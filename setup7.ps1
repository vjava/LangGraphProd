# setup_phase13_15.ps1

$projectName = "production-rag-langgraph"
if (Test-Path $projectName) {
    Set-Location -Path $projectName
}

Write-Host "Phase 15: Creating Sample Banking Policy Documents..." -ForegroundColor Cyan

# 1. Sample Home Loan Policy
$homeLoanPolicy = @"
HOME LOAN POLICY - APEX BANK (Version 2.0)

1. ELIGIBILITY CRITERIA:
- Minimum age of applicant: 21 years at loan application.
- Maximum age at loan maturity: 65 years for salaried and 70 years for self-employed individuals.
- Minimum monthly income: INR 25,000 net for salaried applicants.

2. TENURE AND INTEREST RATES:
- Maximum home loan tenure is 30 years (360 months).
- Interest rates start at 8.40% per annum for borrowers with a CIBIL score of 750 or higher.

3. LOAN TO VALUE (LTV) RATIO:
- Up to INR 30 Lakhs: LTV up to 90%.
- INR 30 Lakhs to INR 75 Lakhs: LTV up to 80%.
- Above INR 75 Lakhs: LTV up to 75%.
"@
Set-Content -Path "sample_data/home_loan_policy.txt" -Value $homeLoanPolicy -Encoding UTF8

# 2. Sample KYC Policy
$kycPolicy = @"
KYC AND IDENTIFICATION POLICY - APEX BANK

1. ACCEPTABLE PROOF OF IDENTITY (POI):
- Passport
- Aadhaar Card
- Voter ID Card
- Driving License
- PAN Card (mandatory for transactions above INR 50,000)

2. ACCEPTABLE PROOF OF ADDRESS (POA):
- Recent Utility Bills (Electricity, Gas, Water - not older than 3 months)
- Bank Account Statement with current address
- Passport or Aadhaar Card
"@
Set-Content -Path "sample_data/kyc_policy.txt" -Value $kycPolicy -Encoding UTF8


Write-Host "Phase 15: Creating Seed Script for Automatic Ingestion..." -ForegroundColor Cyan

# 3. Automated Data Seeding Script
$seedScriptCode = @"
import asyncio
import os
import glob
import logging
import httpx

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("seed_data")

API_BASE_URL = "http://localhost:8000"

async def seed_documents():
    sample_dir = os.path.join(os.path.dirname(__file__), "..", "sample_data")
    txt_files = glob.glob(os.path.join(sample_dir, "*.txt"))

    if not txt_files:
        logger.warning("No sample files found in sample_data directory.")
        return

    async with httpx.AsyncClient(timeout=30.0) as client:
        for file_path in txt_files:
            filename = os.path.basename(file_path)
            logger.info(f"Seeding file: {filename}")
            
            with open(file_path, "r", encoding="utf-8") as f:
                content = f.read()

            payload = {
                "filename": filename,
                "content": content,
                "source": "seed_script",
                "document_type": "txt"
            }

            try:
                response = await client.post(f"{API_BASE_URL}/documents/ingest", json=payload)
                if response.status_code in [200, 201]:
                    logger.info(f"Successfully ingested {filename}: {response.json().get('message')}")
                else:
                    logger.error(f"Failed to ingest {filename}: {response.text}")
            except Exception as e:
                logger.error(f"Error connecting to API server at {API_BASE_URL}: {e}")
                logger.info("Ensure the FastAPI application is running (uvicorn app.main:app --reload)")
                break

if __name__ == "__main__":
    asyncio.run(seed_documents())
"@
Set-Content -Path "scripts/seed_data.py" -Value $seedScriptCode -Encoding UTF8


Write-Host "Phase 13: Setting up Unit and Integration Tests..." -ForegroundColor Cyan

# 4. Unit Test for Chunking Logic
$testChunkingCode = @"
import pytest
from app.rag.chunking import DocumentChunker

def test_document_chunking_size_and_overlap():
    chunker = DocumentChunker(chunk_size=100, chunk_overlap=20)
    sample_text = "This is a long sentence meant to test the chunking mechanism of our production RAG platform. " * 5
    metadata = {"source": "test_source"}
    
    chunks = chunker.chunk_text(sample_text, metadata)
    
    assert len(chunks) > 1
    assert "source" in chunks[0]["metadata"]
    assert chunks[0]["metadata"]["chunk_index"] == 0
    assert chunks[1]["metadata"]["chunk_index"] == 1

def test_chunking_empty_text():
    chunker = DocumentChunker()
    chunks = chunker.chunk_text("", {})
    assert len(chunks) == 0
"@
Set-Content -Path "tests/unit/test_chunking.py" -Value $testChunkingCode -Encoding UTF8

# 5. Integration Test for FastAPI Health & Readiness
$testHealthCode = @"
import pytest
from httpx import AsyncClient
from app.main import app

@pytest.mark.asyncio
async def test_health_endpoint():
    async with AsyncClient(app=app, base_url="http://test") as ac:
        response = await ac.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "healthy"
"@
Set-Content -Path "tests/unit/test_health.py" -Value $testHealthCode -Encoding UTF8

# 6. Pytest Configuration File
$pytestIniCode = @"
[pytest]
asyncio_mode = auto
testpaths = tests
python_files = test_*.py
"@
Set-Content -Path "pytest.ini" -Value $pytestIniCode -Encoding UTF8

Write-Host "Phase 13 and 15 Complete! Sample banking data, seed script, and automated tests are ready." -ForegroundColor Green
Write-Host "Next steps: Dockerization, Graph Visualization, and Documentation (Phases 14, 16 & 31)." -ForegroundColor Yellow