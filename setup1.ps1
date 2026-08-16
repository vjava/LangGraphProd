# setup_phase1.ps1

$projectName = "production-rag-langgraph"
Write-Host "Creating production project structure for $projectName..." -ForegroundColor Cyan

# मुख्य फोल्डर बनाएं
New-Item -ItemType Directory -Force -Path $projectName | Out-Null
Set-Location -Path $projectName

# सभी जरूरी डायरेक्टरीज की लिस्ट
$directories = @(
    "app/api/routes",
    "app/core",
    "app/graph/nodes",
    "app/rag",
    "app/llm",
    "app/embeddings",
    "app/database/repositories",
    "app/documents/loaders",
    "app/schemas",
    "tests/unit",
    "tests/integration",
    "tests/e2e",
    "migrations",
    "scripts",
    "sample_data",
    "docker"
)

# डायरेक्टरीज बनाएं
foreach ($dir in $directories) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
}

# Python पैकेज को मॉड्यूल बनाने के लिए __init__.py फाइल्स डालें
Write-Host "Adding __init__.py files..." -ForegroundColor Cyan
Get-ChildItem -Path "app", "tests" -Recurse -Directory | ForEach-Object {
    New-Item -ItemType File -Force -Path "$($_.FullName)/__init__.py" | Out-Null
}
New-Item -ItemType File -Force -Path "app/__init__.py" | Out-Null
New-Item -ItemType File -Force -Path "tests/__init__.py" | Out-Null

# pyproject.toml बनाएं (Dependencies के लिए)
$pyproject = @"
[tool.poetry]
name = "production-rag"
version = "0.1.0"
description = "Production-grade LangGraph RAG AI Platform"
authors = ["AI Architect"]

[tool.poetry.dependencies]
python = "^3.11"
fastapi = "^0.103.0"
uvicorn = "^0.23.2"
pydantic = "^2.3.0"
pydantic-settings = "^2.0.3"
langchain = "^0.1.0"
langgraph = "^0.0.26"
sqlalchemy = "^2.0.20"
pgvector = "^0.2.3"
psycopg2-binary = "^2.9.7"
alembic = "^1.12.0"
asyncpg = "^0.28.0"
httpx = "^0.25.0"

[tool.poetry.group.dev.dependencies]
pytest = "^7.4.2"
pytest-asyncio = "^0.21.1"
black = "^23.9.1"
ruff = "^0.0.291"
mypy = "^1.5.1"

[build-system]
requires = ["poetry-core"]
build-backend = "poetry.core.masonry.api"
"@
Set-Content -Path "pyproject.toml" -Value $pyproject

# .env.example फाइल बनाएं (Securing Secrets)
$envExample = @"
APP_NAME=production-rag
APP_ENV=local
LOG_LEVEL=INFO

POSTGRES_HOST=localhost
POSTGRES_PORT=5432
POSTGRES_DB=ragdb
POSTGRES_USER=raguser
POSTGRES_PASSWORD=change-me

OLLAMA_BASE_URL=http://localhost:11434
OLLAMA_EMBEDDING_MODEL=nomic-embed-text

LLM_BASE_URL=
LLM_API_KEY=
LLM_MODEL=gpt-4o
LLM_TIMEOUT=60

RAG_TOP_K=5
RAG_SIMILARITY_THRESHOLD=0.70
RAG_MAX_CONTEXT_TOKENS=6000
"@
Set-Content -Path ".env.example" -Value $envExample

# README फाइल की शुरुआत
Set-Content -Path "README.md" -Value "# Production-Grade LangGraph + RAG AI Platform`n`nComplete enterprise architecture documentation."

Write-Host "Phase 1 Complete! Project scaffolded successfully." -ForegroundColor Green
Write-Host "Next steps: We will generate the Configuration, Database Models (PGVector), and Docker Compose files." -ForegroundColor Yellow