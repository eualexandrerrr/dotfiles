import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "common"

MouseArea {
    id: root

    property var plasmoidItem

    Layout.minimumWidth: row.implicitWidth + 30
    Layout.maximumWidth: Layout.minimumWidth
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    activeFocusOnTab: true
    Accessible.name: "Painel rápido"
    Accessible.role: Accessible.Button

    property bool wasOpen: false
    property int wheelSteps: 0

    onPressed: wasOpen = plasmoidItem.expanded
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) {
            plasmoidItem.sink.muted = !plasmoidItem.sink.muted;
            return;
        }
        if (mouse.x < bell.x + bell.width + row.x + row.spacing / 2 && plasmoidItem.unread > 0) {
            plasmoidItem.page = "Notifications";
        }
        plasmoidItem.expanded = !wasOpen;
    }
    onWheel: wheel => {
        if (!plasmoidItem.hasSink) {
            return;
        }
        wheelSteps += wheel.angleDelta.y;
        const steps = Math.trunc(wheelSteps / 120);
        if (steps !== 0) {
            wheelSteps -= steps * 120;
            plasmoidItem.setVolume(plasmoidItem.sink, Math.max(0, Math.min(100, plasmoidItem.volume + steps * plasmoidItem.config.volumeStep)));
            plasmoidItem.feedbackSound();
        }
    }
    Keys.onReturnPressed: plasmoidItem.expanded = !plasmoidItem.expanded
    Keys.onSpacePressed: plasmoidItem.expanded = !plasmoidItem.expanded

    Rectangle {
        anchors.centerIn: parent
        width: parent.width - 6
        height: Math.min(34, parent.height - 8)
        radius: height / 2
        color: root.plasmoidItem.expanded ? "#34324f" : root.containsMouse ? "#24ffffff" : "#12ffffff"
        border.width: root.activeFocus ? 2 : 0
        border.color: "#b0aeff"
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 11

        Item {
            id: bell
            width: count.visible ? count.width : 17
            height: 17
            Sym {
                visible: !count.visible
                name: root.plasmoidItem.dnd ? "notifications-disabled" : "notification-inactive"
                size: 17
            }
            Rectangle {
                id: count
                visible: root.plasmoidItem.unread > 0 && !root.plasmoidItem.dnd
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(18, label.implicitWidth + 9)
                height: 18
                radius: 9
                color: "#8f1420"
                Txt {
                    id: label
                    anchors.centerIn: parent
                    text: Math.min(99, root.plasmoidItem.unread)
                    size: 12
                    font.weight: Font.DemiBold
                    color: "#ffffff"
                }
            }
        }
        Sym {
            name: root.plasmoidItem.networkSymbol
            size: 17
        }
        Sym {
            name: root.plasmoidItem.volumeSymbol
            size: 17
        }
    }
}
