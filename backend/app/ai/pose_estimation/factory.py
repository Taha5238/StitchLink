from app.ai.pose_estimation.base import PoseEstimator, PoseUnavailable
from app.core.config import get_settings

_override: PoseEstimator | None = None


def set_estimator(estimator: PoseEstimator | None) -> None:
    """Plug in another model (also used by tests with synthetic poses)."""
    global _override
    _override = estimator


def get_estimator() -> PoseEstimator:
    if _override is not None:
        return _override
    if get_settings().pose_provider == "mediapipe":
        from app.ai.pose_estimation.mediapipe_estimator import MediaPipeEstimator

        return MediaPipeEstimator()
    raise PoseUnavailable("No pose estimator is configured.")
