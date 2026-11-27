"""Record every AI call for monitoring."""

import time
import uuid
from decimal import Decimal

from sqlalchemy.orm import Session

from app.modules.ai_measurements.models import AiFeature, AiRequest, AiResult


class Timer:
    def __init__(self) -> None:
        self.start = time.perf_counter()

    @property
    def ms(self) -> int:
        return int((time.perf_counter() - self.start) * 1000)


def log(
    db: Session,
    feature: AiFeature,
    provider: str,
    latency_ms: int,
    *,
    model: str = "",
    user_id: uuid.UUID | None = None,
    input_tokens: int = 0,
    output_tokens: int = 0,
    cost: Decimal = Decimal("0"),
    error_type: str | None = None,
    error_message: str | None = None,
    confidence: float | None = None,
    payload: dict | None = None,
) -> None:
    request = AiRequest(
        id=uuid.uuid4(),
        feature=feature,
        provider=provider,
        model=model[:80],
        user_id=user_id,
        success=error_type is None,
        latency_ms=latency_ms,
        input_tokens=input_tokens,
        output_tokens=output_tokens,
        cost=cost,
        error_type=error_type,
        error_message=(error_message or "")[:500] or None,
    )
    db.add(request)
    if payload is not None:
        db.flush()
        db.add(
            AiResult(
                request_id=request.id,
                confidence=None if confidence is None else Decimal(str(confidence)),
                payload=payload,
            )
        )
