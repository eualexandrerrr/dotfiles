import QtQuick

Rectangle {
    id: root

    property int stage

    color: "black"

    Column {
        anchors.centerIn: parent
        spacing: 44
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            source: "file:///usr/share/pixmaps/archlinux-logo.svg"
            width: 92
            height: 92
            sourceSize: Qt.size(184, 184)
            fillMode: Image.PreserveAspectFit
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 180
            height: 6
            radius: 3
            color: "#303030"
            Rectangle {
                width: Math.max(height, parent.width * Math.min(1, root.stage / 6))
                height: parent.height
                radius: 3
                color: "#a3a3a3"
                Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
            }
        }
    }
}
