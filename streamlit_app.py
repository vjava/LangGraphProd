import streamlit as st
import requests

st.set_page_config(page_title="Banking RAG Chat", page_icon="🏦", layout="wide")

hide_st_style = """
            <style>
            #MainMenu {visibility: hidden;}
            footer {visibility: hidden;}
            header {visibility: hidden;}
            </style>
            """
st.markdown(hide_st_style, unsafe_allow_html=True)

st.title("🏦 Banking RAG Context Retrieval Chat")
st.caption("Ask questions about internal banking policies, KYC, and credit scores.")

API_URL = "http://127.0.0.1:8000/query"

st.sidebar.header("Configuration")
top_k = st.sidebar.slider("Select Top K Chunks:", min_value=1, max_value=10, value=2)

query = st.text_input("Ask a question about internal policies:", placeholder="e.g. What is the minimum credit score required for loan approval?")

if st.button("Submit RAG Query", type="primary"):
    if not query.strip():
        st.warning("Please enter a valid question.")
    else:
        with st.spinner("Retrieving context & generating answer..."):
            try:
                # Direct post call with clean URL string
                response = requests.post(
                    API_URL,
                    json={"query": query.strip(), "top_k": top_k},
                    timeout=30.0
                )
                
                if response.status_code == 200:
                    data = response.json()
                    st.success("Query Processed Successfully!")
                    
                    answer = data.get("answer", "No answer provided.")
                    confidence = data.get("confidence_score", 1.0)
                    
                    st.markdown(f"### Answer:\n{answer}")
                    
                    score_val = confidence * 100 if confidence <= 1.0 else confidence
                    st.metric(label="Confidence Score", value=f"{score_val:.1f}%")
                    
                    chunks = data.get("source_documents", [])
                    if chunks:
                        with st.expander("📄 Retrieved Context Chunks", expanded=True):
                            for idx, chunk in enumerate(chunks, 1):
                                st.markdown(f"**Chunk {idx}:**")
                                st.info(chunk)
                else:
                    st.error(f"Error {response.status_code}: {response.text}")
            except Exception as e:
                st.error(f"Could not connect to FastAPI server: {str(e)}")