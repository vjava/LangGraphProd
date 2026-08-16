import os
import time
import asyncio
import httpx
import logging

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%H:%M:%S"
)
logger = logging.getLogger("bulk_ingest_50")

API_URL = "http://127.0.0.1:8000/documents/bulk-ingest"
DATA_DIR = os.path.join("data", "banking_10k")
BATCH_SIZE = 50
TIMEOUT_SECONDS = 300.0

async def main():
    if not os.path.exists(DATA_DIR):
        logger.error(f"Directory {DATA_DIR} not found.")
        return

    files = [f for f in os.listdir(DATA_DIR) if f.endswith(".txt")]
    total_files = len(files)
    
    batches = [files[i:i + BATCH_SIZE] for i in range(0, total_files, BATCH_SIZE)]
    total_batches = len(batches)
    
    logger.info(f"Starting 50-by-50 Sequential Batch Ingestion: {total_files} docs across {total_batches} batches...")

    stats = {
        "success": 0,
        "failed": 0,
        "start_time": time.time()
    }

    limits = httpx.Limits(max_keepalive_connections=5, max_connections=10)
    async with httpx.AsyncClient(limits=limits, timeout=TIMEOUT_SECONDS) as client:
        for idx, batch_files in enumerate(batches, 1):
            batch_payload = []
            for fname in batch_files:
                filepath = os.path.join(DATA_DIR, fname)
                try:
                    with open(filepath, "r", encoding="utf-8") as f:
                        content = f.read()
                    batch_payload.append({
                        "filename": fname,
                        "content": content,
                        "source": "10k_batch_50",
                        "document_type": "customer_record"
                    })
                except Exception as e:
                    logger.error(f"Error reading {fname}: {e}")

            try:
                response = await client.post(API_URL, json=batch_payload)
                if response.status_code in [200, 201]:
                    stats["success"] += len(batch_payload)
                else:
                    stats["failed"] += len(batch_payload)
                    logger.warning(f"Batch {idx}/{total_batches} Failed [{response.status_code}]: {response.text}")
            except Exception as e:
                stats["failed"] += len(batch_payload)
                logger.error(f"Batch {idx}/{total_batches} Request Error: {str(e)}")

            elapsed = time.time() - stats["start_time"]
            total_processed = stats["success"] + stats["failed"]
            speed = total_processed / elapsed if elapsed > 0 else 0
            
            if idx % 5 == 0 or idx == total_batches:
                logger.info(
                    f"Batch [{idx}/{total_batches}] | "
                    f"Ingested Docs: {stats['success']} | "
                    f"Speed: {speed:.1f} docs/sec"
                )

    total_time = time.time() - stats["start_time"]
    logger.info(
        f"FINISHED: Ingested {stats['success']}/{total_files} docs "
        f"in {total_time/60:.2f} minutes ({stats['success']/total_time:.1f} docs/sec)!"
    )

if __name__ == "__main__":
    asyncio.run(main())