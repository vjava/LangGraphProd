# setup_phase3_4.ps1

$projectName = "production-rag-langgraph"
if (Test-Path $projectName) {
    Set-Location -Path $projectName
}

Write-Host "Phase 3: Setting up Core Configuration & Exceptions..." -ForegroundColor Cyan

# 1. Exceptions (Error Handling)
$exceptionsCode = @"
class RAGApplicationError(Exception):
    `"`"`"Base exception for the RAG Application.`"`"`"
    pass

class ConfigurationError(RAGApplicationError): pass
class DatabaseError(RAGApplicationError): pass
class EmbeddingError(RAGApplicationError): pass
class LLMError(RAGApplicationError): pass
class DocumentProcessingError(RAGApplicationError): pass
class RetrievalError(RAGApplicationError): pass
class ValidationError(RAGApplicationError): pass
"@
Set-Content -Path "app/core/exceptions.py" -Value $exceptionsCode -Encoding UTF8

# 2. Configuration (Pydantic Settings)
$configCode = @"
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
"@
Set-Content -Path "app/core/config.py" -Value $configCode -Encoding UTF8


Write-Host "Phase 4: Setting up Database (PostgreSQL + PGVector)..." -ForegroundColor Cyan

# 3. Database Connection (SQLAlchemy Async)
$dbConnectionCode = @"
from sqlalchemy.ext.asyncio import create_async_engine, async_sessionmaker, AsyncSession
from app.core.config import settings

# Connection pooling enabled for production readiness
engine = create_async_engine(
    settings.async_database_url,
    echo=False,
    pool_size=10,
    max_overflow=20,
    pool_pre_ping=True
)

AsyncSessionLocal = async_sessionmaker(
    bind=engine,
    class_=AsyncSession,
    expire_on_commit=False
)

async def get_db_session():
    `"`"`"Dependency for FastAPI to get DB session.`"`"`"
    async with AsyncSessionLocal() as session:
        try:
            yield session
        finally:
            await session.close()
"@
Set-Content -Path "app/database/connection.py" -Value $dbConnectionCode -Encoding UTF8

# 4. Database Models
$modelsCode = @"
from sqlalchemy import Column, String, DateTime, ForeignKey, JSON
from sqlalchemy.orm import declarative_base, relationship
from sqlalchemy.sql import func
from pgvector.sqlalchemy import Vector

Base = declarative_base()

class Document(Base):
    __tablename__ = 'documents'

    id = Column(String, primary_key=True)
    filename = Column(String, nullable=False)
    source = Column(String)
    document_type = Column(String)
    version = Column(String, default="1.0")
    checksum = Column(String, unique=True, index=True, nullable=False) # To prevent duplicate ingestion
    metadata_ = Column("metadata", JSON)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    chunks = relationship("DocumentChunk", back_populates="document", cascade="all, delete-orphan")

class DocumentChunk(Base):
    __tablename__ = 'document_chunks'

    id = Column(String, primary_key=True)
    document_id = Column(String, ForeignKey('documents.id', ondelete="CASCADE"), index=True)
    content = Column(String, nullable=False)
    # 768 is a standard dimension for many open-source models like nomic-embed-text
    embedding = Column(Vector(768)) 
    metadata_ = Column("metadata", JSON)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    document = relationship("Document", back_populates="chunks")
"@
Set-Content -Path "app/database/models.py" -Value $modelsCode -Encoding UTF8

# 5. Docker Compose for PostgreSQL/PGVector
$dockerComposeCode = @"
version: '3.8'

services:
  postgres:
    image: pgvector/pgvector:pg16
    container_name: rag_postgres
    environment:
      POSTGRES_DB: ragdb
      POSTGRES_USER: raguser
      POSTGRES_PASSWORD: change-me
    ports:
      - "5432:5432"
    volumes:
      - pgdata:/var/lib/postgresql/data
      - ./docker/init.sql:/docker-entrypoint-initdb.d/init.sql
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U raguser -d ragdb"]
      interval: 5s
      timeout: 5s
      retries: 5

volumes:
  pgdata:
"@
Set-Content -Path "docker-compose.yml" -Value $dockerComposeCode -Encoding UTF8

# 6. Database Initialization Script (To enable pgvector extension automatically)
$initSqlCode = @"
CREATE EXTENSION IF NOT EXISTS vector;
"@
Set-Content -Path "docker/init.sql" -Value $initSqlCode -Encoding UTF8

Write-Host "Phase 3 and 4 Complete! Configuration and Database layers are ready." -ForegroundColor Green
Write-Host "Run 'docker-compose up -d' later to start your smart database." -ForegroundColor Yellow