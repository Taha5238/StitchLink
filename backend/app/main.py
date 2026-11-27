import asyncio
import contextlib
import logging
import uuid

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy import text

from app.api.v1.router import api
from app.core import database
from app.core.config import get_settings
from app.core.errors import install_error_handlers
from app.core.logging import configure_logging, request_id
from app.core.models import Base  # noqa: F401  (registers every table)
from app.modules.platform import audit, settings_service
from app.websocket.hub import hub

log = logging.getLogger("stitchlink.request")
SECURITY_HEADERS = {
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "DENY",
    "Referrer-Policy": "no-referrer",
}
APP_HEADER = "x-app"  # "customer" | "tailor" | "rider" | "admin"


@contextlib.asynccontextmanager
async def lifespan(_: FastAPI):
    database.get_engine()
    hub.bind_loop(asyncio.get_running_loop())
    relay = asyncio.create_task(hub.relay_from_redis())
    try:
        yield
    finally:
        relay.cancel()
        with contextlib.suppress(asyncio.CancelledError):
            await relay


def create_app() -> FastAPI:
    settings = get_settings()
    configure_logging()
    app = FastAPI(
        title=settings.app_name,
        version="1.0.0",
        lifespan=lifespan,
        docs_url=None if settings.environment == "production" else "/docs",
        redoc_url=None,
        openapi_url=None if settings.environment == "production" else "/openapi.json",
    )
    install_error_handlers(app)

    @app.middleware("http")
    async def context(request: Request, call_next):
        rid = request.headers.get("x-request-id", "")[:64] or uuid.uuid4().hex
        request_id.set(rid)
        audit.request_origin.set(
            (request.client.host if request.client else None, request.headers.get("user-agent"))
        )
        blocked = _maintenance(request)
        response = blocked or await call_next(request)
        response.headers["X-Request-ID"] = rid
        for name, value in SECURITY_HEADERS.items():
            response.headers.setdefault(name, value)
        if settings.is_production:
            response.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains"
        log.info("%s %s -> %s", request.method, request.url.path, response.status_code)
        return response

    def _maintenance(request: Request) -> JSONResponse | None:
        """Mobile apps identify themselves with X-App and are paused during maintenance."""
        name = request.headers.get(APP_HEADER)
        if name not in ("customer", "tailor", "rider") or request.url.path.endswith("/platform/config"):
            return None
        database.get_engine()
        with database.SessionLocal() as db:
            config = settings_service.get(db, "app_config")
        if config["maintenance_mode"] or not config[f"{name}_app_enabled"]:
            return JSONResponse(
                status_code=503,
                content={
                    "error": {"code": "maintenance", "message": config["maintenance_message"], "details": None}
                },
            )
        return None

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_credentials=False,  # bearer tokens, no cookies
        allow_methods=["*"],
        allow_headers=["Authorization", "Content-Type", "Idempotency-Key", "X-App", "X-Request-ID"],
        expose_headers=["Content-Disposition", "X-Request-ID"],
    )
    app.include_router(api, prefix=settings.api_prefix)

    @app.get("/health", tags=["Health"])
    def health():
        """Liveness."""
        return {"status": "ok"}

    @app.get("/health/ready", tags=["Health"])
    def ready():
        try:
            with database.get_engine().connect() as connection:
                connection.execute(text("SELECT 1"))
        except Exception:
            return JSONResponse(status_code=503, content={"status": "unavailable"})
        return {"status": "ready"}

    return app


app = create_app()
