"""One command local backend: database (embedded if DATABASE_URL is unset), migrate, seed, serve.

python scripts/dev.py [--port 8000] [--demo]
"""

import argparse
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "scripts")]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--demo", action="store_true", help="add sample accounts and orders (development only)")
    args = parser.parse_args()
    os.chdir(ROOT)
    has_env = (ROOT / ".env").is_file() and "DATABASE_URL=" in (ROOT / ".env").read_text(encoding="utf-8")
    if not os.environ.get("DATABASE_URL") and not has_env:
        import devdb

        _server, url = devdb.start(ROOT / "var" / "pgdata")
        os.environ["DATABASE_URL"] = url
        print("Using the embedded PostgreSQL in backend/var/pgdata")
    os.environ.setdefault("PUBLIC_BASE_URL", f"http://localhost:{args.port}")
    # Flutter web picks a random port in development.
    os.environ.setdefault(
        "CORS_ORIGINS",
        '["http://localhost:3000","http://localhost:8080","http://localhost:5000","http://127.0.0.1:5000"]',
    )

    import seed
    from alembic import command
    from alembic.config import Config

    from app.core import database
    from app.core.config import get_settings

    if get_settings().is_production:
        raise SystemExit("scripts/dev.py is for development only.")
    command.upgrade(Config(str(ROOT / "alembic.ini")), "head")
    database.get_engine()
    with database.SessionLocal() as db:
        seed.seed(db)
    if args.demo:
        import demo

        demo.create()
    import uvicorn

    print(f"API docs: http://localhost:{args.port}/docs")
    uvicorn.run("app.main:app", host="127.0.0.1", port=args.port)


if __name__ == "__main__":
    main()
