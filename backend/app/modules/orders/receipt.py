"""PDF order receipt."""

import io
from xml.sax.saxutils import escape

from reportlab.lib import colors
from reportlab.lib.pagesizes import A5
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.modules.orders.models import Order
from app.modules.payments.models import ChargeStatus, Payment
from app.modules.platform import settings_service
from app.utils.dates import BUSINESS_TZ

BURGUNDY = colors.HexColor("#7A0D2C")


def build_receipt(db: Session, order: Order) -> bytes:
    business = settings_service.get(db, "business")
    payment = db.scalar(
        select(Payment).where(Payment.order_id == order.id, Payment.status == ChargeStatus.PAID).limit(1)
    )
    styles = getSampleStyleSheet()
    styles["Title"].textColor = BURGUNDY

    def money(value) -> str:
        return f"{order.currency} {value:,.2f}"

    rows = [
        ["Order ID", f"#{order.code}"],
        ["Order date", order.created_at.astimezone(BUSINESS_TZ).strftime("%d %b %Y")],
        ["Customer", order.customer.user.full_name],
        ["Tailor", order.workshop.name if order.workshop else "Not assigned"],
    ]
    rows += [[f"{item.title} x {item.quantity}", money(item.line_total)] for item in order.items]
    rows.append(["Subtotal", money(order.subtotal)])
    for label, value in (
        ("Urgency", order.urgency_fee),
        ("Pickup service", order.pickup_fee),
        ("Delivery", order.delivery_fee),
        ("Tax", order.tax),
    ):
        if value:
            rows.append([label, money(value)])
    if order.discount:
        rows.append(["Discount", f"- {money(order.discount)}"])
    rows.append(["Total", money(order.total)])
    rows.append(["Payment status", order.payment_status.value.replace("_", " ").title()])
    rows.append(["Payment method", order.payment_method.value.replace("_", " ").title()])
    if payment and payment.provider_reference:
        rows.append(["Transaction ID", payment.provider_reference])
    total_row = next(i for i, row in enumerate(rows) if row[0] == "Total")

    table = Table([[Paragraph(escape(str(a)), styles["BodyText"]), b] for a, b in rows], colWidths=[200, 150])
    table.setStyle(
        TableStyle(
            [
                ("ALIGN", (1, 0), (1, -1), "RIGHT"),
                ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
                ("LINEBELOW", (0, 0), (-1, -1), 0.25, colors.HexColor("#E7D6D6")),
                ("BACKGROUND", (0, total_row), (-1, total_row), colors.HexColor("#F9EDE6")),
                ("FONTNAME", (1, total_row), (1, total_row), "Helvetica-Bold"),
            ]
        )
    )
    buffer = io.BytesIO()
    document = SimpleDocTemplate(buffer, pagesize=A5, title=f"Receipt {order.code}")
    document.build(
        [
            Paragraph(escape(business["platform_name"]), styles["Title"]),
            Paragraph("Order Receipt", styles["Heading2"]),
            table,
            Spacer(1, 12),
            Paragraph(escape(f"Support: {business['support_email']}"), styles["BodyText"]),
        ]
    )
    return buffer.getvalue()
