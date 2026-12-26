import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

T.AbstractButton {
    id: root

    property string symbol
    property string detail
    property bool on: false
    property bool compact: false
    property bool page: false
    signal opened()

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: compact ? 72 : 68
    Accessible.name: text
    Accessible.description: detail

    background: Rectangle {
        radius: root.on ? 24 : root.pressed ? 16 : 14
        color: root.on ? (root.hovered ? "#c1bfff" : "#b0aeff") : root.hovered ? "#303030" : "#242424"
        border.width: root.visualFocus ? 2 : 0
        border.color: "#dddcff"
        Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 140 } }
    }

    contentItem: Item {
        Column {
            visible: root.compact
            anchors.centerIn: parent
            spacing: 6
            Sym {
                anchors.horizontalCenter: parent.horizontalCenter
                name: root.symbol
                size: 22
                color: root.on ? "#17153d" : "#f3f3f3"
            }
            Txt {
                width: root.width - 8
                horizontalAlignment: Text.AlignHCenter
                text: root.text
                size: 12
                color: root.on ? "#17153d" : "#dcdcdc"
            }
        }
        RowLayout {
            visible: !root.compact
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 4
            spacing: 10
            Sym {
                name: root.symbol
                size: 22
                color: root.on ? "#17153d" : "#f3f3f3"
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Txt {
                    Layout.fillWidth: true
                    text: root.text
                    size: 14
                    font.weight: Font.DemiBold
                    color: root.on ? "#17153d" : "#f3f3f3"
                }
                Txt {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.detail
                    size: 12
                    color: root.on ? "#35335e" : "#b9b9b9"
                }
            }
            T.AbstractButton {
                id: more
                visible: root.page
                implicitWidth: 30
                implicitHeight: 40
                Accessible.name: root.text
                onClicked: root.opened()
                background: Rectangle {
                    radius: 15
                    color: more.hovered ? (root.on ? "#9d9bf0" : "#3d3d3d") : "transparent"
                }
                contentItem: Item {
                    Sym {
                        anchors.centerIn: parent
                        name: "go-next"
                        size: 18
                        color: root.on ? "#17153d" : "#b9b9b9"
                    }
                }
            }
        }
    }
}
