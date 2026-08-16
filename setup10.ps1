D:\Learning\LangGraphProd\production-rag-langgraph = "D:\Learning\LangGraphProd\production-rag-langgraph"

if (Test-Path $projectDir) {
    Set-Location -Path $projectDir
    Write-Host "Switched location to: $projectDir" -ForegroundColor Yellow
} else {
    Write-Host "Directory $projectDir not found!" -ForegroundColor Red
    exit
}

Write-Host "Adding Multi-Agent Router, Web Search Fallback, and Streamlit Dashboard..." -ForegroundColor Cyan

New-Item -ItemType Directory -Force -Path "$projectDir\app\api\routes" | Out-Null
New-Item -ItemType Directory -Force -Path "$projectDir\app\graph\nodes" | Out-Null

# 1. Multi-Agent Router Endpoint (app/api/routes/multi_agent.py)
Set-Content -Path "$projectDir\app\api\routes\multi_agent.py" -Value '
from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from typing import Optional, Dict, Any, List
import uuid

from app.database.connection import get_db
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
' -Encoding UTF8

# 2. Web Search Fallback Node (app/graph/nodes/web_search.py)
Set-Content -Path "$projectDir\app\graph\nodes\web_search.py" -Value '
import logging
from typing import Dict, Any

logger = logging.getLogger(__name__)

async def web_search_fallback_node(state: Dict[str, Any]) -> Dict[str, Any]:
    query = state.get("rewritten_query") or state.get("query")
    logger.info(f"Context insufficient. Executing Web Search Fallback for: {query}")
    
    try:
        from duckduckgo_search import DDGS
        with DDGS() as ddgs:
            results = list(ddgs.text(query, max_results=3))
            
        if results:
            search_context = "\n\n".join([f"Source: {r[\"href\"]}\nContent: {r[\"body\"]}" for r in results])
            logger.info("Web Search successfully retrieved fallback context.")
            return {
                "context": f"[WEB SEARCH FALLBACK DATA]\n{search_context}",
                "is_context_sufficient": True
            }
        else:
            logger.warning("Web search returned no results.")
            return {"context": "No relevant web search results found.", "is_context_sufficient": False}
    except Exception as e:
        logger.error(f"Web Search Fallback Error: {e}")
        return {"context": f"Web search error: {str(e)}", "is_context_sufficient": False}
' -Encoding UTF8

# 3. Streamlit Dashboard App (app/ui_dashboard.py)
Set-Content -Path "$projectDir\app\ui_dashboard.py" -Value '
import streamlit as st
import requests

st.set_page_config(
    page_title="Enterprise RAG & Multi-Agent Platform",
    page_icon="🤖",
    layout="wide"
)

API_BASE_URL = "http://localhost:8000"

st.title("🤖 Production-Grade LangGraph RAG & Multi-Agent Dashboard")

tab1, tab2, tab3 = st.tabs(["💬 RAG Query Chat", "🧠 Multi-Agent Supervisor", "📄 Document Management"])

with tab1:
    st.header("RAG Context Retrieval Chat")
    query_input = st.text_input("Ask a question about internal policies:", "What is the maximum home loan tenure?")
    top_k = st.slider("Select Top K Chunks:", min_value=1, max_value=10, value=5)
    
    if st.button("Submit RAG Query", type="primary"):
        with st.spinner("Processing through LangGraph state machine..."):
            try:
                res = requests.post(
                    f"{API_BASE_URL}/rag/query",
                    json={"query": query_input, "top_k": top_k}
                )
                if res.status_code == 200:
                    data = res.json()
                    st.success("Query Processed Successfully!")
                    st.markdown("### **Answer:**")
                    st.write(data.get("answer"))
                    st.metric("Confidence Score", f"{data.get(\"confidence\", 0)*100:.1f}%")
                    
                    with st.expander("🔍 View Retrieved Sources"):
                        for idx, src in enumerate(data.get("sources", []), 1):
                            st.markdown(f"**Source {idx}:** {src.get(\"metadata\", {}).get(\"filename\", \"N/A\")}")
                            st.json(src)
                else:
                    st.error(f"API Error ({res.status_code}): {res.text}")
            except Exception as e:
                st.error(f"Failed to connect to API: {e}")

with tab2:
    st.header("Multi-Agent Supervisor Intelligent Router")
    multi_query = st.text_input("Enter complex query (Policy + Account):", "What is the KYC policy requirement?")
    
    if st.button("Execute Multi-Agent Workflow"):
        with st.spinner("Routing between RAG Agent and DB Agent..."):
            try:
                res = requests.post(
                    f"{API_BASE_URL}/multi-agent/query",
                    json={"query": multi_query}
                )
                if res.status_code == 200:
                    data = res.json()
                    st.success("Supervisor Finished Routing!")
                    st.markdown("### **Final Synthesized Answer:**")
                    st.write(data.get("final_answer"))
                    st.markdown(f"**Execution History:** {\" ➔ \".join(data.get(\"agent_history\", []))}")
                else:
                    st.error(f"Error ({res.status_code}): {res.text}")
            except Exception as e:
                st.error(f"Connection failed: {e}")

with tab3:
    st.header("Ingest New Knowledge Document")
    uploaded_file = st.file_uploader("Choose a policy file (.txt, .md)", type=["txt", "md"])
    doc_type = st.selectbox("Document Type", ["policy", "procedure", "kyc", "general"])
    
    if uploaded_file is not None:
        if st.button("Upload and Vectorize"):
            with st.spinner("Processing, Chunking & Embedding..."):
                files = {"file": (uploaded_file.name, uploaded_file.getvalue(), "text/plain")}
                params = {"document_type": doc_type, "source": "streamlit_ui"}
                try:
                    res = requests.post(f"{API_BASE_URL}/documents/ingest", files=files, params=params)
                    if res.status_code in [200, 201]:
                        st.success(f"Successfully Ingested: {uploaded_file.name}")
                        st.json(res.json())
                    else:
                        st.error(f"Ingestion Error: {res.text}")
                except Exception as e:
                    st.error(f"Failed to ingest: {e}")
' -Encoding UTF8

# 4. Update app/main.py with Multi-Agent router
Set-Content -Path "$projectDir\app\main.py" -Value '
import logging
from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import settings
from app.api.routes import health, documents, rag, multi_agent
from app.database.connection import engine
from app.database.models import Base

logging.basicConfig(
    level=settings.log_level,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s"
)

logger = logging.getLogger(__name__)

@asynccontextmanager
async def lifespan(app: FastAPI):
    async with engine.begin() as conn:
        logger.info("creating database tables if not existing...")
        await conn.run_sync(Base.metadata.create_all)
    yield

app = FastAPI(
    title=settings.app_name,
    version="1.0.0",
    description="Production-Grade LangGraph + RAG AI Platform API",
    docs_url="/swagger",
    redoc_url="/redoc",
    lifespan=lifespan
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(health.router)
app.include_router(documents.router)
app.include_router(rag.router)
app.include_router(multi_agent.router)

@app.get("/", include_in_schema=False)
async def root():
    return {"message": "Welcome to Production LangGraph RAG API. Visit /swagger for interactive documentation."}
' -Encoding UTF8

Write-Host "All 3 components written successfully to production-rag-langgraph!" -ForegroundColor Green
