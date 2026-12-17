# KDE Store Listing: Snowfall

Everything needed to publish Snowfall on [store.kde.org](https://store.kde.org). The fields under "Listing text" are written for store visitors and can be pasted as they are. Plasma's **Get New Wallpaper Plugins…** dialog then installs straight from this listing.

---

## 1. Before you start

- [ ] A store.kde.org account (KDE Store accounts are shared with the other Pling/OpenDesktop sites).
- [ ] The release you're uploading is published on GitHub: `plasmasnow-<version>.tar.gz` from [Releases](https://github.com/PeterKelemen2/plasma-snow/releases).
- [ ] Upload **0.3.0 or newer** (it has the SVG aspect-ratio fix from 0.1.1 and the performance work).

## 2. Fields

| Field | Value |
|-------|-------|
| **Title** | `Snowfall` |
| **Category** | The **Plasma 6** wallpaper plugins category. Don't pick the Plasma 5 one: Plasma 6's Get New… dialog lists only Plasma 6 categories. |
| **Version** | Same as the file, e.g. `0.3.0` |
| **License** | GPL-2.0-or-later ("GPLv2 or later") |
| **Homepage / Source** | `https://github.com/PeterKelemen2/plasma-snow` |
| **Tags** | `snow`, `winter`, `christmas`, `animated`, `wallpaper`, `plasma6`, `lightweight` |
| **Logo** | `docs/images/store/icon.png` (512×512) |
| **Screenshots, in order** | `preview.gif`, `hero.png`, `storm.png`, `bigflakes.png` (in `docs/images/store/`), then `docs/images/settings.png` |
| **File** | `plasmasnow-<version>.tar.gz` from the GitHub release (the same file; don't repack it) |

The store's description editor uses its own simple formatting. The text below is plain text with line breaks and "•" bullets, so it reads the same whether or not markup is supported.

---

## 3. Listing text

### Short summary (one line)

```
Your wallpaper image with gently falling snow, light enough for laptops with integrated graphics.
```

### Description

```
Snowfall shows your own wallpaper image with gently falling snow on top. The snow stays on the desktop, behind your icons and widgets, and never covers your windows.

It is built to be light on laptops with integrated graphics:
• The whole wallpaper (image and snow) is drawn by the GPU, and the snow only costs GPU time where there are flakes.
• The frame rate is capped at 30 fps by default (60 fps or "match display" are available too).
• The animation stops completely while a maximized or fullscreen window covers the screen. On an Intel UHD 620, Plasma then uses as little CPU as with a plain image wallpaper.

What you can change:
• Image: your own picture, positioned scaled and cropped, scaled, keep proportions, centered or tiled, with a background color.
• Amount and look: density, flake size and size variation, opacity and flake color.
• Movement: fall speed, wind in either direction, gusts and sideways sway.
• Depth: far flakes are smaller, slower and dimmer than near ones (on/off and strength).
• Rotation: flakes spin slowly (on/off).
• Shapes: three snowflake shapes, each of which can be turned on or off.
• Performance: frame rate, and pause while the desktop is covered.

How to use: right-click the desktop → Desktop and Wallpaper… → Wallpaper type: Snowfall.

Requirements: KDE Plasma 6.0 or newer.

Source code, bug reports and how it works: https://github.com/PeterKelemen2/plasma-snow
```

### Changelog (for the release's "Changelog" entry)

For **0.3.0**:
```
• More natural motion: flakes drift and curve with the air around them, swing like falling leaves, and tumble as they turn. Fall speeds vary more between flakes.
• Even lighter on the GPU: a frame takes 0.72 ms instead of 1.78 ms in 0.2.0 on an Intel UHD 620, including the new motion.
• On a 4K screen, density is capped at about 920 flakes per megapixel.
```

For **0.2.0**:
```
• Much lighter on the GPU: the snow now takes about a third of the GPU time per frame (1.78 ms instead of 5.12 ms on an Intel UHD 620), with the same look.
• No frames are drawn while density is 0.
• New 20 fps option for the lowest power use (30 fps stays the default).
```

For **0.1.1**:
```
• Fixed: SVG wallpaper images were stretched in "Scaled and cropped" and "Scaled, keep proportions". Images now always keep their aspect ratio.
```

For **0.1.0** (if you add history):
```
First release: wallpaper image with positioning and background color; GPU snow with 4 depth layers, 3 flake shapes, density, size, speed, wind with gusts, sway, rotation, opacity and color; 30/60 fps cap; pauses while a maximized or fullscreen window covers the screen.
```

---

## 4. After publishing

- [ ] Open Plasma → Desktop and Wallpaper… → **Get New Plugins…**, search "Snowfall", and install it from the store on a test account or VM. This checks that the category and file are right.
- [ ] Add the store link to the README's Install section.
- [ ] For each later release: upload the new archive to the **same** product and set the new version. Plasma shows an update in Get New… when the store version is higher.
