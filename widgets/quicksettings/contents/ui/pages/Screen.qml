import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCMUtils
import org.kde.plasma.private.brightnesscontrolplugin
import "../common"

Page {
    id: root

    property var applet
    readonly property bool nightReady: Boolean(applet?.night.properties.enabled)
    readonly property bool awake: applet?.inhibition.isManuallyInhibited ?? false

    title: "Tela"
    settings: "kcm_kscreen"
    pinned: applet?.pinned ?? false

    function go(module) {
        KCMUtils.KCMLauncher.openSystemSettings(module);
        closing();
    }

    Repeater {
        id: screens
        model: root.applet?.brightness.displays ?? null
        ColumnLayout {
            id: screen
            required property string displayName
            required property string label
            required property int brightness
            required property int maxBrightness
            Layout.fillWidth: true
            Layout.bottomMargin: 10
            spacing: 6
            RowLayout {
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                Txt {
                    Layout.fillWidth: true
                    text: screen.label
                    size: 13
                    soft: true
                }
                Txt {
                    text: Math.round(bar.value) + "%"
                    size: 13
                    soft: true
                }
            }
            Bar {
                id: bar
                Layout.fillWidth: true
                symbol: "brightness-high"
                from: 5
                value: screen.brightness / Math.max(1, screen.maxBrightness) * 100
                onMoved: root.applet.brightness.setBrightness(screen.displayName, Math.round(value / 100 * screen.maxBrightness))
            }
        }
    }
    Entry {
        symbol: "redshift-status-on"
        title: "Luz noturna"
        detail: !root.nightReady ? "Não configurada" : root.applet.night.active ? "Ligada" : "Suspensa"
        last: false
        onClicked: root.nightReady ? NightLightInhibitor.toggleInhibition() : root.go("kcm_nightlight")
        Toggle {
            visible: root.nightReady
            text: "Luz noturna"
            on: root.applet?.night.active ?? false
            onClicked: NightLightInhibitor.toggleInhibition()
        }
        Sym {
            visible: !root.nightReady
            name: "go-next"
            size: 18
            color: "#b9b9b9"
        }
    }
    Entry {
        symbol: "video-display"
        title: "Disposição das telas"
        detail: screens.count === 1 ? "1 ligada" : screens.count + " ligadas"
        first: false
        last: false
        onClicked: root.go("kcm_kscreen")
        Sym {
            name: "go-next"
            size: 18
            color: "#b9b9b9"
        }
    }
    Entry {
        symbol: "view-presentation"
        title: "Modo apresentação"
        detail: "A tela não apaga"
        first: false
        onClicked: toggle.clicked()
        Toggle {
            id: toggle
            text: "Modo apresentação"
            on: root.awake
            onClicked: root.awake ? root.applet.inhibition.uninhibit() : root.applet.inhibition.inhibit("Modo apresentação")
        }
    }
}
