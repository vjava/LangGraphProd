import os
from app.graph.graph import build_rag_graph
from app.embeddings.ollama import OllamaEmbeddingProvider
from app.llm.cloud_llm import CloudLLMProvider

def visualize_graph():
    graph = build_rag_graph(db_session=None, embedder=OllamaEmbeddingProvider(), llm=CloudLLMProvider())
    
    try:
        mermaid_png = graph.get_graph().draw_mermaid_png()
        output_path = "graph.png"
        with open(output_path, "wb") as f:
            f.write(mermaid_png)
        print(f"Graph visualization saved successfully to {output_path}")
    except Exception as e:
        print(f"Could not generate PNG visualization: {e}")
        print("Mermaid representation:")
        print(graph.get_graph().draw_mermaid())

if __name__ == "__main__":
    visualize_graph()
