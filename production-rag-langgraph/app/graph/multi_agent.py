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
