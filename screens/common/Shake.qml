import QtQuick

SequentialAnimation {
    id: root

    required property Item target

    NumberAnimation { target: root.target; property: "anchors.horizontalCenterOffset"; to: -14; duration: 60 }
    NumberAnimation { target: root.target; property: "anchors.horizontalCenterOffset"; to: 12; duration: 80 }
    NumberAnimation { target: root.target; property: "anchors.horizontalCenterOffset"; to: -7; duration: 80 }
    NumberAnimation { target: root.target; property: "anchors.horizontalCenterOffset"; to: 0; duration: 60 }
}
