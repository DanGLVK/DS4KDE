// SPDX-FileCopyrightText: 2026 dan2
// SPDX-License-Identifier: GPL-2.0-or-later

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as QQD
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
// Load the plugin bundled under contents/plugin.
import "../plugin"

Rectangle {
    id: card

    required property string deviceId
    required property string deviceName
    required property string mac
    required property string transport
    required property int batteryPercent
    required property string batteryStatus
    required property bool charging
    required property bool batteryKnown
    required property bool lightbarSupported
    required property color lightbarColor
    required property int lightbarBrightness
    required property bool lightbarEnabled
    required property bool minimalOff
    required property string lastError

    // Available height reported by the applet viewport. A non-positive value
    // means the view is not laid out yet, so stay in full mode for measuring.
    property real availableHeight: -1
    readonly property bool measuring: availableHeight <= 0

    // Preview of what the lightbar will emit: the chosen color scaled by
    // brightness, or black when disabled.
    readonly property real effectiveFactor: lightbarEnabled ? lightbarBrightness / 255.0 : 0.0
    readonly property color effectiveColor: Qt.rgba(
        lightbarColor.r * effectiveFactor,
        lightbarColor.g * effectiveFactor,
        lightbarColor.b * effectiveFactor,
        1.0)
    readonly property color batteryColor: batteryPercent > 50 ? Kirigami.Theme.positiveTextColor
                                            : batteryPercent > 20 ? Kirigami.Theme.neutralTextColor
                                            : Kirigami.Theme.negativeTextColor
    readonly property color overlay: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                             Kirigami.Theme.textColor.b, 0.045)
    readonly property color hairline: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                              Kirigami.Theme.textColor.b, 0.12)
    readonly property int brightnessPercent: Math.round(lightbarBrightness / 255 * 100)
    readonly property real padding: Kirigami.Units.largeSpacing
    readonly property real contentSpacing: Kirigami.Units.smallSpacing
    readonly property real sectionPadding: Kirigami.Units.largeSpacing * 0.75

    readonly property var presets: [
        { name: "White", color: "#ffffff" },
        { name: "Red", color: "#ff2a2a" },
        { name: "Orange", color: "#ff8c1a" },
        { name: "Yellow", color: "#ffe600" },
        { name: "Green", color: "#22e04a" },
        { name: "Cyan", color: "#00e5ff" },
        { name: "Blue", color: "#1a6bff" },
        { name: "Purple", color: "#9b30ff" },
        { name: "Pink", color: "#ff4fd8" }
    ]

    // The three modes are derived from measured control sizes, not fixed
    // breakpoints: full includes the clone option, medium keeps the lightbar
    // panel, and tiny keeps the status header plus a direct lightbar switch.
    readonly property real lightbarPanelCoreHeight: lightbarCore.implicitHeight + sectionPadding * 2
    readonly property real baseContentHeight: headerRow.implicitHeight
        + (batteryBar.visible ? contentSpacing + batteryBar.Layout.preferredHeight : 0)
        + (errorRow.visible ? contentSpacing + errorRow.implicitHeight : 0)
    readonly property real mediumContentHeight: baseContentHeight
        + (!batteryKnown ? contentSpacing + batteryUnavailableText.implicitHeight : 0)
        + contentSpacing + divider.Layout.preferredHeight
        + contentSpacing + lightbarPanelCoreHeight
    readonly property real fullContentHeight: mediumContentHeight
        + contentSpacing + cloneRow.implicitHeight
    readonly property real contentHeightBudget: availableHeight - padding * 2
    readonly property bool showFull: measuring || contentHeightBudget >= fullContentHeight
    readonly property bool showLightbar: measuring || showFull
        || contentHeightBudget >= mediumContentHeight

    // When the lightbar panel collapses, expose its on/off switch directly in
    // the status header. The name and transport text elide to make room.
    readonly property bool showTinySwitch: !showLightbar && lightbarSupported

    color: overlay
    radius: Kirigami.Units.smallSpacing
    border.width: 1
    border.color: hairline

    implicitHeight: content.implicitHeight + padding * 2

    QQD.ColorDialog {
        id: colorDialog
        title: i18n("Lightbar color")
        selectedColor: card.lightbarColor
        onAccepted: Ds4Manager.setLightbarColor(card.deviceId, selectedColor)
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: card.padding
        spacing: 0

        RowLayout {
            id: headerRow
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Rectangle {
                id: deviceIcon
                implicitWidth: Kirigami.Units.gridUnit * 2.1
                implicitHeight: implicitWidth
                radius: width / 2
                color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g,
                               Kirigami.Theme.highlightColor.b, 0.16)

                Kirigami.Icon {
                    anchors.centerIn: parent
                    source: "input-gaming"
                    implicitWidth: Kirigami.Units.gridUnit * 1.25
                    implicitHeight: Kirigami.Units.gridUnit * 1.25
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 1

                Text {
                    id: nameText
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: card.deviceName
                    color: Kirigami.Theme.textColor
                    font.bold: true
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.05
                    elide: Text.ElideRight
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: Kirigami.Units.smallSpacing * 0.6

                    Rectangle {
                        implicitWidth: 7
                        implicitHeight: 7
                        radius: 3.5
                        color: card.transport === "bluetooth" ? "#3daee9"
                             : card.transport === "usb" ? Kirigami.Theme.positiveTextColor
                             : Kirigami.Theme.disabledTextColor
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: (card.transport === "bluetooth" ? i18n("Bluetooth")
                             : card.transport === "usb" ? i18n("USB")
                             : i18n("Unknown"))
                              + (card.mac.length > 0 ? " · " + card.mac : "")
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                        elide: Text.ElideRight
                    }
                }
            }

            ColumnLayout {
                id: batteryColumn
                spacing: 1

                Text {
                    Layout.alignment: Qt.AlignRight
                    text: card.batteryKnown ? card.batteryPercent + "%" : i18n("Unknown")
                    color: card.batteryKnown ? card.batteryColor : Kirigami.Theme.disabledTextColor
                    font.bold: true
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.45
                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 3
                    visible: card.batteryKnown

                    Canvas {
                        visible: card.charging
                        implicitWidth: 9
                        implicitHeight: 12
                        onVisibleChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const w = width;
                            const h = height;
                            ctx.fillStyle = Kirigami.Theme.positiveTextColor;
                            ctx.beginPath();
                            ctx.moveTo(w * 0.62, h * 0.04);
                            ctx.lineTo(w * 0.18, h * 0.58);
                            ctx.lineTo(w * 0.46, h * 0.58);
                            ctx.lineTo(w * 0.36, h * 0.96);
                            ctx.lineTo(w * 0.84, h * 0.42);
                            ctx.lineTo(w * 0.54, h * 0.42);
                            ctx.closePath();
                            ctx.fill();
                        }
                    }

                    Text {
                        text: card.charging ? i18n("Charging")
                            : card.batteryStatus === "Full" ? i18n("Full")
                            : card.batteryStatus === "Discharging" ? i18n("Discharging")
                            : i18n("Unknown")
                        color: card.charging ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.82
                    }
                }
            }

            // Compact mode fallback: direct lightbar on/off control.
            PlasmaComponents3.Switch {
                id: tinySwitch
                visible: card.showTinySwitch
                Layout.alignment: Qt.AlignVCenter
                checked: card.lightbarEnabled
                onToggled: Ds4Manager.setLightbarEnabled(card.deviceId, checked)
            }
        }

        Rectangle {
            id: batteryBar
            Layout.fillWidth: true
            Layout.preferredHeight: 6
            Layout.topMargin: card.contentSpacing
            visible: card.batteryKnown
            radius: height / 2
            color: card.hairline

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * Math.max(0, Math.min(100, card.batteryPercent)) / 100
                radius: parent.radius
                color: card.batteryColor
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
        }

        Text {
            id: batteryUnavailableText
            Layout.fillWidth: true
            Layout.topMargin: card.contentSpacing
            visible: !card.batteryKnown && card.showLightbar
            text: i18n("Battery level unavailable")
            color: Kirigami.Theme.disabledTextColor
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
        }

        Rectangle {
            id: divider
            Layout.fillWidth: true
            Layout.topMargin: card.contentSpacing
            Layout.preferredHeight: 1
            visible: card.showLightbar
            color: card.hairline
        }

        // The panel always participates in the layout (so its width and wrapped
        // content height stay measurable) but collapses to zero height when the
        // available space only fits the status header.
        Rectangle {
            id: lightbarPanel
            Layout.fillWidth: true
            Layout.topMargin: card.showLightbar ? card.contentSpacing : 0
            Layout.preferredHeight: implicitHeight
            Layout.maximumHeight: implicitHeight
            Layout.minimumHeight: 0
            implicitHeight: card.showLightbar
                ? panelColumn.implicitHeight + card.sectionPadding * 2
                : 0
            opacity: card.showLightbar ? (card.lightbarSupported ? 1.0 : 0.55) : 0.0
            clip: true
            radius: Kirigami.Units.smallSpacing
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                           Kirigami.Theme.textColor.b, 0.035)
            border.width: card.showLightbar ? 1 : 0
            border.color: card.hairline

            ColumnLayout {
                id: panelColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: card.sectionPadding
                spacing: card.contentSpacing

                ColumnLayout {
                    id: lightbarCore
                    Layout.fillWidth: true
                    spacing: card.contentSpacing

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        // Ring = selected color; filled center = effective brightness.
                        Item {
                            // Keep both circles on the same integer pixel grid so
                            // their centers do not drift apart at fractional sizes.
                            implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.5 / 2) * 2
                            implicitHeight: implicitWidth

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: "transparent"
                                border.width: 2
                                border.color: card.lightbarEnabled
                                    ? Qt.rgba(card.lightbarColor.r, card.lightbarColor.g, card.lightbarColor.b, 0.45)
                                    : card.hairline
                                Behavior on border.color { ColorAnimation { duration: 150 } }
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.round(parent.width * 0.62 / 2) * 2
                                height: width
                                radius: width / 2
                                color: card.lightbarEnabled ? card.effectiveColor : "transparent"
                                border.width: 1
                                border.color: card.hairline
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                text: i18n("Lightbar")
                                color: Kirigami.Theme.textColor
                                font.bold: true
                            }

                            Text {
                                text: card.lightbarEnabled
                                    ? i18n("Brightness %1%", card.brightnessPercent)
                                    : i18n("Off")
                                color: Kirigami.Theme.disabledTextColor
                                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.82
                            }
                        }

                        PlasmaComponents3.Switch {
                            enabled: card.lightbarSupported
                            checked: card.lightbarEnabled
                            onToggled: Ds4Manager.setLightbarEnabled(card.deviceId, checked)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing * 0.75

                        // Preset swatches wrap to as many rows as the width requires;
                        // the panel height follows the wrapped Flow automatically.
                        Flow {
                            Layout.fillWidth: true
                            Layout.preferredHeight: implicitHeight
                            spacing: Kirigami.Units.smallSpacing * 0.75

                            Repeater {
                                model: card.presets

                                delegate: Item {
                                    id: swatch
                                    required property var modelData

                                    readonly property bool selected: Qt.colorEqual(card.lightbarColor, modelData.color)
                                    readonly property bool hovered: hoverArea.containsMouse

                                    implicitWidth: Kirigami.Units.gridUnit * 1.1
                                    implicitHeight: implicitWidth
                                    scale: hovered && card.lightbarSupported ? 1.15 : 1.0
                                    Behavior on scale {
                                        NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: width / 2
                                        color: swatch.modelData.color
                                        opacity: card.lightbarEnabled ? 1.0 : 0.4
                                        border.width: swatch.selected ? 2 : 1
                                        border.color: swatch.selected ? Kirigami.Theme.highlightColor
                                                                      : Qt.rgba(0, 0, 0, 0.28)
                                    }

                                    MouseArea {
                                        id: hoverArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: card.lightbarSupported
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Ds4Manager.setLightbarColor(card.deviceId, swatch.modelData.color)
                                    }
                                }
                            }
                        }

                        PlasmaComponents3.ToolButton {
                            id: customButton
                            icon.name: "color-picker"
                            text: i18n("Custom")
                            display: PlasmaComponents3.ToolButton.IconOnly
                            enabled: card.lightbarSupported
                            onClicked: colorDialog.open()
                            QQC2.ToolTip.visible: customButton.hovered
                            QQC2.ToolTip.text: i18n("Custom")
                            QQC2.ToolTip.delay: 400
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing * 0.75

                        Kirigami.Icon {
                            source: "brightness-low"
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: Kirigami.Units.iconSizes.small
                            opacity: card.lightbarEnabled ? 1.0 : 0.4
                        }

                        PlasmaComponents3.Slider {
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            stepSize: 1
                            enabled: card.lightbarSupported && card.lightbarEnabled
                            value: card.brightnessPercent
                            onMoved: Ds4Manager.setLightbarBrightness(card.deviceId, Math.round(value * 255 / 100))
                        }

                        Kirigami.Icon {
                            source: "brightness-high"
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: Kirigami.Units.iconSizes.small
                            opacity: card.lightbarEnabled ? 1.0 : 0.4
                        }

                        Text {
                            Layout.minimumWidth: Kirigami.Units.gridUnit * 2.2
                            Layout.alignment: Qt.AlignRight
                            text: card.brightnessPercent + "%"
                            color: Kirigami.Theme.disabledTextColor
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }

                RowLayout {
                    id: cloneRow
                    Layout.fillWidth: true
                    visible: card.showFull
                    spacing: Kirigami.Units.smallSpacing

                    PlasmaComponents3.CheckBox {
                        id: cloneCheck
                        Layout.alignment: Qt.AlignVCenter
                        enabled: card.lightbarSupported
                        checked: card.minimalOff
                        onToggled: Ds4Manager.setMinimalOff(card.deviceId, checked)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: i18n("Clone: stay dim instead of off")
                        color: card.lightbarSupported ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                        wrapMode: Text.WordWrap
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85

                        MouseArea {
                            anchors.fill: parent
                            enabled: card.lightbarSupported
                            cursorShape: Qt.PointingHandCursor
                            onClicked: cloneCheck.toggle()
                        }
                    }
                }
            }
        }

        RowLayout {
            id: errorRow
            Layout.fillWidth: true
            Layout.topMargin: card.contentSpacing
            visible: card.lastError.length > 0
            spacing: Kirigami.Units.smallSpacing * 0.75

            Kirigami.Icon {
                source: "dialog-warning"
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
                Layout.alignment: Qt.AlignTop
            }

            Text {
                Layout.fillWidth: true
                text: card.lastError
                color: Kirigami.Theme.negativeTextColor
                wrapMode: Text.WordWrap
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
            }
        }
    }
}
