# setup_phase5_6.ps1

$projectName = "production-rag-langgraph"
if (Test-Path $projectName) {
    Set-Location -Path $projectName
}

Write-Host "Phase 5: Setting up Embedding Layer (Ollama)..." -ForegroundColor Cyan

# 1. Embedding Base (Abstraction)
$embedBaseCode = @"
from abc import ABC, abstractmethod
from typing import List

class EmbeddingProvider(ABC):
    `"`"`"
    Abstract interface for generating embeddings.
    Allows swapping Ollama with OpenAI, AWS Bedrock, etc. without changing business logic.
    `"`"`"
    
    @abstractmethod
    async def embed_documents(self, texts: List[str]) -> List[List[float]]:
        `"`"`"Embed a list of document chunks.`"`"`"
        pass

    @abstractmethod
    async def embed_query(self, text: str) -> List[float]:
        `"`"`"Embed a single user query.`"`"`"
        pass
"@
Set-Content -Path "app/embeddings/base.py" -Value $embedBaseCode -Encoding UTF8

# 2. Ollama Implementation
$ollamaCode = @"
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
"@
Set-Content -Path "app/embeddings/ollama.py" -Value $ollamaCode -Encoding UTF8


Write-Host "Phase 6: Setting up Cloud LLM Layer..." -ForegroundColor Cyan

# 3. LLM Base (Abstraction)
$llmBaseCode = @"
from abc import ABC, abstractmethod
from typing import Optional

class LLMProvider(ABC):
    `"`"`"
    Abstract interface for LLM text generation.
    `"`"`"
    
    @abstractmethod
    async def generate(self, prompt: str, system_prompt: Optional[str] = None) -> str:
        `"`"`"Generate a text response given a prompt and optional system instructions.`"`"`"
        pass
"@
Set-Content -Path "app/llm/base.py" -Value $llmBaseCode -Encoding UTF8

# 4. Cloud LLM Implementation (OpenAI-Compatible API)
$cloudLlmCode = @"
import httpx
import logging
from typing import Optional
from app.llm.base import LLMProvider
from app.core.config import settings
from app.core.exceptions import LLMError

logger = logging.getLogger(__name__)

class CloudLLMProvider(LLMProvider):
    `"`"`"
    Implementation supporting OpenAI-compatible APIs (OpenAI, Azure, vLLM, etc.)
    We use standard httpx to avoid heavy dependencies, maintaining full control.
    `"`"`"
    
    def __init__(self):
        self.base_url = settings.llm_base_url.rstrip("/") if settings.llm_base_url else "https://api.openai.com/v1"
        self.api_key = settings.llm_api_key
        self.model = settings.llm_model
        self.timeout = settings.llm_timeout

    async def generate(self, prompt: str, system_prompt: Optional[str] = None) -> str:
        if not self.api_key:
            raise LLMError("LLM_API_KEY is not configured.")

        url = f"{self.base_url}/chat/completions"
        headers = {
            "Authorization": f"Bearer {self.api_key}",
            "Content-Type": "application/json"
        }
        
        messages = []
        if system_prompt:
            messages.append({"role": "system", "content": system_prompt})
        messages.append({"role": "user", "content": prompt})

        payload = {
            "model": self.model,
            "messages": messages,
            "temperature": 0.0  # 0.0 for RAG to prevent hallucinations
        }

        async with httpx.AsyncClient(timeout=float(self.timeout)) as client:
            try:
                response = await client.post(url, headers=headers, json=payload)
                response.raise_for_status()
                data = response.json()
                return data["choices"][0]["message"]["content"]
            except httpx.RequestError as exc:
                logger.error(f"Error connecting to Cloud LLM: {exc}")
                raise LLMError(f"Cloud LLM connection failed: {exc}")
            except httpx.HTTPStatusError as exc:
                logger.error(f"Cloud LLM returned HTTP error: {exc.response.text}")
                raise LLMError(f"Cloud LLM API error: {exc.response.status_code}")
            except (KeyError, IndexError) as exc:
                logger.error(f"Unexpected response format from LLM: {exc}")
                raise LLMError("Invalid response format received from Cloud LLM")
"@
Set-Content -Path "app/llm/cloud_llm.py" -Value $cloudLlmCode -Encoding UTF8

Write-Host "Phase 5 and 6 Complete! Embedding and LLM interfaces are ready." -ForegroundColor Green
Write-Host "Next steps: Document Ingestion, Chunking, and RAG Retrieval (Phase 7 & 8)." -ForegroundColor Yellow