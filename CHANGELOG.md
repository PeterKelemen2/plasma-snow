# Changelog

## 0.1.1 — 2026-12-06

### Fixed
- SVG wallpaper images were stretched in "Scaled and cropped" and "Scaled, keep proportions". Images now always keep their aspect ratio, and are still loaded no larger than the screen needs.

## 0.1.0 — 2026-12-06

First release.

- Wallpaper image with positioning (scaled and cropped, scaled, keep proportions, centered, tiled) and background color.
- Snow drawn in a single GPU pass: 4 depth layers, 3 flake shapes, density, size and size variation, fall speed, wind with gusts, sway, rotation, opacity and color.
- Frame rate cap: 30 fps (default), 60 fps or match display.
- Pauses completely while a maximized or fullscreen window covers the screen.
