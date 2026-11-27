"""Synthetic poses with known geometry, for testing the measurement pipeline without a model."""

import numpy as np

from app.ai.pose_estimation.base import LANDMARKS, Landmark, PoseResult

WIDTH, HEIGHT = 640, 960
TOP, BOTTOM = 80, 900
SHOULDER_Y, HIP_Y, KNEE_Y, ANKLE_Y = 230, 480, 660, 870
CENTER = 320


def _box(mask, top, bottom, center, width):
    mask[top : bottom + 1, center - width // 2 : center + width // 2] = True


def _pose(points: dict, mask) -> PoseResult:
    landmarks = {name: Landmark(*points[name], 0.98) for name in LANDMARKS}
    return PoseResult(WIDTH, mask.shape[0], 1, landmarks, mask)


def front(height: int = HEIGHT) -> PoseResult:
    mask = np.zeros((height, WIDTH), dtype=bool)
    _box(mask, TOP, 170, CENTER, 76)  # head
    _box(mask, 171, 205, CENTER, 56)  # neck
    _box(mask, 206, 440, CENTER, 150)  # torso
    _box(mask, 441, 540, CENTER, 164)  # hips
    for leg in (CENTER - 42, CENTER + 42):
        _box(mask, 541, BOTTOM, leg, 70)
    points = {"nose": (CENTER, 125)}
    for side, sign in (("left", 1), ("right", -1)):
        points |= {
            f"{side}_shoulder": (CENTER + sign * 80, SHOULDER_Y),
            f"{side}_elbow": (CENTER + sign * 115, 380),
            f"{side}_wrist": (CENTER + sign * 135, 510),
            f"{side}_hip": (CENTER + sign * 42, HIP_Y),
            f"{side}_knee": (CENTER + sign * 42, KNEE_Y),
            f"{side}_ankle": (CENTER + sign * 42, ANKLE_Y),
        }
    return _pose(points, mask)


def side(height: int = HEIGHT) -> PoseResult:
    mask = np.zeros((height, WIDTH), dtype=bool)
    _box(mask, TOP, 170, CENTER, 90)
    _box(mask, 171, 205, CENTER, 56)
    _box(mask, 206, 440, CENTER, 110)
    _box(mask, 441, 540, CENTER, 120)
    _box(mask, 541, BOTTOM, CENTER, 76)
    ys = {"shoulder": SHOULDER_Y, "elbow": 380, "wrist": 510, "hip": HIP_Y, "knee": KNEE_Y, "ankle": ANKLE_Y}
    points = {"nose": (CENTER + 30, 125)}
    for name, y in ys.items():
        points |= {f"left_{name}": (CENTER + 4, y), f"right_{name}": (CENTER - 4, y)}
    return _pose(points, mask)


class FakeEstimator:
    """Front photos are 960 px tall in tests, side photos 968 px."""

    name = "synthetic"

    def __init__(self, front_result=front, side_result=side):
        self.front_result, self.side_result = front_result, side_result

    def estimate(self, image) -> PoseResult:
        height = image.shape[0]
        return self.front_result(height) if height == HEIGHT else self.side_result(height)
