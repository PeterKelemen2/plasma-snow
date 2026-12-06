# Snowfall: a snow wallpaper for KDE Plasma 6

Your wallpaper image with gently falling snow, drawn on the GPU and built to stay light on laptops with integrated graphics.

![Snowfall: animated preview](docs/images/store/preview.gif)

## Features

- **Your own image** underneath, with the usual positioning options (scaled and cropped, scaled, keep proportions, centered, tiled) and a background color.
- **Snow you can tune**: density, flake size and variation, fall speed, wind (either direction) with gusts, sideways sway, slow rotation, opacity and color.
- **Depth**: far flakes are smaller, slower and dimmer than near ones.
- **Three flake shapes**, each of which can be turned on or off.
- **Only on the desktop**: the snow stays behind your icons and widgets, never over windows.
- **Light on power**:
  - The whole wallpaper (image and snow) is drawn in a single GPU pass.
  - Frame rate cap: 30 fps by default, or 60, or match the display.
  - The animation **stops completely** while a maximized or fullscreen window covers the screen. Measured on an Intel UHD 620: plasmashell then uses 0.1 % CPU, the same as a plain image wallpaper.

| Heavy snow with strong wind | Big, close flakes with deep depth |
|---|---|
| ![Heavy snow](docs/images/store/storm.png) | ![Big flakes](docs/images/store/bigflakes.png) |

![Settings page](docs/images/settings.png)

*Screenshots use a CC0 demo background ([docs/images/demo-background.svg](docs/images/demo-background.svg)); regenerate them with `scripts/make-store-assets.sh`.*

## Install

You need KDE Plasma 6.0 or newer.

**From a release (recommended).** Download `plasmasnow-<version>.tar.gz` from the [Releases](https://github.com/PeterKelemen2/plasma-snow/releases) page, then either:
- right-click the desktop → **Desktop and Wallpaper…** → **Get New Plugins…** → **Install from File…**, or
- run `kpackagetool6 -t Plasma/Wallpaper -i plasmasnow-<version>.tar.gz`

Then pick **Snowfall** as the *Wallpaper type*.

**From source.**
```sh
git clone https://github.com/PeterKelemen2/plasma-snow.git
cd plasma-snow
scripts/install.sh            # add --restart to reload plasmashell
```
If `qsb` (package `qt6-shadertools`) is installed, the shaders are rebuilt. Otherwise the committed ones are used.

**Uninstall:** `kpackagetool6 -t Plasma/Wallpaper -r io.github.peterkelemen2.plasmasnow`

## Development

| Task | Command |
|------|---------|
| Run the scene without Plasma | `qml6 dev/harness.qml -- image=/path.png fps=30 density=150` |
| Rebuild shaders after editing `shaders/snow.frag` | `scripts/build-shaders.sh` |
| Render test (as in CI) | `scripts/smoke-test.sh` |
| Measure GPU/CPU (Intel) | `scripts/measure.sh 10 qml6 dev/harness.qml -- fps=30` |
| Build the release archive | `scripts/package.sh [version]` |
| Regenerate screenshots and preview GIF | `scripts/make-store-assets.sh` |

Design and background:
- [docs/PLAN.md](docs/PLAN.md): goals, phases and status
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): how the rendering works
- [docs/PHASE0-RESULTS.md](docs/PHASE0-RESULTS.md): why this design, with measurements
- [docs/RELEASE.md](docs/RELEASE.md): CI, packaging and releases

## License

Code: GPL-2.0-or-later. Snowflake images, the noise texture and the demo background: CC0-1.0. See [LICENSES/](LICENSES/).
