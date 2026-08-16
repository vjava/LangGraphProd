$setupCode = @'
$projectDir = "D:\Learning\LangGraphProd\production-rag-langgraph"

if (Test-Path $projectDir) {
    Set-Location -Path $projectDir
    Write-Host "Switched location to: $projectDir" -ForegroundColor Yellow
} else {
    Write-Host "Directory $projectDir not found!" -ForegroundColor Red
    exit
}

Write-Host "Phase 39: Generating Advanced RAG Modules..." -ForegroundColor Cyan

New-Item -ItemType Directory -Force -Path "$projectDir\app\graph" | Out-Null
New-Item -ItemType Directory -Force -Path "$projectDir\app\mcp" | Out-Null
New-Item -ItemType Directory -Force -Path "$projectDir\scripts" | Out-Null

# 1. Multi-Agent Supervisor Module
@'
import logging
from typing import TypedDict, List, Dict, Any, Optional
from langgraph.graph import StateGraph, END
from app.llm.base import LLMProvider
from app.embeddings.base import EmbeddingProvider
from app.graph.graph import build_rag_graph
from sqlalchemy.ext.asyncio import AsyncSession

logger = logging.getLogger(__name__)

class MultiAgentState(TypedDict):
    request_id: str
    user_query: str
    next_agent: Optional[str]
    agent_history: List[str]
    rag_response: Optional[Dict[str, Any]]
    db_response: Optional[str]
    final_answer: Optional[str]

async def supervisor_node(state: MultiAgentState, llm: LLMProvider) -> Dict[str, Any]:
    query = state["user_query"].lower()
    history = state.get("agent_history", [])
    
    if "rag_agent" not in history and any(k in query for k in ["policy", "tenure", "kyc", "document", "loan"]):
        logger.info("Supervisor routing request to: rag_agent")
        return {"next_agent": "rag_agent"}
    elif "db_agent" not in history and any(k in query for k in ["balance", "transaction", "account status"]):
        logger.info("Supervisor routing request to: db_agent")
        return {"next_agent": "db_agent"}
    else:
        logger.info("Supervisor routing request to: synthesizer")
        return {"next_agent": "synthesizer"}

async def rag_agent_node(state: MultiAgentState, db_session: AsyncSession, embedder: EmbeddingProvider, llm: LLMProvider) -> Dict[str, Any]:
    rag_graph = build_rag_graph(db_session=db_session, embedder=embedder, llm=llm)
    rag_input = {
        "request_id": state["request_id"],
        "user_id": None,
        "query": state["user_query"],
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
    result = await rag_graph.ainvoke(rag_input)
    history = state.get("agent_history", []) + ["rag_agent"]
    return {"rag_response": result, "agent_history": history}

async def db_agent_node(state: MultiAgentState) -> Dict[str, Any]:
    res = "Customer account balance: Active, No pending compliance flags."
    history = state.get("agent_history", []) + ["db_agent"]
    return {"db_response": res, "agent_history": history}

async def synthesizer_node(state: MultiAgentState, llm: LLMProvider) -> Dict[str, Any]:
    rag_res = state.get("rag_response", {}).get("answer") if state.get("rag_response") else None
    db_res = state.get("db_response")
    
    if rag_res and db_res:
        final = f"Policy Info: {rag_res}\nAccount Info: {db_res}"
    elif rag_res:
        final = rag_res
    elif db_res:
        final = db_res
    else:
        final = "Unable to route query to appropriate agent."
        
    return {"final_answer": final}

def build_multi_agent_system(db_session: AsyncSession, embedder: EmbeddingProvider, llm: LLMProvider):
    workflow = StateGraph(MultiAgentState)
    
    workflow.add_node("supervisor", lambda state: supervisor_node(state, llm))
    workflow.add_node("rag_agent", lambda state: rag_agent_node(state, db_session, embedder, llm))
    workflow.add_node("db_agent", db_agent_node)
    workflow.add_node("synthesizer", lambda state: synthesizer_node(state, llm))
    
    workflow.set_entry_point("supervisor")
    
    workflow.add_conditional_edges(
        "supervisor",
        lambda state: state["next_agent"],
        {
            "rag_agent": "rag_agent",
            "db_agent": "db_agent",
            "synthesizer": "synthesizer"
        }
    )
    
    workflow.add_edge("rag_agent", "supervisor")
    workflow.add_edge("db_agent", "supervisor")
    workflow.add_edge("synthesizer", END)
    
    return workflow.compile()
'@ | Out-File -FilePath "$projectDir\app\graph\multi_agent.py" -Encoding utf8

# 2. RAG Evaluation Framework Script
@'
import asyncio
import httpx
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("rag_evaluator")

API_URL = "http://localhost:8000/rag/query"

TEST_DATASET = [
    {
        "query": "What is the maximum home loan tenure?",
        "expected_keyword": "30 years",
        "expected_document": "home_loan_policy.txt"
    },
    {
        "query": "What is the minimum age for a home loan?",
        "expected_keyword": "21 years",
        "expected_document": "home_loan_policy.txt"
    },
    {
        "query": "Which documents are valid for identity proof?",
        "expected_keyword": "Passport",
        "expected_document": "kyc_policy.txt"
    }
]

async def run_evaluation():
    total_tests = len(TEST_DATASET)
    retrieval_hits = 0
    keyword_matches = 0

    async with httpx.AsyncClient(timeout=30.0) as client:
        for item in TEST_DATASET:
            payload = {"query": item["query"], "top_k": 5}
            try:
                response = await client.post(API_URL, json=payload)
            except Exception as e:
                logger.error(f"Connection error to {API_URL}: {e}")
                continue
                
            if response.status_code != 200:
                logger.error(f"Failed query evaluation: {item['query']}")
                continue
                
            data = response.json()
            answer = data.get("answer", "")
            sources = data.get("sources", [])
            
            doc_hit = any(item["expected_document"] in s.get("metadata", {}).get("filename", "") for s in sources)
            if doc_hit:
                retrieval_hits += 1
                
            if item["expected_keyword"].lower() in answer.lower():
                keyword_matches += 1

    retrieval_precision = (retrieval_hits / total_tests) * 100 if total_tests > 0 else 0
    answer_accuracy = (keyword_matches / total_tests) * 100 if total_tests > 0 else 0

    print("\n" + "="*40)
    print("      RAG EVALUATION METRICS REPORT      ")
    print("="*40)
    print(f"Total Test Cases      : {total_tests}")
    print(f"Retrieval Precision   : {retrieval_precision:.2f}%")
    print(f"Generation Accuracy   : {answer_accuracy:.2f}%")
    print("="*40 + "\n")

if __name__ == "__main__":
    asyncio.run(run_evaluation())
'@ | Out-File -FilePath "$projectDir\scripts\evaluate_rag.py" -Encoding utf8

# 3. MCP Abstraction Base
@'
from abc import ABC, abstractmethod
from typing import Dict, Any, List

class MCPToolProvider(ABC):
    @abstractmethod
    def get_tool_definitions(self) -> List[Dict[str, Any]]:
        pass

    @abstractmethod
    async def execute_tool(self, tool_name: str, arguments: Dict[str, Any]) -> Any:
        pass

class DatabaseMCPTool(MCPToolProvider):
    def get_tool_definitions(self) -> List[Dict[str, Any]]:
        return [{
            "name": "fetch_user_account",
            "description": "Fetch user account profile and balance",
            "inputSchema": {
                "type": "object",
                "properties": {
                    "account_id": {"type": "string"}
                },
                "required": ["account_id"]
            }
        }]

    async def execute_tool(self, tool_name: str, arguments: Dict[str, Any]) -> Any:
        if tool_name == "fetch_user_account":
            account_id = arguments.get("account_id")
            return {"account_id": account_id, "balance": "$12,450.00", "status": "Active"}
        raise ValueError(f"Unknown MCP tool: {tool_name}")
'@ | Out-File -FilePath "$projectDir\app\mcp\base.py" -Encoding utf8

Write-Host "Phase 39 Complete! All files created cleanly and successfully." -ForegroundColor Green
'@

$setupCode | Out-File -FilePath "setup9.ps1" -Encoding utf8