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
