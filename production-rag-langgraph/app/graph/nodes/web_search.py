import logging
from typing import Dict, Any

logger = logging.getLogger(__name__)

async def web_search_fallback_node(state: Dict[str, Any]) -> Dict[str, Any]:
    query = state.get("rewritten_query") or state.get("query")
    logger.info(f"Context insufficient. Executing Web Search Fallback for: '{query}'")
    try:
        from duckduckgo_search import DDGS
        with DDGS() as ddgs:
            results = list(ddgs.text(query, max_results=3))
        if results:
            search_context = "\n\n".join([f"Source: {r['href']}\nContent: {r['body']}" for r in results])
            return {
                "context": f"[WEB SEARCH FALLBACK DATA]\n{search_context}",
                "is_context_sufficient": True
            }
        else:
            return {"context": "No relevant web search results found.", "is_context_sufficient": False}
    except Exception as e:
        return {"context": f"Web search error: {str(e)}", "is_context_sufficient": False}
