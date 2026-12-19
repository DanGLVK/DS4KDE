pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.dan2.ds4control 1.0

Item {
    id: compact

    required property var plasmoidItem

    Layout.minimumWidth: Kirigami.Units.gridUnit * 2
    Layout.preferredWidth: compactRow.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.minimumHeight: Kirigami.Units.gridUnit * 2
    Layout.preferredHeight: Kirigami.Units.gridUnit * 2

    RowLayout {
        id: compactRow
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
                        radius: 3
                        color: "transparent"
                        border.width: 1
                        border.color: Kirigami.Theme.textColor

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 2
                            radius: 2
                            width: Math.max(0, (shell.width - 4)
                                   * Math.max(0, Math.min(100, dev.batteryKnown ? dev.batteryPercent : 0)) / 100)
                            color: !dev.batteryKnown ? Kirigami.Theme.disabledTextColor
                                 : dev.batteryPercent > 50 ? Kirigami.Theme.positiveTextColor
                                 : dev.batteryPercent > 20 ? Kirigami.Theme.neutralTextColor
                                 : Kirigami.Theme.negativeTextColor
                            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }

                        Rectangle {
                            anchors.left: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2
                            height: parent.height * 0.4
                            radius: 1
                            color: Kirigami.Theme.textColor
                        }
                    }
                }

                Text {
                    text: dev.batteryKnown ? dev.batteryPercent + "%" : "—"
                    color: Kirigami.Theme.textColor
                    font.bold: true
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.95
                }

                Canvas {
                    visible: dev.charging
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
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: compact.plasmoidItem.expanded = !compact.plasmoidItem.expanded
    }
}
