// SPDX-License-Identifier: GPL-2.0-or-later
//
// Runs SnowScene outside plasmashell.
//   qml6 dev/harness.qml -- [key=value ...]
// Keys: image=/path.jpg fill=0|1|2|3|6 (Image.FillMode) fps=30|60|0 density=150 size=18 wind=10 fullscreen=1 paused=1 seconds=N shot=/out.png
// While running: Space = pause/resume, F = cycle fps cap, Up/Down = density ±50.
// Prints frames rendered per second to stdout every 2 s (printing does not trigger redraws).

import QtQuick
import QtQuick.Window
import "../package/contents/ui"

Window {
    id: win
    width: 1280
    height: 720
    visible: true
    title: "plasma-snow harness"

    readonly property var args: {
        const out = {};
        for (const a of Qt.application.arguments) {
            const m = /^(\w+)=(.*)$/.exec(a);
            if (m) out[m[1]] = m[2];
        }
        return out;
    }

    visibility: args.fullscreen === "1" ? Window.FullScreen : Window.Windowed

    property int frames: 0
    property int totalFrames: 0
    property real startTime: Date.now()
    onFrameSwapped: { frames++; totalFrames++; }

    SnowScene {
        id: scene
        anchors.fill: parent
        focus: true
        imageSource: win.args.image ? "file://" + win.args.image : ""
        fpsCap: win.args.fps !== undefined ? parseInt(win.args.fps) : 30
        density: win.args.density !== undefined ? parseFloat(win.args.density) : 150
        flakeSize: win.args.size !== undefined ? parseFloat(win.args.size) : 18
        wind: win.args.wind !== undefined ? parseFloat(win.args.wind) : 10
        running: win.args.paused !== "1"
        fillMode: win.args.fill !== undefined ? parseInt(win.args.fill) : Image.PreserveAspectCrop

        Keys.onSpacePressed: running = !running
        Keys.onUpPressed: density += 50
        Keys.onDownPressed: density = Math.max(0, density - 50)
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_F)
                fpsCap = fpsCap === 30 ? 60 : (fpsCap === 60 ? 0 : 30);
            else {
                e.accepted = false;
                return;
            }
            console.log("fpsCap", fpsCap === 0 ? "vsync" : fpsCap);
        }
        onRunningChanged: console.log(running ? "resumed" : "paused")
        onDensityChanged: console.log("density", density)
    }

    Timer {
        interval: 2000; repeat: true; running: true
        onTriggered: {
            console.log("fps:", (win.frames / 2).toFixed(1));
            win.frames = 0;
        }
    }
    // shot=/path.png : save a screenshot of the scene after 3 s
    Timer {
        interval: 3000
        running: win.args.shot !== undefined
        onTriggered: scene.grabToImage(r => {
            r.saveToFile(win.args.shot);
            console.log("saved", win.args.shot);
        })
    }
    Timer {
        interval: (parseFloat(win.args.seconds) || 0) * 1000
        running: interval > 0
        onTriggered: {
            const s = (Date.now() - win.startTime) / 1000;
            console.log("RESULT avg_fps:", (win.totalFrames / s).toFixed(1));
            Qt.quit();
        }
    }
}
