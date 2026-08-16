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
    """Execute full LangGraph RAG orchestration workflow."""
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
