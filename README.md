# Production-Ready Banking RAG System with PGVector, Ollama & FastAPI

A high-performance, asynchronous Retrieval-Augmented Generation (RAG) system built with **FastAPI**, **SQLAlchemy (Async)**, **PGVector / PostgreSQL**, **Ollama**, and **Streamlit**. Designed for ingesting, chunking, embedding, and querying internal banking policies, credit score guidelines, and KYC rules.

---

## System Architecture & Workflow

[ Local Documents / Bulk Data ] -> [ FastAPI Ingestion API ] -> [ Async Processing ]
                                                                      |
                                                                      v
[ Streamlit UI / User Queries ] -> [ Vector Search ] <- [ PGVector Store ]

---

## Step 1: Start Services

### 1. Start FastAPI Backend Server
uvicorn app.main:app --reload --port 8000

### 2. Start Streamlit User Interface
streamlit run streamlit_app.py

### 3. Ingest Test Policy Documents
python ingest_test.py