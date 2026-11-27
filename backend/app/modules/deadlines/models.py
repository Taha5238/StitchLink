import uuid
from datetime import date, datetime
from enum import StrEnum

from sqlalchemy import ForeignKey, Index, String, text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Entity, str_enum
from app.modules.orders.models import Order


class RiskLevel(StrEnum):
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"


class AlertType(StrEnum):
    APPROACHING = "approaching"
    AT_RISK = "at_risk"
    DELAYED = "delayed"
    ESCALATION = "escalation"


class AlertStatus(StrEnum):
    OPEN = "open"
    IN_RESOLUTION = "in_resolution"
    RESOLVED = "resolved"


class ExtensionStatus(StrEnum):
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"


class DeadlineAlert(Entity):
    __tablename__ = "deadline_alerts"
    __table_args__ = (
        Index(
            "uq_deadline_alerts_open",
            "order_id",
            "alert_type",
            unique=True,
            postgresql_where=text("status <> 'resolved'"),
        ),
    )

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    alert_type: Mapped[AlertType] = mapped_column(str_enum(AlertType), index=True)
    risk_level: Mapped[RiskLevel] = mapped_column(str_enum(RiskLevel))
    risk_score: Mapped[int]
    reason: Mapped[str] = mapped_column(String(300))
    status: Mapped[AlertStatus] = mapped_column(str_enum(AlertStatus), default=AlertStatus.OPEN, index=True)
    resolution: Mapped[str | None] = mapped_column(String(300))
    escalated_to: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    resolved_at: Mapped[datetime | None]
    order: Mapped[Order] = relationship(lazy="joined")


class ExtensionRequest(Entity):
    __tablename__ = "deadline_extensions"
    __table_args__ = (
        Index(
            "uq_deadline_extensions_pending",
            "order_id",
            unique=True,
            postgresql_where=text("status = 'pending'"),
        ),
    )

    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    requested_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"))
    current_due: Mapped[date]
    requested_due: Mapped[date]
    reason: Mapped[str] = mapped_column(String(300))
    status: Mapped[ExtensionStatus] = mapped_column(
        str_enum(ExtensionStatus), default=ExtensionStatus.PENDING, index=True
    )
    reviewed_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    reviewed_at: Mapped[datetime | None]
    review_note: Mapped[str | None] = mapped_column(String(300))
    order: Mapped[Order] = relationship(lazy="joined")
