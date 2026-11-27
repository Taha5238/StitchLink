"""Geometry on landmarks and segmentation masks."""

from math import hypot, pi, sqrt

from app.ai.pose_estimation.base import Landmark


def distance(a: Landmark, b: Landmark) -> float:
    return hypot(a.x - b.x, a.y - b.y)


def ellipse_circumference(width: float, depth: float) -> float:
    """Ramanujan's approximation for a cross-section with the given full width and depth."""
    a, b = width / 2, depth / 2
    if a <= 0 or b <= 0:
        return 0.0
    h = ((a - b) / (a + b)) ** 2
    return pi * (a + b) * (1 + 3 * h / (10 + sqrt(4 - 3 * h)))


def vertical_extent(mask) -> tuple[int, int] | None:
    """First and last image rows containing the person."""
    rows = mask.any(axis=1).nonzero()[0]
    return (int(rows[0]), int(rows[-1])) if rows.size else None


def run_width(mask, row: float, center_x: float) -> int:
    """Width of the unbroken person segment on `row` that contains (or is nearest to) `center_x`."""
    row_index = int(round(row))
    if not 0 <= row_index < mask.shape[0]:
        return 0
    columns = mask[row_index].nonzero()[0]
    if not columns.size:
        return 0
    start = previous = columns[0]
    best: tuple[float, int] | None = None
    for column in [*columns[1:], None]:
        if column is not None and column == previous + 1:
            previous = column
            continue
        gap = 0 if start <= center_x <= previous else min(abs(center_x - start), abs(center_x - previous))
        if best is None or gap < best[0]:
            best = (gap, int(previous - start + 1))
        if column is not None:
            start = previous = column
    return best[1]


def extreme_width(mask, top: float, bottom: float, center_x: float, pick=max, samples: int = 9) -> int:
    """Widest (pick=max) or narrowest (pick=min) segment between two rows."""
    step = (bottom - top) / max(samples - 1, 1)
    widths = [w for i in range(samples) if (w := run_width(mask, top + i * step, center_x))]
    return pick(widths) if widths else 0
