import os
import asyncio
import httpx

API_URL = 'http://localhost:8000/documents/ingest'
DATA_DIR = os.path.join('data', 'banking_10k')

async def ingest_batch(client, semaphore, filename, idx, total):
    async with semaphore:
        filepath = os.path.join(DATA_DIR, filename)
        try:
            with open(filepath, 'rb') as f:
                response = await client.post(
                    API_URL,
                    files={'file': (filename, f, 'text/plain')},
                    params={'document_type': 'customer_record', 'source': '10k_bulk_load'}
                )
            if idx % 500 == 0:
                print(f"Progress: Ingested {idx}/{total} documents...")
            return response.status_code in [200, 201]
        except Exception as e:
            return False

async def main():
    if not os.path.exists(DATA_DIR):
        print(f"Directory {DATA_DIR} not found! Run make_10k_files.py first.")
        return

    files = [f for f in os.listdir(DATA_DIR) if f.endswith('.txt')]
    total = len(files)
    print(f"Starting async ingestion of {total} documents into PGVector...")
    
    semaphore = asyncio.Semaphore(10) # 10 Parallel Connections
    async with httpx.AsyncClient(timeout=60.0) as client:
        tasks = [ingest_batch(client, semaphore, filename, idx, total) for idx, filename in enumerate(files, 1)]
        results = await asyncio.gather(*tasks)
        
    successful = sum(1 for r in results if r)
    print(f"COMPLETED: {successful}/{total} documents successfully embedded and stored in PGVector!")

if __name__ == '__main__':
    asyncio.run(main())