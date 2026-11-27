from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.modules.notifications.service import notify
from app.modules.reviews.models import Review, ReviewTarget
from app.modules.riders.models import Rider
from app.modules.tailors.models import Workshop

ASPECTS = ("quality", "fitting", "timeliness", "communication")


def recalculate(db: Session, review: Review) -> None:
    """Refresh the denormalised rating on the reviewed workshop or rider."""
    if review.target == ReviewTarget.WORKSHOP:
        model, target_id, column = Workshop, review.workshop_id, Review.workshop_id
    else:
        model, target_id, column = Rider, review.rider_id, Review.rider_id
    # Lock only the row itself: eager outer joins cannot be locked.
    db.execute(select(model.id).where(model.id == target_id).with_for_update())
    target = db.get(model, target_id)
    where = column == target.id
    average, count = db.execute(
        select(func.avg(Review.rating), func.count()).where(where, ~Review.is_hidden)
    ).one()
    target.rating_avg = Decimal(average or 0).quantize(Decimal("0.01"))
    target.rating_count = count


def publish(db: Session, review: Review) -> Review:
    db.add(review)
    db.flush()
    recalculate(db, review)
    if review.target == ReviewTarget.WORKSHOP:
        user_id = db.get(Workshop, review.workshop_id).tailor.user_id
    else:
        user_id = db.get(Rider, review.rider_id).user_id
    notify(db, user_id, "review.received", {"review_id": str(review.id)}, rating=review.rating)
    db.commit()
    return review


def summary(db: Session, where) -> dict:
    visible = (where, ~Review.is_hidden)
    distribution = {stars: 0 for stars in range(5, 0, -1)}
    for rating, count in db.execute(select(Review.rating, func.count()).where(*visible).group_by(Review.rating)):
        distribution[rating] = count
    total = sum(distribution.values())
    average = sum(r * n for r, n in distribution.items()) / total if total else 0
    columns = [func.avg(getattr(Review, name)) for name in ASPECTS]
    aspects = db.execute(select(*columns).where(*visible)).one()
    return {
        "average": Decimal(str(average)).quantize(Decimal("0.01")),
        "count": total,
        "distribution": distribution,
        "satisfaction_percent": round((distribution[5] + distribution[4]) * 100 / total) if total else 0,
        "aspects_percent": {
            name: None if value is None else round(float(value) * 20)
            for name, value in zip(ASPECTS, aspects, strict=True)
        },
    }
