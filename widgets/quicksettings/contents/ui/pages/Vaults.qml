import QtQuick
import QtQuick.Layouts
import "../common"

Page {
    id: root

    property var applet
    property var vaults: []
    readonly property string service: "qdbus6 --literal org.kde.kded6 /modules/plasmavault org.kde.plasmavault."

    title: "Cofres"
    pinned: applet?.pinned ?? false

    function call(method, device) {
        applet.shell.run(service + method + (device ? " '" + device.replace(/'/g, "'\\''") + "'" : ""), refresh);
    }
    function refresh() {
        applet?.shell.run(service + "availableDevices; echo; cat /proc/mounts", out => {
            const found = [];
            const entry = /\(sssqsasb\) "([^"]*)", "([^"]*)", "([^"]*)"/g;
            let match;
            while ((match = entry.exec(out)) !== null) {
                found.push({ name: match[1], device: match[2], open: out.includes(" " + match[3].replace(/ /g, "\\040") + " fuse") });
            }
            vaults = found;
        });
    }

    onAppletChanged: refresh()
    Timer {
        interval: 3000
        running: root.visible
        repeat: true
        onTriggered: root.refresh()
    }

    Repeater {
        model: root.vaults
        Entry {
            required property int index
            required property var modelData
            symbol: modelData.open ? "object-unlocked" : "object-locked"
            title: modelData.name
            detail: modelData.open ? "Aberto" : "Fechado"
            chosen: modelData.open
            first: index === 0
            last: index === root.vaults.length - 1
            onClicked: root.call(modelData.open ? "openVaultInFileManager" : "openVault", modelData.device)
            Pill {
                text: modelData.open ? "Fechar" : "Abrir"
                onClicked: root.call(modelData.open ? "closeVault" : "openVault", modelData.device)
            }
        }
    }
    Empty {
        visible: root.vaults.length === 0
        symbol: "object-locked"
        text: "Nenhum cofre criado"
        detail: "Um cofre é uma pasta que só abre com senha."
    }
    Pill {
        Layout.alignment: root.vaults.length === 0 ? Qt.AlignHCenter : Qt.AlignRight
        Layout.topMargin: root.vaults.length === 0 ? 0 : 12
        accent: root.vaults.length === 0
        text: "Criar cofre"
        onClicked: {
            root.call("requestNewVault");
            root.closing();
        }
    }
}
