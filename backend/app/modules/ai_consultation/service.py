"""AI stylist conversations."""

import uuid
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.ai.providers.llm import LLMError, LLMRequest, get_llm
from app.core.database import utcnow
from app.core.errors import Forbidden, NotFound, TooManyRequests, Unavailable
from app.modules.ai_consultation.models import AiConversation, AiDesign, AiMessage
from app.modules.ai_measurements import requests as ai_log
from app.modules.ai_measurements.models import AiFeature
from app.modules.customers.models import Customer
from app.modules.platform import settings_service
from app.utils.dates import day_bounds, local_today

HISTORY_LIMIT = 20
_STRINGS = {"type": "array", "items": {"type": "string"}}
_DESIGN_PROPERTIES = {
    "title": {"type": "string"},
    "description": {"type": "string"},
    "fabrics": _STRINGS,
    "colors": _STRINGS,
    "style_details": {"type": "string"},
    "occasion": {"type": "string"},
    "tags": _STRINGS,
}
SCHEMA = {
    "type": "object",
    "properties": {
        "reply": {"type": "string"},
        "designs": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": _DESIGN_PROPERTIES,
                "required": list(_DESIGN_PROPERTIES),
                "additionalProperties": False,
            },
        },
    },
    "required": ["reply", "designs"],
    "additionalProperties": False,
}
OUTPUT_RULES = (
    " Reply in the customer's language. Put conversational text in `reply` (under 120 words) and up to three "
    "concrete suggestions in `designs`; leave `designs` empty when the customer only asks a question."
)


def get_conversation(db: Session, customer: Customer, conversation_id: uuid.UUID) -> AiConversation:
    row = db.get(AiConversation, conversation_id)
    if row is None or row.deleted_at or row.customer_id != customer.id:
        raise NotFound("Conversation was not found.")
    return row


def _check_limits(db: Session, customer: Customer, config: dict) -> None:
    if not config["features"]["consultation"]:
        raise Forbidden("The AI stylist is currently unavailable.")
    start = day_bounds(local_today())[0]
    used = db.scalar(
        select(func.count())
        .select_from(AiMessage)
        .join(AiConversation, AiConversation.id == AiMessage.conversation_id)
        .where(AiConversation.customer_id == customer.id, AiMessage.role == "user", AiMessage.created_at >= start)
    )
    if used >= config["daily_consultation_limit"]:
        raise TooManyRequests("You have reached today's AI stylist limit. Try again tomorrow.")


def _preferences(customer: Customer) -> str:
    gender = customer.user.gender.value if customer.user.gender else "not stated"
    return f" Customer profile: gender {gender}; preferred fit {customer.preferred_fit.value}."


def _text(value, limit: int) -> str:
    return str(value or "")[:limit]


def _list(value, limit: int) -> list[str]:
    return [str(v)[:limit] for v in value[:8]] if isinstance(value, list) else []


def send(db: Session, customer: Customer, conversation_id: uuid.UUID | None, text: str):
    config = settings_service.get(db, "ai")
    _check_limits(db, customer, config)
    conversation = get_conversation(db, customer, conversation_id) if conversation_id else None
    history = [{"role": m.role, "content": m.content} for m in conversation.messages] if conversation else []
    history = history[-HISTORY_LIMIT:]
    while history and history[0]["role"] != "user":
        history.pop(0)
    provider = get_llm()
    request = LLMRequest(
        system=config["consultation_prompt"] + OUTPUT_RULES + _preferences(customer),
        messages=[*history, {"role": "user", "content": text}],
        schema=SCHEMA,
        model=config["primary_model"],
        max_tokens=config["max_tokens"],
        temperature=config["temperature"],
        top_p=config["top_p"],
    )
    result = None
    models = [config["primary_model"]]
    if config["backup_model"] and config["backup_model"] != config["primary_model"]:
        models.append(config["backup_model"])
    for model in models:
        request.model = model
        timer = ai_log.Timer()
        try:
            result = provider.complete(request)
            if not isinstance(result.data.get("reply"), str):
                raise LLMError("invalid_response", "The reply was missing.")
        except LLMError as exc:
            result = None
            ai_log.log(
                db,
                AiFeature.CONSULTATION,
                provider.name,
                timer.ms,
                model=model,
                user_id=customer.user_id,
                error_type=exc.kind,
                error_message=str(exc),
            )
            db.commit()
            if exc.kind == "refusal":
                raise Unavailable(str(exc), code="ai_declined") from exc
            continue
        cost = (
            Decimal(result.input_tokens) * Decimal(config["cost_per_1k_input"])
            + Decimal(result.output_tokens) * Decimal(config["cost_per_1k_output"])
        ) / 1000
        ai_log.log(
            db,
            AiFeature.CONSULTATION,
            provider.name,
            timer.ms,
            model=result.model,
            user_id=customer.user_id,
            input_tokens=result.input_tokens,
            output_tokens=result.output_tokens,
            cost=cost,
        )
        break
    if result is None:
        raise Unavailable("The AI stylist is not responding. Please try again.", code="ai_unavailable")

    if conversation is None:
        conversation = AiConversation(customer_id=customer.id, title=text[:60])
        db.add(conversation)
        db.flush()
    position = len(conversation.messages)
    question = AiMessage(position=position, role="user", content=text)
    answer = AiMessage(position=position + 1, role="assistant", content=result.data["reply"][:6000])
    conversation.messages.extend([question, answer])
    conversation.updated_at = utcnow()
    db.flush()
    designs = result.data.get("designs")
    for item in (designs if isinstance(designs, list) else [])[:3]:
        if isinstance(item, dict) and item.get("title"):
            answer.designs.append(
                AiDesign(
                    customer_id=customer.id,
                    title=_text(item["title"], 120),
                    description=_text(item.get("description"), 600),
                    fabrics=_list(item.get("fabrics"), 60),
                    colors=_list(item.get("colors"), 40),
                    style_details=_text(item.get("style_details"), 300),
                    occasion=_text(item.get("occasion"), 60),
                    tags=_list(item.get("tags"), 30),
                )
            )
    db.commit()
    return conversation, answer
