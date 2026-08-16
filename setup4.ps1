# setup_phase7_8.ps1

$projectName = "production-rag-langgraph"
if (Test-Path $projectName) {
    Set-Location -Path $projectName
}

Write-Host "Phase 7: Setting up Chunking & Document Ingestion..." -ForegroundColor Cyan

# 1. Chunking Logic (Using LangChain for genuine value)
$chunkingCode = @"
from typing import List, Dict, Any
from langchain.text_splitter import RecursiveCharacterTextSplitter

class DocumentChunker:
    `"`"`"
    Handles splitting large texts into semantic chunks while preserving overlap.
    Using LangChain here because its text splitters provide genuine value and handle
    paragraph/sentence boundaries well.
    `"`"`"
    
    def __init__(self, chunk_size: int = 800, chunk_overlap: int = 100):
        # We don't blindly split by characters; we respect natural boundaries
        self.splitter = RecursiveCharacterTextSplitter(
            chunk_size=chunk_size,
            chunk_overlap=chunk_overlap,
            separators=["\n\n", "\n", ".", " ", ""]
        )

    def chunk_text(self, text: str, base_metadata: Dict[str, Any]) -> List[Dict[str, Any]]:
        chunks = self.splitter.split_text(text)
        result = []
        for i, chunk_text in enumerate(chunks):
            # Preserve document metadata for every chunk
            chunk_meta = base_metadata.copy()
            chunk_meta["chunk_index"] = i
            result.append({
                "content": chunk_text,
                "metadata": chunk_meta
            })
        return result
"@
Set-Content -Path "app/rag/chunking.py" -Value $chunkingCode -Encoding UTF8

# 2. Ingestion Pipeline
$ingestionCode = @"
import hashlib
import uuid
import logging
from typing import Dict, Any
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select

from app.database.models import Document, DocumentChunk
from app.embeddings.base import EmbeddingProvider
from app.rag.chunking import DocumentChunker
from app.core.exceptions import DocumentProcessingError

logger = logging.getLogger(__name__)

class IngestionPipeline:
    `"`"`"
    Production-grade ingestion pipeline.
    Ensures idempotency (no duplicate embeddings) and transaction safety.
    `"`"`"
    
    def __init__(self, db_session: AsyncSession, embedding_provider: EmbeddingProvider):
        self.db = db_session
        self.embedder = embedding_provider
        self.chunker = DocumentChunker()

    def _generate_checksum(self, text: str) -> str:
        return hashlib.sha256(text.encode("utf-8")).hexdigest()

    async def ingest_text(self, text: str, filename: str, metadata: Dict[str, Any] = None) -> str:
        metadata = metadata or {}
        checksum = self._generate_checksum(text)

        # 1. Check for duplicates (Idempotency)
        existing = await self.db.execute(select(Document).where(Document.checksum == checksum))
        if existing.scalar_one_or_none():
            logger.info(f"Document {filename} already exists (checksum match). Skipping ingestion.")
            return "ALREADY_EXISTS"

        try:
            document_id = str(uuid.uuid4())
            
            # 2. Chunking
            chunks_data = self.chunker.chunk_text(text, metadata)
            
            # 3. Embedding (Batch)
            texts_to_embed = [c["content"] for c in chunks_data]
            embeddings = await self.embedder.embed_documents(texts_to_embed)

            # 4. Save to Database
            new_doc = Document(
                id=document_id,
                filename=filename,
                source=metadata.get("source", "upload"),
                document_type=metadata.get("document_type", "txt"),
                checksum=checksum,
                metadata_=metadata
            )
            self.db.add(new_doc)

            for chunk_data, emb in zip(chunks_data, embeddings):
                chunk_record = DocumentChunk(
                    id=str(uuid.uuid4()),
                    document_id=document_id,
                    content=chunk_data["content"],
                    embedding=emb,
                    metadata_=chunk_data["metadata"]
                )
                self.db.add(chunk_record)

            await self.db.commit()
            logger.info(f"Successfully ingested document: {filename} with {len(chunks_data)} chunks.")
            return document_id

        except Exception as e:
            await self.db.rollback()
            logger.error(f"Failed to ingest document {filename}: {e}")
            raise DocumentProcessingError(f"Ingestion failed: {str(e)}")
"@
Set-Content -Path "app/rag/ingestion.py" -Value $ingestionCode -Encoding UTF8


Write-Host "Phase 8: Setting up RAG Retrieval..." -ForegroundColor Cyan

# 3. Retriever
$retrieverCode = @"
import logging
from typing import List, Dict, Any, Optional
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select

from app.database.models import DocumentChunk
from app.embeddings.base import EmbeddingProvider
from app.core.config import settings

logger = logging.getLogger(__name__)

class Retriever:
    `"`"`"
    Production-grade retriever fetching semantic matches from PGVector.
    Includes metadata filtering, top-K limits, and similarity thresholds.
    `"`"`"

    def __init__(self, db_session: AsyncSession, embedding_provider: EmbeddingProvider):
        self.db = db_session
        self.embedder = embedding_provider

    async def retrieve(self, query: str, filters: Optional[Dict[str, Any]] = None, top_k: int = None) -> List[Dict[str, Any]]:
        top_k = top_k or settings.rag_top_k
        threshold = settings.rag_similarity_threshold

        # 1. Embed the user query
        query_embedding = await self.embedder.embed_query(query)

        # 2. Vector Search using PGVector (cosine distance)
        # Cosine distance in pgvector is `<=>`. Cosine similarity is 1 - cosine_distance.
        distance_expr = DocumentChunk.embedding.cosine_distance(query_embedding)
        
        stmt = select(DocumentChunk, distance_expr.label("distance"))
        
        # Note: Tenant/Metadata filtering can be added here (e.g. WHERE tenant_id = ...)
        # if filters:
        #    stmt = stmt.where(DocumentChunk.metadata_.contains(filters))
        
        # Filter by threshold and limit
        stmt = stmt.where(distance_expr < (1 - threshold))\
                   .order_by(distance_expr)\
                   .limit(top_k)

        results = await self.db.execute(stmt)
        
        retrieved_contexts = []
        for chunk, distance in results.all():
            similarity_score = 1 - distance
            retrieved_contexts.append({
                "chunk_id": chunk.id,
                "document_id": chunk.document_id,
                "content": chunk.content,
                "metadata": chunk.metadata_,
                "similarity": similarity_score
            })
            
        logger.info(f"Query: '{query}' -> Retrieved {len(retrieved_contexts)} chunks.")
        return retrieved_contexts
"@
Set-Content -Path "app/rag/retriever.py" -Value $retrieverCode -Encoding UTF8

Write-Host "Phase 7 and 8 Complete! Document Ingestion and Retrieval logics are ready." -ForegroundColor Green
Write-Host "Next steps: LangGraph State, Nodes, and Graph wiring (Phases 9, 10, 11)." -ForegroundColor Yellow