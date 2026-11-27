"""Real PostgreSQL for every API test: TEST_DATABASE_URL (CI) or an embedded server."""

import os
import sys
import tempfile
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "scripts")]

_TMP = Path(tempfile.mkdtemp(prefix="stitchlink-test-"))
# Must be set before the application is imported; a developer's .env must not leak into tests.
os.environ.update(
    ENVIRONMENT="test",
    SECRET_KEY="test-secret-key-test-secret-key-test-secret",
    RATE_LIMIT_ENABLED="false",
    LOCAL_STORAGE_DIR=str(_TMP / "uploads"),
    BACKUP_DIR=str(_TMP / "backups"),
    REDIS_URL="",
    STORAGE_BACKEND="local",
    SMS_PROVIDER="console",
    EMAIL_PROVIDER="console",
    PUSH_PROVIDER="console",
    PAYMENT_PROVIDER="mock",
    LLM_PROVIDER="mock",
    TRYON_PROVIDER="mock",
    PAYMENT_WEBHOOK_SECRET="test-webhook",
    GOOGLE_CLIENT_IDS="[]",
    SEED_ADMIN_EMAIL="admin@example.com",
    SEED_ADMIN_PASSWORD="DevAdmin-Pass-2026",
)


@pytest.fixture(scope="session")
def database_url():
    server = None
    url = os.environ.get("TEST_DATABASE_URL")
    if not url:
        import devdb

        server, url = devdb.start(_TMP / "pg", "stitchlink_test", cleanup="delete")
    os.environ["DATABASE_URL"] = url
    yield url
    if server:
        from app.core import database

        database.get_engine().dispose()
        server.cleanup()


@pytest.fixture(scope="session")
def migrated(database_url):
    from alembic import command
    from alembic.config import Config

    from app.core.config import get_settings

    get_settings.cache_clear()
    config = Config(str(ROOT / "alembic.ini"))
    config.set_main_option("script_location", str(ROOT / "migrations"))
    config.attributes["skip_logging"] = True
    command.upgrade(config, "head")
    from app.core import database

    database.init_engine(database_url)
    yield config


@pytest.fixture
def db(migrated):
    """A freshly seeded database for each test."""
    import seed
    from sqlalchemy import text

    from app.core import database
    from app.core.models import Base
    from app.integrations import messaging

    tables = ", ".join(f'"{t}"' for t in Base.metadata.tables)
    with database.get_engine().begin() as connection:
        connection.execute(text(f"TRUNCATE {tables} CASCADE"))
    with database.SessionLocal() as session:
        seed.seed(session)
    messaging.outbox.clear()
    with database.SessionLocal() as session:
        yield session


@pytest.fixture
def client(db):
    from fastapi.testclient import TestClient

    from app.main import app

    with TestClient(app) as test_client:
        yield test_client


@pytest.fixture
def world(client, db):
    from tests.helpers import World

    return World(client, db)
