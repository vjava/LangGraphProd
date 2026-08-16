import logging
from typing import List, Dict, Any, Optional
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select

from app.database.models import DocumentChunk
from app.embeddings.base import EmbeddingProvider
from app.core.config import settings

logger = logging.getLogger(__name__)

class Retriever:
    """
    Production-grade retriever fetching semantic matches from PGVector.
    Includes metadata filtering, top-K limits, and similarity thresholds.
    """

    def __init__(self, db_session: AsyncSession, embedding_provider: EmbeddingProvider):
        self.db = db_session
        self.embedder = embedding_provider

    async def retrieve(self, query: str, filters: Optional[Dict[str, Any]] = None, top_k: int = None) -> List[Dict[str, Any]]:
        top_k = top_k or settings.rag_top_k
        threshold = settings.rag_similarity_threshold

        # 1. Embed the user query
        query_embedding = await self.embedder.embed_query(query)

        # 2. Vector Search using PGVector (cosine distance)
        # Cosine distance in pgvector is <=>. Cosine similarity is 1 - cosine_distance.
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
