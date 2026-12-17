# Performance

Measured GPU and CPU cost of the wallpaper, per release, so changes can be compared. Add a column (or a row block) for each release that changes rendering.

## 1. Environment

| | |
|---|---|
| Machine | Intel Core i5-8250U, **Intel UHD 620** (Kaby Lake GT2, 24 EUs), Mesa 26.2 (iris), OpenGL |
| Screen | 1366×768 eDP, 60 Hz |
| Software | Plasma 6.8.2, Qt 6.12, Wayland, Linux 7.3 |
| Harness window | 1280×720 (≈ 0.92 Mpx) unless noted; fullscreen = 1366×768 (≈ 1.05 Mpx) |

Other applications were open during all runs (the idle baseline shows how busy the GPU is without us).

## 2. Method and metrics

All tools need no root.

- **`scripts/frame-time.sh SECONDS cmd…`: GPU time per frame (the main metric).** Qt measures every frame with GPU timestamp queries (`QSG_RHI_PROFILE=1`) and logs it (`QSG_RENDER_TIMING=1`). The script reports the median (p50) over the run, the average GPU clock, and `Mcycles` = p50 × clock, which stays comparable when the clock changes. It is precise (round-to-round spread ≈ 1 %), so small shader changes show up. The logging costs CPU, so CPU is measured separately.
- **`scripts/measure.sh SECONDS cmd…`: GPU busy %, GPU clock, process CPU %.** GPU busy is 100 % − RC6 (deep idle) residency. It is **not linear in load**: the GPU stays out of RC6 for a while after every frame, so it mostly counts wake-ups (frames per second, ours and the compositor's), not work. The GPU clock floor is 300 MHz (RPn); it only rises when the GPU needs throughput, so at 30 fps it stays at the floor and hides differences.
- **`scripts/bench.sh [-r ROUNDS] [-s SECONDS] harness.qml…`** runs the standard configurations below with both scripts, interleaving the harness copies (A, B, A, B, …), and prints median [min–max]. To compare with a release: `git worktree add /tmp/snow-vX vX` and pass `/tmp/snow-vX/dev/harness.qml dev/harness.qml`.
- **NVIDIA (proprietary driver)**: the same scripts work. `scripts/gpu-sample.sh` reads the clock and utilization from `nvidia-smi` instead of the i915 sysfs. Qt logs GPU frame times on NVIDIA only with its **Vulkan** backend, so `frame-time.sh` sets `QSG_RHI_BACKEND=vulkan` there (unless it is already set). Differences from Intel:
  - Compare **GPU ms**, not Mcycles. The GPU boosts for each frame faster than `nvidia-smi` samples the clock, so the average clock (and Mcycles) varies between runs while the frame time doesn't (p50 spread ≈ 0.5 % between rounds on a GTX 1070).
  - `gpu_busy` is the `nvidia-smi` utilization (share of time the GPU ran any work), not RC6 residency; it doesn't compare with the Intel numbers.
  - A desktop GPU is ≈ 10–20× faster, so the times are small (0.3 ms at 1080p). Use `fullscreen=1` on a large screen for the clearest numbers.
- **`INTEL_DEBUG=fs MESA_SHADER_CACHE_DISABLE=true qml6 dev/harness.qml`** prints the compiled shader (instruction count, SIMD width, spills); useful to see what the compiler made of a change.
- Each configuration: 2 s warm-up, then 8 s, 3 rounds. Tables show median [min–max].

Standard configurations (harness `key=value` options, see the header of `dev/harness.qml`):

| Name | Options | Why |
|---|---|---|
| idle | (no harness) | what the rest of the desktop costs |
| redraw control | `density=0 redraw=1` | pure redraw cost, no snow (v0.1.1 redraws at `density=0` by itself) |
| no snow | `density=0` | |
| default | `fps=30` | default settings |
| 20 / 60 fps, vsync | `fps=20`, `fps=60`, `fps=0` | |
| heavy | `density=600 size=32` | many large flakes: most pixels run the flake code |
| image | `image=docs/images/demo-background.svg` | default snow over a 1:1 background image (the realistic case) |
| fullscreen | `fullscreen=1` | 1366×768 |

A larger scene with `w=`/`h=` does **not** cost more GPU time: live frames are still drawn at the window size (measured: `w=1920 h=1080` = 5.10 ms, same as the 1280×720 window), so it is only useful for screenshots. Use `fullscreen=1` or a higher frame rate for stress.

## 3. Results

Harness, 1280×720 window (fullscreen: 1366×768), GPU at the 300 MHz floor unless the clock column says otherwise. `v0.1.1` = the release; `v0.2.0` = this round of changes (§4), measured interleaved with v0.1.1 in one session (2026-12-06, `scripts/bench.sh -r 3 -s 8`). Median [min–max] of 3 rounds.

### 3.1 Summary: GPU time per frame (ms)

Add a column per release.

v0.3.0 was measured in a later session (§3.7); v0.2.0 re-measured there matched these numbers within 0.01 ms (§3.6).

| Config | v0.1.1 | v0.2.0 | v0.3.0 |
|---|---|---|---|
| redraw control (`density=0 redraw=1`) | 1.00 | 0.71 | no frames⁴ |
| no snow (`density=0`) | 1.00 | no frames | no frames |
| default, 20 fps | 5.11 | 1.78 | 0.71 |
| **default, 30 fps** | **5.12** | **1.78** (−65 %) | **0.72** (−60 %) |
| default, 60 fps | 4.50² | 1.77 | 0.73 |
| default, vsync | 4.41² | 1.71 | – |
| heavy (`density=600 size=32`) | 6.79 | 3.12 (−54 %) | 0.92 (−71 %) |
| image (default snow + 1:1 background) | 5.46 | 2.39 (−56 %) | 0.75 (−69 %) |
| fullscreen 1366×768 | 5.94 | 2.09 (−65 %) | 0.88 (−58 %) |

² At 60 fps the GPU clock rises (351–359 MHz), so the same work takes fewer ms. Compare Mcycles (below): 1.58 vs 1.62 at 30 fps.

⁴ Since v0.3.0 the background is a separate item that doesn't change, so the redraw control (which only moves the clock) draws no frames.

For reference: a trivial full-screen shader (one color) takes 0.66 ms, so from v0.1.1 to v0.2.0 the snow itself went from ≈ 4.5 ms to ≈ 1.1 ms per frame (and to ≈ 0.05–0.1 ms in v0.3.0, §3.7).

### 3.2 v0.1.1 (baseline)

| Config | GPU ms/frame | GPU Mcycles/frame | frames/s | GPU busy % | GPU MHz | CPU % |
|---|---|---|---|---|---|---|
| idle (no harness) | – | – | – | 20.6 [20.4–20.6] | 300 | – |
| redraw control | 1.00 [1.00–1.00] | 0.30 | 30.4 | 52.0 [52.0–52.1] | 301 [301–302] | 5.1 [5.1–5.1] |
| no snow | 1.00 [1.00–1.00] | 0.30 | 30.5 | 51.9 [50.8–52.5] | 302 [302–302] | 5.2 [4.9–5.8] |
| default, 20 fps | 5.11 [5.10–5.13] | 1.58 | 20.2 | 54.2 [53.3–54.7] | 307 [307–310] | 3.8 [3.7–4.2] |
| default, 30 fps | 5.12 [5.11–5.14] | 1.62 | 30.5 | 59.9 [59.7–60.2] | 316 [316–321] | 5.4 [5.2–5.6] |
| default, 60 fps | 4.50 [4.50–4.51] | 1.58 | 58.9 | 67.9 [67.4–68.6] | 351 [341–352] | 9.7 [9.1–10.0] |
| default, vsync | 4.41 [4.37–4.43] | 1.56 | 60.2 | 65.0 [65.0–67.3] | 359 [358–361] | 9.1 [8.7–9.2] |
| heavy | 6.79 [6.77–6.80] | 2.31 | 30.4 | 61.1 [60.7–61.3] | 338 [337–341] | 5.4 [5.2–5.5] |
| image | 5.46 [5.45–5.47] | 1.73 | 30.5 | 60.3 [60.1–60.4] | 318 [318–323] | 5.4 [5.2–5.6] |
| fullscreen | 5.94 [5.93–5.95] | 1.81 | 30.8 | 28.5 [28.5–28.6]³ | 305 [305–307] | 7.4 [7.3–7.4] |

### 3.3 v0.2.0

| Config | GPU ms/frame | GPU Mcycles/frame | frames/s | GPU busy % | GPU MHz | CPU % |
|---|---|---|---|---|---|---|
| idle (no harness) | – | – | – | 20.6 [20.4–20.6] | 300 | – |
| redraw control | 0.71 [0.71–0.71] | 0.22 | 30.4 | 51.9 [51.6–52.0] | 301 [300–303] | 4.8 [4.7–5.0] |
| no snow | – (no frames) | – | 0 | 20.0 [19.9–20.5] | 300 | 0.0 [0.0–0.1] |
| default, 20 fps | 1.78 [1.77–1.78] | 0.54 | 20.1 | 50.2 [45.8–50.5] | 302 [302–303] | 3.7 [2.9–4.2] |
| default, 30 fps | 1.78 [1.78–1.78] | 0.54 | 30.5 | 53.7 [52.8–54.0] | 302 [302–303] | 5.1 [5.0–5.2] |
| default, 60 fps | 1.77 [1.75–1.77] | 0.54 | 59.2 | 58.7 [58.7–58.9] | 307 [306–308] | 9.3 [9.0–9.5] |
| default, vsync | 1.71 [1.69–1.74] | 0.53 | 60.2 | 57.8 [57.2–58.5] | 312 [311–312] | 8.2 [7.9–8.3] |
| heavy | 3.12 [3.12–3.14] | 0.95 | 30.4 | 56.4 [56.0–56.6] | 304 [303–306] | 5.3 [5.1–5.3] |
| image | 2.39 [2.39–2.40] | 0.73 | 30.5 | 54.9 [54.2–55.0] | 302 [301–304] | 5.2 [5.1–5.6] |
| fullscreen | 2.09 [2.09–2.09] | 0.63 | 30.8 | 16.6 [16.5–16.7]³ | 300 | 7.0 [7.0–7.1] |

³ A fullscreen window is probably scanned out directly by KWin (no compositing), so the busy % is lower than the idle desktop; compare fullscreen rows only with each other.

Reading the numbers:
- **GPU work per frame dropped 54–65 %** in every configuration, and the GPU no longer has to raise its clock at 60 fps / vsync (351–359 → 307–312 MHz).
- **GPU busy %** at 30 fps went from 59.9 to 53.7 (idle 20.6, redraw-only 52). Most of what is left is the GPU waking up 30 times a second (for us and for KWin's compositing), which only fewer frames can reduce.
- **CPU %** barely changed: it is the per-frame cost of Qt, the driver and Wayland, not of the snow (§4.5). It scales with the frame rate: 3.7 % at 20 fps, 5.1 % at 30, 9.3 % at 60.

### 3.4 Inside plasmashell

Wallpaper active on the real desktop (1366×768, default settings, user's background image `Sweet-space.png`), desktop shown with KWin's "Show Desktop", plasmashell process measured for 10 s after 3 s settling. The GPU busy % here is **bimodal**: consecutive Show Desktop toggles alternate between two levels ≈ 10 points apart (also with the released version), so both are listed; the GPU clock and CPU are stable.

| plasmashell | GPU busy % (alternating) | GPU MHz | CPU % |
|---|---|---|---|
| desktop covered (paused), either version | 20.0–20.6 | 300 | 0.0–0.2 |
| v0.1.1, snowing | 50.5–50.9 / 41.0–41.2 | 305–313 | 8.0–8.7 |
| v0.2.0, snowing | 41.3–41.6 / 30.8 | 300 | 8.2–8.6 |

GPU frame times can't be taken inside plasmashell without restarting it with the profiling variables, so they were not measured there.

### 3.5 GTX 1070: v0.2.0 vs dev (air flow, flutter, tumble)

NVIDIA GeForce GTX 1070, proprietary driver, Qt Vulkan backend, 2 screens at 1920×1080, the wallpaper itself running on both (so `gpu_busy` includes it). `scripts/bench.sh -r 2 -s 5`, 2026-12-17. GPU ms per frame, median of 2 rounds (spread ≤ 0.01 ms).

| Config | v0.2.0 | dev | Δ |
|---|---|---|---|
| redraw control | 0.09 | 0.09 | – |
| default, 30 fps | 0.15 | 0.17 | +0.02 |
| heavy | 0.20 | 0.24 | +0.04 |
| image | 0.17 | 0.19 | +0.02 |
| fullscreen 1920×1080 | 0.31 | 0.37 | +0.06 (+19 %) |

Snow alone (minus the redraw control) costs ≈ 30 % more, from the two extra `vec4` sines per pixel. That is still about 1 % of a 30 fps frame. (This was the first version, with an air-flow field per layer.)

### 3.6 UHD 620: air-flow variants

The laptop of §1, `scripts/bench.sh -r 3 -s 8` with 5 configurations, 2026-12-17, all at 300 MHz. GPU ms per frame, median of 3 rounds (rounds agreed to 0.01 ms).

| Config | v0.2.0 | field per layer, `sin` | field per layer, parabola instead of `sin` | **one shared field (kept)** |
|---|---|---|---|---|
| redraw control | 0.71 | 0.78 | 0.78 | 0.75 |
| default, 30 fps | 1.77 | 2.52 | 2.99 | **2.16** |
| heavy | 3.12 | 4.17 | 4.59 | **3.87** |
| image | 2.38 | 3.04 | 3.44 | **2.71** |
| fullscreen | 2.09 | 2.98 | 3.52 | **2.55** |

- Replacing `sin` by a parabola (5–6 plain ALU instructions) was slower: on this GPU one `math.sin` costs less than the instructions that replace it. Total instruction count is what matters, not the extended-math unit.
- One field for all layers (2 scalar sines instead of 2 `vec4`) halved the extra cost. Most of what is left (+0.39 ms at default) is the per-flake flutter and tumble code.

### 3.7 v0.3.0: flakes as geometry (UHD 620)

The laptop of §1, `scripts/bench.sh -r 3 -s 6`, 2026-12-17, interleaved with the previous dev version (one shared air-flow field, §3.6). Median of 3 rounds; GPU ms spread ≤ 0.01 ms, all at 300 MHz except where noted.

The snow is no longer a full-screen procedural shader: a background-only pass, then all flakes as quads in one draw call (ARCHITECTURE §3). The fragment work is now one atlas lookup per pixel *covered by a flake*, instead of 4 layers of cell lookups for every pixel.

| Config | GPU ms: before | GPU ms: after | | CPU % before | CPU % after |
|---|---|---|---|---|---|
| default, 20 fps | 2.16 | **0.71** | 3.0× | 4.6 | 4.6 |
| **default, 30 fps** | **2.16** | **0.72** | **3.0×** | 6.6 | 6.8 |
| default, 60 fps | 2.13 (307 MHz) | 0.73 (302 MHz) | 2.9× | 9.8 | 10.0 |
| heavy (`density=600 size=32`) | 3.88 | **0.92** | 4.2× | 6.6 | 6.8 |
| maximum (`density=1000 size=64`) | 6.16 (309 MHz) | **1.93** | 3.2× | 6.6 | 7.0 |
| image | 2.70 | **0.75** | 3.6× | 6.6 | 7.0 |
| fullscreen 1366×768 | 2.55 | **0.88** | 2.9× | 6.8 | 7.1 |

- The whole frame at default settings (0.72 ms) now costs less than the old version's redraw-only control (0.75 ms, the procedural shader exiting early at density 0). The snow itself went from ≈ 1.4 ms to ≈ 0.05–0.1 ms; what is left is the full-screen background pass that Qt Quick redraws every frame.
- Cost now grows with the number of flake *pixels*, not with the screen size: fullscreen and image scale only with the background pass.
- GPU busy % at 30 fps: 37.2 → 34.5 (idle 1.4). As in §3.3, most of it is the GPU waking up for every frame, which only fewer frames can reduce.
- CPU: +0.2 points (a second `ShaderEffect` item). A first version with one `ShaderEffect` per layer (4 draws, 16 binding updates per tick) cost 8.0 % CPU at 30 fps (vs 6.6 %) for the same GPU time, so all layers share one mesh and one draw.
- Limit: `GridMesh` uses 16-bit indices, so at most 8192 flakes (2048 per layer). That caps the density only on a 4K screen above ≈ 920 flakes/Mpx.

### 3.8 Not measured

- Other GPUs / drivers (AMD, ARM; NVIDIA only for dev, §3.5). The changes trade texture lookups for a few ALU instructions; that should help or be neutral elsewhere, but was not checked.
- Larger screens (1080p, 1440p, 4K). Since §3.7 only the background pass is per screen pixel; the snow scales with flake count × flake size.
- Power draw in watts (no RAPL access without root).
- Qt 6.6 / 6.8 locally (CI renders with Qt 6.6.3 and 6.8.3 under llvmpipe).

## 4. Changes after v0.1.1: what was tried

All rows are GPU ms per frame (p50, median of ≥ 2–3 interleaved rounds, spread ≤ 1 % unless noted) at 1280×720, 30 fps, GPU at 300 MHz; "default" = default settings without an image, "heavy" = `density=600 size=32`. Each experiment was compared with the step before it in the same session, so the absolute numbers drift a little (±1 %) between rows.

### 4.1 Where the time went in v0.1.1

| Measurement | GPU ms |
|---|---|
| Trivial shader (one color) — the floor of any full-screen pass | 0.66 |
| v0.1.1, density 0 (loop over 4 empty layers) | 1.00 |
| v0.1.1, density 1 / 10 / 150 / 600 | 4.93 / 4.97 / 5.09 / 5.71 |
| v0.1.1, heavy | 6.81 |

So almost all of the cost was the fixed per-pixel "skeleton" (column lookup → row → cell lookup, per layer), not the flakes. The Mesa compiler output (`INTEL_DEBUG=fs`) showed why: the 4-layer loop was **not unrolled**, so each pixel waited for 8 texture fetches one after the other (each cell lookup depends on its column lookup, and each layer ran after the previous one). The GPU was mostly waiting.

### 4.2 Kept

| # | Change | default | heavy | Image change |
|---|---|---|---|---|
| 1 | **Issue the noise lookups of all layers together** (4 column lookups, then 4 cell lookups, then the flake code only for occupied cells) | 5.12 → **2.53** | 6.81 → **4.54** | bit-identical |
| 2 | **Grid positions in noise-texture units** (`fract(px · 1/(cell·256) − offset)` is the texel coordinate; no floor/int/&255 per lookup); speed classes 17/20…23/20 so one wrapped fall offset per layer replaces the 16 per-class offsets | 2.53 → **2.37** | 4.54 → **4.02** | < 1 pixel differs by 1 level |
| 3 | **Per-column random value from an ALU hash** (`fract(sin(col)·43758.5453)`) instead of a texture lookup; the per-layer column shift moved into the CPU-side wind offset | 2.37 → **1.87** | 4.04 → **3.92** | statistically the same (other column phases) |
| 4 | **Cheaper flake drawing**: one texture atlas for the 3 shapes (`images/flakes.svg`) instead of a branch over 3 samplers; enabled-shape table and `log2(texture size)` from the CPU; skip pixels outside the shape's inscribed circle before the rotation and the 3rd lookup | 1.86 → **1.78** | 3.92 → **3.16** | PSNR 58 dB (mipmap rounding of small flakes) |
| 5 | **No frames without snow**: the clock stops while `density` is 0 | density 0: 30 → 0 frames/s, CPU 4.8 % → 0 % | | none |
| 6 | **20 fps setting** (opt-in; 30 stays the default). 20 fps = an even 3 vsyncs at 60 Hz | see §5 | | less smooth motion |


Why rows 2–3 work: after row 1 the shader was bound by the texture sampler, not by waiting. Removing the 4 column lookups entirely (diagnostic only, wrong output) dropped the time from 2.37 to 1.51 ms, i.e. ≈ 0.21 ms per lookup per pixel; one ALU instruction per pixel costs ≈ 0.017 ms (6 fewer instructions = −0.105 ms, measured). A lookup is worth ≈ 12 instructions, so a short hash wins for the column value, but not for the per-cell values (the shader is now roughly balanced between ALU and sampler).

### 4.3 Tried and rejected

| Change | Result | Why rejected |
|---|---|---|
| Column hash: float hash without `sin` (Hoskins `hash11`) | 2.05 (sin hash: 1.92) | slower |
| Column hash: cheaper quadratic hash | 2.02 | slower than `sin`, weaker |
| Hash only the 2 far layers, look up the 2 near ones | 1.97 | slower than hashing all |
| Single-channel noise lookups (`.r` only, re-fetch on a hit) | 2.36 vs 2.37, heavy −2 % | no effect on the default; the sampler cost is per lookup, not per channel |
| `floor(u·256 + k)` instead of `floor(u·256) + k` | 1.83 vs 1.81 | no effect |
| Background UV transform precomputed on the CPU (no divide / branchy bounds test) | image −1.5 %, no image +1.5 % | no net gain |
| `textureLod(bg, uv, 0)` instead of `texture(bg, uv)` | −0.3 % | noise level |
| Per-layer `1/cell` as a uniform | not built | the compiler already computes uniform-only math once per thread (scalar `math.inv` in the dump) |
| `mediump` | not built | qsb emits `precision highp` for GLSL ES and desktop GL ignores precision; Intel's GL driver gains nothing |
| Share lookups between the 4 pixels of a 2×2 quad via `dFdx`/`dFdy` | not built | needs fine derivatives (`dFdxFine`), which GLSL 330 / ES 300 don't have; coarse/fine is driver-dependent, so output would differ between GPUs |
| 30 fps paced by `FrameAnimation` (tick every 2nd frame) instead of `Timer` | 59.6 frames/s drawn, CPU 7.7 % vs 5.0 % | `FrameAnimation` makes Qt render every vsync |
| Fewer uniform writes per tick (3 → 1) | CPU 4.7 % → 4.7 % | no effect (kept 3, down from 6 in v0.1.1 anyway) |

### 4.4 Not done (ideas with numbers)

- **3 layers instead of 4**: each layer costs ≈ 0.28 ms per frame at 1280×720 ((1.78 − 0.66) / 4), so 3 layers would save ≈ 16 % of the GPU time. It changes the look (fewer depth steps, denser layers), so it was not made the default.
- **2 layers when depth is off** (all layers then have the same depth): would save ≈ 0.56 ms in that mode, but changes the distribution at high density (at most one flake per cell, so cells saturate) and needs a uniform branch that may cost the 4-layer path. Not built.
- **Background image**: with a screen-sized image the background sample costs ≈ 0.6 ms per frame (1.78 → 2.39 ms); with a small upscaled image ≈ 0.4 ms. Every pixel needs it every frame (Qt Quick redraws the whole window), so the only lever would be a smaller image, which looks worse.

### 4.5 CPU

At 30 fps the harness uses ≈ 4.7 % CPU. Measured breakdown:

| Variant | CPU % |
|---|---|
| clock `Timer` firing, but nothing changes (no frames) | 0.5 |
| full tick, 3 uniform writes | 4.7 |
| tick writing only `uTime` (1 uniform) | 4.7 |
| per thread (full tick): GUI thread / QSGRenderThread / 2 Wayland event threads | 2.1 / 1.6 / 1.2 |

So the JavaScript and the uniform uploads are negligible; the cost is Qt's per-frame machinery (polish/sync handshake, render, swap), the driver and the Wayland round trip, ≈ 0.15 % CPU per frame/s. The levers are the number of frames (pause when covered, no frames without snow, the 20 fps setting), not the QML code.
