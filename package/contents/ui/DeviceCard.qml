pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Dialogs as QQD
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.dan2.ds4control 1.0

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
    required property string lastError

    readonly property real effectiveFactor: lightbarEnabled ? lightbarBrightness / 255.0 : 0.0
    readonly property color effectiveColor: Qt.rgba(
        lightbarColor.r * effectiveFactor,
        lightbarColor.g * effectiveFactor,
        lightbarColor.b * effectiveFactor,
        1.0)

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

    color: Kirigami.Theme.backgroundColor
    radius: Kirigami.Units.smallSpacing
    border.width: 1
    border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                          Kirigami.Theme.textColor.b, 0.18)
    implicitHeight: content.implicitHeight + Kirigami.Units.largeSpacing * 2

    QQD.ColorDialog {
        id: colorDialog
        title: i18n("Lightbar color")
        selectedColor: card.lightbarColor
        onAccepted: Ds4Manager.setLightbarColor(card.deviceId, selectedColor)
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: "input-gaming"
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: card.deviceName
                    color: Kirigami.Theme.textColor
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: (card.transport === "bluetooth" ? i18n("Bluetooth")
                         : card.transport === "usb" ? i18n("USB")
                         : i18n("Unknown"))
                          + (card.mac.length > 0 ? " · " + card.mac : "")
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                }
            }

            ColumnLayout {
                spacing: 0

                Text {
                    Layout.alignment: Qt.AlignRight
                    text: card.batteryKnown ? card.batteryPercent + "%" : i18n("Unknown")
                    color: Kirigami.Theme.textColor
                    font.bold: true
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.25
                }

                Text {
                    Layout.alignment: Qt.AlignRight
                    visible: card.batteryKnown
                    text: card.charging ? i18n("Charging") : card.batteryStatus
                    color: card.charging ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.smallSpacing * 1.2
            visible: card.batteryKnown
            radius: height / 2
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                           Kirigami.Theme.textColor.b, 0.15)

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * Math.max(0, Math.min(100, card.batteryPercent)) / 100
                radius: parent.radius
                color: card.batteryPercent > 50 ? Kirigami.Theme.positiveTextColor
                     : card.batteryPercent > 20 ? Kirigami.Theme.neutralTextColor
                     : Kirigami.Theme.negativeTextColor
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            Rectangle {
                implicitWidth: Kirigami.Units.gridUnit * 1.1
                implicitHeight: implicitWidth
                radius: width / 2
                color: card.lightbarEnabled ? card.effectiveColor : "transparent"
                border.width: 1
                border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                      Kirigami.Theme.textColor.b, 0.5)
            }

            Text {
                Layout.fillWidth: true
                text: i18n("Lightbar")
                color: Kirigami.Theme.textColor
                font.bold: true
            }

            PlasmaComponents3.Switch {
                enabled: card.lightbarSupported
                checked: card.lightbarEnabled
                onToggled: Ds4Manager.setLightbarEnabled(card.deviceId, checked)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: card.presets

                delegate: Rectangle {
                    id: swatch
                    required property var modelData

                    readonly property bool selected: Qt.colorEqual(card.lightbarColor, modelData.color)

                    implicitWidth: Kirigami.Units.gridUnit * 1.1
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: modelData.color
                    opacity: card.lightbarEnabled ? 1.0 : 0.45
                    border.width: selected ? 2 : 1
                    border.color: selected ? Kirigami.Theme.highlightColor
                                           : Qt.rgba(0, 0, 0, 0.3)

                    MouseArea {
                        anchors.fill: parent
                        enabled: card.lightbarSupported
                        onClicked: Ds4Manager.setLightbarColor(card.deviceId, swatch.modelData.color)
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            PlasmaComponents3.ToolButton {
                icon.name: "color-picker"
                text: i18n("Custom")
                display: PlasmaComponents3.ToolButton.TextBesideIcon
                enabled: card.lightbarSupported
                onClicked: colorDialog.open()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Text {
                text: i18n("Brightness")
                color: Kirigami.Theme.textColor
            }

            PlasmaComponents3.Slider {
                Layout.fillWidth: true
                from: 0
                to: 100
                stepSize: 1
                enabled: card.lightbarSupported && card.lightbarEnabled
                value: Math.round(card.lightbarBrightness / 255 * 100)
                onMoved: Ds4Manager.setLightbarBrightness(card.deviceId, Math.round(value * 255 / 100))
            }

            Text {
                Layout.minimumWidth: Kirigami.Units.gridUnit * 2.4
                Layout.alignment: Qt.AlignRight
                text: Math.round(card.lightbarBrightness / 255 * 100) + "%"
                color: Kirigami.Theme.disabledTextColor
                horizontalAlignment: Text.AlignRight
            }
        }

        Text {
            Layout.fillWidth: true
            visible: card.lastError.length > 0
            text: card.lastError
            color: Kirigami.Theme.negativeTextColor
            wrapMode: Text.WordWrap
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
        }
    }
}
