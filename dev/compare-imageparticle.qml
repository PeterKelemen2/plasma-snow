// SPDX-License-Identifier: GPL-2.0-or-later
// Reference scene for Phase 0 measurements: the same approach as the existing
// org.kde.snow wallpaper (Image + ParticleSystem/ImageParticle, vsync-driven).
//   qml6 dev/compare-imageparticle.qml -- image=/path.png particles=300
import QtQuick
import QtQuick.Window
import QtQuick.Particles

Window {
    id: win
    width: 1280; height: 720; visible: true
    title: "imageparticle reference"
    readonly property var args: {
        const out = {};
        for (const a of Qt.application.arguments) {
            const m = /^(\w+)=(.*)$/.exec(a);
            if (m) out[m[1]] = m[2];
        }
        return out;
    }
    Image {
        id: root
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        source: win.args.image ? "file://" + win.args.image : ""
        readonly property int velocity: 100
        readonly property int numParticles: parseInt(win.args.particles || "300")
        readonly property int particleSize: 18
        readonly property real particleLifeSpan: 1.5 * height / velocity
        ParticleSystem { id: particles }
        ImageParticle {
            rotationVelocityVariation: 80
            system: particles
            source: Qt.resolvedUrl("../package/contents/images/flake1.svg")
        }
        Emitter {
            system: particles
            emitRate: root.numParticles / root.particleLifeSpan
            maximumEmitted: root.numParticles
            lifeSpan: 1000 * root.particleLifeSpan
            velocity: PointDirection { y: root.velocity; yVariation: root.velocity / 2; xVariation: root.velocity / 3 }
            size: root.particleSize
            sizeVariation: root.particleSize / 3
            width: parent.width; height: 10; y: -20
        }
    }
}
