from fastapi import Request, HTTPException
from starlette.middleware.base import BaseHTTPMiddleware
from api.config import API_KEYS


class ApiKeyMiddleware(BaseHTTPMiddleware):
    async def dispatch(self, request: Request, call_next):
        # 健康检查和文档不需要认证
        if request.url.path in ("/", "/health", "/docs", "/openapi.json", "/redoc"):
            return await call_next(request)

        api_key = request.headers.get("X-API-Key")
        if not api_key or api_key not in API_KEYS:
            raise HTTPException(
                status_code=401,
                detail={"error": "INVALID_API_KEY", "message": "API Key 无效或缺失"},
            )
        return await call_next(request)
