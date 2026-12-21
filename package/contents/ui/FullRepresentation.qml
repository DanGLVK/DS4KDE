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

    readonly property real listMargin: Kirigami.Units.largeSpacing
    readonly property real listSpacing: Kirigami.Units.largeSpacing
    property real singleCardNaturalHeight: 0

    Layout.minimumWidth: Kirigami.Units.gridUnit * 12
    Layout.preferredWidth: Kirigami.Units.gridUnit * 24
    Layout.minimumHeight: Kirigami.Units.gridUnit * 5
    Layout.preferredHeight: {
        if (deviceList.count === 0) {
            return Kirigami.Units.gridUnit * 9;
        }
        // ListView margins are separate from contentHeight; single-card
        // preferred height uses the natural uncollapsed height so resizing the
        // popup does not feed back through the active collapse stage.
        const rawHeight = (deviceList.count === 1 && root.singleCardNaturalHeight > 0)
            ? root.singleCardNaturalHeight + root.listMargin * 2
            : deviceList.contentHeight + root.listMargin * 2;
        return Math.min(Kirigami.Units.gridUnit * 34, Math.round(rawHeight));
    }

    // One card per controller; the placeholder appears when the list is empty.
    PlasmaComponents3.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

        contentItem: ListView {
            id: deviceList
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: root.listSpacing
            leftMargin: root.listMargin
            rightMargin: root.listMargin
            bottomMargin: root.listMargin
            topMargin: {
                // Center a lone card in the available viewport without using
                // root.height for the delegate's collapse decision. Rounding
                // down avoids creating a one-pixel vertical scroll range.
                if (deviceList.count === 1) {
                    const spare = deviceList.height - deviceList.contentHeight;
                    return Math.max(root.listMargin, Math.floor(spare / 2));
                }
                return root.listMargin;
            }

            model: Ds4Manager

            delegate: DeviceCard {
                id: cardDelegate
                required property int index

                width: Math.max(0, deviceList.width - deviceList.leftMargin - deviceList.rightMargin)
                availableHeight: root.height - root.listMargin * 2

                Binding {
                    target: root
                    property: "singleCardNaturalHeight"
                    value: cardDelegate.naturalFullHeight
                    when: cardDelegate.index === 0
                    restoreMode: Binding.RestoreNone
                }
            }

            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: Math.max(0, deviceList.width - Kirigami.Units.gridUnit * 4)
                visible: deviceList.count === 0
                iconName: "input-gaming"
                text: i18n("No DualShock 4 connected")
                explanation: root.height >= Kirigami.Units.gridUnit * 9
                    ? i18n("Connect a DualShock 4 over Bluetooth or USB.")
                    : ""
            }
        }
    }
}
