// SPDX-FileCopyrightText: 2026 dan2
// SPDX-License-Identifier: GPL-2.0-or-later

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
// Load the plugin bundled under contents/plugin.
import "../plugin"

PlasmaExtras.Representation {
    id: root

    collapseMarginsHint: true

    Layout.minimumWidth: Kirigami.Units.gridUnit * 22
    Layout.preferredWidth: Kirigami.Units.gridUnit * 24
    Layout.minimumHeight: Kirigami.Units.gridUnit * 8
    Layout.preferredHeight: Math.min(Kirigami.Units.gridUnit * 34,
                                     deviceList.contentHeight + Kirigami.Units.gridUnit * 4)

    // One card per controller; the placeholder appears when the list is empty.
    PlasmaComponents3.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

        contentItem: ListView {
            id: deviceList
            clip: true
            spacing: Kirigami.Units.largeSpacing
            topMargin: Kirigami.Units.largeSpacing
            bottomMargin: Kirigami.Units.largeSpacing
            leftMargin: Kirigami.Units.largeSpacing
            rightMargin: Kirigami.Units.largeSpacing

            model: Ds4Manager

            delegate: DeviceCard {
                width: ListView.view.width - ListView.view.leftMargin - ListView.view.rightMargin
            }

            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 4
                visible: deviceList.count === 0
                iconName: "input-gaming"
                text: i18n("No DualShock 4 connected")
                explanation: i18n("Connect a DualShock 4 over Bluetooth or USB.")
            }
        }
    }
}
