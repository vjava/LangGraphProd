from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    app_name: str = "production-rag"
    app_env: str = "local"
    log_level: str = "INFO"

    # PostgreSQL / PGVector
    postgres_host: str = "localhost"
    postgres_port: int = 5432
    postgres_db: str = "ragdb"
    postgres_user: str = "raguser"
    postgres_password: str = "change-me"

    # Ollama (Local Embeddings)
    ollama_base_url: str = "http://localhost:11434"
    ollama_embedding_model: str = "nomic-embed-text"
    
    # Cloud LLM (Generation)
    llm_base_url: str = ""
    llm_api_key: str = ""
    llm_model: str = "gpt-4o"
    llm_timeout: int = 60

    # RAG Settings
    rag_top_k: int = 5
    rag_similarity_threshold: float = 0.70
    rag_max_context_tokens: int = 6000

    @property
    def async_database_url(self) -> str:
        # Never log this directly to avoid leaking passwords
        return f"postgresql+asyncpg://{self.postgres_user}:{self.postgres_password}@{self.postgres_host}:{self.postgres_port}/{self.postgres_db}"

    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

settings = Settings()
