"""Embedded PostgreSQL for machines without a database server (development and tests only)."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))


def start(directory: Path, database: str = "stitchlink", cleanup: str | None = "stop"):
    """Return (server, SQLAlchemy URL). Creates `database` if missing."""
    import pgserver
    import psycopg

    directory.parent.mkdir(parents=True, exist_ok=True)
    server = pgserver.get_server(directory, cleanup_mode=cleanup)
    base = server.get_uri()
    with psycopg.connect(base, autocommit=True) as connection:
        found = connection.execute("SELECT 1 FROM pg_database WHERE datname = %s", (database,)).fetchone()
        if not found:
            connection.execute(f'CREATE DATABASE "{database}"')
    url = base.replace("postgresql://", "postgresql+psycopg://").rsplit("/", 1)[0] + f"/{database}"
    return server, url
