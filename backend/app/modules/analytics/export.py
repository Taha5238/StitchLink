"""CSV, XLSX and PDF rendering of a tabular report."""

import csv
import io
from xml.sax.saxutils import escape

from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.platypus import Paragraph, SimpleDocTemplate, Table, TableStyle

from app.modules.analytics.service import Period, Report

CONTENT_TYPES = {
    "csv": "text/csv; charset=utf-8",
    "xlsx": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    "pdf": "application/pdf",
}
PDF_ROW_LIMIT = 3000


def _safe(value):
    """Spreadsheet programs execute text that starts like a formula; prefix it to keep it text."""
    if isinstance(value, str) and value.startswith(("=", "+", "-", "@", "\t", "\r")):
        return "'" + value
    return "" if value is None else value


def _matrix(report: Report, rows: list[dict]) -> list[list]:
    return [[row.get(key) for key, _ in report.columns] for row in rows]


def to_csv(report: Report, rows: list[dict], period: Period) -> bytes:
    out = io.StringIO()
    writer = csv.writer(out)
    writer.writerow([label for _, label in report.columns])
    writer.writerows([[_safe(v) for v in row] for row in _matrix(report, rows)])
    return out.getvalue().encode("utf-8-sig")


def to_xlsx(report: Report, rows: list[dict], period: Period) -> bytes:
    book = Workbook()
    sheet = book.active
    sheet.title = report.title[:31].replace("&", "and")
    sheet.append([label for _, label in report.columns])
    for cell in sheet[1]:
        cell.font = Font(bold=True, color="FFFFFF")
        cell.fill = PatternFill("solid", fgColor="7A0D2C")
    for row in _matrix(report, rows):
        sheet.append([_safe(v) for v in row])
    for index, (_, label) in enumerate(report.columns):
        sheet.column_dimensions[chr(ord("A") + index)].width = max(14, len(label) + 4)
    sheet.freeze_panes = "A2"
    out = io.BytesIO()
    book.save(out)
    return out.getvalue()


def to_pdf(report: Report, rows: list[dict], period: Period) -> bytes:
    styles = getSampleStyleSheet()
    cell = styles["BodyText"]
    cell.fontSize, cell.leading = 7, 9
    data = [[label for _, label in report.columns]]
    data += [
        [Paragraph(escape("" if v is None else str(v)), cell) for v in row]
        for row in _matrix(report, rows[:PDF_ROW_LIMIT])
    ]
    table = Table(data, repeatRows=1, colWidths=[770 / len(report.columns)] * len(report.columns))
    table.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#7A0D2C")),
                ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                ("FONTSIZE", (0, 0), (-1, 0), 8),
                ("GRID", (0, 0), (-1, -1), 0.25, colors.HexColor("#E7D6D6")),
                ("VALIGN", (0, 0), (-1, -1), "TOP"),
            ]
        )
    )
    story = [
        Paragraph(escape(report.title), styles["Title"]),
        Paragraph(f"{period.start:%d %b %Y} - {period.end:%d %b %Y} · {len(rows)} rows", styles["Normal"]),
        table,
    ]
    if len(rows) > PDF_ROW_LIMIT:
        story.append(Paragraph(f"Showing the first {PDF_ROW_LIMIT} rows. Export CSV for all.", styles["Normal"]))
    out = io.BytesIO()
    SimpleDocTemplate(out, pagesize=landscape(A4), title=report.title, leftMargin=36, rightMargin=36).build(story)
    return out.getvalue()


RENDERERS = {"csv": to_csv, "xlsx": to_xlsx, "pdf": to_pdf}
