# Implementation Notes

1. Treat the project's original `design/` folder as the final UI source of truth if it contains higher-fidelity individual screen designs.
2. Use the same tokens across Customer, Tailor, Rider and Admin.
3. Keep SVG icons monochrome and tint them through theme-aware icon wrappers where practical.
4. Use PNG for transparent raster illustrations; use JPG/WebP for photographs and fabric imagery.
5. Prefer SVG for logos and icons because they scale cleanly.
6. Keep assets in feature-specific subfolders once copied into each app.
7. Do not use composite UI collages as production screen backgrounds.
8. Verify licensing and source rights before shipping third-party imagery.
