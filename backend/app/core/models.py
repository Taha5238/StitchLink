"""Import every model so `Base.metadata` is complete (Alembic, tests, scripts)."""

from importlib import import_module

from app.core.database import Base

MODEL_MODULES = (
    "users",
    "files",
    "customers",
    "catalog",
    "tailors",
    "riders",
    "measurements",
    "orders",
    "assignments",
    "production",
    "logistics",
    "payments",
    "notifications",
    "messaging",
    "reviews",
    "support",
    "deadlines",
    "ai_measurements",
    "ai_consultation",
    "virtual_tryon",
    "platform",
)

for _name in MODEL_MODULES:
    import_module(f"app.modules.{_name}.models")

__all__ = ["Base"]
