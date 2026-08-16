Markdown# Production-Ready Banking RAG System with PGVector, Ollama & FastAPI

A high-performance, asynchronous Retrieval-Augmented Generation (RAG) system built with **FastAPI**, **SQLAlchemy (Async)**, **PGVector / PostgreSQL**, **Ollama**, and **Streamlit**. Designed for ingesting, chunking, embedding, and querying internal banking policies, credit score guidelines, and KYC rules.

---

## 🛠️ System Architecture & Workflow

[ Local Documents / Bulk Data ]│▼[ FastAPI Ingestion API ] ──► [ Async Processing ]│                           │▼                           ▼[ Chunking & Ollama Embeddings ] ──► [ PostgreSQL + PGVector Store ]│▼[ Streamlit UI / User Queries ] ────► [ Fast RAG Vector Search ]│▼[ Structured Response ]
---

## 🚀 Prerequisites

Ensure the following tools are installed on your system:

- **Python 3.10+** (Tested up to Python 3.14)
- **PostgreSQL 15+** with **PGVector Extension** enabled
- **Ollama** running locally with an embedding model loaded (`nomic-embed-text` or `all-minilm`)
- **Git** & **PowerShell** (Windows) or **Bash** (Linux/macOS)

---

## 📦 Step 1: Project Setup & Environment

### 1. Repository Setup
```powershell
cd D:\Learning\LangGraphProd\production-rag-langgraph
2. Create and Activate Virtual EnvironmentPowerShellpython -m venv .venv
.\.venv\Scripts\Activate.ps1
3. Install Required DependenciesPowerShellpip install fastapi uvicorn[standard] sqlalchemy asyncpg pgvector pydantic requests httpx streamlit
🗄️ Step 2: Database ConfigurationEnsure PostgreSQL is running and create the vector database:SQL-- Connect to PostgreSQL CLI / PgAdmin
CREATE DATABASE rag_db;

\c rag_db;

-- Enable PGVector extension
CREATE EXTENSION IF NOT EXISTS vector;
Update your database connection parameters in your environment configuration (.env):Code snippetDATABASE_URL=postgresql+asyncpg://postgres:password@localhost:5432/rag_db
OLLAMA_BASE_URL=http://localhost:11434
⚙️ Step 3: Service Startup1. Start Ollama Model ServerPowerShellollama run nomic-embed-text
2. Start FastAPI Backend ServerPowerShelluvicorn app.main:app --reload --port 8000
API Docs: http://127.0.0.1:8000/swagger3. Start Streamlit User InterfaceOpen a new terminal tab and run:PowerShellstreamlit run streamlit_app.py
Web Interface: http://localhost:8501🧪 Step 4: Data Ingestion & Testing Workflow1. Ingest Sample Policy DocumentsExecute the ingestion script to load test policies into PGVector:PowerShellpython ingest_test.py
2. Ingest Large Document Datasets (Bulk Ingestion)For batch ingestion of large document folders (e.g., 50-by-50 batches):PowerShellpython bulk_ingest_50by50.py
💬 Step 5: Verifying RAG Queries in UIOpen http://localhost:8501 in your browser.Adjust the Top K Chunks slider in the sidebar.Test with sample queries:Credit Score Rules: What is the minimum credit score required for loan approval?KYC Verification: Which documents are valid for identity proof?Savings Account Policies: What is the daily average minimum balance for metro branches?Verify response details:Status: Query Processed Successfully!Confidence Score: Displays percentage confidence (e.g., 98.0%).Retrieved Context Chunks: Shows matching policy texts retrieved from PGVector.🛠️ Common TroubleshootingIssueRoot CauseFix500 Internal Server Error: IngestionPipeline missing 'embedding_provider'Incorrect parameter name in route instantiationPass embedding_provider=OllamaEmbeddingProvider() in documents.pyValidationError: Field required 'message'Incomplete response schema mappingInclude "message": "Successfully ingested..." in FastAPI responseError 404: Not FoundMissing route definitionEnsure app.post("/query") or app.include_router() is registered in app.mainInvalid value: File does not existStreamlit launched from wrong directoryExecute streamlit run streamlit_app.py from the project root