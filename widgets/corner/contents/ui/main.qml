import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "common"

PlasmoidItem {
    id: root

    function toggle() {
        shell.run("qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut dotfiles-minimize-all");
    }

    preferredRepresentation: fullRepresentation
    toolTipMainText: "Mostrar área de trabalho"
    Plasmoid.icon: "user-desktop"
    Plasmoid.onActivated: toggle()

    Shell { id: shell }

    fullRepresentation: MouseArea {
        Layout.minimumWidth: 8
        Layout.preferredWidth: 8
        Layout.maximumWidth: 8
        hoverEnabled: true
        Accessible.name: "Mostrar área de trabalho"
        Accessible.role: Accessible.Button
        onClicked: root.toggle()

        Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: 24
            radius: 1.5
            color: "#f3f3f3"
            opacity: parent.containsMouse ? 0.7 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
    }
}
