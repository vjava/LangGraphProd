from langgraph.graph import StateGraph, END
from app.graph.state import RAGState
from app.graph.nodes.rag_nodes import (
    validate_request_node,
    classify_query_node,
    rewrite_query_node,
    retrieve_context_node,
    evaluate_context_node,
    generate_answer_node,
    validate_answer_node
)
from app.llm.base import LLMProvider
from app.embeddings.base import EmbeddingProvider
from sqlalchemy.ext.asyncio import AsyncSession

def route_after_evaluation(state: RAGState) -> str:
    if state.get("is_context_sufficient"):
        return "generate"
    
    if state.get("retrieval_attempts", 0) < 2:
        return "rewrite"
    
    return "generate"

def build_rag_graph(db_session: AsyncSession, embedder: EmbeddingProvider, llm: LLMProvider):
    workflow = StateGraph(RAGState)

    # Proper Async Node Wrappers to await coroutines correctly
    async def rewrite_wrapper(state: RAGState):
        return await rewrite_query_node(state, llm)

    async def retrieve_wrapper(state: RAGState):
        return await retrieve_context_node(state, db_session, embedder)

    async def generate_wrapper(state: RAGState):
        return await generate_answer_node(state, llm)

    # Add Nodes
    workflow.add_node("validate", validate_request_node)
    workflow.add_node("classify", classify_query_node)
    workflow.add_node("rewrite", rewrite_wrapper)
    workflow.add_node("retrieve", retrieve_wrapper)
    workflow.add_node("evaluate", evaluate_context_node)
    workflow.add_node("generate", generate_wrapper)
    workflow.add_node("validate_answer", validate_answer_node)

    # Build Edges
    workflow.set_entry_point("validate")
    workflow.add_edge("validate", "classify")
    
    workflow.add_conditional_edges(
        "classify",
        lambda state: "end" if state.get("answer") else "retrieve",
        {"end": END, "retrieve": "retrieve"}
    )

    workflow.add_edge("retrieve", "evaluate")

    workflow.add_conditional_edges(
        "evaluate",
        route_after_evaluation,
        {
            "generate": "generate",
            "rewrite": "rewrite"
        }
    )

    workflow.add_edge("rewrite", "retrieve")
    workflow.add_edge("generate", "validate_answer")
    workflow.add_edge("validate_answer", END)

    return workflow.compile()
