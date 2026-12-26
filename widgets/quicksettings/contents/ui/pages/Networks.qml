import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kitemmodels as KItemModels
import org.kde.networkmanager as NMQt
import org.kde.plasma.networkmanagement as PlasmaNM
import "../common"

Page {
    id: root

    property var applet
    property string search
    property string open

    title: "Redes"
    settings: "kcm_networkmanagement"
    pinned: applet?.pinned ?? false

    function speed(bytes) {
        const units = ["B/s", "KB/s", "MB/s", "GB/s"];
        let at = 0;
        let value = bytes / 2;
        while (value >= 1000 && at < 3) {
            value /= 1000;
            at++;
        }
        return (at === 0 ? Math.round(value) : value.toLocaleString(Qt.locale("pt_BR"), "f", 1)) + " " + units[at];
    }

    PlasmaNM.NetworkModel { id: networks }
    PlasmaNM.AppletProxyModel {
        id: proxy
        sourceModel: networks
    }
    PlasmaNM.EnabledConnections { id: enabledConnections }
    PlasmaNM.AvailableDevices { id: available }
    Component.onCompleted: if (available.wirelessDeviceAvailable) handler.requestScan()
    PlasmaNM.Handler { id: handler }

    actions: IconButton {
        visible: available.wirelessDeviceAvailable
        symbol: "network-wireless"
        accent: enabledConnections.wirelessEnabled
        text: "Wi-Fi"
        onClicked: handler.enableWireless(!enabledConnections.wirelessEnabled)
    }

    SearchField {
        Layout.fillWidth: true
        Layout.bottomMargin: 9
        onTextChanged: root.search = text
    }

    Repeater {
        id: list
        model: proxy

        ColumnLayout {
            id: item

            required property int index
            required property var model
            readonly property bool on: model.ConnectionState === PlasmaNM.Enums.Activated
            readonly property bool busy: model.ConnectionState === PlasmaNM.Enums.Activating
            readonly property bool matches: root.search.length === 0 || model.ItemUniqueName.toLowerCase().includes(root.search.toLowerCase())
            readonly property bool known: model.Uuid.length > 0
            property double down: 0
            property double up: 0
            property double lastRx: 0
            property double lastTx: 0

            visible: matches
            Layout.fillWidth: true
            spacing: 3

            function press() {
                if (on || busy) {
                    handler.deactivateConnection(model.ConnectionPath, model.DevicePath);
                } else if (known) {
                    handler.activateConnection(model.ConnectionPath, model.DevicePath, model.SpecificPath);
                } else if (model.SecurityType === PlasmaNM.Enums.NoneSecurity) {
                    handler.addAndActivateConnection(model.DevicePath, model.SpecificPath, "");
                } else {
                    root.open = root.open === model.ItemUniqueName ? "" : model.ItemUniqueName;
                }
            }

            Component.onCompleted: if (on && model.DevicePath) networks.setDeviceStatisticsRefreshRateMs(model.DevicePath, 2000)
            Component.onDestruction: if (model.DevicePath) networks.setDeviceStatisticsRefreshRateMs(model.DevicePath, 0)

            Timer {
                interval: 2000
                repeat: true
                running: item.on
                triggeredOnStart: true
                onTriggered: {
                    const rx = Number(item.model.RxBytes);
                    const tx = Number(item.model.TxBytes);
                    item.down = item.lastRx ? Math.max(0, rx - item.lastRx) : 0;
                    item.up = item.lastTx ? Math.max(0, tx - item.lastTx) : 0;
                    item.lastRx = rx;
                    item.lastTx = tx;
                }
            }

            Entry {
                symbol: item.model.ConnectionIcon.replace(/-symbolic$/, "")
                title: item.model.ItemUniqueName
                detail: item.busy ? "Conectando…" : item.on ? "↓ " + root.speed(item.down) + "   ↑ " + root.speed(item.up) : item.known ? "Salva" : "Pede senha"
                chosen: item.on
                first: item.index === 0
                last: item.index === list.count - 1 && !details.visible && !password.visible
                onClicked: if (item.on) root.open = root.open === item.model.ItemUniqueName ? "" : item.model.ItemUniqueName; else item.press()
                Pill {
                    text: item.on || item.busy ? "Desconectar" : "Conectar"
                    onClicked: item.press()
                }
            }
            Rectangle {
                id: password
                visible: root.open === item.model.ItemUniqueName && !item.on && !item.known
                Layout.fillWidth: true
                implicitHeight: 60
                radius: 6
                color: "#242424"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    SearchField {
                        id: secret
                        Layout.fillWidth: true
                        symbol: "dialog-password"
                        hint: "Senha da rede"
                        secret: true
                        onAccepted: connect.clicked()
                    }
                    Pill {
                        id: connect
                        accent: true
                        text: "Entrar"
                        enabled: secret.text.length >= 8
                        onClicked: {
                            handler.addAndActivateConnection(item.model.DevicePath, item.model.SpecificPath, secret.text);
                            root.open = "";
                        }
                    }
                }
            }
            Rectangle {
                id: details
                visible: root.open === item.model.ItemUniqueName && item.on
                Layout.fillWidth: true
                implicitHeight: facts.implicitHeight + 28
                radius: 6
                bottomLeftRadius: 14
                bottomRightRadius: 14
                color: "#242424"
                ColumnLayout {
                    id: facts
                    x: 16
                    y: 14
                    width: parent.width - 32
                    spacing: 6
                    Repeater {
                        model: details.visible ? item.model.ConnectionDetailsModel : null
                        RowLayout {
                            required property var model
                            Layout.fillWidth: true
                            visible: (model.detailValue ?? "") !== ""
                            Txt {
                                Layout.preferredWidth: 130
                                text: parent.model.detailLabel ?? ""
                                size: 13
                                soft: true
                            }
                            Txt {
                                Layout.fillWidth: true
                                text: parent.model.detailValue ?? ""
                                size: 13
                                horizontalAlignment: Text.AlignRight
                            }
                        }
                    }
                }
            }
        }
    }
    Empty {
        visible: list.count === 0
        symbol: "network-unavailable"
        text: "Nenhuma rede"
        detail: "Confira o cabo ou abra as configurações."
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 12
        Item { Layout.fillWidth: true }
        Pill {
            text: "Todas as redes"
            onClicked: root.applet.launch("systemsettings kcm_networkmanagement")
        }
    }
}
