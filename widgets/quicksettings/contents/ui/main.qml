import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.notificationmanager as NM
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.plasma.plasmoid
import org.kde.plasma.private.batterymonitor
import org.kde.plasma.private.brightnesscontrolplugin
import org.kde.plasma.private.volume
import org.kde.plasma.workspace.dbus as DBus
import "common"

PlasmoidItem {
    id: root

    property string page: "Home"
    property bool pinned: false

    readonly property var sink: PreferredDevice.sink
    readonly property bool hasSink: !!sink && sink.name !== "auto_null"
    readonly property int volume: hasSink ? percent(sink.volume) : 0
    readonly property bool muted: !hasSink || sink.muted
    readonly property string volumeSymbol: symbolOf(AudioIcon.forVolume(volume, muted, ""))
    readonly property string networkSymbol: symbolOf(networkIcon.connectionIcon || "network-unavailable")
    readonly property bool dnd: {
        const until = settings.notificationsInhibitedUntil;
        return (!isNaN(until.getTime()) && until.getTime() > Date.now()) || settings.notificationsInhibitedByApplication;
    }
    readonly property int unread: history.unreadNotificationsCount
    readonly property alias history: history
    readonly property alias settings: settings
    readonly property alias network: networkStatus
    readonly property alias handler: handler
    readonly property alias brightness: brightness
    readonly property alias night: night
    readonly property string nightDetail: !night.properties.enabled ? "Não configurada" : night.active ? "Ligada" : "Suspensa"
    readonly property alias power: power
    readonly property alias inhibition: inhibition
    readonly property alias shell: shell
    readonly property alias config: config

    function symbolOf(name) {
        return name.replace(/-symbolic$/, "");
    }
    function percent(value) {
        return Math.round(value / PulseAudio.NormalVolume * 100);
    }
    function setVolume(object, value) {
        object.volume = Math.round(value / 100 * PulseAudio.NormalVolume);
        object.muted = value === 0;
    }
    function toggleDnd() {
        if (dnd) {
            settings.notificationsInhibitedUntil = undefined;
            settings.revokeApplicationInhibitions();
        } else {
            const until = new Date();
            until.setFullYear(until.getFullYear() + 1);
            settings.notificationsInhibitedUntil = until;
        }
        settings.save();
    }
    function toggleNight() {
        if (!night.properties.enabled) {
            page = "Screen";
        } else {
            NightLightInhibitor.toggleInhibition();
        }
    }
    function launch(command) {
        close();
        shell.run(command);
    }
    function close() {
        if (!pinned) {
            expanded = false;
        }
    }

    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: !pinned
    Plasmoid.icon: "configure"
    toolTipMainText: hasSink ? "Volume em " + volume + "%" : "Sem saída de som"
    toolTipSubText: (networkStatus.activeConnections || "Sem rede") + (unread > 0 ? "\n" + unread + (unread === 1 ? " notificação nova" : " notificações novas") : "")

    onExpandedChanged: isOpen => {
        if (isOpen) {
            history.lastRead = undefined;
        } else {
            page = "Home";
            history.lastRead = undefined;
        }
    }

    GlobalConfig { id: config }
    VolumeFeedback { id: feedback }
    PlasmaNM.NetworkStatus { id: networkStatus }
    PlasmaNM.ConnectionIcon { id: networkIcon }
    PlasmaNM.Handler { id: handler }
    ScreenBrightnessControl {
        id: brightness
        isSilent: root.expanded
    }
    PowerProfilesControl {
        id: power
        isSilent: root.expanded
    }
    InhibitionControl { id: inhibition }
    DBus.Properties {
        id: night
        busType: DBus.BusType.Session
        service: "org.kde.KWin.NightLight"
        path: "/org/kde/KWin/NightLight"
        iface: "org.kde.KWin.NightLight"
        readonly property bool active: Boolean(properties.enabled) && !NightLightInhibitor.inhibited && !Boolean(properties.inhibited)
    }
    Shell { id: shell }
    NM.Settings { id: settings }
    NM.Notifications {
        id: history
        showExpired: true
        showDismissed: true
        showJobs: settings.jobsInNotifications
        sortMode: NM.Notifications.SortByTypeAndUrgency
        groupMode: NM.Notifications.GroupApplicationsFlat
        groupLimit: 2
        expandUnread: true
        blacklistedDesktopEntries: settings.historyBlacklistedApplications
        blacklistedNotifyRcNames: settings.historyBlacklistedServices
        urgencies: NM.Notifications.CriticalUrgency | NM.Notifications.NormalUrgency | (settings.lowPriorityHistory ? NM.Notifications.LowUrgency : 0)
    }

    function feedbackSound() {
        if (config.audioFeedback && hasSink) {
            feedback.play(sink.index);
        }
    }

    compactRepresentation: Compact { plasmoidItem: root }

    fullRepresentation: Item {
        id: full

        readonly property Item current: loader.item
        readonly property int wanted: Math.min(760, Math.max(200, (current ? current.implicitHeight : 400) + 32))

        Layout.minimumWidth: 404
        Layout.preferredWidth: 404
        Layout.maximumWidth: 404
        Layout.minimumHeight: wanted
        Layout.preferredHeight: wanted
        Layout.maximumHeight: wanted
        focus: true

        Loader {
            id: loader
            anchors.fill: parent
            anchors.margins: 16
            focus: true
            source: "pages/" + root.page + ".qml"
            opacity: status === Loader.Ready ? 1 : 0
            onLoaded: {
                item.forceActiveFocus();
                enter.restart();
            }
            NumberAnimation {
                id: enter
                target: loader
                property: "opacity"
                from: 0
                to: 1
                duration: Kirigami.Units.shortDuration
            }
        }
        Binding {
            target: loader.item
            property: "applet"
            value: root
        }
        Connections {
            target: loader.item
            ignoreUnknownSignals: true
            function onGoBack() { root.page = "Home"; }
            function onPinToggled() { root.pinned = !root.pinned; }
            function onClosing() { root.close(); }
        }
    }
}
