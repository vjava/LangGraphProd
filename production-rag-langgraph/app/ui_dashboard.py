import streamlit as st
import requests

st.set_page_config(page_title="Enterprise RAG Platform", page_icon="🤖", layout="wide")
API_BASE_URL = "http://localhost:8000"

st.title("🤖 LangGraph RAG & Multi-Agent Dashboard")
tab1, tab2, tab3 = st.tabs(["💬 RAG Query Chat", "🧠 Multi-Agent Supervisor", "📄 Document Management"])

with tab1:
    st.header("RAG Context Retrieval Chat")
    query_input = st.text_input("Ask a question about internal policies:", "What is the maximum home loan tenure?")
    top_k = st.slider("Select Top K Chunks:", min_value=1, max_value=10, value=5)
    if st.button("Submit RAG Query", type="primary"):
        with st.spinner("Processing through LangGraph state machine..."):
            try:
                res = requests.post(f"{API_BASE_URL}/rag/query", json={"query": query_input, "top_k": top_k})
                if res.status_code == 200:
                    data = res.json()
                    st.success("Query Processed Successfully!")
                    st.markdown("### **Answer:**")
                    st.write(data.get("answer"))
                    st.metric("Confidence Score", f"{data.get('confidence', 0)*100:.1f}%")
                else:
                    st.error(f"API Error ({res.status_code}): {res.text}")
            except Exception as e:
                st.error(f"Failed to connect to API: {e}")

with tab2:
    st.header("Multi-Agent Supervisor Intelligent Router")
    multi_query = st.text_input("Enter complex query (Policy + Account):", "What is the KYC policy requirement?")
    if st.button("Execute Multi-Agent Workflow"):
        with st.spinner("Routing between RAG Agent and DB Agent..."):
            try:
                res = requests.post(f"{API_BASE_URL}/multi-agent/query", json={"query": multi_query})
                if res.status_code == 200:
                    data = res.json()
                    st.success("Supervisor Finished Routing!")
                    st.markdown("### **Final Synthesized Answer:**")
                    st.write(data.get("final_answer"))
                    st.markdown(f"**Execution Trace:** `{' -> '.join(data.get('agent_history', []))}`")
                else:
                    st.error(f"Error ({res.status_code}): {res.text}")
            except Exception as e:
                st.error(f"Connection failed: {e}")

with tab3:
    st.header("Ingest New Knowledge Document")
    uploaded_file = st.file_uploader("Choose a policy file (.txt, .md)", type=["txt", "md"])
    doc_type = st.selectbox("Document Type", ["policy", "procedure", "kyc", "general"])
    if uploaded_file is not None and st.button("Upload and Vectorize"):
        with st.spinner("Processing, Chunking & Embedding..."):
            files = {"file": (uploaded_file.name, uploaded_file.getvalue(), "text/plain")}
            params = {"document_type": doc_type, "source": "streamlit_ui"}
            try:
                res = requests.post(f"{API_BASE_URL}/documents/ingest", files=files, params=params)
                if res.status_code in [200, 201]:
                    st.success(f"Successfully Ingested: {uploaded_file.name}")
                    st.json(res.json())
                else:
                    st.error(f"Ingestion Error: {res.text}")
            except Exception as e:
                st.error(f"Failed to ingest: {e}")
