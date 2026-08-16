from typing import TypedDict, List, Dict, Any, Optional

class RAGState(TypedDict):
    """
    Shared memory/state for the entire LangGraph execution pipeline.
    """
    request_id: str
    user_id: Optional[str]
    query: str
    rewritten_query: Optional[str]

    retrieved_documents: List[Dict[str, Any]]
    context: str

    retrieval_attempts: int
    is_context_sufficient: bool

    answer: Optional[str]
    sources: List[Dict[str, Any]]
    confidence: Optional[float]
    is_answer_valid: bool

    error: Optional[str]
