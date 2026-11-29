from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_DIR = Path(__file__).resolve().parents[2]
_DEV_SECRET = "dev-only-secret-change-me-dev-only-secret-change-me"


class Settings(BaseSettings):
    # Blank entries copied from .env.example fall back to the defaults.
    model_config = SettingsConfigDict(env_file=BACKEND_DIR / ".env", env_ignore_empty=True, extra="ignore")

    environment: Literal["development", "test", "staging", "production"] = "development"
    app_name: str = "StitchLink API"
    api_prefix: str = "/api/v1"
    public_base_url: str = "http://localhost:8000"
    cors_origins: list[str] = ["http://localhost:3000", "http://localhost:8080"]

    database_url: str = "postgresql+psycopg://postgres:postgres@localhost:5432/stitchlink"
    supabase_url: str | None = None
    supabase_publishable_key: str | None = None
    supabase_secret_key: str | None = None
    supabase_jwks_url: str | None = None
    redis_url: str | None = None

    secret_key: str = _DEV_SECRET
    # Fernet key for encrypting CNIC, bank accounts, TOTP secrets. Derived from secret_key if unset.
    encryption_key: str | None = None
    access_token_minutes: int = 15
    refresh_token_days: int = 30
    otp_ttl_seconds: int = 300
    otp_resend_seconds: int = 30
    otp_max_attempts: int = 5
    rate_limit_enabled: bool = True

    storage_backend: Literal["local", "s3"] = "local"
    local_storage_dir: Path = BACKEND_DIR / "var" / "uploads"
    s3_bucket: str = "stitchlink"
    s3_endpoint_url: str | None = None
    s3_region: str = "us-east-1"
    s3_access_key: str | None = None
    s3_secret_key: str | None = None
    signed_url_seconds: int = 900
    body_photo_retention_days: int = 30

    # Providers: "console" logs the message instead of sending it.
    sms_provider: Literal["console", "twilio"] = "console"
    twilio_account_sid: str | None = None
    twilio_auth_token: str | None = None
    twilio_sender: str | None = None
    email_provider: Literal["console", "smtp"] = "console"
    smtp_host: str | None = None
    smtp_port: int = 587
    smtp_user: str | None = None
    smtp_password: str | None = None
    email_from: str = "StitchLink <no-reply@stitchlink.local>"
    push_provider: Literal["console", "fcm"] = "console"
    fcm_project_id: str | None = "stitchlink-3a969"
    fcm_access_token: str | None = None
    firebase_project_id: str | None = "stitchlink-3a969"
    map_provider: Literal["osrm", "haversine"] = "osrm"
    payment_provider: Literal["mock", "disabled"] = "mock"
    payment_webhook_secret: str = "dev-webhook-secret"

    llm_provider: Literal["mock", "anthropic", "openai"] = "mock"
    llm_api_key: str | None = None
    llm_model: str = ""
    llm_base_url: str | None = None
    tryon_provider: Literal["mock", "http"] = "mock"
    tryon_api_url: str | None = None
    tryon_api_key: str | None = None
    pose_provider: Literal["mediapipe", "mock"] = "mediapipe"
    pose_model_path: Path = BACKEND_DIR / "var" / "models" / "pose_landmarker_full.task"

    google_client_ids: list[str] = []
    pg_dump_path: str = "pg_dump"
    backup_dir: Path = BACKEND_DIR / "var" / "backups"

    @property
    def is_production(self) -> bool:
        return self.environment in ("staging", "production")

    @model_validator(mode="after")
    def _refuse_unsafe_production(self) -> "Settings":
        if self.environment != "production":
            return self
        problems = []
        if self.secret_key == _DEV_SECRET or len(self.secret_key) < 32:
            problems.append("SECRET_KEY must be a unique value of at least 32 characters")
        if not self.encryption_key:
            problems.append("ENCRYPTION_KEY is required")
        if self.payment_provider == "mock":
            problems.append("PAYMENT_PROVIDER=mock is not allowed")
        if not self.redis_url:
            problems.append("REDIS_URL is required")
        for name in ("llm_provider", "tryon_provider", "pose_provider"):
            if getattr(self, name) == "mock":
                problems.append(f"{name.upper()}=mock would show customers fabricated results")
        for name in ("sms_provider", "email_provider"):
            if getattr(self, name) == "console":
                problems.append(f"{name.upper()}=console would leak one-time codes into logs")
        if problems:
            raise ValueError("Unsafe production configuration: " + "; ".join(problems))
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()
