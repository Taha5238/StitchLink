"""Customer reviews of workshops and riders, tailor responses and moderation."""

import uuid
from datetime import datetime
from decimal import Decimal

from fastapi import APIRouter, Depends
from pydantic import Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import get_db, utcnow
from app.core.dependencies import (
    current_customer,
    current_rider,
    current_user,
    require_permission,
    verified_workshop,
)
from app.core.errors import Conflict, Invalid, NotFound
from app.core.http import Data, Page, PageParams, Schema, get_or_404, paginate
from app.modules.customers.models import Customer
from app.modules.logistics.models import DeliveryTask, TaskStatus
from app.modules.orders import service as orders
from app.modules.orders.models import Order, OrderStatus
from app.modules.platform import audit
from app.modules.reviews import service
from app.modules.reviews.models import Review, ReviewTarget
from app.modules.riders.models import Rider
from app.modules.tailors.models import Workshop
from app.modules.users.models import User

router = APIRouter(prefix="/reviews", tags=["Reviews"])
Stars = Field(None, ge=1, le=5)


class ReviewIn(Schema):
    order_id: uuid.UUID
    target: ReviewTarget = ReviewTarget.WORKSHOP
    rating: int = Field(ge=1, le=5)
    quality: int | None = Stars
    fitting: int | None = Stars
    timeliness: int | None = Stars
    communication: int | None = Stars
    comment: str | None = Field(None, max_length=500)


class ResponseIn(Schema):
    response: str = Field(min_length=2, max_length=300)


class ModerateIn(Schema):
    hidden: bool
    reason: str = Field(min_length=2, max_length=300)


class ReviewOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    order_code: str
    target: ReviewTarget
    workshop_id: uuid.UUID | None
    rider_id: uuid.UUID | None
    author_name: str
    author_avatar_file_id: uuid.UUID | None
    rating: int
    quality: int | None
    fitting: int | None
    timeliness: int | None
    communication: int | None
    comment: str | None
    response: str | None
    responded_at: datetime | None
    is_hidden: bool
    created_at: datetime


class Summary(Schema):
    average: Decimal
    count: int
    distribution: dict[int, int]
    satisfaction_percent: int
    aspects_percent: dict[str, int | None]


def review_out(db: Session, row: Review) -> ReviewOut:
    return ReviewOut(
        **{
            k: getattr(row, k)
            for k in ReviewOut.model_fields
            if k not in ("order_code", "author_name", "author_avatar_file_id")
        },
        order_code=db.get(Order, row.order_id).code,
        author_name=row.author.full_name,
        author_avatar_file_id=row.author.avatar_file_id,
    )


def _page(db: Session, stmt, params: PageParams) -> dict:
    page = paginate(
        db, stmt, params, {"rating": Review.rating, "created_at": Review.created_at}, Review.created_at.desc()
    )
    page["data"] = [review_out(db, r) for r in page["data"]]
    return page


@router.post("", status_code=201, response_model=Data[ReviewOut])
def create(body: ReviewIn, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    order = orders.customer_order(db, customer, body.order_id, lock=True)
    if order.status not in (OrderStatus.DELIVERED, OrderStatus.COMPLETED):
        raise Conflict("You can rate an order after it is delivered.", code="invalid_order_state")
    review = Review(author=customer.user, **body.model_dump())
    if body.target == ReviewTarget.WORKSHOP:
        review.workshop_id = order.workshop_id
    else:
        review.rider_id = db.scalar(
            select(DeliveryTask.rider_id)
            .where(DeliveryTask.order_id == order.id, DeliveryTask.status == TaskStatus.COMPLETED)
            .order_by(DeliveryTask.completed_at.desc())
            .limit(1)
        )
        if review.rider_id is None:
            raise Invalid("No rider delivered this order.")
    if db.scalar(
        select(Review.id).where(
            Review.order_id == order.id, Review.author_id == customer.user_id, Review.target == body.target
        )
    ):
        raise Conflict("You have already rated this order.")
    return {"data": review_out(db, service.publish(db, review))}


@router.get("/mine", response_model=Page[ReviewOut])
def mine(params: PageParams = Depends(), user: User = Depends(current_user), db: Session = Depends(get_db)):
    return _page(db, select(Review).where(Review.author_id == user.id), params)


@router.get("/workshops/{workshop_id}", response_model=Page[ReviewOut])
def workshop_reviews(
    workshop_id: uuid.UUID,
    rating: int | None = None,
    params: PageParams = Depends(),
    _: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    stmt = select(Review).where(Review.workshop_id == workshop_id, ~Review.is_hidden)
    if rating:
        stmt = stmt.where(Review.rating == rating)
    return _page(db, stmt, params)


@router.get("/workshops/{workshop_id}/summary", response_model=Data[Summary])
def workshop_summary(workshop_id: uuid.UUID, _: User = Depends(current_user), db: Session = Depends(get_db)):
    return {"data": service.summary(db, Review.workshop_id == workshop_id)}


@router.get("/my-workshop", response_model=Page[ReviewOut])
def my_workshop_reviews(
    rating: int | None = None,
    params: PageParams = Depends(),
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    stmt = select(Review).where(Review.workshop_id == workshop.id, ~Review.is_hidden)
    if rating:
        stmt = stmt.where(Review.rating == rating)
    return _page(db, stmt, params)


@router.get("/my-rider", response_model=Data[Summary])
def my_rider_summary(rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    return {"data": service.summary(db, Review.rider_id == rider.id)}


@router.get("/{review_id}", response_model=Data[ReviewOut])
def read(review_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    row = get_or_404(db, Review, review_id, "Review")
    if row.is_hidden and row.author_id != user.id and "support:read" not in user.permission_codes:
        raise NotFound("Review was not found.")
    return {"data": review_out(db, row)}


@router.post("/{review_id}/response", response_model=Data[ReviewOut])
def respond(
    review_id: uuid.UUID,
    body: ResponseIn,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    row = db.get(Review, review_id)
    if row is None or row.workshop_id != workshop.id or row.is_hidden:
        raise NotFound("Review was not found.")
    row.response, row.responded_at = body.response, utcnow()
    db.commit()
    return {"data": review_out(db, row)}


@router.get("", response_model=Page[ReviewOut])
def all_reviews(
    author_id: uuid.UUID | None = None,
    workshop_id: uuid.UUID | None = None,
    rider_id: uuid.UUID | None = None,
    params: PageParams = Depends(),
    _: User = Depends(require_permission("support:read")),
    db: Session = Depends(get_db),
):
    stmt = select(Review)
    for column, value in (
        (Review.author_id, author_id),
        (Review.workshop_id, workshop_id),
        (Review.rider_id, rider_id),
    ):
        if value:
            stmt = stmt.where(column == value)
    return _page(db, stmt, params)


@router.post("/{review_id}/moderate", response_model=Data[ReviewOut])
def moderate(
    review_id: uuid.UUID,
    body: ModerateIn,
    actor: User = Depends(require_permission("support:write")),
    db: Session = Depends(get_db),
):
    row = get_or_404(db, Review, review_id, "Review")
    row.is_hidden = body.hidden
    db.flush()
    service.recalculate(db, row)
    audit.record(db, actor, "hide" if body.hidden else "restore", "support", body.reason, row)
    db.commit()
    return {"data": review_out(db, row)}
