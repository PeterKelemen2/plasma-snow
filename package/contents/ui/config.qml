// SPDX-License-Identifier: GPL-2.0-or-later
//
// Settings page shown under Desktop and Wallpaper → Wallpaper type: Snowfall.
// Each cfg_<Key> property maps to an entry in config/main.xml.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Dialogs as QtDialogs
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls

Kirigami.FormLayout {
    id: root

    // Set by Plasma's wallpaper config dialog / KCM.
    property var configDialog
    property var wallpaperConfiguration
    property var parentLayout   // aligns our labels with the dialog's own form
    Component.onCompleted: {
        if (parentLayout)
            twinFormLayouts.push(parentLayout);
    }

    readonly property string domain: "plasma_wallpaper_io.github.peterkelemen2.plasmasnow"

    // ---- config bindings ----
    property string cfg_Image
    property int cfg_FillMode
    property alias cfg_BackgroundColor: bgColorButton.color

    property alias cfg_Density: density.value
    property alias cfg_FlakeSize: flakeSize.value
    property alias cfg_SizeVariation: sizeVariation.value
    property alias cfg_Speed: speed.value
    property alias cfg_Wind: wind.value
    property alias cfg_Gust: gust.value
    property alias cfg_Sway: sway.value
    property alias cfg_DepthEnabled: depthEnabled.checked
    property alias cfg_DepthSpread: depthSpread.value
    property alias cfg_Rotation: rotation.checked
    property alias cfg_Opacity: flakeOpacity.value
    property alias cfg_Tint: tintButton.color
    property int cfg_Shapes: 7

    property int cfg_FpsCap
    property alias cfg_PauseWhenCovered: pauseWhenCovered.checked

    // ---- reusable slider row: [slider][value] ----
    // The slider itself is continuous (stepSize 0, so Breeze draws no tick marks);
    // `value` is the integer, rounded to `step`, that is stored in the config.
    component SliderRow: RowLayout {
        id: row
        property alias from: slider.from
        property alias to: slider.to
        property int value
        property int step: 1
        property string suffix: ""
        property var format: v => v + suffix

        onValueChanged: if (Math.round(slider.value / step) * step !== value) slider.value = value

        Layout.fillWidth: true
        Layout.maximumWidth: Kirigami.Units.gridUnit * 20
        spacing: Kirigami.Units.smallSpacing

        QQC2.Slider {
            id: slider
            Layout.fillWidth: true
            Component.onCompleted: value = row.value
            onMoved: row.value = Math.round(value / row.step) * row.step
        }
        QQC2.Label {
            Layout.minimumWidth: Kirigami.Units.gridUnit * 3
            horizontalAlignment: Text.AlignRight
            text: row.format(row.value)
            font.features: ({ "tnum": 1 })
        }
    }

    // =====================================================================
    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18nd(root.domain, "Wallpaper")
    }

    RowLayout {
        Kirigami.FormData.label: i18nd(root.domain, "Image:")
        spacing: Kirigami.Units.smallSpacing

        Rectangle {
            implicitWidth: Kirigami.Units.gridUnit * 8
            implicitHeight: Kirigami.Units.gridUnit * 4.5
            color: bgColorButton.color
            border.color: Kirigami.Theme.disabledTextColor
            border.width: 1
            Image {
                anchors.fill: parent
                anchors.margins: 1
                source: root.cfg_Image
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            QQC2.Label {
                anchors.centerIn: parent
                visible: !root.cfg_Image
                text: i18nd(root.domain, "No image")
                color: "white"
                opacity: 0.7
            }
        }
        ColumnLayout {
            QQC2.Button {
                icon.name: "document-open"
                text: i18nd(root.domain, "Choose…")
                onClicked: fileDialog.open()
            }
            QQC2.Button {
                icon.name: "edit-clear"
                text: i18nd(root.domain, "Clear")
                enabled: root.cfg_Image !== ""
                onClicked: root.cfg_Image = ""
            }
        }
    }

    QtDialogs.FileDialog {
        id: fileDialog
        title: i18nd(root.domain, "Choose Wallpaper Image")
        fileMode: QtDialogs.FileDialog.OpenFile
        nameFilters: [i18nd(root.domain, "Images (*.png *.jpg *.jpeg *.webp *.bmp *.svg *.avif *.jxl)")]
        onAccepted: root.cfg_Image = selectedFile.toString()
    }

    QQC2.ComboBox {
        id: fillModeCombo
        Kirigami.FormData.label: i18nd(root.domain, "Positioning:")
        textRole: "text"
        valueRole: "value"
        model: [
            { text: i18nd(root.domain, "Scaled and cropped"), value: Image.PreserveAspectCrop },
            { text: i18nd(root.domain, "Scaled"), value: Image.Stretch },
            { text: i18nd(root.domain, "Scaled, keep proportions"), value: Image.PreserveAspectFit },
            { text: i18nd(root.domain, "Centered"), value: Image.Pad },
            { text: i18nd(root.domain, "Tiled"), value: Image.Tile }
        ]
        onActivated: root.cfg_FillMode = currentValue
        Component.onCompleted: currentIndex = indexOfValue(root.cfg_FillMode)
    }

    KQuickControls.ColorButton {
        id: bgColorButton
        Kirigami.FormData.label: i18nd(root.domain, "Background color:")
        dialogTitle: i18nd(root.domain, "Select Background Color")
    }

    // =====================================================================
    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18nd(root.domain, "Snow")
    }

    SliderRow {
        id: density
        Kirigami.FormData.label: i18nd(root.domain, "Density:")
        from: 0; to: 1000; step: 10
    }
    SliderRow {
        id: flakeSize
        Kirigami.FormData.label: i18nd(root.domain, "Flake size:")
        from: 4; to: 64
        suffix: " px"
    }
    SliderRow {
        id: sizeVariation
        Kirigami.FormData.label: i18nd(root.domain, "Size variation:")
        from: 0; to: 100
        suffix: " %"
    }
    SliderRow {
        id: speed
        Kirigami.FormData.label: i18nd(root.domain, "Fall speed:")
        from: 1; to: 100
    }
    SliderRow {
        id: wind
        Kirigami.FormData.label: i18nd(root.domain, "Wind:")
        from: -100; to: 100
        format: v => v === 0 ? i18nd(root.domain, "calm") : (v < 0 ? "← " + (-v) : v + " →")
    }
    SliderRow {
        id: gust
        Kirigami.FormData.label: i18nd(root.domain, "Gusts:")
        from: 0; to: 100
    }
    SliderRow {
        id: sway
        Kirigami.FormData.label: i18nd(root.domain, "Sway:")
        from: 0; to: 100
    }

    QQC2.CheckBox {
        id: depthEnabled
        Kirigami.FormData.label: i18nd(root.domain, "Depth:")
        text: i18nd(root.domain, "Far flakes are smaller, slower and dimmer")
    }
    SliderRow {
        id: depthSpread
        Kirigami.FormData.label: i18nd(root.domain, "Depth spread:")
        enabled: depthEnabled.checked
        from: 0; to: 100
    }
    QQC2.CheckBox {
        id: rotation
        Kirigami.FormData.label: i18nd(root.domain, "Rotation:")
        text: i18nd(root.domain, "Flakes spin slowly")
    }
    SliderRow {
        id: flakeOpacity
        Kirigami.FormData.label: i18nd(root.domain, "Opacity:")
        from: 10; to: 100
        suffix: " %"
    }
    KQuickControls.ColorButton {
        id: tintButton
        Kirigami.FormData.label: i18nd(root.domain, "Flake color:")
        dialogTitle: i18nd(root.domain, "Select Flake Color")
    }

    RowLayout {
        Kirigami.FormData.label: i18nd(root.domain, "Shapes:")
        spacing: Kirigami.Units.largeSpacing
        Repeater {
            model: 3
            delegate: QQC2.ToolButton {
                id: shapeButton
                required property int index
                readonly property int bit: 1 << index
                checkable: true
                checked: (root.cfg_Shapes & bit) !== 0
                // Never allow turning off the last remaining shape.
                enabled: !checked || (root.cfg_Shapes & ~bit) !== 0
                onToggled: root.cfg_Shapes = checked ? (root.cfg_Shapes | bit) : (root.cfg_Shapes & ~bit)
                QQC2.ToolTip.text: checked ? i18nd(root.domain, "Shape in use, click to turn it off")
                                           : i18nd(root.domain, "Click to use this shape")
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                contentItem: Rectangle {
                    implicitWidth: Kirigami.Units.iconSizes.medium + Kirigami.Units.smallSpacing * 2
                    implicitHeight: implicitWidth
                    radius: Kirigami.Units.cornerRadius
                    color: "#1d3557"
                    opacity: shapeButton.checked ? 1.0 : 0.35
                    Image {
                        anchors.centerIn: parent
                        width: Kirigami.Units.iconSizes.medium
                        height: width
                        sourceSize: Qt.size(width * 2, height * 2)
                        source: Qt.resolvedUrl("../images/flake" + (shapeButton.index + 1) + ".svg")
                    }
                }
            }
        }
    }

    // =====================================================================
    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18nd(root.domain, "Performance")
    }

    QQC2.ComboBox {
        id: fpsCombo
        Kirigami.FormData.label: i18nd(root.domain, "Frame rate:")
        textRole: "text"
        valueRole: "value"
        model: [
            { text: i18nd(root.domain, "20 fps (saves power, less smooth)"), value: 20 },
            { text: i18nd(root.domain, "30 fps (recommended)"), value: 30 },
            { text: i18nd(root.domain, "60 fps"), value: 60 },
            { text: i18nd(root.domain, "Match display (uses the most power)"), value: 0 }
        ]
        onActivated: root.cfg_FpsCap = currentValue
        Component.onCompleted: currentIndex = indexOfValue(root.cfg_FpsCap)
    }
    QQC2.CheckBox {
        id: pauseWhenCovered
        text: i18nd(root.domain, "Pause when a maximized or fullscreen window covers the desktop")
    }
}
