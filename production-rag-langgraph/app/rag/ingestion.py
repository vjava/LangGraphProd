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
    """
    Production-grade ingestion pipeline.
    Ensures idempotency (no duplicate embeddings) and transaction safety.
    """
    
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
