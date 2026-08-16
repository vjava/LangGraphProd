from abc import ABC, abstractmethod
from typing import List

class EmbeddingProvider(ABC):
    """
    Abstract interface for generating embeddings.
    Allows swapping Ollama with OpenAI, AWS Bedrock, etc. without changing business logic.
    """
    
    @abstractmethod
    async def embed_documents(self, texts: List[str]) -> List[List[float]]:
        """Embed a list of document chunks."""
        pass

    @abstractmethod
    async def embed_query(self, text: str) -> List[float]:
        """Embed a single user query."""
        pass
