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
