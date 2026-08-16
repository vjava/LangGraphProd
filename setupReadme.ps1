Write-Host "Starting Full Setup and Documentation Generation..." -ForegroundColor Cyan

# 1. Create Directories if they don't exist
$dirs = @("data\test_policies", "app\api\routes")
foreach ($d in $dirs) {
    if (-not (Test-Path $d)) {
        New-Item -ItemType Directory -Force -Path $d | Out-Null
        Write-Host "Created directory: $d" -ForegroundColor Yellow
    }
}

# 2. Generate Detailed README.md
$readmeContent = @"
# Production-Ready Banking RAG System with PGVector, Ollama & FastAPI

A high-performance, asynchronous Retrieval-Augmented Generation (RAG) system built with **FastAPI**, **SQLAlchemy (Async)**, **PGVector / PostgreSQL**, **Ollama**, and **Streamlit**. Designed for ingesting, chunking, embedding, and querying internal banking policies, credit score guidelines, and KYC rules.

---

## ðŸ› ï¸ System Architecture & Workflow

\`\`\`
[ Local Documents / Bulk Data ]
              â”‚
              â–¼
    [ FastAPI Ingestion API ] â”€â”€â–º [ Async Processing ]
              â”‚                           â”‚
              â–¼                           â–¼
  [ Chunking & Ollama Embeddings ] â”€â”€â–º [ PostgreSQL + PGVector Store ]
                                               â”‚
                                               â–¼
[ Streamlit UI / User Queries ] â”€â”€â”€â”€â–º [ Fast RAG Vector Search ]
                                               â”‚
                                               â–¼
                                      [ Structured Response ]
\`\`\`

---

## ðŸš€ Prerequisites

Ensure the following tools are installed on your system:

- **Python 3.10+** (Tested up to Python 3.14)
- **PostgreSQL 15+** with **PGVector Extension** enabled
- **Ollama** running locally with an embedding model loaded (\`nomic-embed-text\` or \`all-minilm\`)
- **Git** & **PowerShell** (Windows) or **Bash** (Linux/macOS)

---

## ðŸ“¦ Step 1: Project Setup & Environment

### 1. Repository Setup
\`\`\`powershell
cd D:\Learning\LangGraphProd\production-rag-langgraph
\`\`\`

### 2. Create and Activate Virtual Environment
\`\`\`powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
\`\`\`

### 3. Install Required Dependencies
\`\`\`powershell
pip install fastapi uvicorn[standard] sqlalchemy asyncpg pgvector pydantic requests httpx streamlit
\`\`\`

---

## ðŸ—„ï¸ Step 2: Database Configuration

Ensure PostgreSQL is running and create the vector database:

\`\`\`sql
-- Connect to PostgreSQL CLI / PgAdmin
CREATE DATABASE rag_db;

\c rag_db;

-- Enable PGVector extension
CREATE EXTENSION IF NOT EXISTS vector;
\`\`\`

Update your database connection parameters in your environment configuration (\`.env\`):

\`\`\`env
DATABASE_URL=postgresql+asyncpg://postgres:password@localhost:5432/rag_db
OLLAMA_BASE_URL=http://localhost:11434
\`\`\`

---

## âš™ï¸ Step 3: Service Startup

### 1. Start Ollama Model Server
\`\`\`powershell
ollama run nomic-embed-text
\`\`\`

### 2. Start FastAPI Backend Server
\`\`\`powershell
uvicorn app.main:app --reload --port 8000
\`\`\`
- **API Docs**: [http://127.0.0.1:8000/swagger](http://127.0.0.1:8000/swagger)

### 3. Start Streamlit User Interface
Open a new terminal tab and run:
\`\`\`powershell
streamlit run streamlit_app.py
\`\`\`
- **Web Interface**: [http://localhost:8501](http://localhost:8501)

---

## ðŸ§ª Step 4: Data Ingestion & Testing Workflow

### 1. Ingest Sample Policy Documents
Execute the ingestion script to load test policies into PGVector:
\`\`\`powershell
python ingest_test.py
\`\`\`

### 2. Ingest Large Document Datasets (Bulk Ingestion)
For batch ingestion of large document folders (e.g., 50-by-50 batches):
\`\`\`powershell
python bulk_ingest_50by50.py
\`\`\`

---

## ðŸ’¬ Step 5: Verifying RAG Queries in UI

1. Open **[http://localhost:8501](http://localhost:8501)** in your browser.
2. Adjust the **Top K Chunks** slider in the sidebar.
3. Test with sample queries:
   - **Credit Score Rules:** \`What is the minimum credit score required for loan approval?\`
   - **KYC Verification:** \`Which documents are valid for identity proof?\`
   - **Savings Account Policies:** \`What is the daily average minimum balance for metro branches?\`
4. Verify response details:
   - **Status:** \`Query Processed Successfully!\`
   - **Confidence Score:** Displays percentage confidence (e.g., \`98.0%\`).
   - **Retrieved Context Chunks:** Shows matching policy texts retrieved from PGVector.

---

## ðŸ› ï¸ Common Troubleshooting

| Issue | Root Cause | Fix |
|---|---|---|
| \`500 Internal Server Error: IngestionPipeline missing 'embedding_provider'\` | Incorrect parameter name in route instantiation | Pass \`embedding_provider=OllamaEmbeddingProvider()\` in \`documents.py\` |
| \`ValidationError: Field required 'message'\` | Incomplete response schema mapping | Include \`"message": "Successfully ingested..."\` in FastAPI response |
| \`Error 404: Not Found\` | Missing route definition | Ensure \`app.post("/query")\` or \`app.include_router()\` is registered in \`app/main.py\` |
| \`Invalid value: File does not exist\` | Streamlit launched from wrong directory | Execute \`streamlit run streamlit_app.py\` from the project root |
"@

[System.IO.File]::WriteAllText("$PWD\README.md", $readmeContent, [System.Text.Encoding]::UTF8)
Write-Host "ðŸ“– Comprehensive README.md generated successfully!" -ForegroundColor Green