import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.kicker as Kicker
import "common"

PlasmoidItem {
    id: root

    readonly property alias apps: apps
    readonly property alias finder: finder
    readonly property alias places: folders
    readonly property alias recent: recent

    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: true
    Plasmoid.icon: "start-here-kde-symbolic"
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Editar aplicativos…"
            icon.name: "kmenuedit"
            onTriggered: runner.runMenuEditor()
        }
    ]
    Component.onCompleted: {
        Plasmoid.activationTogglesExpanded = true;
        apps.refresh();
    }

    Kicker.ProcessRunner { id: runner }

    Kicker.RootModel {
        id: apps
        autoPopulate: false
        appletInterface: root
        appNameFormat: 0
        flat: true
        sorted: true
        showSeparators: false
        showRootSeparator: false
        showTopLevelItems: true
        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: true
        highlightNewlyInstalledApps: false
        Component.onCompleted: {
            favoritesModel.initForClient("org.kde.plasma.kickoff.favorites.instance-" + Plasmoid.id);
            if (favoritesModel.count < 1) {
                favoritesModel.portOldFavorites([
                    "org.kde.discover.desktop", "org.kde.dolphin.desktop", "systemsettings.desktop", "google-chrome.desktop",
                    "discord.desktop", "com.mitchellh.ghostty.desktop", "obsidian.desktop", "org.kde.spectacle.desktop",
                    "org.kde.gwenview.desktop", "mpv.desktop", "org.kde.plasma-systemmonitor.desktop", "code-oss.desktop"
                ]);
            }
        }
    }

    Kicker.RunnerModel {
        id: finder
        appletInterface: root
        mergeResults: true
        favoritesModel: apps.favoritesModel
    }

    Kicker.ComputerModel {
        id: places
        appletInterface: root
        favoritesModel: apps.favoritesModel
        systemApplications: []
    }

    KItemModels.KSortFilterProxyModel {
        id: folders

        readonly property var favoritesModel: apps.favoritesModel

        function trigger(row, action, argument) {
            return places.trigger(mapToSource(index(row, 0)).row, action, argument);
        }

        sourceModel: places
        filterRowCallback: (row, parent) => {
            const address = String(places.data(places.index(row, 0, parent), places.KItemModels.KRoleNames.role("url")) ?? "");
            return address.length > 0 && !address.startsWith("recentlyused");
        }
    }

    Kicker.RecentUsageModel {
        id: recent
        favoritesModel: apps.favoritesModel
        shownItems: Kicker.RecentUsageModel.OnlyDocs
    }

    compactRepresentation: MouseArea {
        id: face

        property bool wasOpen: false

        Layout.minimumWidth: height
        Layout.maximumWidth: height
        hoverEnabled: true
        activeFocusOnTab: true
        Accessible.name: "Menu de aplicativos"
        Accessible.role: Accessible.Button
        onPressed: wasOpen = root.expanded
        onClicked: root.expanded = !wasOpen
        Keys.onReturnPressed: root.expanded = !root.expanded
        Keys.onSpacePressed: root.expanded = !root.expanded

        DropArea {
            anchors.fill: parent
            onEntered: drag => {
                if (drag.hasUrls) {
                    dragOpen.start();
                }
            }
            onExited: dragOpen.stop()
        }
        Timer {
            id: dragOpen
            interval: 250
            onTriggered: root.expanded = true
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: 12
            visible: face.activeFocus && !root.expanded
            color: "transparent"
            border.width: 2
            border.color: "#b0aeff"
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.min(32, parent.height)
            height: width
            source: Plasmoid.icon
            scale: face.pressed ? 0.94 : face.containsMouse || root.expanded ? 1.12 : 1
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }
    }

    fullRepresentation: MenuPage {
        Layout.minimumWidth: 640
        Layout.preferredWidth: 640
        Layout.maximumWidth: 640
        Layout.minimumHeight: 580
        Layout.preferredHeight: 580
        Layout.maximumHeight: 580
        apps: root.apps
        finder: root.finder
        places: root.places
        recent: root.recent
        open: root.expanded
        onClosing: root.expanded = false
    }
}
