# AI Measurement Engine

```
photos (front, side) + height + consent
  → image quality (resolution, light, contrast, blur)        app/ai/validation/capture.py
  → MediaPipe Pose Landmarker + segmentation mask            app/ai/pose_estimation/
  → pose checks (one person, full body, facing, upright)     app/ai/validation/capture.py
  → per-photo scale = height / silhouette height             app/ai/measurement_engine/engine.py
  → widths from the mask, depths from the side mask          app/ai/geometry/shapes.py
  → girth = ellipse circumference (Ramanujan)
  → range checks, confidence per value
  → customer review and corrections → versioned profile → tailor confirmation
```

| Value | Method | Confidence weight |
|---|---|---:|
| shoulder, sleeve, length, trouser length | landmark distance | 0.92 |
| neck, chest, waist, hip, thigh | front width + side depth | 0.84 |
| armhole | ratio of chest | 0.60 |

Another model can be plugged in by implementing `PoseEstimator` and calling `set_estimator`.

## Accuracy — read this
- These are **estimates**. The level fractions and correction factors in `Calibration` are anthropometric
  approximations that **have not been calibrated against tape measurements**. Before launch, collect photo +
  tape samples, measure the error per field and tune the factors.
- Loose clothing, arms touching the body and camera tilt reduce accuracy; there is no perspective
  correction beyond independent per-photo scaling.
- Confidence reflects landmark visibility and method, not measured accuracy.
- The design screen shows "94% Accuracy": the app must show the computed confidence, never a fixed claim.

## Setup
`python scripts/download_models.py` downloads `pose_landmarker_full.task` to `backend/var/models/`.
Without it, jobs fail cleanly and the customer is offered manual entry. Tests use synthetic poses; the real
model has **not** been exercised in this repository yet.

## Privacy
Consent is recorded per job; photos are owner-only, EXIF stripped, deleted after
`BODY_PHOTO_RETENTION_DAYS` (30) or on request. Use S3 server-side encryption in deployments.
