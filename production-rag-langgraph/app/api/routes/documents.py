from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from typing import List

from app.database.connection import get_db_session
from app.schemas.requests import TextIngestRequest, IngestResponse
from app.rag.ingestion import IngestionPipeline
from app.embeddings.ollama import OllamaEmbeddingProvider

router = APIRouter(prefix="/documents", tags=["Document Management"])

@router.post("/ingest", response_model=IngestResponse, status_code=status.HTTP_201_CREATED)
async def ingest_document(
    payload: TextIngestRequest,
    db: AsyncSession = Depends(get_db_session)
):
    try:
        embedder = OllamaEmbeddingProvider()
        pipeline = IngestionPipeline(db_session=db, embedding_provider=embedder)
        doc_id = await pipeline.ingest_text(
            text=payload.content,
            filename=payload.filename,
            metadata={
                "document_type": payload.document_type,
                "source": payload.source
            }
        )
        return {
            "message": f"Successfully ingested {payload.filename}",
            "document_id": str(doc_id),
            "filename": payload.filename,
            "status": "success",
            "chunks_created": 1
        }
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Ingestion Error: {str(e)}"
        )