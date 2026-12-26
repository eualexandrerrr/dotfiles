import QtQuick
import QtQuick.Templates as T

T.ScrollBar {
    id: root

    visible: size < 1
    implicitWidth: 6
    contentItem: Rectangle {
        radius: 3
        color: root.pressed ? "#8c8c8c" : "#4a4a4a"
    }
}
