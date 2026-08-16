import httpx
import logging
from typing import Optional
from app.llm.base import LLMProvider
from app.core.config import settings
from app.core.exceptions import LLMError

logger = logging.getLogger(__name__)

class CloudLLMProvider(LLMProvider):
    """
    Implementation supporting OpenAI-compatible APIs (OpenAI, Azure, vLLM, etc.)
    We use standard httpx to avoid heavy dependencies, maintaining full control.
    """
    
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
