class RAGApplicationError(Exception):
    """Base exception for the RAG Application."""
    pass

class ConfigurationError(RAGApplicationError): pass
class DatabaseError(RAGApplicationError): pass
class EmbeddingError(RAGApplicationError): pass
class LLMError(RAGApplicationError): pass
class DocumentProcessingError(RAGApplicationError): pass
class RetrievalError(RAGApplicationError): pass
class ValidationError(RAGApplicationError): pass
