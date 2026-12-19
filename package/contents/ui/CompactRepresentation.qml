pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.dan2.ds4control 1.0

Item {
    id: compact

    required property var plasmoidItem

    Layout.minimumWidth: Kirigami.Units.gridUnit * 2
    Layout.preferredWidth: Kirigami.Units.gridUnit * 3
    Layout.minimumHeight: Kirigami.Units.gridUnit * 2
    Layout.preferredHeight: Kirigami.Units.gridUnit * 2

    RowLayout {
        anchors.centerIn: parent
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: "input-gaming"
            implicitWidth: Kirigami.Units.iconSizes.smallMedium
            implicitHeight: Kirigami.Units.iconSizes.smallMedium
            opacity: Ds4Manager.count > 0 ? 1.0 : 0.55
        }

        Repeater {
            model: Ds4Manager

            delegate: RowLayout {
                id: dev

                required property int index
                required property int batteryPercent
                required property bool batteryKnown
                required property bool charging

                visible: index === 0
                spacing: Kirigami.Units.smallSpacing

                Item {
                    implicitWidth: Kirigami.Units.iconSizes.medium * 1.35
                    implicitHeight: Kirigami.Units.iconSizes.smallMedium

                    Rectangle {
                        id: shell
                        anchors.fill: parent
                        anchors.rightMargin: 2
                        radius: 2
                        color: "transparent"
                        border.width: 1
                        border.color: Kirigami.Theme.textColor

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 2
                            radius: 1
                            width: Math.max(0, (shell.width - 4)
                                   * Math.max(0, Math.min(100, dev.batteryKnown ? dev.batteryPercent : 0)) / 100)
                            color: !dev.batteryKnown ? Kirigami.Theme.disabledTextColor
                                 : dev.batteryPercent > 50 ? Kirigami.Theme.positiveTextColor
                                 : dev.batteryPercent > 20 ? Kirigami.Theme.neutralTextColor
                                 : Kirigami.Theme.negativeTextColor
                        }

                        Rectangle {
                            anchors.left: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2
                            height: parent.height * 0.4
                            color: Kirigami.Theme.textColor
                        }
                    }
                }

                Text {
                    text: dev.batteryKnown ? dev.batteryPercent + "%" : "—"
                    color: Kirigami.Theme.textColor
                    font: Kirigami.Theme.defaultFont
                }

                Kirigami.Icon {
                    visible: dev.charging
                    source: "battery-charging"
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: Kirigami.Units.iconSizes.small
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: compact.plasmoidItem.expanded = !compact.plasmoidItem.expanded
    }
}
