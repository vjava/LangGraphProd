import streamlit as st
import requests

st.set_page_config(page_title="RAG Context Retrieval Chat", page_icon="🏦", layout="wide")

st.title("🏦 Banking RAG Context Retrieval Chat")
st.caption("Ask questions about internal banking policies and credit scores.")

API_URL = "http://127.0.0.1:8000"

st.sidebar.header("Configuration")
top_k = st.sidebar.slider("Select Top K Chunks:", min_value=1, max_value=10, value=2)

query = st.text_input("Ask a question about internal policies:", placeholder="e.g. What is the minimum credit score required for loan approval?")

if st.button("Submit RAG Query", type="primary"):
    if not query.strip():
        st.warning("Please enter a valid question.")
    else:
        with st.spinner("Retrieving context & generating answer..."):
            try:
                # Target endpoint depending on backend setup
                response = requests.post(
                    f"{API_URL}/query",
                    json={"query": query, "top_k": top_k},
                    timeout=30.0
                )
                
                if response.status_code == 200:
                    data = response.json()
                    st.success("Query Processed Successfully!")
                    
                    answer = data.get("answer", data.get("response", "No answer field in response."))
                    confidence = data.get("confidence_score", data.get("confidence", 1.0))
                    
                    st.markdown(f"### Answer:\n{answer}")
                    
                    if isinstance(confidence, (int, float)):
                        st.metric(label="Confidence Score", value=f"{confidence * 100:.1f}%" if confidence <= 1 else f"{confidence}%")
                    
                    chunks = data.get("source_documents", data.get("chunks", []))
                    if chunks:
                        with st.expander("Retrieved Context Chunks"):
                            for idx, chunk in enumerate(chunks, 1):
                                st.markdown(f"**Chunk {idx}:**")
                                st.write(chunk)
                else:
                    st.error(f"Error {response.status_code}: {response.text}")
            except Exception as e:
                st.error(f"Could not connect to FastAPI server: {str(e)}")