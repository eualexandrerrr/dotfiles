import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCMUtils
import org.kde.plasma.plasmoid
import "../common"

Item {
    id: root

    property var applet
    property bool editing: false
    property var now: new Date()

    readonly property var catalog: [
        { id: "clipboard", text: "Copiados", symbol: "klipper", page: "Clips" },
        { id: "devices", text: "Aparelhos", symbol: "device-notifier", page: "Devices" },
        { id: "capture", text: "Capturar", symbol: "camera-photo", run: "spectacle" },
        { id: "screen", text: "Telas", symbol: "preferences-desktop-display", page: "Screen" },
        { id: "media", text: "Tocando", symbol: "media-playback-start", page: "Media" },
        { id: "lock", text: "Bloquear", symbol: "lock", run: "loginctl lock-session" },
        { id: "color", text: "Pegar cor", symbol: "color-picker", action: "color" },
        { id: "keyboard", text: "Teclado", symbol: "input-keyboard", page: "Keyboard" },
        { id: "printers", text: "Imprimir", symbol: "document-print", page: "Printers" },
        { id: "power", text: "Acordado", symbol: "battery", page: "Power" },
        { id: "vaults", text: "Cofres", symbol: "object-locked", page: "Vaults" },
        { id: "record", text: "Gravar tela", symbol: "media-record", run: "spectacle -R s" }
    ]
    readonly property var chosen: Plasmoid.configuration.tiles
    readonly property var shown: editing ? catalog : chosen.map(id => catalog.find(tile => tile.id === id)).filter(Boolean)

    implicitHeight: column.implicitHeight

    function press(tile) {
        if (editing) {
            const list = [...chosen];
            const at = list.indexOf(tile.id);
            if (at >= 0) {
                list.splice(at, 1);
            } else {
                list.push(tile.id);
            }
            Plasmoid.configuration.tiles = list;
        } else if (tile.page) {
            applet.page = tile.page;
        } else if (tile.run) {
            applet.launch(tile.run);
        } else if (tile.action === "color") {
            applet.launch("sleep 0.3; c=$(qdbus6 --literal org.kde.KWin /ColorPicker org.kde.kwin.ColorPicker.pick | grep -oE '[0-9]+' | tail -1); [ -n \"$c\" ] && h=$(printf '#%06x' $((c & 0xffffff))) && wl-copy \"$h\" && notify-send -a 'Pegar cor' -i color-picker \"$h\" 'Copiada'");
        }
    }

    Timer {
        interval: 1000
        running: root.applet?.expanded ?? false
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                spacing: 0
                Txt {
                    Layout.fillWidth: true
                    text: Qt.formatTime(root.now, "HH:mm")
                    size: 28
                    font.weight: Font.DemiBold
                }
                Txt {
                    Layout.fillWidth: true
                    text: root.now.toLocaleDateString(Qt.locale("pt_BR"), "dddd, d 'de' MMMM")
                    size: 13
                    soft: true
                }
            }
            IconButton {
                symbol: root.editing ? "dialog-ok" : "document-edit"
                accent: root.editing
                text: root.editing ? "Pronto" : "Escolher botões"
                onClicked: root.editing = !root.editing
            }
            IconButton {
                symbol: "configure"
                text: "Configurações do sistema"
                onClicked: root.applet.launch("systemsettings")
            }
            IconButton {
                symbol: "system-shutdown"
                text: "Desligar"
                onClicked: root.applet.launch("qdbus6 org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt.promptAll")
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 6
            Bar {
                Layout.fillWidth: true
                symbol: root.applet?.volumeSymbol ?? ""
                dimmed: root.applet?.muted ?? false
                value: root.applet?.volume ?? 0
                enabled: root.applet?.hasSink ?? false
                onMoved: root.applet.setVolume(root.applet.sink, value)
                onPressedChanged: if (!pressed) root.applet.feedbackSound()
            }
            IconButton {
                symbol: "go-next"
                filled: false
                size: 36
                text: "Volume"
                onClicked: root.applet.page = "Volume"
            }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: root.applet?.brightness.isBrightnessAvailable ?? false
            spacing: 6
            Bar {
                id: light
                property var screens: []
                Layout.fillWidth: true
                symbol: "brightness-high"
                from: 5
                onMoved: {
                    for (let i = 0; i < screenList.count; i++) {
                        const screen = screenList.itemAt(i);
                        root.applet.brightness.setBrightness(screen.displayName, Math.round(value / 100 * screen.maxBrightness));
                    }
                }
                Repeater {
                    id: screenList
                    model: root.applet?.brightness.displays ?? null
                    delegate: Item {
                        required property int index
                        required property string displayName
                        required property int brightness
                        required property int maxBrightness
                        readonly property real share: brightness / Math.max(1, maxBrightness) * 100
                        onShareChanged: if (index === 0 && !light.pressed) light.value = share
                        Component.onCompleted: if (index === 0) light.value = share
                    }
                }
            }
            IconButton {
                symbol: "go-next"
                filled: false
                size: 36
                text: "Tela"
                onClicked: root.applet.page = "Screen"
            }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            columns: 2
            rowSpacing: 8
            columnSpacing: 8
            enabled: !root.editing
            opacity: root.editing ? 0.4 : 1

            Tile {
                readonly property bool online: (root.applet?.network.activeConnections ?? "").length > 0
                text: "Redes"
                detail: online ? "Conectada" : "Desconectada"
                symbol: root.applet?.networkSymbol ?? ""
                on: online
                page: true
                onClicked: root.applet.page = "Networks"
                onOpened: root.applet.page = "Networks"
            }
            Tile {
                text: "Não perturbe"
                detail: on ? "Ligado" : "Desligado"
                symbol: on ? "notifications-disabled" : "notifications"
                on: root.applet?.dnd ?? false
                page: true
                onClicked: root.applet.toggleDnd()
                onOpened: root.applet.page = "Notifications"
            }
            Tile {
                text: "Luz noturna"
                detail: root.applet?.nightDetail ?? ""
                symbol: "redshift-status-on"
                on: root.applet?.night.active ?? false
                page: true
                onClicked: root.applet.toggleNight()
                onOpened: root.applet.page = "Screen"
            }
            Tile {
                readonly property string profile: root.applet?.power.activeProfile ?? ""
                text: "Energia"
                detail: profile === "performance" ? "Máximo" : profile === "power-saver" ? "Economia" : profile === "balanced" ? "Equilibrado" : "No máximo"
                symbol: "power-profile-performance"
                on: profile === "performance" || profile === ""
                page: true
                onClicked: {
                    if (profile === "") {
                        root.applet.page = "Power";
                    } else {
                        root.applet.power.setProfile(profile === "performance" ? "balanced" : "performance");
                    }
                }
                onOpened: root.applet.page = "Power"
            }
        }

        Txt {
            visible: root.editing
            Layout.leftMargin: 6
            text: "Toque para mostrar ou esconder"
            size: 13
            soft: true
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 4
            rowSpacing: 8
            columnSpacing: 8
            uniformCellWidths: true

            Repeater {
                model: root.shown
                Tile {
                    required property var modelData
                    compact: true
                    text: modelData.text
                    symbol: modelData.symbol
                    on: root.editing && root.chosen.includes(modelData.id)
                    onClicked: root.press(modelData)
                }
            }
        }

        Entry {
            visible: (root.applet?.history.count ?? 0) > 0
            symbol: "notifications"
            title: "Notificações"
            detail: {
                const total = root.applet?.history.count ?? 0;
                return total === 1 ? "1 guardada" : total + " guardadas";
            }
            onClicked: root.applet.page = "Notifications"
            Sym {
                name: "go-next"
                size: 18
                color: "#b9b9b9"
            }
        }
    }
}
