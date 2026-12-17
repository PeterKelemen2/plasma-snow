# Plasma Snow: Packaging and Release

How the plugin is built, tested, installed and published. See [PLAN.md](PLAN.md), Phase 3.

---

## 1. Package format

The plugin is a **KPackage** of type `Plasma/Wallpaper`. It is the `package/` folder (QML, SVG and `.qsb` files) with no compiled code.

`package/metadata.json` (sketch):
```json
{
  "KPackageStructure": "Plasma/Wallpaper",
  "KPlugin": {
    "Id": "io.github.peterkelemen2.plasmasnow",
    "Name": "Snowfall",
    "Description": "Your wallpaper with lightweight, GPU-driven snowfall",
    "Authors": [{ "Name": "PeterKelemen2" }],
    "License": "GPL-2.0-or-later",
    "Version": "1.0.0",
    "Website": "https://github.com/PeterKelemen2/plasma-snow",
    "Icon": "weather-snow"
  },
  "X-Plasma-API-Minimum-Version": "6.0"
}
```

## 2. Shaders (`.qsb`)

- The sources are in `shaders/*.frag` and `shaders/*.vert` (GLSL 440). `scripts/build-shaders.sh` runs, for each:
  ```sh
  qsb --qsbversion 65 --glsl "300 es,150,330" -o package/contents/shaders/flake.vert.qsb shaders/flake.vert
  ```
  - `--qsbversion 65` writes the **Qt 6.5 file format** (`QSB_VERSION: 8`). Without it, a newer `qsb` writes a format that older Qt can't load (Qt 6.12 writes version 9). Every Qt ≥ 6.5 reads version 8, so one build covers our whole range (Qt 6.6+).
  - SPIR-V (for Vulkan) is always included. GLSL 100 es/120 are left out on purpose: the vertex shader needs integer ops (the hash). HLSL/MSL aren't needed on Linux.
- The `.qsb` files are **committed**, and release archives ship exactly those files.
- `build-shaders.sh` also writes `package/contents/shaders/SOURCES.sha256`, a hash of the shader sources and of `build-shaders.sh` itself. CI recomputes it, so a shader edit without a rebuild fails CI.
- Without `qsb` installed (no `qt6-shadertools`), `build-shaders.sh` keeps the committed files, so `install.sh` still works.

## 3. Local development

| Task | Command |
|------|---------|
| Fast iteration (no plasmashell) | `qml6 dev/harness.qml -- image=/path.png fps=30 density=150` |
| Measure GPU/CPU | `scripts/measure.sh 10 qml6 dev/harness.qml -- …` |
| Install / update | `kpackagetool6 -t Plasma/Wallpaper -i package` (or `-u package`) |
| Reload | `systemctl --user restart plasma-plasmashell` (or `plasmashell --replace &`) |
| Logs | `journalctl --user -f -t plasmashell` |
| Frame timing | `QSG_RENDER_TIMING=1 plasmashell --replace` |
| Remove | `kpackagetool6 -t Plasma/Wallpaper -r io.github.peterkelemen2.plasmasnow` |

`scripts/install.sh` builds the shaders, then installs or upgrades the package. `--restart` also restarts plasmashell (needed when `main.qml` or `SnowScene.qml` change; `config.qml` is reloaded each time the dialog opens).

## 4. Distribution

### Phase A: GitHub Releases (CI: `.github/workflows/ci.yml`)

Runs on every push to `main`, on pull requests and on `v*` tags:

| Job | What it checks |
|-----|----------------|
| **Shaders are up to date** | `SOURCES.sha256` matches the current shader sources (see §2) |
| **Lint + render test** (Qt 6.6.3 and Qt 6.8.3) | `qmllint` (errors fail; warnings about Plasma-only imports are expected), then `scripts/smoke-test.sh` under `xvfb-run` with Mesa: renders the harness with the **committed** shaders, fails on shader/image/QML errors in the log, and `scripts/check-render.py` checks that the screenshot has the background color and enough flake pixels. The screenshot and log are uploaded as an artifact. |
| **Package** | `scripts/package.sh <version>` → `plasmasnow-<version>.tar.gz` + `.sha256` (uploaded as an artifact). Version: the tag without `v`, or `<metadata version>+git.<sha>` for untagged builds. **On a `v*` tag it also creates the GitHub release** with both files and auto-generated notes. |

To release: bump `Version` in `package/metadata.json`, commit, then `git tag v1.0.0 && git push --tags`.

The archive has one top-level folder named after the plugin ID (with `LICENSES/` inside). It is reproducible: fixed owner, mtime and order. It was tested locally with `kpackagetool6 -t Plasma/Wallpaper -u`.

How users install it:
- GUI: Desktop → Configure Desktop and Wallpaper → Wallpaper type → **Get New Plugins… → Install from File**, or
- CLI: `kpackagetool6 -t Plasma/Wallpaper -i plasmasnow-<version>.tar.gz`

Run locally:

| Check | Command |
|-------|---------|
| Render test | `scripts/smoke-test.sh` (uses `qml`/`qml6` from PATH) |
| Shader freshness | `[ "$(scripts/shader-sources-hash.sh)" = "$(cat package/contents/shaders/SOURCES.sha256)" ]` |
| Archive | `scripts/package.sh [version]` → `build/` |

### Phase B: KDE Store (store.kde.org)
- **Ready-to-paste listing, assets and checklist: [STORE-LISTING.md](STORE-LISTING.md).**
- Create a store.kde.org account and add a product in the **Plasma 6 wallpaper plugins** category.
- Upload the same `.tar.gz` that the release builds. Plasma's "Get New Wallpaper Plugins…" dialog installs straight from the store, and updates show when you upload a new file with a higher version.
- The listing needs: a description, at least 3 screenshots (light and dark image, settings page), a GPL-2.0-or-later license and a link to the source.
- Pure QML packages (like ours) are what the store's install dialog can handle. This is the main reason we avoid a C++ plugin.
- Optional later: an AUR package (`plasma6-wallpapers-plasmasnow`) for Arch/CachyOS users.

## 5. Release checklist
- [ ] Performance budget (PLAN §6) re-measured on the UHD 620
- [ ] Tested on the oldest supported Plasma (a VM or a Kubuntu/Fedora live image) and on the current one
- [ ] Multi-monitor and mixed-DPI check
- [ ] Settings migrate cleanly (new keys have defaults, no keys renamed)
- [ ] `Version` bumped, CHANGELOG updated, tag pushed
- [ ] Store listing updated with the new file
