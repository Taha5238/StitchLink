from alembic import command
from alembic.autogenerate import compare_metadata
from alembic.runtime.migration import MigrationContext
from sqlalchemy import inspect

from app.core import database
from app.core.models import Base


def test_models_and_migrations_agree(migrated):
    with database.get_engine().connect() as connection:
        context = MigrationContext.configure(connection, opts={"compare_type": True})
        assert compare_metadata(context, Base.metadata) == []


def test_downgrade_and_upgrade(migrated):
    command.downgrade(migrated, "base")
    assert inspect(database.get_engine()).get_table_names() == ["alembic_version"]
    command.upgrade(migrated, "head")
    assert "orders" in inspect(database.get_engine()).get_table_names()
