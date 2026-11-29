# StitchLink UI Assets Pack

This package is prepared for the StitchLink Customer App, Tailor App, Rider App and Admin Dashboard.

## Folder structure

- `icons/svg/` — 90 editable SVG outline icons, consistent 24x24 grid.
- `icons/png/` — reserved for rasterized icon exports at implementation time.
- `assets/brand/` — logo and app icon vector assets plus brand references.
- `assets/illustrations/` — tailoring illustration and tool reference crops.
- `assets/garments/` — garment and service visual references.
- `assets/fabrics/` — fabric texture references.
- `assets/ui_states/` — empty, success, error and progress UI references.
- `assets/reference_designs/` — generated UI collages from this conversation, grouped as visual references.
- `design_system/` — JSON design tokens and a Flutter theme starter.
- `documentation/` — implementation notes.

## Design tokens

Primary palette: Burgundy `#7A0D2C`, dark burgundy `#5A0820`, ivory `#FFF8F4`, white `#FFFFFF`.
Typography: Poppins (Inter fallback).
Spacing: 4pt base scale.
Use the JSON tokens as the source of truth and refine against the approved screens in the project `design/` folder.

## Flutter usage

Add `flutter_svg` to the relevant app and render SVG icons using `SvgPicture.asset(...)`.
Copy `design_system/stitchlink_theme.dart` into the shared design-system package, then adapt it to the exact Flutter SDK version used by the project.

## Important source note

The `reference_designs/` files are composite screen collages generated during the conversation. They are visual references, not layered Figma files or individual exported screen assets. Cropped illustration/fabric/garment references are provided where separable from the generated asset board. The SVG icon set and logo are clean vector assets prepared for implementation.

For production, replace any reference-only cropped collage visual with individually approved, licensed or original source artwork where needed. Do not treat text or controls embedded in a collage as standalone assets.
