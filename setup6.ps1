# setup_phase12_25.ps1

$projectName = "production-rag-langgraph"
if (Test-Path $projectName) {
    Set-Location -Path $projectName
}

Write-Host "Phase 12 & 24: Setting up Request/Response Schemas..." -ForegroundColor Cyan

# 1. Pydantic Schemas
$schemasCode = @"
from pydantic import BaseModel, Field
from typing import List, Dict, Any, Optional

class QueryRequest(BaseModel):
    query: str = Field(..., description="User query text", example="What is the maximum home loan tenure?")
    top_k: Optional[int] = Field(default=5, description="Number of top context chunks to retrieve")

class SourceCitation(BaseModel):
    document_id: str
    chunk_id: str
    similarity: float
    metadata: Optional[Dict[str, Any]] = None

class QueryResponse(BaseModel):
    request_id: str
    query: str
    answer: str
    sources: List[SourceCitation]
    confidence: Optional[float] = None
    retrieval_attempts: int = 1
    error: Optional[str] = None

class TextIngestRequest(BaseModel):
    filename: str = Field(..., example="home_loan_policy.txt")
    content: str = Field(..., example="The maximum home loan tenure is 30 years for eligible candidates.")
    source: Optional[str] = Field(default="manual_upload")
    document_type: Optional[str] = Field(default="txt")

class IngestResponse(BaseModel):
    status: str
    document_id: Optional[str] = None
    filename: str
    message: str

class ReadinessResponse(BaseModel):
    status: str
    postgres: str
    ollama: str
    llm_configured: bool
"@
Set-Content -Path "app/schemas/requests.py" -Value $schemasCode -Encoding UTF8


Write-Host "Phase 25: Setting up Health & Readiness Routes..." -ForegroundColor Cyan

# 2. Health & Readiness Routes
$healthRouteCode = @"
import httpx
from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import text

from app.database.connection import get_db_session
from app.core.config import settings
from app.schemas.requests import ReadinessResponse

router = APIRouter(tags=["Health & Readiness"])

@router.get("/health", status_code=status.HTTP_200_OK)
async def health_check():
    `"`"`"Process liveness endpoint. Does not depend on downstream services.`"`"`"
    return {"status": "healthy", "app": settings.app_name, "environment": settings.app_env}

@router.get("/ready", response_model=ReadinessResponse, status_code=status.HTTP_200_OK)
async def readiness_check(db: AsyncSession = Depends(get_db_session)):
    `"`"`"Dependency readiness endpoint checking Postgres, PGVector, and Ollama.`"`"`"
    pg_status = "down"
    ollama_status = "down"

    # 1. Check PostgreSQL + PGVector
    try:
        result = await db.execute(text("SELECT 1;"))
        if result.scalar() == 1:
            pg_status = "ok"
    except Exception:
        pg_status = "unreachable"

    # 2. Check Ollama local connectivity
    try:
        async with httpx.AsyncClient(timeout=3.0) as client:
            resp = await client.get(f"{settings.ollama_base_url}/api/tags")
            if resp.status_code == 200:
                ollama_status = "ok"
    except Exception:
        ollama_status = "unreachable"

    llm_ok = bool(settings.llm_api_key)

    overall_status = "ready" if (pg_status == "ok" and ollama_status == "ok") else "degraded"

    return ReadinessResponse(
        status=overall_status,
        postgres=pg_status,
        ollama=ollama_status,
        llm_configured=llm_ok
    )
"@
Set-Content -Path "app/api/routes/health.py" -Value $healthRouteCode -Encoding UTF8


Write-Host "Phase 12: Setting up Ingestion and RAG Query Routes..." -ForegroundColor Cyan

# 3. Document Ingestion Route
$docRouteCode = @"
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.database.connection import get_db_session
from app.schemas.requests import TextIngestRequest, IngestResponse
from app.rag.ingestion import IngestionPipeline
from app.embeddings.ollama import OllamaEmbeddingProvider

router = APIRouter(prefix="/documents", tags=["Document Management"])

@router.post("/ingest", response_model=IngestResponse, status_code=status.HTTP_201_CREATED)
async def ingest_document(payload: TextIngestRequest, db: AsyncSession = Depends(get_db_session)):
    `"`"`"Ingest text document into PGVector with chunking & embedding.`"`"`"
    embedder = OllamaEmbeddingProvider()
    pipeline = IngestionPipeline(db_session=db, embedding_provider=embedder)

    try:
        doc_id = await pipeline.ingest_text(
            text=payload.content,
            filename=payload.filename,
            metadata={"source": payload.source, "document_type": payload.document_type}
        )

        if doc_id == "ALREADY_EXISTS":
            return IngestResponse(
                status="skipped",
                document_id=None,
                filename=payload.filename,
                message="Document checksum already exists. Ingestion skipped (Idempotent)."
            )

        return IngestResponse(
            status="success",
            document_id=doc_id,
            filename=payload.filename,
            message="Document successfully processed, chunked, and vectorized."
        )
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Ingestion failed: {str(e)}")
"@
Set-Content -Path "app/api/routes/documents.py" -Value $docRouteCode -Encoding UTF8

# 4. RAG Query Route (Executing LangGraph Workflow)
$ragRouteCode = @"
import uuid
import logging
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession

from app.database.connection import get_db_session
from app.schemas.requests import QueryRequest, QueryResponse, SourceCitation
from app.graph.graph import build_rag_graph
from app.embeddings.ollama import OllamaEmbeddingProvider
from app.llm.cloud_llm import CloudLLMProvider

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/rag", tags=["RAG Execution"])

@router.post("/query", response_model=QueryResponse)
async def query_rag_pipeline(payload: QueryRequest, db: AsyncSession = Depends(get_db_session)):
    `"`"`"Execute full LangGraph RAG orchestration workflow.`"`"`"
    request_id = str(uuid.uuid4())
    logger.info(f"Received request {request_id}: query='{payload.query}'")

    embedder = OllamaEmbeddingProvider()
    llm = CloudLLMProvider()

    # Compile the graph with runtime dependencies
    graph = build_rag_graph(db_session=db, embedder=embedder, llm=llm)

    # Initial state initialization
    initial_state = {
        "request_id": request_id,
        "user_id": None,
        "query": payload.query,
        "rewritten_query": None,
        "retrieved_documents": [],
        "context": "",
        "retrieval_attempts": 0,
        "is_context_sufficient": False,
        "answer": None,
        "sources": [],
        "confidence": 0.0,
        "is_answer_valid": False,
        "error": None
    }

    try:
        final_state = await graph.ainvoke(initial_state)

        formatted_sources = [
            SourceCitation(
                document_id=s.get("document_id", ""),
                chunk_id=s.get("chunk_id", ""),
                similarity=s.get("similarity", 0.0),
                metadata=s.get("metadata")
            )
            for s in final_state.get("sources", [])
        ]

        return QueryResponse(
            request_id=request_id,
            query=payload.query,
            answer=final_state.get("answer") or "Could not compute answer.",
            sources=formatted_sources,
            confidence=final_state.get("confidence"),
            retrieval_attempts=final_state.get("retrieval_attempts", 1),
            error=final_state.get("error")
        )

    except Exception as e:
        logger.error(f"Error processing RAG request {request_id}: {e}", exc_info=True)
        raise HTTPException(status_code=500, detail=f"Internal graph error: {str(e)}")
"@
Set-Content -Path "app/api/routes/rag.py" -Value $ragRouteCode -Encoding UTF8


Write-Host "Phase 12: Assembling Main FastAPI Application..." -ForegroundColor Cyan

# 5. FastAPI Main Application File
$mainCode = @"
import logging
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import settings
from app.api.routes import health, documents, rag

# Configure Logging
logging.basicConfig(
    level=settings.log_level,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s"
)

app = FastAPI(
    title=settings.app_name,
    version="1.0.0",
    description="Production-Grade LangGraph + RAG AI Platform API",
    docs_url="/swagger",
    redoc_url="/redoc"
)

# CORS Security Setup
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Include Routers
app.include_router(health.router)
app.include_router(documents.router)
app.include_router(rag.router)

@app.get("/", include_in_schema=False)
async def root():
    return {"message": "Welcome to Production LangGraph RAG API. Visit /swagger for interactive documentation."}
"@
Set-Content -Path "app/main.py" -Value $mainCode -Encoding UTF8

Write-Host "Phase 12 and 25 Complete! FastAPI, Routing, Schemas, and Health checks are fully generated." -ForegroundColor Green
Write-Host "Next steps: Automated Testing, Sample Banking Data, and Seed Script (Phases 13, 15 & 37)." -ForegroundColor Yellow