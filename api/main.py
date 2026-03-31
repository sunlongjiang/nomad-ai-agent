from fastapi import FastAPI
from api.middleware.auth import ApiKeyMiddleware
from api.routers.sessions import router as sessions_router
from api.services.session_manager import session_manager

app = FastAPI(
    title="Nomad AI Guide API",
    description="景区主动引导触发判定服务",
    version="0.1.0",
)

app.add_middleware(ApiKeyMiddleware)
app.include_router(sessions_router)


@app.on_event("startup")
async def startup():
    session_manager.start_cleanup_loop()


@app.get("/health")
def health():
    return {"status": "ok"}
