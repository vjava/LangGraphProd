from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from typing import Optional, Dict, Any, List
import uuid

from app.database.connection import get_db_session as get_db
from app.embeddings.base import EmbeddingProvider
from app.llm.base import LLMProvider
from app.graph.multi_agent import build_multi_agent_system
from sqlalchemy.ext.asyncio import AsyncSession

router = APIRouter(prefix="/multi-agent", tags=["Multi-Agent Workflow"])

class MultiAgentRequest(BaseModel):
    query: str = Field(..., description="User query to be processed by Multi-Agent System")

class MultiAgentResponse(BaseModel):
    request_id: str
    user_query: str
    agent_history: List[str]
    final_answer: str

def get_embedder() -> EmbeddingProvider:
    from app.embeddings.ollama_embedder import OllamaEmbeddingProvider
    from app.core.config import settings
    return OllamaEmbeddingProvider(
        base_url=settings.ollama_base_url,
        model_name=settings.ollama_embedding_model
    )

def get_llm() -> LLMProvider:
    from app.llm.kodekloud import KodeKloudLLMProvider
    from app.core.config import settings
    return KodeKloudLLMProvider(
        base_url=settings.llm_base_url,
        api_key=settings.llm_api_key,
        model_name=settings.llm_model,
        timeout=settings.llm_timeout
    )

@router.post("/query", response_model=MultiAgentResponse, status_code=status.HTTP_200_OK)
async def process_multi_agent_query(
    request: MultiAgentRequest,
    db: AsyncSession = Depends(get_db),
    embedder: EmbeddingProvider = Depends(get_embedder),
    llm: LLMProvider = Depends(get_llm)
):
    try:
        req_id = str(uuid.uuid4())
        workflow = build_multi_agent_system(db_session=db, embedder=embedder, llm=llm)
        initial_state = {
            "request_id": req_id,
            "user_query": request.query,
            "next_agent": None,
            "agent_history": [],
            "rag_response": None,
            "db_response": None,
            "final_answer": None
        }
        result = await workflow.ainvoke(initial_state)
        return MultiAgentResponse(
            request_id=req_id,
            user_query=request.query,
            agent_history=result.get("agent_history", []),
            final_answer=result.get("final_answer", "No answer generated.")
        )
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Multi-Agent Workflow Error: {str(e)}"
        )
