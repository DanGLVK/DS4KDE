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
    // means the view is not laid out yet, so all rows stay visible for measuring.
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

    // Scale the theme font while tolerating pixel-sized system fonts.
    function scaledFont(factor, bold) {
        const base = Kirigami.Theme.defaultFont;
        const result = Qt.font({ family: base.family, bold: !!bold });
        if (base.pointSize > 0) {
            result.pointSize = base.pointSize * factor;
        } else if (base.pixelSize > 0) {
            result.pixelSize = Math.max(1, Math.round(base.pixelSize * factor));
        }
        return result;
    }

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

    // Narrow cards drop decorative icons and secondary status text first.
    readonly property bool compactWidth: width < Kirigami.Units.gridUnit * 17
    readonly property bool veryCompactWidth: width < Kirigami.Units.gridUnit * 14

    // Header height is computed without the collapsed lightbar toggle so
    // showing/hiding it cannot feed back into collapse decisions via row height.
    readonly property real headerBaseHeight: Math.max(
        deviceIcon.visible ? deviceIcon.implicitHeight : 0,
        headerTextColumn.implicitHeight,
        batteryColumn.implicitHeight)

    readonly property real baseContentHeight: headerBaseHeight
        + (batteryBar.visible ? contentSpacing + batteryBar.Layout.preferredHeight : 0)
        + (errorRow.visible ? contentSpacing + errorRow.implicitHeight : 0)
    readonly property real lightbarMinimalHeight: baseContentHeight
        + (!batteryKnown ? contentSpacing + batteryUnavailableText.implicitHeight : 0)
        + contentSpacing + 1
        + contentSpacing + lightbarHeaderRow.implicitHeight + sectionPadding * 2
    readonly property real lightbarSwatchesHeight: lightbarMinimalHeight
        + contentSpacing + swatchesFlow.implicitHeight
    readonly property real lightbarSliderHeight: lightbarSwatchesHeight
        + contentSpacing + sliderRow.implicitHeight
    readonly property real fullContentHeight: lightbarSliderHeight
        + contentSpacing + cloneRow.implicitHeight
    readonly property real naturalFullHeight: Math.round(fullContentHeight + padding * 2)

    // The lightbar panel collapses one row at a time, bottom row first, so a
    // height change removes only the least essential visible controls.
    readonly property real contentHeightBudget: availableHeight - padding * 2
    readonly property bool showLightbarPanel: measuring
        || contentHeightBudget >= lightbarMinimalHeight
    readonly property bool showSwatches: measuring
        || (showLightbarPanel && contentHeightBudget >= lightbarSwatchesHeight)
    readonly property bool showSlider: measuring
        || (showSwatches && contentHeightBudget >= lightbarSliderHeight)
    readonly property bool showClone: measuring
        || (showSlider && contentHeightBudget >= fullContentHeight)
    readonly property bool showTinySwitch: !showLightbarPanel && lightbarSupported

    color: overlay
    radius: Kirigami.Units.smallSpacing
    border.width: 1
    border.color: hairline

    implicitHeight: Math.round(content.implicitHeight + padding * 2)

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
                visible: !card.compactWidth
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
                id: headerTextColumn
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 1

                Text {
                    id: nameText
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: card.deviceName
                    color: Kirigami.Theme.textColor
                    font: card.scaledFont(1.05, true)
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
                              + (card.mac.length > 0 ? " · " + card.mac.toUpperCase() : "")
                        color: Kirigami.Theme.disabledTextColor
                        font: card.scaledFont(0.85, false)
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
                    font: card.scaledFont(1.45, true)
                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 3
                    visible: card.batteryKnown && !card.veryCompactWidth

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
                        font: card.scaledFont(0.82, false)
                    }
                }
            }

            // Direct lightbar on/off control when the panel is fully collapsed.
            // The ring preview keeps the state readable without a theme icon.
            PlasmaComponents3.ToolButton {
                id: tinyLightbarButton
                visible: card.showTinySwitch
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: Kirigami.Units.gridUnit * 1.9
                implicitHeight: implicitWidth
                checkable: true
                checked: card.lightbarEnabled
                flat: false
                Accessible.name: i18n("Lightbar")
                onToggled: Ds4Manager.setLightbarEnabled(card.deviceId, checked)

                QQC2.ToolTip.visible: tinyLightbarButton.hovered
                QQC2.ToolTip.text: card.lightbarEnabled
                    ? i18n("Turn lightbar off")
                    : i18n("Turn lightbar on")
                QQC2.ToolTip.delay: 400

                contentItem: Item {
                    Item {
                        anchors.centerIn: parent
                        width: Math.round(Kirigami.Units.gridUnit * 1.1 / 2) * 2
                        height: width

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "transparent"
                            border.width: 2
                            border.color: card.lightbarEnabled
                                ? Qt.rgba(card.lightbarColor.r, card.lightbarColor.g, card.lightbarColor.b, 0.55)
                                : Kirigami.Theme.disabledTextColor
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.58 / 2) * 2
                            height: width
                            radius: width / 2
                            color: card.lightbarEnabled ? card.effectiveColor : "transparent"
                            border.width: 1
                            border.color: card.hairline
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            visible: !card.lightbarEnabled
                            width: parent.width * 1.15
                            height: 1.5
                            radius: height / 2
                            rotation: -45
                            color: Kirigami.Theme.disabledTextColor
                        }
                    }
                }
            }
        }

        Rectangle {
            id: batteryBar
            Layout.fillWidth: true
            Layout.preferredHeight: 4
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
            Layout.minimumWidth: 0
            Layout.topMargin: card.contentSpacing
            visible: !card.batteryKnown && card.showLightbarPanel
            wrapMode: Text.WordWrap
            text: i18n("Battery level unavailable")
            color: Kirigami.Theme.disabledTextColor
            font: card.scaledFont(0.85, false)
        }

        Rectangle {
            id: divider
            Layout.fillWidth: true
            Layout.topMargin: card.contentSpacing
            Layout.preferredHeight: 1
            visible: card.showLightbarPanel
            color: card.hairline
        }

        // The panel wrapper always gets the real card width so nested rows can
        // measure their wrapped heights even while collapsed to zero height.
        Rectangle {
            id: lightbarPanel
            Layout.fillWidth: true
            Layout.topMargin: card.showLightbarPanel ? card.contentSpacing : 0
            Layout.preferredHeight: implicitHeight
            Layout.maximumHeight: implicitHeight
            Layout.minimumHeight: 0
            implicitHeight: card.showLightbarPanel
                ? panelColumn.implicitHeight + card.sectionPadding * 2
                : 0
            opacity: card.showLightbarPanel ? (card.lightbarSupported ? 1.0 : 0.55) : 0.0
            clip: true
            radius: Kirigami.Units.smallSpacing
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                           Kirigami.Theme.textColor.b, 0.035)

            ColumnLayout {
                id: panelColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: card.sectionPadding
                spacing: 0

                RowLayout {
                    id: lightbarHeaderRow
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    // Ring = selected color; filled center = effective brightness.
                    Item {
                        // Keep both circles on the same integer pixel grid so
                        // their centers do not drift apart at fractional sizes.
                        visible: !card.compactWidth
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
                        Layout.minimumWidth: 0
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: i18n("Lightbar")
                            color: Kirigami.Theme.textColor
                            font: card.scaledFont(1.0, true)
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: card.lightbarEnabled
                                ? i18n("Brightness %1%", card.brightnessPercent)
                                : i18n("Off")
                            color: Kirigami.Theme.disabledTextColor
                            font: card.scaledFont(0.82, false)
                            elide: Text.ElideRight
                        }
                    }

                    PlasmaComponents3.Switch {
                        enabled: card.lightbarSupported && card.showLightbarPanel
                        checked: card.lightbarEnabled
                        onToggled: Ds4Manager.setLightbarEnabled(card.deviceId, checked)
                    }
                }

                // Color presets + custom picker. Collapses after the header switch.
                Item {
                    Layout.fillWidth: true
                    Layout.topMargin: card.showSwatches ? card.contentSpacing : 0
                    Layout.preferredHeight: card.showSwatches ? swatchesFlow.implicitHeight : 0
                    opacity: card.showSwatches ? 1.0 : 0.0
                    clip: true

                    // Presets and the custom picker wrap together as swatch-sized
                    // circles so the picker never sits apart on a wrapped row.
                    Flow {
                        id: swatchesFlow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: implicitHeight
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
                                opacity: card.lightbarEnabled ? 1.0 : 0.45
                                scale: hovered && card.lightbarSupported && card.lightbarEnabled
                                    && card.showSwatches ? 1.15 : 1.0
                                Behavior on scale {
                                    NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
                                }

                                // Outer highlight ring, separated by a small gap
                                // from the selected color circle.
                                Rectangle {
                                    anchors.fill: parent
                                    visible: swatch.selected
                                    radius: width / 2
                                    color: "transparent"
                                    border.width: 2
                                    border.color: Kirigami.Theme.highlightColor
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: swatch.selected ? 3 : 0
                                    radius: width / 2
                                    color: swatch.modelData.color
                                    border.width: 1
                                    border.color: Qt.rgba(0, 0, 0, 0.28)
                                }

                                MouseArea {
                                    id: hoverArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: card.lightbarSupported && card.lightbarEnabled && card.showSwatches
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Ds4Manager.setLightbarColor(card.deviceId, swatch.modelData.color)
                                }
                            }
                        }

                        PlasmaComponents3.ToolButton {
                            id: customButton
                            implicitWidth: Kirigami.Units.gridUnit * 1.1
                            implicitHeight: implicitWidth
                            icon.name: "color-picker"
                            icon.width: Math.round(Kirigami.Units.gridUnit * 0.65)
                            icon.height: Math.round(Kirigami.Units.gridUnit * 0.65)
                            text: i18n("Custom")
                            display: PlasmaComponents3.ToolButton.IconOnly
                            padding: 0
                            enabled: card.lightbarSupported && card.lightbarEnabled && card.showSwatches
                            onClicked: colorDialog.open()
                            QQC2.ToolTip.visible: customButton.hovered
                            QQC2.ToolTip.text: i18n("Custom")
                            QQC2.ToolTip.delay: 400
                            background: Rectangle {
                                radius: width / 2
                                color: customButton.hovered && customButton.enabled
                                    ? Qt.rgba(Kirigami.Theme.highlightColor.r,
                                              Kirigami.Theme.highlightColor.g,
                                              Kirigami.Theme.highlightColor.b, 0.16)
                                    : "transparent"
                                border.width: 1
                                border.color: card.hairline
                            }
                        }
                    }
                }

                // Brightness slider. Collapses after the presets row.
                Item {
                    Layout.fillWidth: true
                    Layout.topMargin: card.showSlider ? card.contentSpacing : 0
                    Layout.preferredHeight: card.showSlider ? sliderRow.implicitHeight : 0
                    opacity: card.showSlider ? 1.0 : 0.0
                    clip: true

                    RowLayout {
                        id: sliderRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        spacing: Kirigami.Units.smallSpacing * 0.75

                        Kirigami.Icon {
                            visible: !card.compactWidth
                            source: "brightness-low"
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: Kirigami.Units.iconSizes.small
                            color: card.lightbarEnabled
                                ? Kirigami.Theme.textColor
                                : Kirigami.Theme.disabledTextColor
                        }

                        PlasmaComponents3.Slider {
                            Layout.fillWidth: true
                            Layout.minimumWidth: Kirigami.Units.gridUnit * 4
                            from: 0
                            to: 100
                            stepSize: 1
                            enabled: card.lightbarSupported && card.lightbarEnabled && card.showSlider
                            value: card.brightnessPercent
                            onMoved: Ds4Manager.setLightbarBrightness(card.deviceId, Math.round(value * 255 / 100))
                        }

                        Kirigami.Icon {
                            visible: !card.compactWidth
                            source: "brightness-high"
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: Kirigami.Units.iconSizes.small
                            color: card.lightbarEnabled
                                ? Kirigami.Theme.textColor
                                : Kirigami.Theme.disabledTextColor
                        }

                        Text {
                            Layout.minimumWidth: Kirigami.Units.gridUnit * 2.2
                            Layout.alignment: Qt.AlignRight
                            text: card.brightnessPercent + "%"
                            color: Kirigami.Theme.disabledTextColor
                            font: card.scaledFont(0.85, false)
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }

                // Clone workaround. Collapses last, when height cannot fit it.
                Item {
                    Layout.fillWidth: true
                    Layout.topMargin: card.showClone ? card.contentSpacing : 0
                    Layout.preferredHeight: card.showClone ? cloneRow.implicitHeight : 0
                    opacity: card.showClone ? 1.0 : 0.0
                    clip: true

                    RowLayout {
                        id: cloneRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        spacing: 0

                        PlasmaComponents3.CheckBox {
                            id: cloneCheck
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            enabled: card.lightbarSupported && card.showClone
                            checked: card.minimalOff
                            text: i18n("Clone: stay dim instead of off")
                            onToggled: Ds4Manager.setMinimalOff(card.deviceId, checked)

                            contentItem: Text {
                                leftPadding: cloneCheck.indicator.width + cloneCheck.spacing
                                text: cloneCheck.text
                                font: card.scaledFont(0.85, false)
                                color: cloneCheck.enabled
                                    ? Kirigami.Theme.textColor
                                    : Kirigami.Theme.disabledTextColor
                                wrapMode: Text.WordWrap
                                verticalAlignment: Text.AlignVCenter
                            }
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
                Layout.minimumWidth: 0
                text: card.lastError
                color: Kirigami.Theme.negativeTextColor
                wrapMode: Text.WordWrap
                font: card.scaledFont(0.85, false)
            }
        }
    }
}
