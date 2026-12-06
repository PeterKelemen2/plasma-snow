# Plasma Snow: Project Plan

A KDE Plasma 6 **wallpaper plugin** that shows a user-chosen wallpaper image with animated snowfall on top.
It is built to run well on integrated GPUs.

Related documents:
- [ARCHITECTURE.md](ARCHITECTURE.md): the technical design (rendering, shaders, config, pausing)
- [RELEASE.md](RELEASE.md): packaging, CI, GitHub releases and the KDE Store

---

## 1. Goals

| # | Goal | How we meet it |
|---|------|----------------|
| G1 | Snow only on the desktop, beneath desktop icons | Build it as a **wallpaper plugin**. Plasma draws icons (Folder View) above the wallpaper, and windows cover it. |
| G2 | User picks the wallpaper image | The plugin draws the image itself: image path, fill mode and background color. |
| G3 | 3 snowflake SVG shapes fall | We ship 3 simple SVGs. Each flake picks one of them at random. |
| G4 | Settings: wind, flake size, density, speed | A KConfigXT schema and a Kirigami settings page. Plus gusts, sway, depth and FPS cap. |
| G5 | Light on integrated GPUs | All motion runs in a GPU vertex shader, with one draw call and a static vertex buffer. An FPS cap and pause-when-covered keep the GPU idle when the snow can't be seen. |
| G6 | Distributable | Phase 1: a `.tar.gz` package on GitHub Releases. Then the KDE Store ("Get New Wallpaper Plugins"). |

### Non-goals (for v1)
- Snow over windows or over the whole screen (this would need a KWin effect, which is a different project).
- Snow piling up at the bottom of the screen.
- Slideshows or video wallpapers.
- Plasma 5 support.

---

## 2. Key decisions

| Decision | Choice | Why |
|----------|--------|-----|
| Plugin type | Plasma 6 **wallpaper plugin** (KPackage `Plasma/Wallpaper`) | Desktop-only and beneath icons by design. It installs through the "Get New Wallpaper Plugins" dialog. |
| Language | **Pure QML plus precompiled shaders (`.qsb`)**, no C++ | The KDE Store can only distribute pure packages. A compiled plugin would need a separate build for each distro. |
| Renderer | **One procedural full-screen `ShaderEffect`** that draws the background image and 4 snow layers in a single pass (ARCHITECTURE §3) | Chosen in Phase 0 because `CustomParticle` no longer exists in Qt 6. Measured: less CPU than the existing snow plugin, with the GPU at minimum clock (PHASE0-RESULTS). |
| Animation clock | Our own `Timer` (30/60 fps) or `FrameAnimation` (vsync), which updates shader uniforms | Qt Quick redraws only when something changes, so the timer rate *is* the frame rate. This is what makes the FPS cap work. |
| Motion model | Stateless: each cell's flake = f(noise texture, accumulated fall/wind offsets, time), with wrap-around | No per-flake CPU state, and nothing to update each frame. |
| Flake textures | 3 SVGs, each rasterized **once** into a mipmapped texture | SVGs are never re-rendered each frame. They are re-rasterized only when the size setting changes. |
| Fallback renderer | `C++ QSGGeometryNode` plugin (GitHub/AUR only) | Not planned. Only if high-resolution tests in Phase 2 show the per-pixel cost is too high. |
| Min. target | Plasma 6.0 / Qt 6.6 (developed and tested on Plasma 6.8.2 / Qt 6.12) | Covers current LTS distros. Shaders are built with the oldest supported Qt (see RELEASE §2). |

---

## 3. Feature list and settings

### v1.0 (release target)

**Wallpaper**
- Image file (file picker), with a default bundled image or a plain color when none is set
- Fill mode: Scaled & Cropped, Scaled (keep proportions), Stretched, Centered, Tiled
- Background color (shows behind "Scaled" and "Centered")

**Snow**
- Density: flakes per megapixel. The flake count adapts to each monitor's size.
- Flake size: base size and size variation
- Fall speed
- Wind: strength and direction (−100…+100)
- Gusts: wind strength changes slowly over time (amount)
- Sway: flakes drift side to side (amount)
- Depth: near flakes are bigger, faster and more opaque, far flakes smaller and dimmer (on/off and spread)
- Rotation: slow spin for each flake (on/off)
- Opacity and color tint
- Which of the 3 flake shapes to use (checkboxes)

**Performance**
- Frame rate: 30 fps (default), 60 fps, Uncapped (vsync)
- Pause when the desktop is covered (a maximized or fullscreen window on that screen; on by default)

### Later (backlog, not in v1)
- **Mouse interaction**: flakes near the cursor sway or get pushed. A `HoverHandler` inside the wallpaper doesn't get hover events under Folder View (Phase 0). Next spike: a handler on an ancestor item (ARCHITECTURE §7).
- Pause or reduce snow on battery
- User-supplied custom SVG flakes
- Slideshow of a folder of images
- Lock screen support (the lock screen can use wallpaper plugins; this needs testing)

---

## 4. Phases and milestones

### Phase 0: Technical spike ✅ done (2026-12-06), see [PHASE0-RESULTS.md](PHASE0-RESULTS.md)
- [x] `CustomParticle` checked: **removed in Qt 6**, so we switched to the procedural `ShaderEffect` design
- [x] FPS cap through a Timer-driven uniform: 30 fps → 30 fps, paused → 0 redraws
- [x] Baseline vs `org.kde.snow` in plasmashell: 8.5 % vs 11.8 % CPU, GPU at minimum clock for both
- [x] Shader optimized: noise-texture lookups instead of ALU hashes (GPU clock about 390 → 320 MHz)
- [x] Hover check: the wallpaper does **not** get hover under Folder View (mouse feature needs an ancestor-handler spike)
- [x] `.qsb` compatibility: baked with `--qsbversion 65` (readable by Qt ≥ 6.5). CI render-tests the committed shaders on Qt 6.6.3 and 6.8.3.

### Phase 1: MVP wallpaper
- [x] P1.1 Repo skeleton (ARCHITECTURE §2), `metadata.json`, `install.sh`, `build-shaders.sh`, a dev harness
- [x] P1.2 Wallpaper image layer: image, fill mode, background color (inside the shader)
- [x] P1.3 Draw 3 simple snowflake SVGs (6-fold symmetric, white, transparent background, square viewBox)
- [x] P1.4 Flake textures from the 3 SVGs (mipmapped, re-rasterized when the size changes)
- [x] P1.5 Snow shader v1: fall, wind, size, density, wrap-around, shape selection
- [x] P1.6 Animation clock with FPS cap (30/60/vsync), and fall/wind offsets accumulated on the CPU so slider changes don't make flakes jump
- [x] P1.7 `main.xml` config schema
- [x] P1.8 `config.qml` settings page (Kirigami FormLayout), with all settings live
- [x] P1.9 Check fill modes (crop, centered, tiled) in the harness and live setting changes in plasmashell
- [x] P1.10 Density independent of screen size (cell occupancy, so no re-seeding needed)

**Exit:** installable with `kpackagetool6`. All MVP settings work live, and 30 fps is confirmed. ✅ Done 2026-12-06.

### Phase 2: v1.0 features and performance
- [x] P2.1 Depth layers (size, speed and opacity by depth), built early in the Phase 0 shader
- [x] P2.2 Gusts (smooth noise on the wind, computed on the CPU) and sway (sine in the shader)
- [x] P2.3 Rotation, opacity, tint, shape mask (shader side; UI comes in P1.8)
- [x] P2.4 Pause when covered (`TasksModel` for each screen, activity and virtual desktop; honours Show Desktop). Measured: 0.1 % plasmashell CPU while covered.
- [ ] P2.5 Multi-monitor test: each screen gets its own instance with its own density and pause state
- [ ] P2.6 Performance pass against the budget in §6: test at 1080p, 1440p and 4K (cost grows with pixel count), a 3-layer option, trim per-tick JS. Tune the defaults.
- [ ] P2.7 i18n scaffolding (`i18n()` everywhere, a `.pot` extraction script)

**Exit:** all v1.0 features are done, the performance budget is met, and there is no visible jumping, popping or tearing.

### Phase 3: Release
- [x] P3.1 GitHub Actions: shader freshness check, qmllint + render test on Qt 6.6.3 and 6.8.3, package `.tar.gz`, attach it to the release when a tag is pushed (RELEASE §4). Shaders are baked in the Qt 6.5 format with `--qsbversion 65`. *First run on GitHub still pending (no remote yet).*
- [x] P3.2 README with screenshots and a GIF, install instructions (GUI and `kpackagetool6`)
- [x] P3.3 First GitHub release: `v0.1.0` (2026-12-06), built and published by CI
- [ ] P3.4 KDE Store listing: text, screenshots, GIF and icon ready in [STORE-LISTING.md](STORE-LISTING.md); publishing needs your store account

### Phase 4: Later (backlog, §3)
Mouse interaction first, then the other backlog items, as you decide.

---

## 5. Risks

| Risk | Impact | Mitigation |
|------|--------|-----------|
| Per-pixel shader cost at 4K on an iGPU | Higher GPU clock and power on large screens | Measure in P2.6. Options: fewer layers, a 20 fps option, the C++ fallback as a last resort. |
| `.qsb` format version too new for older Qt | The plugin loads blank on older distros | `--qsbversion 65`, plus the CI render test on Qt 6.6.3 (RELEASE §2). |
| The desktop surface is recomposited by KWin every frame (Qt Quick reports full-window damage) | Power use comes from compositing, not from our shader | The FPS cap (30 fps default) and pause-when-covered. Measure it in P0.5/P2.6. |
| A large wallpaper image is re-blitted every frame | Memory bandwidth cost on the iGPU | Set the Image `sourceSize` to the screen size (no oversized textures). Measure. |
| Plasma API changes between 6.x versions | Breakage | Use only the documented `WallpaperItem` / `configuration` API. Test on the oldest and newest versions. |
| Mouse hover not delivered to the wallpaper (**confirmed** for a handler inside the wallpaper) | The later feature can't be built | Spike a passive handler on an ancestor item before promising the feature. |

---

## 6. Performance budget (reference: Intel UHD 620, 1920×1080)

| Metric | Target at default settings (30 fps, ~150 flakes/MP) |
|--------|-------------------------------------------------------|
| plasmashell CPU added by snow | < 2 % of one core |
| GPU busy (`intel_gpu_top` Render/3D) | < 10 % |
| Redraws when paused / covered | **0** |
| Per-frame CPU work | 1 timer tick + a few uniform writes. No JS loops over flakes. |
| Draw calls for snow | 1 |

How we measure: `intel_gpu_top`, `QSG_RENDER_TIMING=1 plasmashell --replace`, `top -p $(pidof plasmashell)`, `powertop` (power draw at idle with and without snow).

---

## 7. Decisions made (2026-12-06)

| Item | Decision |
|------|----------|
| Plugin ID | `io.github.peterkelemen2.plasmasnow` |
| Display name | "Snowfall" |
| License | Code: GPL-2.0-or-later. SVG flakes and noise texture: CC0. |
| Default wallpaper | No bundled photo. Dark blue (`#0b1a2e`) until the user picks an image. |
| Renderer | Procedural `ShaderEffect` (after Phase 0) |
