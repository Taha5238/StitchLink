import uuid
from datetime import datetime
from decimal import Decimal

from sqlalchemy import CheckConstraint, ForeignKey, Numeric, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Entity, SoftDelete, str_enum
from app.modules.ai_measurements.models import JobStatus


class TryOnOutfit(Entity):
    """Catalogue of outfits a customer can try on."""

    __tablename__ = "tryon_outfits"

    name: Mapped[str] = mapped_column(String(120))
    category: Mapped[str] = mapped_column(String(30), index=True)  # formal, casual, wedding, traditional
    image_file_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("files.id", ondelete="RESTRICT"))
    fabric: Mapped[str] = mapped_column(String(80), default="")
    colors: Mapped[str] = mapped_column(String(120), default="")
    work: Mapped[str] = mapped_column(String(80), default="")
    style: Mapped[str] = mapped_column(String(120), default="")
    is_active: Mapped[bool] = mapped_column(default=True)


class TryOnJob(Entity, SoftDelete):
    __tablename__ = "virtual_tryon_jobs"
    __table_args__ = (CheckConstraint("progress BETWEEN 0 AND 100", name="progress"),)

    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"), index=True)
    person_file_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("files.id", ondelete="SET NULL"), index=True
    )
    garment_file_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("files.id", ondelete="RESTRICT"))
    outfit_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("tryon_outfits.id", ondelete="SET NULL"))
    result_file_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("files.id", ondelete="SET NULL"), index=True
    )
    status: Mapped[JobStatus] = mapped_column(str_enum(JobStatus), default=JobStatus.PENDING, index=True)
    progress: Mapped[int] = mapped_column(default=0)
    provider: Mapped[str] = mapped_column(String(40))
    attempts: Mapped[int] = mapped_column(default=0)
    next_attempt_at: Mapped[datetime | None]
    error: Mapped[str | None] = mapped_column(String(300))
    cost: Mapped[Decimal] = mapped_column(Numeric(12, 4), default=Decimal("0"))
    consent_at: Mapped[datetime]
    is_saved: Mapped[bool] = mapped_column(default=False)
    completed_at: Mapped[datetime | None]
