"""AI request log (all features) and AI measurement jobs."""

import uuid
from datetime import datetime
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import ForeignKey, Numeric, String
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Entity, str_enum


class AiFeature(StrEnum):
    MEASUREMENT = "measurement"
    CONSULTATION = "consultation"
    DESIGN_IMAGE = "design_image"
    TRYON = "tryon"
    RECOMMENDATION = "tailor_recommendation"
    ASSIGNMENT = "auto_assignment"
    RISK = "deadline_risk"


class JobStatus(StrEnum):
    PENDING = "pending"
    PROCESSING = "processing"
    SUCCEEDED = "succeeded"
    FAILED = "failed"


class AiRequest(Entity):
    __tablename__ = "ai_requests"

    feature: Mapped[AiFeature] = mapped_column(str_enum(AiFeature), index=True)
    provider: Mapped[str] = mapped_column(String(40))
    model: Mapped[str] = mapped_column(String(80), default="")
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    order_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("orders.id", ondelete="SET NULL"))
    success: Mapped[bool] = mapped_column(index=True)
    latency_ms: Mapped[int]
    input_tokens: Mapped[int] = mapped_column(default=0)
    output_tokens: Mapped[int] = mapped_column(default=0)
    cost: Mapped[Decimal] = mapped_column(Numeric(12, 4), default=Decimal("0"))
    error_type: Mapped[str | None] = mapped_column(String(60), index=True)
    error_message: Mapped[str | None] = mapped_column(String(500))


class AiResult(Entity):
    """Structured output of a request, kept for monitoring and accuracy review."""

    __tablename__ = "ai_results"

    request_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("ai_requests.id", ondelete="CASCADE"), unique=True)
    confidence: Mapped[Decimal | None] = mapped_column(Numeric(5, 2))
    payload: Mapped[dict] = mapped_column(JSONB)


class AiMeasurementJob(Entity):
    __tablename__ = "ai_measurement_jobs"

    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"), index=True)
    garment_type_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("garment_types.id", ondelete="RESTRICT"))
    height_cm: Mapped[Decimal] = mapped_column(Numeric(5, 1))
    front_file_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("files.id", ondelete="SET NULL"), index=True
    )
    side_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("files.id", ondelete="SET NULL"), index=True)
    status: Mapped[JobStatus] = mapped_column(str_enum(JobStatus), default=JobStatus.PENDING, index=True)
    consent_at: Mapped[datetime]
    confidence: Mapped[Decimal | None] = mapped_column(Numeric(5, 2))
    estimates: Mapped[dict | None] = mapped_column(JSONB)  # {field_code: {value_cm, confidence}}
    warnings: Mapped[list[str]] = mapped_column(ARRAY(String(200)), default=list)
    failure_reasons: Mapped[list[str]] = mapped_column(ARRAY(String(200)), default=list)
    completed_at: Mapped[datetime | None]


class AiAlertRule(Entity):
    __tablename__ = "ai_alert_rules"

    alert_type: Mapped[str] = mapped_column(String(40), unique=True)  # failure_rate, latency, error_spike, usage
    threshold: Mapped[Decimal] = mapped_column(Numeric(12, 2))
    window_minutes: Mapped[int] = mapped_column(default=30)
    channels: Mapped[list[str]] = mapped_column(ARRAY(String(10)))
    enabled: Mapped[bool] = mapped_column(default=True)
    last_triggered_at: Mapped[datetime | None]
