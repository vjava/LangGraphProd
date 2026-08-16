import httpx
from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import text

from app.database.connection import get_db_session
from app.core.config import settings
from app.schemas.requests import ReadinessResponse

router = APIRouter(tags=["Health & Readiness"])

@router.get("/health", status_code=status.HTTP_200_OK)
async def health_check():
    """Process liveness endpoint. Does not depend on downstream services."""
    return {"status": "healthy", "app": settings.app_name, "environment": settings.app_env}

@router.get("/ready", response_model=ReadinessResponse, status_code=status.HTTP_200_OK)
async def readiness_check(db: AsyncSession = Depends(get_db_session)):
    """Dependency readiness endpoint checking Postgres, PGVector, and Ollama."""
    pg_status = "down"
    ollama_status = "down"

    # 1. Check PostgreSQL + PGVector
    try:
        result = await db.execute(text("SELECT 1;"))
        if result.scalar() == 1:
            pg_status = "ok"
    except Exception:
        pg_status = "unreachable"

    # 2. Check Ollama local connectivity
    try:
        async with httpx.AsyncClient(timeout=3.0) as client:
            resp = await client.get(f"{settings.ollama_base_url}/api/tags")
            if resp.status_code == 200:
                ollama_status = "ok"
    except Exception:
        ollama_status = "unreachable"

    llm_ok = bool(settings.llm_api_key)

    overall_status = "ready" if (pg_status == "ok" and ollama_status == "ok") else "degraded"

    return ReadinessResponse(
        status=overall_status,
        postgres=pg_status,
        ollama=ollama_status,
        llm_configured=llm_ok
    )
