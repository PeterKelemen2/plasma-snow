# Changelog

## 0.3.0 — 2026-12-17

### Performance
- The snow is drawn as one quad per flake instead of a shader that checked every pixel of the screen. A frame takes 0.72 ms of GPU time instead of 1.78 ms in 0.2.0 on an Intel UHD 620 at 1280×720, 30 fps, including the new motion below (heavy snow: 0.92 instead of 3.12 ms). The snow itself is now almost free; nearly all that is left is drawing the background. Figures: docs/PERFORMANCE.md §3.6–3.7.
- On a 4K screen, density is capped at about 920 flakes per megapixel (8192 flakes in all).

### Changed
- More natural snowfall motion:
  - Flakes now move with the air around them. Neighbouring flakes drift, curve, slow down and speed up together, instead of each falling in a straight line. The Gust setting also makes this air movement stronger.
  - Each flake swings like a falling leaf. It moves along an arc, rises a little at the ends of each swing and leans into it. Before, it moved straight from side to side.
  - With rotation on, flakes also tumble, so they look narrower and wider as they turn.
  - Fall speeds now vary more between flakes (±25 % instead of ±15 %).

## 0.2.0 — 2026-12-06

### Performance
- The snow costs about a third of the GPU time it did in 0.1.1: 1.78 ms instead of 5.12 ms per frame on an Intel UHD 620 at 1280×720, 30 fps, with the same look. The GPU now stays at its lowest clock while snowing. Figures and method: docs/PERFORMANCE.md.
- No frames are drawn at all while density is 0.

### Added
- 20 fps frame rate option, for the lowest power use (30 fps stays the default).

## 0.1.1 — 2026-12-06

### Fixed
- SVG wallpaper images were stretched in "Scaled and cropped" and "Scaled, keep proportions". Images now always keep their aspect ratio, and are still loaded no larger than the screen needs.

## 0.1.0 — 2026-12-06

First release.

- Wallpaper image with positioning (scaled and cropped, scaled, keep proportions, centered, tiled) and background color.
- Snow drawn in a single GPU pass: 4 depth layers, 3 flake shapes, density, size and size variation, fall speed, wind with gusts, sway, rotation, opacity and color.
- Frame rate cap: 30 fps (default), 60 fps or match display.
- Pauses completely while a maximized or fullscreen window covers the screen.
