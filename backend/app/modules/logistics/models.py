"""Pickup and delivery legs share one lifecycle (decision D4)."""

import uuid
from datetime import date, datetime, time
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import ForeignKey, Index, Numeric, Sequence, String, text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base, Entity, str_enum
from app.modules.orders.models import Order
from app.modules.riders.models import Rider

task_code_seq = Sequence("task_code_seq", start=10001, metadata=Base.metadata)


class TaskKind(StrEnum):
    PICKUP = "pickup"  # customer -> workshop
    DELIVERY = "delivery"  # workshop -> customer


class TaskStatus(StrEnum):
    PENDING = "pending"  # no rider yet
    ASSIGNED = "assigned"  # offered to a rider
    ACCEPTED = "accepted"
    TO_ORIGIN = "en_route_to_origin"
    AT_ORIGIN = "arrived_at_origin"
    PICKED_UP = "picked_up"
    TO_DESTINATION = "en_route_to_destination"
    AT_DESTINATION = "arrived_at_destination"
    COMPLETED = "completed"
    FAILED = "failed"
    CANCELLED = "cancelled"


OPEN_TASK = tuple(
    s for s in TaskStatus if s not in (TaskStatus.COMPLETED, TaskStatus.FAILED, TaskStatus.CANCELLED)
)


class DeliveryTask(Entity):
    __tablename__ = "delivery_tasks"
    __table_args__ = (
        Index(
            "uq_delivery_tasks_open_leg",
            "order_id",
            "kind",
            unique=True,
            postgresql_where=text("status NOT IN ('completed','failed','cancelled')"),
        ),
    )

    code: Mapped[str] = mapped_column(String(20), unique=True)
    order_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    kind: Mapped[TaskKind] = mapped_column(str_enum(TaskKind), index=True)
    status: Mapped[TaskStatus] = mapped_column(str_enum(TaskStatus), default=TaskStatus.PENDING, index=True)
    rider_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("riders.id", ondelete="RESTRICT"), index=True)

    origin_name: Mapped[str] = mapped_column(String(120))
    origin_phone: Mapped[str | None] = mapped_column(String(20))
    origin_address: Mapped[str] = mapped_column(String(400))
    origin_latitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    origin_longitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    destination_name: Mapped[str] = mapped_column(String(120))
    destination_phone: Mapped[str | None] = mapped_column(String(20))
    destination_address: Mapped[str] = mapped_column(String(400))
    destination_latitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    destination_longitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))

    scheduled_date: Mapped[date] = mapped_column(index=True)
    slot_start: Mapped[time | None]
    slot_end: Mapped[time | None]
    notes: Mapped[str | None] = mapped_column(String(200))

    # Parcel QR value (printed / shown at handover) and customer-held delivery OTP.
    qr_code: Mapped[str] = mapped_column(String(64), unique=True)
    otp_encrypted: Mapped[str] = mapped_column(String(200))
    otp_attempts: Mapped[int] = mapped_column(default=0)
    qr_verified_at: Mapped[datetime | None]

    distance_km: Mapped[Decimal | None] = mapped_column(Numeric(7, 2))
    base_fee: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    distance_bonus: Mapped[Decimal] = mapped_column(default=Decimal("0"))
    incentive: Mapped[Decimal] = mapped_column(default=Decimal("0"))

    accepted_at: Mapped[datetime | None]
    picked_up_at: Mapped[datetime | None]
    completed_at: Mapped[datetime | None]
    failed_at: Mapped[datetime | None]
    failure_reason: Mapped[str | None] = mapped_column(String(60))
    failure_note: Mapped[str | None] = mapped_column(String(300))
    proof_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("files.id", ondelete="SET NULL"))
    attempt: Mapped[int] = mapped_column(default=1)
    previous_task_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("delivery_tasks.id", ondelete="SET NULL")
    )

    order: Mapped[Order] = relationship(lazy="joined")
    rider: Mapped[Rider | None] = relationship(lazy="selectin")


class TaskEvent(Entity):
    __tablename__ = "delivery_task_events"

    task_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("delivery_tasks.id", ondelete="CASCADE"), index=True)
    status: Mapped[TaskStatus] = mapped_column(str_enum(TaskStatus))
    note: Mapped[str | None] = mapped_column(String(300))
    latitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    longitude: Mapped[Decimal | None] = mapped_column(Numeric(9, 6))
    actor_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
