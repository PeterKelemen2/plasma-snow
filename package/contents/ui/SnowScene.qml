// SPDX-License-Identifier: GPL-2.0-or-later
//
// Background image + snowfall: one full-screen ShaderEffect for the background,
// then one ShaderEffect per depth layer that draws the flakes as quads (far to near).
// Has no Plasma imports, so it runs in dev/harness.qml as well as in main.qml.

import QtQuick

Item {
    id: root

    // ---- public API (mirrors the config keys) ----
    property url imageSource
    property int fillMode: Image.PreserveAspectCrop
    property color backgroundColor: "#0b1a2e"

    property real density: 150          // flakes per megapixel
    property real flakeSize: 18         // px, near layer
    property real sizeVariation: 40     // 0..100 %
    property real speed: 50             // 1..100
    property real wind: 10              // -100..100
    property real gust: 30              // 0..100
    property real sway: 30              // 0..100
    property bool depthEnabled: true
    property real depthSpread: 60       // 0..100
    property bool spin: true
    property real flakeOpacity: 90      // 10..100
    property color tint: "white"
    property int shapes: 7              // bit mask
    property int fpsCap: 30             // 20, 30, 60, 0 = vsync
    property bool running: true

    // ---- derived per-layer values ----
    readonly property int layers: 4

    function depthK(i) {
        if (!depthEnabled)
            return 1.0;
        const far = 1.0 - 0.7 * depthSpread / 100.0;
        return far + (1.0 - far) * i / (layers - 1);
    }
    readonly property real swayPx: sway / 100.0 * flakeSize
    readonly property var layerK: [depthK(0), depthK(1), depthK(2), depthK(3)]
    readonly property var layerFlake: layerK.map(k => flakeSize * k)
    readonly property var layerAlpha: [0, 1, 2, 3].map(i =>
        flakeOpacity / 100.0 * (depthEnabled ? 0.45 + 0.55 * i / (layers - 1) : 1.0))

    // Flakes fall at one of 11 speeds, 0.75 ... 1.25 (chosen in the shader). They are
    // multiples of 1/speedPeriod, so the fall offset can be wrapped to speedPeriod spans.
    readonly property real speedPeriod: 20
    readonly property real fallPxPerSec: 20 + speed * 2.8
    readonly property real windPxPerSec: wind * 2.0
    readonly property real gustPxPerSec: gust / 100.0 * 120.0
    // Air-flow displacement at near depth: some eddies even in calm air, more when gusty.
    readonly property real flowPx: 8 + gust * 0.5

    // Flakes wrap around a span larger than the item by a margin on each side, so
    // they leave the screen completely before they come back on the other side.
    readonly property real margin: Math.ceil(0.75 * flakeSize * (1.0 + sizeVariation / 200.0)
                                             + swayPx + flowPx + 2.0)
    readonly property real spanW: Math.max(1, width) + 2 * margin
    readonly property real spanH: Math.max(1, height) + 2 * margin
    // Flakes per layer: density is per megapixel of screen, shared by the layers.
    // GridMesh indexes its vertices with 16 bits, so one mesh holds at most 65536
    // vertices = 8192 flakes (8 vertices each) = 2048 per layer. Only a 4K screen at
    // a density above ≈ 920 reaches that; there the density is capped.
    readonly property int maxLayerCount: 2048
    readonly property int layerCount: Math.min(maxLayerCount,
                                               Math.round(density / 1e6 / layers * spanW * spanH))

    // Flake texture size (one atlas tile): power of two ≥ 2× the largest flake,
    // clamped to 32..256
    readonly property int flakeTexSize: {
        const want = 2 * flakeSize * (1.0 + sizeVariation / 200.0);
        let s = 32;
        while (s < want && s < 256) s *= 2;
        return s;
    }

    function v4(a) { return Qt.vector4d(a[0], a[1], a[2], a[3]); }

    // ---- textures (hidden; used only as shader inputs) ----
    // All flake shapes in one texture (4 tiles in a row, the last one empty), so the
    // shader samples one texture without branching on the shape.
    Image {
        id: flakeAtlas; visible: false
        source: Qt.resolvedUrl("../images/flakes.svg")
        sourceSize: Qt.size(4 * root.flakeTexSize, root.flakeTexSize)
        mipmap: true; smooth: true
    }
    Image {
        id: bg; visible: false
        source: root.imageSource
        asynchronous: true
        cache: false
        smooth: true
        // Load the image no bigger than needed. Tile/Pad keep the native size,
        // Stretch loads exactly the screen size.
        // Crop and Fit set only ONE dimension so the aspect ratio is kept (with both
        // set, SVGs are drawn distorted into that exact box). We start with the
        // width; if the result doesn't cover (Crop) or fit (Fit) the screen, we
        // reload once by height instead.
        property bool byHeight: false
        sourceSize: {
            const W = Math.ceil(root.width), H = Math.ceil(root.height);
            switch (root.fillMode) {
            case Image.Tile: case Image.Pad: return undefined;
            case Image.Stretch: return Qt.size(W, H);
            default: return byHeight ? Qt.size(0, H) : Qt.size(W, 0);
            }
        }
        onStatusChanged: {
            if (status !== Image.Ready || byHeight)
                return;
            const crop = root.fillMode === Image.PreserveAspectCrop;
            const fit = root.fillMode === Image.PreserveAspectFit;
            if ((crop && implicitHeight < root.height - 0.5) || (fit && implicitHeight > root.height + 0.5))
                byHeight = true;
        }
        function resetSizing() { byHeight = false; }
        Connections {
            target: root
            function onImageSourceChanged() { bg.resetSizing(); }
            function onFillModeChanged() { bg.resetSizing(); }
            function onWidthChanged() { bg.resetSizing(); }
            function onHeightChanged() { bg.resetSizing(); }
        }
    }

    // ---- the background ----
    ShaderEffect {
        id: bgFx
        anchors.fill: parent
        blending: false
        fragmentShader: Qt.resolvedUrl("../shaders/background.frag.qsb")

        property vector2d uResolution: Qt.vector2d(width, height)
        property vector4d uBgColor: Qt.vector4d(root.backgroundColor.r, root.backgroundColor.g,
                                                root.backgroundColor.b, 1)
        property real uHasImage: bg.status === Image.Ready ? 1 : 0
        property real uTile: root.fillMode === Image.Tile ? 1 : 0
        property vector4d uImgRect: {
            const W = width, H = height;
            const iw = Math.max(1, bg.implicitWidth), ih = Math.max(1, bg.implicitHeight);
            let s;
            switch (root.fillMode) {
            case Image.Stretch: return Qt.vector4d(0, 0, W, H);
            case Image.Tile: return Qt.vector4d(0, 0, iw, ih);
            case Image.Pad: return Qt.vector4d((W - iw) / 2, (H - ih) / 2, iw, ih);
            case Image.PreserveAspectFit: s = Math.min(W / iw, H / ih); break;
            default: s = Math.max(W / iw, H / ih); break;
            }
            return Qt.vector4d((W - iw * s) / 2, (H - ih * s) / 2, iw * s, ih * s);
        }
        property variant bgImage: bg
    }

    // ---- the snow: all layers in one draw, far to near ----
    ShaderEffect {
        id: fx
        anchors.fill: parent
        visible: root.layerCount > 0
        blending: true
        vertexShader: Qt.resolvedUrl("../shaders/flake.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../shaders/flake.frag.qsb")
        mesh: GridMesh { resolution: Qt.size(fx.uCols, 1) }

        property real uCount: Math.max(1, root.layerCount)
        property real uCols: 4 * root.layers * uCount - 1

        property vector4d uFlake: root.v4(root.layerFlake)
        property vector4d uSwayA: root.v4(root.layerK.map(k => root.swayPx * k))
        property vector4d uAlpha: root.v4(root.layerAlpha)
        property vector4d uWind     // set by advance()
        property vector4d uFall
        property vector4d uFlowAmp: root.v4(root.layerK.map(k => root.flowPx * k))
        property vector2d uFlowPh   // set by advance()
        property real uTime: 0

        property vector2d uSpan: Qt.vector2d(root.spanW, root.spanH)
        property real uMargin: root.margin
        property real uSizeVar: root.sizeVariation / 100.0
        property real uSpin: root.spin ? 1 : 0
        // count of enabled shapes, then their atlas tiles (the list padded with the last one)
        property vector4d uShapes: {
            const on = [0, 1, 2].filter(s => root.shapes & (1 << s));
            if (on.length === 0)
                on.push(0);
            return Qt.vector4d(on.length, on[0], on[Math.min(1, on.length - 1)], on[on.length - 1]);
        }
        property vector4d uTint: Qt.vector4d(root.tint.r * root.tint.a, root.tint.g * root.tint.a,
                                             root.tint.b * root.tint.a, root.tint.a)

        property variant flakeTex: flakeAtlas
    }

    // ---- clock ----
    // Accumulated distances are kept in JS doubles and wrapped per layer, so the
    // shader only ever sees small floats and slider changes never cause jumps.
    property real _fall: 0      // px travelled by a near-layer, speed-class-1.0 flake
    property real _wind: 0      // px of horizontal drift, near layer
    property real _time: 0      // s, for gust noise
    property real _last: 0

    function gustNoise(t) {
        return (Math.sin(0.31 * t) + 0.6 * Math.sin(0.73 * t + 1.3) + 0.4 * Math.sin(1.37 * t + 4.1)) / 2.0;
    }

    function wrap(v, p) { return ((v % p) + p) % p; }

    function tick() {
        const now = Date.now() / 1000.0;
        const dt = _last > 0 ? Math.min(now - _last, 0.1) : 0;
        _last = now;
        advance(dt);
    }

    // Offsets for the shader, in spans (1.0 = the wrap span of the layer's axis):
    // wind wrapped to [0, 1), fall wrapped to [0, speedPeriod).
    function windU(i) {
        return wrap(_wind * layerK[i] / spanW, 1.0);
    }
    function fallU(i) {
        return wrap(_fall * layerK[i], spanH * speedPeriod) / spanH;
    }

    // Air-flow phases (rad). The field moves along with the near layer's wind: its
    // waves have x wave numbers 0.0011 and 0.0029 rad/px in the shader. On top of
    // that it changes slowly in time.
    function flowPh(kx, w) {
        return wrap(-kx * _wind + w * _time, 2 * Math.PI);
    }

    // Move the snow forward by dt seconds and upload the uniforms.
    // The clock calls this through tick(); dev/harness.qml calls it directly
    // to record frame-exact animations.
    function advance(dt) {
        _time += dt;
        _fall += fallPxPerSec * dt;
        _wind += (windPxPerSec + gustPxPerSec * gustNoise(_time)) * dt;

        fx.uWind = Qt.vector4d(windU(0), windU(1), windU(2), windU(3));
        fx.uFall = Qt.vector4d(fallU(0), fallU(1), fallU(2), fallU(3));
        fx.uFlowPh = Qt.vector2d(flowPh(0.0011, 0.31), flowPh(0.0029, -0.23));
        fx.uTime = wrap(_time, 64.0);
    }

    // The clock runs only while there is snow to move: without snow nothing on
    // screen changes, so no frames are drawn at all.
    readonly property bool animating: running && density > 0
    onAnimatingChanged: _last = 0

    Timer {
        interval: root.fpsCap > 0 ? Math.round(1000 / root.fpsCap) : 1000
        repeat: true
        running: root.animating && root.fpsCap > 0
        onTriggered: root.tick()
    }
    FrameAnimation {
        running: root.animating && root.fpsCap <= 0
        onTriggered: root.tick()
    }

    Component.onCompleted: tick()
}
