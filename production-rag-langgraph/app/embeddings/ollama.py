import httpx
import logging
from typing import List
from app.embeddings.base import EmbeddingProvider
from app.core.config import settings
from app.core.exceptions import EmbeddingError

logger = logging.getLogger(__name__)

class OllamaEmbeddingProvider(EmbeddingProvider):
    def __init__(self):
        self.base_url = settings.ollama_base_url.rstrip("/")
        self.model = settings.ollama_embedding_model

    async def _call_ollama(self, prompt: str) -> List[float]:
        url = f"{self.base_url}/api/embeddings"
        payload = {
            "model": self.model,
            "prompt": prompt
        }
        
        # Timeout handling is mandatory for production external calls
        async with httpx.AsyncClient(timeout=30.0) as client:
            try:
                response = await client.post(url, json=payload)
                response.raise_for_status()
                data = response.json()
                return data.get("embedding", [])
            except httpx.RequestError as exc:
                logger.error(f"Error connecting to Ollama: {exc}")
                raise EmbeddingError(f"Ollama connection failed: {exc}")
            except httpx.HTTPStatusError as exc:
                logger.error(f"Ollama returned HTTP error: {exc}")
                raise EmbeddingError(f"Ollama API error: {exc}")

    async def embed_documents(self, texts: List[str]) -> List[List[float]]:
        # In a real heavy-load production, this should be batched concurrently.
        # Ollama handles one at a time efficiently on local GPUs.
        embeddings = []
        for text in texts:
            emb = await self._call_ollama(text)
            embeddings.append(emb)
        return embeddings

    async def embed_query(self, text: str) -> List[float]:
        return await self._call_ollama(text)
