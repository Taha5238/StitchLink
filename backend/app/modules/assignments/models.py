import uuid
from datetime import datetime
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Index, Numeric, String, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Entity, str_enum
from app.modules.riders.models import Rider
from app.modules.tailors.models import Workshop


class AssigneeType(StrEnum):
    TAILOR = "tailor"
    RIDER = "rider"


class AssignmentStatus(StrEnum):
    OFFERED = "offered"
    ACCEPTED = "accepted"
    REJECTED = "rejected"
    EXPIRED = "expired"
    CANCELLED = "cancelled"
    REASSIGNED = "reassigned"
    COMPLETED = "completed"


class AssignmentSource(StrEnum):
    AUTO = "auto"
    MANUAL = "manual"
    CUSTOMER = "customer"


ACTIVE_ASSIGNMENT = (AssignmentStatus.OFFERED, AssignmentStatus.ACCEPTED)
_ACTIVE_SQL = "status IN ('offered','accepted')"


class Assignment(Entity):
    __tablename__ = "order_assignments"
    __table_args__ = (
        CheckConstraint(
            "(assignee_type = 'tailor' AND workshop_id IS NOT NULL AND rider_id IS NULL) OR "
            "(assignee_type = 'rider' AND rider_id IS NOT NULL AND task_id IS NOT NULL AND workshop_id IS NULL)",
            name="assignee",
        ),
        Index(
            "uq_order_assignments_active_tailor",
            "order_id",
            unique=True,
            postgresql_where=text(f"assignee_type = 'tailor' AND {_ACTIVE_SQL}"),
        ),
        Index(
            "uq_order_assignments_active_rider",
            "task_id",
            unique=True,
            postgresql_where=text(f"assignee_type = 'rider' AND {_ACTIVE_SQL}"),
        ),
    )

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    assignee_type: Mapped[AssigneeType] = mapped_column(str_enum(AssigneeType))
    workshop_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("workshops.id", ondelete="RESTRICT"), index=True
    )
    rider_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("riders.id", ondelete="RESTRICT"), index=True)
    task_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("delivery_tasks.id", ondelete="CASCADE"), index=True
    )
    status: Mapped[AssignmentStatus] = mapped_column(
        str_enum(AssignmentStatus), default=AssignmentStatus.OFFERED, index=True
    )
    source: Mapped[AssignmentSource] = mapped_column(str_enum(AssignmentSource))
    score: Mapped[Decimal | None] = mapped_column(Numeric(5, 2))
    score_breakdown: Mapped[dict | None] = mapped_column(JSONB)
    assigned_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    reason: Mapped[str | None] = mapped_column(String(300))  # override / reassignment reason
    response_reason: Mapped[str | None] = mapped_column(String(300))
    expires_at: Mapped[datetime | None]
    responded_at: Mapped[datetime | None]
    workshop: Mapped[Workshop | None] = relationship(lazy="selectin")
    rider: Mapped[Rider | None] = relationship(lazy="selectin")
