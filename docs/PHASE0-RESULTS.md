# Phase 0 Results: Renderer Spike

Date: 2026-12-06. Test machine: Intel UHD 620 (Kaby Lake GT2), Mesa, 1366×768 eDP, Plasma 6.8.2, Qt 6.12, Wayland.

## 1. The planned renderer does not exist

`CustomParticle` (and `ShaderEffect`-based particle painters) were **removed in Qt 6**. Qt 6.12's `QtQuick.Particles` only has `ImageParticle` and `ItemParticle`. The "static instance buffer" design in ARCHITECTURE §3 (first version) cannot be built in pure QML.

Pure-QML alternatives we considered:

| Option | Verdict |
|--------|---------|
| `ImageParticle` (as in `org.kde.snow`) | GPU motion is linear only. Sway needs `Wander` (CPU, every particle, every frame). No FPS cap, because the particle clock is tied to vsync. |
| `ShaderEffect` + `GridMesh` per-flake quads | Grid cells share vertices, so quads can't move independently. |
| Qt Quick 3D instancing | Pulls in an extra module that isn't always installed, plus a 3D render pass. |
| **Procedural full-screen `ShaderEffect`** | **Built and measured (below).** |
| C++ `QSGGeometryNode` plugin | The best GPU cost, but it can't be installed from the KDE Store. Kept as a fallback only. |

## 2. What was built

- `shaders/snow.frag`: one full-screen pass that draws the background image (all fill modes) **and** the snow.
  - 4 depth layers. Each layer is a grid of cells that scrolls down (fall) and sideways (wind), with at most one flake per cell.
  - Per-flake randomness comes from a 256×256 noise texture (`texelFetch`), not from ALU hashes.
  - Columns have 4 speed classes, plus a random phase for each column. Flakes have jitter, size variation, sway, spin and one of 3 shapes.
  - Sway and spin frequencies are multiples of 2π/64 s, so `uTime` wraps every 64 s with no visible jump.
- `SnowScene.qml`: accumulates fall and wind distances in JS doubles and wraps them per layer, so the shader only ever sees small floats and slider changes never cause jumps. The clock is a `Timer` (30/60 fps) or `FrameAnimation` (vsync).
- `dev/harness.qml`, `dev/compare-imageparticle.qml`, `scripts/measure.sh` (GPU busy % from the i915 RC6 counter, average GPU clock, process CPU %; no root needed).
- A minimal `main.qml` and `main.xml`. The plugin is installed and running in plasmashell.

## 3. Checks

| Check | Result |
|-------|--------|
| FPS cap works (Timer → uniform → exactly one redraw) | ✅ 30 fps cap → 29.5–30.5 fps measured |
| Paused → no redraws | ✅ 0 frames/s after the first frame |
| Visual quality | ✅ No visible grid pattern, depth layers read well (screenshots in the spike session) |
| Runs inside plasmashell, no QML/shader errors | ✅ |
| Wayland stops rendering a covered desktop by itself | ❌ plasmashell keeps rendering at 8.5 % CPU while covered, so **pause-when-covered is required** |
| `.qsb` built with Qt 6.12 loads on Qt 6.6 | ⏳ Not tested locally. Moved to CI (build release shaders with Qt 6.6) |
| Mouse hover reaches the wallpaper under Folder View (P0.6) | ❌ Only 4 events in a thin strip above the panel. Folder View takes them. Next: a handler on an ancestor item |

## 4. Measurements

RC6 "GPU busy" is not linear in load (the GPU leaves deep idle whenever it gets regular work). The average GPU clock is the better signal: 300 MHz is the minimum, and it rises when the GPU actually needs more throughput. Use the numbers to compare runs, not as absolute values.

### Harness, 1280×720 window

| Scene | GPU busy | GPU clock | CPU |
|-------|----------|-----------|-----|
| Idle baseline (other apps open) | 31–36 % | 300 MHz | – |
| Ours, 30 fps, no snow (redraw cost only) | 55–57 % | 303 MHz | 4.8 % |
| Ours, 30 fps, default, **integer PCG hash** (1st version) | 70–72 % | 378–398 MHz | 2.6–4.9 % |
| Ours, 30 fps, default, float hash (2nd version) | 70 % | 358–362 MHz | 5.0 % |
| **Ours, 30 fps, default, noise texture (current)** | **64 %** | **319–323 MHz** | **5.0 %** |
| Ours, 30 fps, heavy (density 600, size 32) | 67–69 % | 335–353 MHz | 5.1 % |
| Ours, 60 fps, default | 73 % | 360–364 MHz | 9.5 % |
| `ImageParticle` reference, 200 flakes (~60 fps, vsync) | 53 % | 302 MHz | 6.9 % |

Finding: the snow cost is a **fixed amount per pixel** (density 10 costs the same as density 150), not a cost per flake. It grows with screen resolution. Moving the hashes to a noise texture removed most of it.

### Inside plasmashell, desktop covered by windows

| Wallpaper | plasmashell CPU | GPU busy | GPU clock |
|-----------|-----------------|----------|-----------|
| Stock image | 0.2 % | 36 % | 300 MHz |
| Existing `org.kde.snow` | 11.8 % | 48 % | 300 MHz |
| **Ours, 30 fps** | **8.5 %** | 52 % | 306 MHz |

## 5. Recommendation

Go ahead with the **procedural `ShaderEffect`** renderer (pure QML, works with the KDE Store):
- It uses less CPU than the existing snow plugin, with similar GPU use at minimum clock, and it adds sway, depth, spin, gusts and smooth wind changes.
- The FPS cap and pause give the big savings: once pause-when-covered is in, the covered-desktop cost drops to the stock wallpaper's 0.2 %.

Follow-ups for the Phase 2 performance pass:
- Test at 1080p, 1440p and 4K on an external monitor, because cost grows with pixel count.
- Offer a 3-layer mode or reduce the layer count when depth is off.
- Trim the per-tick JS (no array allocations) and the number of uniforms.
- Consider making 30 fps the only "battery friendly" default and adding a 20 fps option.
