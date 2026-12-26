import QtQuick
import QtQuick.Layouts
import "../common"

Page {
    id: root

    property var applet
    readonly property var names: ["power-saver", "balanced", "performance"]
    readonly property bool managed: applet?.power.isPowerProfileDaemonInstalled ?? false
    readonly property bool awake: applet?.inhibition.isManuallyInhibited ?? false

    title: "Energia"
    settings: "kcm_powerdevilprofilesconfig"
    pinned: applet?.pinned ?? false

    Segments {
        visible: root.managed
        Layout.fillWidth: true
        Layout.bottomMargin: 12
        options: ["Economia", "Equilibrado", "Máximo"]
        current: root.names.indexOf(root.applet?.power.activeProfile ?? "")
        onPicked: index => root.applet.power.setProfile(root.names[index])
    }
    Entry {
        visible: !root.managed
        symbol: "power-profile-performance"
        title: "Desempenho no máximo"
        detail: "O processador fica sempre assim nesta máquina"
        last: false
        wrap: true
    }
    Entry {
        symbol: "system-suspend-inhibited"
        title: "Manter acordado"
        detail: "Não apaga a tela nem suspende"
        first: root.managed
        last: blockers.count === 0
        onClicked: toggle.clicked()
        Toggle {
            id: toggle
            text: "Manter acordado"
            on: root.awake
            onClicked: root.awake ? root.applet.inhibition.uninhibit() : root.applet.inhibition.inhibit("Manter acordado")
        }
    }
    Repeater {
        id: blockers
        model: root.applet?.inhibition.requestedInhibitions ?? null
        Entry {
            required property int index
            required property var modelData
            picture: modelData.icon || "application-x-executable"
            title: modelData.prettyName || modelData.appName
            detail: modelData.reason || "Mantendo o computador acordado"
            first: false
            last: index === blockers.count - 1
        }
    }
}
