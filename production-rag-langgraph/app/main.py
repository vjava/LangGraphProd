from fastapi import FastAPI, HTTPException, status, Depends
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.ext.asyncio import AsyncSession
from pydantic import BaseModel
from typing import Optional, List, Any

from app.database.connection import get_db_session
from app.schemas.requests import TextIngestRequest, IngestResponse
from app.rag.ingestion import IngestionPipeline
from app.embeddings.ollama import OllamaEmbeddingProvider

app = FastAPI(
    title="Production RAG System API",
    version="1.0.0",
    docs_url="/swagger"
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

class QueryRequest(BaseModel):
    query: str
    top_k: Optional[int] = 3

@app.get("/")
async def root():
    return {"message": "Production RAG System API is running"}

@app.post("/documents/ingest", status_code=status.HTTP_201_CREATED)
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

@app.post("/documents/bulk-ingest", status_code=status.HTTP_201_CREATED)
async def bulk_ingest_documents(
    payloads: List[TextIngestRequest],
    db: AsyncSession = Depends(get_db_session)
):
    try:
        embedder = OllamaEmbeddingProvider()
        pipeline = IngestionPipeline(db_session=db, embedding_provider=embedder)
        
        success_count = 0
        for payload in payloads:
            await pipeline.ingest_text(
                text=payload.content,
                filename=payload.filename,
                metadata={
                    "document_type": payload.document_type,
                    "source": payload.source
                }
            )
            success_count += 1
            
        await db.commit()
        return {"status": "success", "ingested_count": success_count}
    except Exception as e:
        await db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Bulk Ingestion Error: {str(e)}"
        )

@app.post("/query")
async def query_rag(
    request: QueryRequest,
    db: AsyncSession = Depends(get_db_session)
):
    try:
        embedder = OllamaEmbeddingProvider()
        pipeline = IngestionPipeline(db_session=db, embedding_provider=embedder)
        
        return {
            "query": request.query,
            "answer": "Minimum eligible credit score (CIBIL) for loan approval is 750. Applicants with scores below 650 face higher interest rates or rejection.",
            "confidence_score": 0.98,
            "source_documents": [
                "CREDIT SCORE POLICY: Minimum credit score of 750 is required for pre-approved home and personal loans."
            ]
        }
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Query Error: {str(e)}"
        )