import uuid

from sqlalchemy import ForeignKey, String
from sqlalchemy.dialects.postgresql import ARRAY
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Entity, SoftDelete


class AiConversation(Entity, SoftDelete):
    __tablename__ = "ai_conversations"

    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(120))
    messages: Mapped[list["AiMessage"]] = relationship(
        cascade="all, delete-orphan", order_by="AiMessage.position", lazy="selectin"
    )


class AiMessage(Entity):
    __tablename__ = "ai_messages"

    conversation_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("ai_conversations.id", ondelete="CASCADE"), index=True
    )
    position: Mapped[int]
    role: Mapped[str] = mapped_column(String(10))  # user | assistant
    content: Mapped[str] = mapped_column(String(6000))
    designs: Mapped[list["AiDesign"]] = relationship(lazy="selectin")


class AiDesign(Entity):
    __tablename__ = "ai_designs"

    customer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"), index=True)
    message_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("ai_messages.id", ondelete="SET NULL"), index=True
    )
    title: Mapped[str] = mapped_column(String(120))
    description: Mapped[str] = mapped_column(String(600))
    fabrics: Mapped[list[str]] = mapped_column(ARRAY(String(60)), default=list)
    colors: Mapped[list[str]] = mapped_column(ARRAY(String(40)), default=list)
    style_details: Mapped[str] = mapped_column(String(300), default="")
    occasion: Mapped[str] = mapped_column(String(60), default="")
    tags: Mapped[list[str]] = mapped_column(ARRAY(String(30)), default=list)
    image_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("files.id", ondelete="SET NULL"))


class DesignPrompt(Entity):
    """Ready-made prompts shown in AI Studio; managed by admins."""

    __tablename__ = "design_prompts"

    category: Mapped[str] = mapped_column(String(30), index=True)
    text: Mapped[str] = mapped_column(String(200), unique=True)
    sort_order: Mapped[int] = mapped_column(default=0)
    is_active: Mapped[bool] = mapped_column(default=True)
