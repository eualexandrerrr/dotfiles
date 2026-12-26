import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kcmutils as KCMUtils
import org.kde.plasma.components as PC

Item {
    id: root

    property string title
    property bool back: true
    property string settings
    property bool pinned: false
    property alias actions: actions.data
    default property alias content: column.data
    signal goBack()
    signal pinToggled()
    signal closing()

    implicitHeight: 48 + 12 + column.implicitHeight

    Keys.onEscapePressed: event => {
        event.accepted = back;
        if (back) {
            goBack();
        }
    }

    RowLayout {
        id: header
        width: parent.width
        height: 48
        spacing: 6

        IconButton {
            visible: root.back
            symbol: "go-previous"
            text: "Voltar"
            onClicked: root.goBack()
        }
        Txt {
            Layout.fillWidth: true
            Layout.leftMargin: root.back ? 4 : 8
            text: root.title
            size: 20
            font.weight: Font.DemiBold
        }
        RowLayout {
            id: actions
            spacing: 6
        }
        IconButton {
            visible: root.settings.length > 0
            symbol: "configure"
            filled: false
            text: "Configurações"
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings(root.settings);
                root.closing();
            }
        }
        IconButton {
            symbol: "pin"
            accent: root.pinned
            filled: false
            text: root.pinned ? "Soltar" : "Manter aberto"
            onClicked: root.pinToggled()
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.topMargin: 60
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: T.ScrollBar {
            id: bar
            visible: size < 1
            implicitWidth: 6
            contentItem: Rectangle {
                radius: 3
                color: bar.pressed ? "#8c8c8c" : "#4a4a4a"
            }
        }

        ColumnLayout {
            id: column
            width: parent.width - (bar.visible ? 12 : 0)
            spacing: 3
        }
    }
}
