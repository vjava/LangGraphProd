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
logger = logging.getLogger("bulk_ingest")

API_URL = "http://127.0.0.1:8000/documents/ingest"
DATA_DIR = os.path.join("data", "banking_10k")

CONCURRENCY_LIMIT = 5
TIMEOUT_SECONDS = 120.0

async def send_file(client, semaphore, filename, stats, total_files):
    filepath = os.path.join(DATA_DIR, filename)
    async with semaphore:
        try:
            with open(filepath, "r", encoding="utf-8") as f:
                content_text = f.read()

            # Exact schema matching TextIngestRequest
            payload = {
                "filename": filename,
                "content": content_text,
                "source": "10k_fast_bulk",
                "document_type": "customer_record"
            }

            response = await client.post(
                API_URL,
                json=payload,
                timeout=TIMEOUT_SECONDS
            )

            if response.status_code in [200, 201]:
                stats["success"] += 1
            else:
                stats["failed"] += 1
                if stats["failed"] <= 5:
                    logger.warning(f"Failed [{filename}]: Status {response.status_code} -> {response.text}")
        except Exception as e:
            stats["failed"] += 1
            logger.error(f"Error [{filename}]: {str(e)}")

        stats["processed"] += 1
        if stats["processed"] % 100 == 0 or stats["processed"] == total_files:
            elapsed = time.time() - stats["start_time"]
            speed = stats["processed"] / elapsed if elapsed > 0 else 0
            remaining = (total_files - stats["processed"]) / speed if speed > 0 else 0
            logger.info(
                f"Progress: {stats['processed']}/{total_files} | "
                f"Success: {stats['success']} | "
                f"Failed: {stats['failed']} | "
                f"Speed: {speed:.1f} docs/sec | "
                f"ETA: {remaining/60:.1f} min"
            )

async def main():
    if not os.path.exists(DATA_DIR):
        logger.error(f"Directory {DATA_DIR} not found.")
        return

    files = [f for f in os.listdir(DATA_DIR) if f.endswith(".txt")]
    total_files = len(files)
    logger.info(f"Starting optimized ingestion for {total_files} documents...")

    semaphore = asyncio.Semaphore(CONCURRENCY_LIMIT)
    stats = {
        "processed": 0,
        "success": 0,
        "failed": 0,
        "start_time": time.time()
    }

    limits = httpx.Limits(max_keepalive_connections=10, max_connections=20)
    async with httpx.AsyncClient(limits=limits, timeout=TIMEOUT_SECONDS) as client:
        tasks = [send_file(client, semaphore, fname, stats, total_files) for fname in files]
        await asyncio.gather(*tasks)

    total_time = time.time() - stats["start_time"]
    logger.info(
        f"FINISHED: Ingested {stats['success']}/{total_files} docs in {total_time/60:.2f} minutes "
        f"({stats['success']/total_time:.1f} docs/sec)"
    )

if __name__ == "__main__":
    asyncio.run(main())