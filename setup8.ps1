# setup8.ps1 - Fixed File Writing Mechanism

$projectName = "production-rag-langgraph"
if (Test-Path $projectName) {
    Set-Location -Path $projectName
}

Write-Host "Phase 14: Setting up Docker Infrastructure..." -ForegroundColor Cyan

# 1. Production Dockerfile
@'
FROM python:3.11-slim

WORKDIR /app

RUN apt-get update && apt-get install -y \
    build-essential \
    libpq-dev \
    curl \
    && rm -rf /var/lib/apt/lists/*

COPY pyproject.toml ./

RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir \
    fastapi uvicorn pydantic pydantic-settings \
    langchain langgraph sqlalchemy pgvector psycopg2-binary asyncpg httpx

COPY ./app ./app
COPY ./sample_data ./sample_data
COPY ./scripts ./scripts

EXPOSE 8000

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
'@ | Set-Content -Path "Dockerfile" -Encoding UTF8

# 2. Updated Docker-Compose with App Service
@'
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

  app:
    build: .
    container_name: rag_app
    ports:
      - "8000:8000"
    environment:
      - POSTGRES_HOST=postgres
      - POSTGRES_PORT=5432
      - POSTGRES_DB=ragdb
      - POSTGRES_USER=raguser
      - POSTGRES_PASSWORD=change-me
      - OLLAMA_BASE_URL=http://host.docker.internal:11434
    depends_on:
      postgres:
        condition: service_healthy

volumes:
  pgdata:
'@ | Set-Content -Path "docker-compose.yml" -Encoding UTF8


Write-Host "Phase 31: Creating Graph Visualization Script..." -ForegroundColor Cyan

# 3. LangGraph Visualizer Script
@'
import os
from app.graph.graph import build_rag_graph
from app.embeddings.ollama import OllamaEmbeddingProvider
from app.llm.cloud_llm import CloudLLMProvider

def visualize_graph():
    graph = build_rag_graph(db_session=None, embedder=OllamaEmbeddingProvider(), llm=CloudLLMProvider())
    
    try:
        mermaid_png = graph.get_graph().draw_mermaid_png()
        output_path = "graph.png"
        with open(output_path, "wb") as f:
            f.write(mermaid_png)
        print(f"Graph visualization saved successfully to {output_path}")
    except Exception as e:
        print(f"Could not generate PNG visualization: {e}")
        print("Mermaid representation:")
        print(graph.get_graph().draw_mermaid())

if __name__ == "__main__":
    visualize_graph()
'@ | Set-Content -Path "scripts/visualize_graph.py" -Encoding UTF8


Write-Host "Phase 16: Generating Production README..." -ForegroundColor Cyan

# 4. Master Production README.md
@'
# Production-Grade LangGraph + RAG AI Platform

An enterprise-ready, modular, secure, and observable RAG architecture built with Python 3.11+, LangGraph, FastAPI, PGVector, and Ollama.

## Quick Start Guide

1. Pull embedding model:
   ollama pull nomic-embed-text

2. Start Infrastructure:
   docker-compose up -d postgres

3. Run Application:
   uvicorn app.main:app --reload

4. Ingest Sample Data:
   python scripts/seed_data.py

5. Test API:
   Visit http://localhost:8000/swagger
'@ | Set-Content -Path "README.md" -Encoding UTF8

Write-Host "Phases 14, 16, and 31 Complete! All files generated successfully." -ForegroundColor Green
Write-Host "Entire Platform Setup Complete! Run 'docker-compose up -d postgres' to start." -ForegroundColor Yellow