import uuid
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import ForeignKey, Index, Numeric, Sequence, String, UniqueConstraint, text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base, Entity, SoftDelete, str_enum
from app.modules.users.models import User

customer_code_seq = Sequence("customer_code_seq", start=1001, metadata=Base.metadata)


class FitPreference(StrEnum):
    SLIM = "slim"
    REGULAR = "regular"
    LOOSE = "loose"


class AddressLabel(StrEnum):
    HOME = "home"
    OFFICE = "office"
    OTHER = "other"


class Customer(Entity):
    __tablename__ = "customers"

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), unique=True)
    code: Mapped[str] = mapped_column(String(20), unique=True)
    preferred_fit: Mapped[FitPreference] = mapped_column(str_enum(FitPreference), default=FitPreference.REGULAR)
    notes: Mapped[str | None] = mapped_column(String(500))
    user: Mapped[User] = relationship(lazy="joined")


class CustomerAddress(Entity, SoftDelete):
    __tablename__ = "customer_addresses"
    __table_args__ = (
        Index(
            "uq_customer_addresses_default",
            "customer_id",
            unique=True,
            postgresql_where=text("is_default AND deleted_at IS NULL"),
        ),
    )

    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"), index=True)
    label: Mapped[AddressLabel] = mapped_column(str_enum(AddressLabel), default=AddressLabel.HOME)
    title: Mapped[str] = mapped_column(String(60))
    recipient_name: Mapped[str] = mapped_column(String(120))
    phone: Mapped[str] = mapped_column(String(20))
    line1: Mapped[str] = mapped_column(String(200))
    area: Mapped[str] = mapped_column(String(100))
    city: Mapped[str] = mapped_column(String(80))
    landmark: Mapped[str | None] = mapped_column(String(120))
    instructions: Mapped[str | None] = mapped_column(String(200))
    latitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    longitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    is_default: Mapped[bool] = mapped_column(default=False)


class FavoriteWorkshop(Entity):
    __tablename__ = "favorite_workshops"
    __table_args__ = (UniqueConstraint("customer_id", "workshop_id"),)

    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"), index=True)
    workshop_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("workshops.id", ondelete="CASCADE"))


class SavedDesign(Entity):
    __tablename__ = "saved_designs"

    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(120))
    image_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("files.id", ondelete="SET NULL"))
    ai_design_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("ai_designs.id", ondelete="CASCADE"))
    tryon_job_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("virtual_tryon_jobs.id", ondelete="CASCADE"))
