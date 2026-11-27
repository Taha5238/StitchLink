"""MediaPipe Pose Landmarker with a person segmentation mask.

Model: pose_landmarker_full.task (see scripts/download_models.py).
"""

import threading

from app.ai.pose_estimation.base import Landmark, PoseResult, PoseUnavailable
from app.core.config import get_settings

# BlazePose landmark indices.
INDEX = {
    "nose": 0,
    "left_shoulder": 11,
    "right_shoulder": 12,
    "left_elbow": 13,
    "right_elbow": 14,
    "left_wrist": 15,
    "right_wrist": 16,
    "left_hip": 23,
    "right_hip": 24,
    "left_knee": 25,
    "right_knee": 26,
    "left_ankle": 27,
    "right_ankle": 28,
}


class MediaPipeEstimator:
    name = "mediapipe-pose-landmarker"
    _lock = threading.Lock()
    _landmarker = None

    def _load(self):
        path = get_settings().pose_model_path
        if not path.is_file():
            raise PoseUnavailable(f"Pose model not found at {path}. Run scripts/download_models.py.")
        try:
            import mediapipe as mp
            from mediapipe.tasks import python as tasks
            from mediapipe.tasks.python import vision
        except ImportError as exc:
            raise PoseUnavailable("Install the 'ai' extra to enable pose estimation.") from exc
        options = vision.PoseLandmarkerOptions(
            base_options=tasks.BaseOptions(model_asset_path=str(path)),
            running_mode=vision.RunningMode.IMAGE,
            num_poses=2,  # detect a second person so the capture can be rejected
            output_segmentation_masks=True,
        )
        return mp, vision.PoseLandmarker.create_from_options(options)

    def estimate(self, image) -> PoseResult:
        import numpy as np

        height, width = image.shape[:2]
        with self._lock:  # the native task object is not thread safe
            if MediaPipeEstimator._landmarker is None:
                MediaPipeEstimator._landmarker = self._load()
            mp, landmarker = MediaPipeEstimator._landmarker
            result = landmarker.detect(
                mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(image))
            )
            people = len(result.pose_landmarks)
            if not people:
                return PoseResult(width, height, 0, {}, np.zeros((height, width), dtype=bool))
            points = result.pose_landmarks[0]
            mask = np.squeeze(np.array(result.segmentation_masks[0].numpy_view())) > 0.5
        landmarks = {
            name: Landmark(points[i].x * width, points[i].y * height, points[i].visibility or 0.0)
            for name, i in INDEX.items()
        }
        return PoseResult(width, height, people, landmarks, mask)
