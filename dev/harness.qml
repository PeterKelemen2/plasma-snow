// SPDX-License-Identifier: GPL-2.0-or-later
//
// Runs SnowScene outside plasmashell.
//   qml6 dev/harness.qml -- [key=value ...]
//
// Scene:   image=/path  fill=0|1|2|3|6 (Image.FillMode)  density= size= sizevar= speed=
//          wind= gust= sway= spread= opacity= depth=0|1 spin=0|1  shapes=1..7 (bit mask)
//          fps=30|60|20|0  paused=1
//          redraw=1   keep redrawing at the fps cap even with density=0 (the scene
//                     itself stops its clock when there is no snow)
// Window:  fullscreen=1  w=  h=  (w/h set the scene size; screenshots use it even if
//          the window is smaller)
// Output:  seconds=N         quit after N s and print the average frame rate
//          shot=/out.png     save a screenshot after 3 s
//          record=/dir frames=N rate=30
//                            save N frames, each exactly 1/rate s apart, then quit
//                            (dir/frame_0000.png …); the live clock is stopped
// Keys:    Space = pause/resume, F = cycle fps cap, Up/Down = density ±50.
// Prints frames rendered per second every 2 s (printing does not trigger redraws).

import QtQuick
import QtQuick.Window
import "../package/contents/ui"

Window {
    id: win
    width: 1280
    height: 720
    visible: true
    title: "plasma-snow harness"
    color: "black"

    readonly property var args: {
        const out = {};
        for (const a of Qt.application.arguments) {
            const m = /^(\w+)=(.*)$/.exec(a);
            if (m) out[m[1]] = m[2];
        }
        return out;
    }
    function num(key, fallback) {
        return args[key] !== undefined ? parseFloat(args[key]) : fallback;
    }

    visibility: args.fullscreen === "1" ? Window.FullScreen : Window.Windowed

    property int frames: 0
    property int totalFrames: 0
    property real startTime: Date.now()
    onFrameSwapped: { frames++; totalFrames++; }

    SnowScene {
        id: scene
        width: win.args.w ? parseInt(win.args.w) : win.width
        height: win.args.h ? parseInt(win.args.h) : win.height
        focus: true

        imageSource: win.args.image ? "file://" + win.args.image : ""
        fillMode: win.num("fill", Image.PreserveAspectCrop)
        density: win.num("density", 150)
        flakeSize: win.num("size", 18)
        sizeVariation: win.num("sizevar", 40)
        speed: win.num("speed", 50)
        wind: win.num("wind", 10)
        gust: win.num("gust", 30)
        sway: win.num("sway", 30)
        depthSpread: win.num("spread", 60)
        flakeOpacity: win.num("opacity", 90)
        depthEnabled: win.args.depth !== "0"
        spin: win.args.spin !== "0"
        shapes: win.num("shapes", 7)
        fpsCap: win.num("fps", 30)
        running: win.args.paused !== "1" && win.args.record === undefined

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

    // redraw=1 : redraw-cost control for measurements (density=0 draws no frames)
    Timer {
        interval: Math.round(1000 / Math.max(1, scene.fpsCap > 0 ? scene.fpsCap : 60))
        repeat: true
        running: win.args.redraw === "1" && scene.running && !scene.animating
        onTriggered: scene.advance(interval / 1000)
    }

    Timer {
        interval: 2000; repeat: true; running: win.args.record === undefined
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

    // record=/dir : frame-exact capture
    property int recFrame: 0
    function recordNext() {
        const total = parseInt(args.frames || "90");
        if (recFrame >= total) {
            console.log("recorded", total, "frames to", args.record);
            Qt.quit();
            return;
        }
        scene.advance(1.0 / num("rate", 30));
        scene.grabToImage(r => {
            r.saveToFile(args.record + "/frame_" + String(recFrame).padStart(4, "0") + ".png");
            recFrame++;
            recordNext();
        });
    }
    Timer {
        interval: 1500   // let images and SVGs load first
        running: win.args.record !== undefined
        onTriggered: {
            scene.advance(3.0);   // start mid-fall rather than at t = 0
            win.recordNext();
        }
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
