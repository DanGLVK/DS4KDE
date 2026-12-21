// SPDX-FileCopyrightText: 2026 dan2
// SPDX-License-Identifier: GPL-2.0-or-later

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
// Load the plugin bundled under contents/plugin.
import "../plugin"

Item {
    id: compact

    required property var plasmoidItem

    readonly property real minSide: Math.min(compact.width, compact.height)

    implicitWidth: Kirigami.Units.iconSizes.medium
    implicitHeight: Kirigami.Units.iconSizes.medium
    Layout.minimumWidth: Kirigami.Units.iconSizes.small
    Layout.preferredWidth: implicitWidth
    Layout.minimumHeight: Kirigami.Units.iconSizes.small
    Layout.preferredHeight: implicitHeight

    Kirigami.Icon {
        anchors.fill: parent
        anchors.margins: Math.round(compact.minSide * 0.12)
        source: "input-gaming"
        opacity: Ds4Manager.count > 0 ? 1.0 : 0.55
    }

    // Battery bar for the first connected controller, drawn under the icon.
    Repeater {
        model: Ds4Manager

        delegate: Item {
            id: dev

            required property int index
            required property int batteryPercent
            required property bool batteryKnown
            required property bool charging

            visible: index === 0
            anchors.fill: parent

            Rectangle {
                id: track
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: Math.round(compact.minSide * 0.2)
                anchors.rightMargin: Math.round(compact.minSide * 0.2)
                anchors.bottomMargin: Math.round(compact.minSide * 0.06)
                height: Math.max(3, Math.round(compact.minSide * 0.14))
                radius: height / 2
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                               Kirigami.Theme.textColor.b, 0.3)

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * Math.max(0, Math.min(100, dev.batteryKnown ? dev.batteryPercent : 0)) / 100
                    radius: parent.radius
                    color: !dev.batteryKnown ? Kirigami.Theme.disabledTextColor
                         : dev.batteryPercent > 50 ? Kirigami.Theme.positiveTextColor
                         : dev.batteryPercent > 20 ? Kirigami.Theme.neutralTextColor
                         : Kirigami.Theme.negativeTextColor
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    // Subtle pulse while charging
                    SequentialAnimation on opacity {
                        running: dev.charging
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: compact.plasmoidItem.expanded = !compact.plasmoidItem.expanded
    }
}
