import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "common"

MouseArea {
    id: face

    property var control
    property bool expanded: false
    property bool animate: Kirigami.Units.longDuration > 1
    property int fps: 10
    property bool wasOpen: false
    signal toggle(bool open)

    Layout.minimumWidth: content.implicitWidth + 34
    Layout.maximumWidth: Layout.minimumWidth
    hoverEnabled: true
    activeFocusOnTab: true
    Accessible.name: "Casa"
    Accessible.description: control ? control.summary : ""
    Accessible.role: Accessible.Button
    onPressed: wasOpen = expanded
    onClicked: toggle(!wasOpen)
    Keys.onReturnPressed: toggle(!expanded)
    Keys.onSpacePressed: toggle(!expanded)

    Rectangle {
        anchors.centerIn: parent
        width: parent.width - 6
        height: Math.min(34, parent.height - 8)
        radius: height / 2
        color: face.expanded ? "#34324f" : face.containsMouse ? "#24ffffff" : "#12ffffff"
        border.width: face.activeFocus ? 2 : 0
        border.color: "#b0aeff"
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }
    Row {
        id: content
        anchors.centerIn: parent
        spacing: 7
        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            name: "home"
            size: 17
            fps: face.fps
            breathe: face.animate && face.visible && !!face.control && face.control.lit.length > 0 && !face.control.away
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            visible: text.length > 0
            text: face.control ? face.control.summary : ""
            size: 15
        }
    }
}
