import os
import requests

API_URL = "[http://127.0.0.1:8000/documents/ingest](http://127.0.0.1:8000/documents/ingest)"
DATA_DIR = os.path.join("data", "test_policies")

if not os.path.exists(DATA_DIR):
    print(f"Error: {DATA_DIR} directory not found.")
else:
    for filename in os.listdir(DATA_DIR):
        filepath = os.path.join(DATA_DIR, filename)
        with open(filepath, "r", encoding="utf-8") as f:
            content = f.read()

        payload = {
            "filename": filename,
            "content": content,
            "source": "quick_test_ingest",
            "document_type": "policy"
        }

        try:
            res = requests.post(API_URL, json=payload)
            if res.status_code in [200, 201]:
                print(f"Ingested: {filename} -> Success (201 Created)!")
            else:
                print(f"Failed [{filename}]: Status {res.status_code} -> {res.text}")
        except Exception as e:
            print(f"Error connecting to server for {filename}: {e}")