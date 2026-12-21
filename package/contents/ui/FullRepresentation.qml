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

    // Keep keyboard focus inside the popup. Otherwise an unhandled arrow key
    // can be picked up by the panel/system tray, moving focus to a neighboring
    // item and repositioning the open popup (partly offscreen near a screen
    // edge). Controls that use arrow keys, such as the brightness slider,
    // keep handling them before they bubble up here.
    focus: true

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_Right:
        case Qt.Key_Up:
        case Qt.Key_Down:
            event.accepted = true
            break
        }
    }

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
            topMargin: root.listMargin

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

            // Scale the empty-state content to the viewport so the icon and
            // wrapped message never get clipped in a short popup.
            Item {
                id: emptyState
                anchors.fill: parent
                visible: deviceList.count === 0

                readonly property real sideMargin: Math.round(Kirigami.Units.gridUnit * 1.25)
                readonly property real contentSpacing: Kirigami.Units.smallSpacing * 1.5
                readonly property real textGap: Kirigami.Units.smallSpacing
                readonly property real availableWidth: Math.max(0, width - sideMargin * 2)
                readonly property real availableHeight: Math.max(0, height - root.listMargin * 2)
                readonly property real preferredIconSize: Math.round(Math.max(
                    Kirigami.Units.iconSizes.small,
                    Math.min(Kirigami.Units.iconSizes.huge,
                             availableHeight * 0.38,
                             availableWidth * 0.24)))
                readonly property bool showExplanation: availableHeight
                    >= heading.implicitHeight + textGap + explanationText.implicitHeight
                readonly property real textHeight: heading.implicitHeight
                    + (showExplanation ? textGap + explanationText.implicitHeight : 0)
                readonly property bool showIcon: availableHeight
                    >= textHeight + contentSpacing + preferredIconSize

                ColumnLayout {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    width: emptyState.availableWidth
                    spacing: emptyState.contentSpacing

                    Kirigami.Icon {
                        visible: emptyState.showIcon
                        source: "input-gaming"
                        opacity: 0.75
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: emptyState.preferredIconSize
                        Layout.preferredHeight: emptyState.preferredIconSize
                    }

                    Kirigami.Heading {
                        id: heading
                        Layout.fillWidth: true
                        text: i18n("No DualShock 4 connected")
                        type: Kirigami.Heading.Primary
                        opacity: 0.75
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                    }

                    PlasmaComponents3.Label {
                        id: explanationText
                        visible: emptyState.showExplanation
                        Layout.fillWidth: true
                        Layout.topMargin: emptyState.showExplanation
                            ? -emptyState.contentSpacing + emptyState.textGap : 0
                        text: i18n("Connect a DualShock 4 over Bluetooth or USB.")
                        opacity: 0.75
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
    }
}
