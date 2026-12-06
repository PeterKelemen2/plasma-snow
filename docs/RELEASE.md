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

- The sources are in `shaders/*.vert|frag` (GLSL 440). `scripts/build-shaders.sh` runs:
  ```sh
  qsb --glsl "300 es,150,330" -o package/contents/shaders/snow.frag.qsb shaders/snow.frag
  ```
  SPIR-V (for Vulkan) is always included. GLSL 100 es/120 are left out on purpose: the shader needs `texelFetch`, `textureLod` and integer ops. HLSL/MSL aren't needed on Linux.
  Locally, `qsb` is at `/usr/lib/qt6/bin/qsb`.
- **Compatibility rule:** newer Qt versions can read `.qsb` files made by older `qsb`, but not the other way round. CI builds the release shaders with **Qt 6.6** (the oldest supported version) using `aqtinstall` or a Qt 6.6 container.
- The generated `.qsb` files are **committed**, so a plain `git clone` plus `install.sh` works. CI checks that they match the sources.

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

### Phase A: GitHub Releases
- `.github/workflows/release.yml` runs when a tag `v*` is pushed:
  1. Build the shaders with Qt 6.6 and check them against the committed copies
  2. Run `qmllint` on all QML (warnings are allowed, errors fail the build)
  3. Set `Version` in `metadata.json` from the tag
  4. `tar czf plasmasnow-<ver>.tar.gz -C package .` (the package root must be at the top of the archive)
  5. Attach the archive to the GitHub release, together with its SHA256
- How users install it:
  - GUI: Desktop → Configure Desktop and Wallpaper → Wallpaper type → **Get New Plugins… → Install from File**, or
  - CLI: `kpackagetool6 -t Plasma/Wallpaper -i plasmasnow-<ver>.tar.gz`

### Phase B: KDE Store (store.kde.org)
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
