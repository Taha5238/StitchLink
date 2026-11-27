"""Restore a backup made by the application. Destructive: it replaces the target database objects.

    python scripts/restore_backup.py var/backups/backup_x.dump --database-url postgresql+psycopg://...

Restore into an empty database first and verify it before pointing the application at it.
"""

import argparse
import os
import shutil
import subprocess

from sqlalchemy.engine import make_url


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("dump")
    parser.add_argument("--database-url", required=True)
    parser.add_argument("--pg-restore", default=shutil.which("pg_restore") or "pg_restore")
    args = parser.parse_args()
    url = make_url(args.database_url)
    if input(f"Type the database name '{url.database}' to overwrite it: ") != url.database:
        raise SystemExit("Cancelled.")
    env = os.environ | ({"PGPASSWORD": url.password} if url.password else {})
    subprocess.run(
        [
            args.pg_restore,
            "--clean",
            "--if-exists",
            "--no-owner",
            "--exit-on-error",
            f"--host={url.host}",
            f"--port={url.port or 5432}",
            f"--username={url.username}",
            f"--dbname={url.database}",
            args.dump,
        ],
        env=env,
        check=True,
    )
    print("Restore finished.")


if __name__ == "__main__":
    main()
