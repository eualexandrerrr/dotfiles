import QtQuick
import QtQuick.Layouts
import plasma.applet.org.kde.plasma.devicenotifier
import "../common"

Page {
    id: root

    property var applet
    property string open

    title: "Aparelhos"
    settings: "kcm_device_automounter"
    pinned: applet?.pinned ?? false

    DeviceFilterControl {
        id: devices
        filterType: DeviceFilterControl.All
    }
    Repeater {
        id: list
        model: devices
        ColumnLayout {
            id: item
            required property int index
            required property var model
            readonly property var actions: model.deviceActions
            readonly property bool expanded: root.open === model.deviceUdi

            Layout.fillWidth: true
            spacing: 3

            Entry {
                symbol: String(item.model.deviceIcon ?? "drive-harddisk").replace(/-symbolic$/, "")
                title: item.model.deviceDescription ?? ""
                detail: item.model.deviceIsBusy ? "Aguarde…" : item.model.deviceMessage ? item.model.deviceMessage : item.model.deviceFreeSpace > 0 ? item.model.deviceFreeSpaceText + " livres de " + item.model.deviceSizeText : item.model.deviceMounted ? "" : "Fechado"
                first: item.index === 0
                last: item.index === list.count - 1 && !item.expanded
                onClicked: root.open = item.expanded ? "" : item.model.deviceUdi
                Pill {
                    visible: (item.actions?.defaultActionText ?? "").length > 0
                    enabled: !item.model.deviceIsBusy
                    text: item.model.deviceMounted && item.model.deviceIsRemovable ? "Ejetar" : "Abrir"
                    onClicked: item.actions.actionTriggered(item.actions.defaultActionName)
                }
            }
            Repeater {
                id: options
                model: item.expanded ? item.actions : null
                Entry {
                    required property int index
                    required property var model
                    first: false
                    last: item.index === list.count - 1 && index === options.count - 1
                    implicitHeight: 44
                    symbol: String(model.Icon ?? "").replace(/-symbolic$/, "")
                    title: model.Text ?? ""
                    onClicked: {
                        item.actions.actionTriggered(model.Name);
                        root.closing();
                    }
                }
            }
        }
    }
    Empty {
        visible: list.count === 0
        symbol: "device-notifier"
        text: "Nenhum aparelho conectado"
    }
}
