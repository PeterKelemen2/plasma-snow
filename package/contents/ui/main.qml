// SPDX-License-Identifier: GPL-2.0-or-later
//
// Wallpaper entry point: connects the Plasma configuration to SnowScene and
// pauses the animation while the desktop is covered.

import QtQuick
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root

    readonly property var cfg: root.configuration

    function toUrl(s) {
        if (!s)
            return "";
        s = s.toString();
        return s.startsWith("/") ? "file://" + s : s;
    }

    Loader {
        id: coverLoader
        active: root.cfg.PauseWhenCovered
        source: "CoverWatcher.qml"
    }
    Binding {
        target: coverLoader.item
        property: "screenGeometry"
        // The wallpaper's parent is the containment item, which knows its screen.
        value: root.parent ? root.parent.screenGeometry : Qt.rect(0, 0, 0, 0)
        when: coverLoader.item !== null && root.parent !== null
    }

    SnowScene {
        id: scene
        anchors.fill: parent

        running: !(coverLoader.item && coverLoader.item.covered)

        imageSource: root.toUrl(root.cfg.Image)
        fillMode: root.cfg.FillMode
        backgroundColor: root.cfg.BackgroundColor

        density: root.cfg.Density
        flakeSize: root.cfg.FlakeSize
        sizeVariation: root.cfg.SizeVariation
        speed: root.cfg.Speed
        wind: root.cfg.Wind
        gust: root.cfg.Gust
        sway: root.cfg.Sway
        depthEnabled: root.cfg.DepthEnabled
        depthSpread: root.cfg.DepthSpread
        spin: root.cfg.Rotation
        flakeOpacity: root.cfg.Opacity
        tint: root.cfg.Tint
        shapes: root.cfg.Shapes
        fpsCap: root.cfg.FpsCap
    }
}
