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
