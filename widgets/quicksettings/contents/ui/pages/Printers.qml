import QtQuick
import QtQuick.Layouts
import "../common"

Page {
    id: root

    property var applet

    title: "Impressoras"
    pinned: applet?.pinned ?? false

    Empty {
        symbol: "document-print"
        text: "Impressão não instalada"
        detail: "Para imprimir, instale o CUPS e adicione a impressora."
    }
    Pill {
        Layout.alignment: Qt.AlignHCenter
        Layout.bottomMargin: 16
        accent: true
        text: "Abrir impressoras"
        onClicked: root.applet.launch("systemsettings kcm_printer_manager")
    }
}
