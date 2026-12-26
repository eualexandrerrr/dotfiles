import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.coreaddons as KCoreAddons
import org.kde.kirigamiaddons.components as Components
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.private.sessions as Sessions
import "common"

FocusScope {
    id: root

    property var apps
    property var finder
    property var places
    property var recent
    property bool open: false
    property int tab: 0
    property int category: 1
    property bool session: false
    property var dragged: null
    property var actions: null
    property var actionsFor: null
    property var free: ({})
    property point lastMouse
    readonly property bool searching: search.text.length > 0
    readonly property var view: session ? sessionPage : searching ? results : tab === 0 ? favorites : tab === 1 ? all : placesList
    signal closing()

    function reset() {
        search.clear();
        session = false;
        tab = 0;
        category = 1;
        favorites.currentIndex = 0;
        favorites.positionViewAtBeginning();
        search.forceActiveFocus();
    }
    function trigger(model, index) {
        if (model.trigger(index, "", null)) {
            closing();
        }
    }
    function moved() {
        const now = mouse.point.position;
        const changed = now.x !== lastMouse.x || now.y !== lastMouse.y;
        lastMouse = Qt.point(now.x, now.y);
        return changed;
    }
    function clean(text, title) {
        const raw = String(text ?? "").replace(/^file:\/\//, "");
        const value = raw.startsWith("/") ? raw : raw.replace(/&(?=[^\s&])/g, "");
        const space = free[title];
        if (space) {
            return space + " livres";
        }
        return value === title || value.startsWith("KICKER") ? "" : value;
    }
    function drag(item, active) {
        if (!active) {
            carrier.Drag.active = false;
            dragged = null;
            return;
        }
        item.picture.grabToImage(result => {
            dragged = item;
            carrier.Drag.imageSource = result.url;
            carrier.Drag.mimeData = { "text/uri-list": [item.model.url] };
            carrier.Drag.active = true;
        });
    }
    function openActions(item, x, y) {
        const list = item.model.hasActionList ? Array.from(item.model.actionList) : [];
        const id = item.model.favoriteId;
        const favoritesModel = apps.favoritesModel;
        if (id && favoritesModel.enabled) {
            const saved = favoritesModel.isFavorite(id);
            const entry = {
                text: saved ? "Remover dos favoritos" : "Adicionar aos favoritos",
                icon: saved ? "bookmark-remove" : "bookmark-new",
                favorite: id,
                saved
            };
            const place = list.findIndex(action => ["addToDesktop", "addToTaskManager", "addToPanel"].includes(action?.actionId));
            if (place >= 0) {
                list.splice(place, 0, entry);
            } else {
                list.push(entry);
            }
        }
        if (!list.length) {
            return;
        }
        actionsFor = { model: item.view.model, index: item.index };
        menu.visualParent = item;
        actions = null;
        actions = list;
        menu.open(x, y);
    }

    focus: true
    Keys.forwardTo: [search]
    onOpenChanged: {
        if (open) {
            reset();
            recent.refresh();
            shell.run("lsblk -Pno LABEL,PARTLABEL,FSAVAIL", out => {
                const found = {};
                for (const line of out.split("\n")) {
                    const match = line.match(/^LABEL="([^"]*)" PARTLABEL="([^"]*)" FSAVAIL="([^"]+)"/);
                    if (match) {
                        found[match[1] || match[2]] = match[3].replace(".", ",").replace(/([KMGT])$/, " $1B");
                    }
                }
                free = found;
            });
        }
    }
    onSearchingChanged: session = false

    Shell { id: shell }
    KCoreAddons.KUser { id: user }
    Sessions.SessionManagement { id: power }
    HoverHandler { id: mouse }
    Item {
        id: carrier
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction
    }

    PlasmaExtras.Menu {
        id: menu
        placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
    }
    Component {
        id: subMenu
        PlasmaExtras.Menu {}
    }
    Component {
        id: menuItem
        PlasmaExtras.MenuItem {
            id: entry

            required property var modelData
            readonly property var below: modelData.subActions ? subMenu.createObject(entry, { visualParent: entry.action }) : null
            readonly property Instantiator children: Instantiator {
                active: entry.below !== null
                model: entry.modelData.subActions
                delegate: menuItem
                onObjectAdded: (index, object) => entry.below.addMenuItem(object)
                onObjectRemoved: (index, object) => entry.below.removeMenuItem(object)
            }

            text: modelData.text ?? ""
            enabled: modelData.type !== "title" && (modelData.enabled ?? true)
            separator: modelData.type === "separator"
            section: modelData.type === "title"
            icon: modelData.icon ?? null
            checkable: modelData.checkable ?? false
            checked: modelData.checked ?? false
            onClicked: {
                if (modelData.favorite) {
                    if (modelData.saved) {
                        root.apps.favoritesModel.removeFavorite(modelData.favorite);
                    } else {
                        root.apps.favoritesModel.addFavorite(modelData.favorite);
                    }
                } else if (root.actionsFor.model.trigger(root.actionsFor.index, modelData.actionId, modelData.actionArgument)) {
                    root.closing();
                }
            }
        }
    }
    Instantiator {
        model: root.actions
        delegate: menuItem
        onObjectAdded: (index, object) => menu.addMenuItem(object)
        onObjectRemoved: (index, object) => menu.removeMenuItem(object)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        SearchField {
            id: search
            Layout.fillWidth: true
            implicitHeight: 44
            leftPadding: 46
            rightPadding: 48
            glyph: 20
            quiet: true
            focus: true
            hint: "Aplicativos, arquivos e configurações"
            onTextChanged: {
                root.finder.query = text;
                results.currentIndex = 0;
            }
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                const typing = text.length > 0;
                event.accepted = true;
                if (event.key === Qt.Key_Down) {
                    root.view.step(0, 1);
                } else if (event.key === Qt.Key_Up) {
                    root.view.step(0, -1);
                } else if (event.key === Qt.Key_Right && !typing) {
                    root.view.step(1, 0);
                } else if (event.key === Qt.Key_Left && !typing) {
                    root.view.step(-1, 0);
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.view.run();
                } else if ((event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) && !typing) {
                    root.session = false;
                    root.tab = (root.tab + (event.key === Qt.Key_PageDown ? 1 : 2)) % 3;
                } else if (event.key === Qt.Key_Escape && (typing || root.session)) {
                    clear();
                    root.session = false;
                } else {
                    event.accepted = false;
                }
            }

            IconButton {
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                visible: root.searching
                filled: false
                symbol: "window-close"
                text: "Limpar"
                focusPolicy: Qt.NoFocus
                onClicked: search.clear()
            }
        }

        Segments {
            Layout.fillWidth: true
            visible: !root.searching && !root.session
            options: ["Favoritos", "Todos", "Locais"]
            current: root.tab
            onPicked: index => {
                root.tab = index;
                search.forceActiveFocus();
            }
        }

        Flow {
            Layout.fillWidth: true
            visible: !root.searching && !root.session && root.tab === 1
            spacing: 5
            Repeater {
                model: root.apps
                T.AbstractButton {
                    id: chip

                    required property var model
                    required property int index
                    readonly property bool on: root.category === index

                    visible: index > 0 && model.isSeparator !== true && model.hasChildren === true
                    implicitWidth: name.implicitWidth + 20
                    implicitHeight: 28
                    focusPolicy: Qt.TabFocus
                    Accessible.name: name.text
                    onClicked: {
                        root.category = index;
                        all.currentIndex = 0;
                        all.positionViewAtBeginning();
                    }
                    background: Rectangle {
                        radius: chip.on ? 14 : 10
                        color: chip.on ? "#34324f" : chip.hovered ? "#24ffffff" : "#14ffffff"
                        border.width: chip.visualFocus ? 2 : 0
                        border.color: "#dddcff"
                    }
                    contentItem: Txt {
                        id: name
                        text: chip.index === 1 ? "Tudo" : chip.model.display ?? ""
                        size: 13
                        font.weight: Font.Medium
                        horizontalAlignment: Text.AlignHCenter
                        color: chip.on ? "#dddcff" : "#f3f3f3"
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ItemGrid {
                id: favorites
                anchors.fill: parent
                visible: root.view === favorites
                page: root
                tall: true
                sortable: true
                columns: 4
                cellHeight: Math.max(104, Math.min(124, Math.floor(height / Math.max(3, Math.ceil(count / 4)))))
                model: root.apps.favoritesModel
            }
            ItemGrid {
                id: all
                anchors.fill: parent
                visible: root.view === all
                page: root
                cellHeight: 54
                model: {
                    root.stamp;
                    return root.apps.modelForRow(root.category);
                }
            }
            RowLayout {
                anchors.fill: parent
                visible: root.view === placesList
                spacing: 14
                ItemList {
                    id: placesList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    page: root
                    model: root.places
                }
                ItemList {
                    id: recentList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    page: root
                    heading: "Recentes"
                    currentIndex: -1
                    model: root.recent
                    Txt {
                        x: 8
                        y: 40
                        visible: recentList.count === 0
                        text: "Os arquivos que você abrir aparecem aqui."
                        size: 14
                        soft: true
                    }
                }
            }
            ItemList {
                id: results
                anchors.fill: parent
                visible: root.view === results
                page: root
                chosen: true
                model: root.finder.count ? root.finder.modelForRow(0) : null
            }
            Empty {
                anchors.centerIn: parent
                visible: root.searching && !root.finder.querying && results.count === 0
                symbol: "search"
                text: "Nada encontrado"
            }
            Empty {
                anchors.centerIn: parent
                visible: root.view === favorites && favorites.count === 0
                symbol: "favorite"
                text: "Nenhum favorito"
                detail: "Clique com o botão direito num aplicativo para adicionar."
            }
            ColumnLayout {
                id: sessionPage

                property int currentIndex: -1
                readonly property var choices: [
                    { symbol: "system-lock-screen", title: "Bloquear", run: () => power.lock(), can: power.canLock },
                    { symbol: "system-suspend", title: "Suspender", run: () => power.suspend(), can: power.canSuspend },
                    { symbol: "system-log-out", title: "Sair da sessão", run: () => power.requestLogout(), can: power.canLogout },
                    { symbol: "system-reboot", title: "Reiniciar", run: () => power.requestReboot(), can: power.canReboot },
                    { symbol: "system-shutdown", title: "Desligar", run: () => power.requestShutdown(), can: power.canShutdown }
                ].filter(choice => choice.can)

                function step(horizontal, vertical) {
                    currentIndex = Math.max(0, Math.min(choices.length - 1, currentIndex + vertical));
                }
                function run() {
                    if (currentIndex >= 0) {
                        root.closing();
                        choices[currentIndex].run();
                    }
                }

                width: Math.min(460, parent.width)
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.session
                spacing: 3

                RowLayout {
                    Layout.bottomMargin: 12
                    spacing: 10
                    IconButton {
                        symbol: "go-previous"
                        text: "Voltar"
                        onClicked: {
                            root.session = false;
                            search.forceActiveFocus();
                        }
                    }
                    Txt {
                        text: "Sessão"
                        size: 20
                        font.weight: Font.DemiBold
                    }
                }
                Repeater {
                    model: sessionPage.choices
                    Entry {
                        required property var modelData
                        required property int index
                        implicitHeight: 64
                        symbol: modelData.symbol
                        title: modelData.title
                        first: index === 0
                        last: index === sessionPage.choices.length - 1
                        chosen: sessionPage.currentIndex === index
                        onClicked: {
                            sessionPage.currentIndex = index;
                            sessionPage.run();
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Components.Avatar {
                id: face
                implicitWidth: 36
                implicitHeight: 36
                source: String(user.faceIconUrl)
                name: user.fullName
            }
            Txt {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                text: user.fullName.length ? user.fullName : user.loginName
                font.weight: Font.DemiBold
            }
            IconButton {
                size: 36
                symbol: "folder"
                text: "Pasta pessoal"
                onClicked: {
                    Qt.openUrlExternally(user.homeUrl);
                    root.closing();
                }
            }
            IconButton {
                size: 36
                symbol: "configure"
                text: "Configurações do sistema"
                onClicked: {
                    shell.run("kstart --application systemsettings", () => {});
                    root.closing();
                }
            }
            IconButton {
                size: 36
                symbol: "system-reboot"
                text: "Reiniciar"
                onClicked: {
                    root.closing();
                    power.requestReboot();
                }
            }
            IconButton {
                size: 36
                symbol: "system-shutdown"
                text: "Sessão e desligar"
                accent: root.session
                onClicked: {
                    search.clear();
                    sessionPage.currentIndex = -1;
                    root.session = !root.session;
                    search.forceActiveFocus();
                }
            }
        }
    }

    property int stamp: 0
    Connections {
        target: root.apps
        function onRefreshed() {
            root.stamp++;
        }
    }
}
