#!/usr/bin/env bash
set -uo pipefail

STOCK=org.kde.plasma.systemtray
ID=$STOCK.compact
SO=/usr/lib/qt6/plugins/plasma/applets/$STOCK.so
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
PACKAGE="$DATA/plasma/plasmoids/$ID"
PLUGIN="$HOME/.local/lib/qt6/plugins/plasma/applets/$ID.so"
LOCALE="$DATA/locale/pt_BR/LC_MESSAGES/plasma_applet_$ID.mo"
PANEL="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
THEME="$DATA/icons/Win11-dark"
SELF="$(readlink -f "$0")"
HERE="$(dirname "$SELF")"
ICONS="$(dirname "$HERE")/vendor/fluent-ui-icons"

icon() {
    local source="$ICONS/$1_16_regular.svg" name dir
    shift
    for name in "$@"; do
        for dir in "$THEME"/{status,devices,actions,apps}/{16,22,24,32,symbolic}; do
            [[ -e $dir/$name.svg || -L $dir/$name.svg ]] && rm -f "$dir/$name.svg"
        done
        sed -e 's|\(<svg[^>]*>\)|\1<style id="current-color-scheme" type="text/css">.ColorScheme-Text{color:#ffffff}</style>|' \
            -e 's|<path |<path class="ColorScheme-Text" fill="currentColor" |g' \
            "$source" > "$THEME/status/symbolic/$name.svg"
    done
}

if [[ -d $THEME/status/symbolic ]]; then
    icon alert notification-inactive-symbolic notification-active-symbolic notification-progress-inactive-symbolic
    icon alert_snooze notifications-disabled-symbolic
    icon clipboard klipper-symbolic
    icon play_circle media-playback-playing-symbolic
    icon pause_circle media-playback-paused-symbolic
    icon record_stop media-playback-stopped-symbolic
    icon brightness_high brightness-high-symbolic redshift-status-off-symbolic
    icon weather_sunny redshift-status-day-symbolic
    icon weather_moon redshift-status-on-symbolic
    icon usb device-notifier-symbolic drive-removable-media-symbolic drive-removable-media-usb-symbolic \
        drive-removable-media-usb-pendrive-symbolic
    icon desktop network-wired-symbolic network-wired-activated-symbolic network-wired-activated-locked-symbolic
    icon globe_error network-wired-activated-limited-symbolic network-wired-error-symbolic network-wired-no-route-symbolic
    icon globe_off network-wired-disconnected-symbolic network-wired-unavailable-symbolic \
        network-wired-available-symbolic network-wired-offline-symbolic
    icon speaker_2 audio-volume-high-symbolic
    icon speaker_1 audio-volume-medium-symbolic
    icon speaker_0 audio-volume-low-symbolic
    icon speaker_mute audio-volume-muted-symbolic
    icon chevron_up tray-chevron-up-symbolic
    icon chevron_down tray-chevron-down-symbolic
    printf '%s\n' '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="-4 -4 32 32"><style id="current-color-scheme" type="text/css">.ColorScheme-Text{color:#ffffff}</style><path class="ColorScheme-Text" fill="none" stroke="currentColor" stroke-linecap="round" d="M7.5 6.5h9a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2h-9a2 2 0 0 1-2-2v-7a2 2 0 0 1 2-2zM8.5 15h7"/></svg>' \
        > "$THEME/status/symbolic/tray-show-desktop-symbolic.svg"
    rm -f "$THEME/icon-theme.cache"
fi

use_tray() {
    [[ -f $PANEL ]] || return 0
    pgrep -u "$UID" -x plasmashell >/dev/null && return 0
    sed -i -E "s/^plugin=org\.kde\.plasma\.systemtray(\.compact)?\$/plugin=$1/" "$PANEL"
}

stock() {
    use_tray "$STOCK"
    [[ -d $PACKAGE ]] && rm -r -- "$PACKAGE"
    printf 'apply-tray: %s; bandeja original mantida\n' "$1" >&2
    exit 1
}

[[ -f $SO ]] || stock "plugin da bandeja nao encontrado"
stamp="$(cat "$SO" "$HERE/dump-plasma-applet.cpp" "$SELF" | sha256sum | cut -d' ' -f1)"
if [[ ${1:-} != --force && -f $PACKAGE/.stamp && -L $PLUGIN && "$(<"$PACKAGE/.stamp")" == "$stamp" ]]; then
    use_tray "$ID"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -r -- "$work"' EXIT
g++ -O1 -fPIC "$HERE/dump-plasma-applet.cpp" -o "$work/dump" \
    $(pkg-config --cflags --libs Qt6Core) 2>"$work/log" || stock "nao compilou o extrator"
"$work/dump" "$SO" :/qt/qml/plasma/applet/org/kde/plasma/systemtray "$work/raw" \
    || stock "nao consegui extrair a bandeja instalada"

python3 - "$work/raw" <<'PY' || stock "a bandeja mudou e o ajuste nao encaixa"
import sys
from pathlib import Path

root = Path(sys.argv[1])


def patch(name, pairs):
    path = root / name
    text = path.read_text()
    for old, new in pairs:
        if old not in text:
            sys.exit(f"{name}: {old}")
        text = text.replace(old, new)
    path.write_text(text)


patch("main.qml", [
    ("smallIconSize: Kirigami.Units.iconSizes.smallMedium", "smallIconSize: 16"),
    ("autoSize: Plasmoid.configuration.scaleIconsToFit", "autoSize: false"),
    ("rowsOrColumns: autoSize ? 1 : Math.max(1, Math.min(count, Math.floor(gridThickness / (smallIconSize + Kirigami.Units.smallSpacing))))",
     "rowsOrColumns: 1"),
    ("return value === PlasmaCore.Types.ActiveStatus;", "return false;"),
    ("return value === PlasmaCore.Types.PassiveStatus",
     """return backgroundItem(sourceModel, sourceModel.index(sourceRow, 0, sourceParent), value);"""),
    ("    KItemModels.KSortFilterProxyModel {\n        id: activeModel", """    function backgroundItem(items, position, visibility) {
        const read = name => items.data(position, items.KItemModels.KRoleNames.role(name));
        const kind = read("itemType");
        if (kind === "Plasmoid") {
            return read("itemId") === "org.kde.plasma.cameraindicator" && visibility === PlasmaCore.Types.ActiveStatus;
        }
        return visibility === PlasmaCore.Types.ActiveStatus || visibility === PlasmaCore.Types.PassiveStatus;
    }

    KItemModels.KSortFilterProxyModel {
        id: everyModel
        Component.onCompleted: sourceModel = Plasmoid.systemTrayModel
    }

    KItemModels.KSortFilterProxyModel {
        id: activeModel"""),
    ("model: hiddenModel\n        delegate: Connections", "model: everyModel\n        delegate: Connections"),
    ("mainLayout.implicitWidth + Kirigami.Units.smallSpacing", "34"),
])
patch("AbstractItem.qml", [
    ("inHiddenLayout: effectiveStatus === PlasmaCore.Types.PassiveStatus", "inHiddenLayout: true"),
    ("inVisibleLayout: effectiveStatus === PlasmaCore.Types.ActiveStatus", "inVisibleLayout: false"),
    ("abstractItem.inVisibleLayout ? root.itemSize : Kirigami.Units.iconSizes.medium", "abstractItem.inVisibleLayout ? root.itemSize : 22"),
    ("        anchors.margins: abstractItem.inHiddenLayout ? abstractItem.margins : 0\n\n        spacing: Kirigami.Units.smallSpacing\n",
     "        anchors.margins: abstractItem.margins\n        anchors.leftMargin: 12\n        anchors.rightMargin: 12\n\n        spacing: 12\n"),
])
patch("HiddenItemsView.qml", [("readonly property int columns: 2", "readonly property int columns: 1")])
patch("ExpandedRepresentation.qml", [
    ("Layout.minimumWidth: Kirigami.Units.gridUnit * 24", "Layout.minimumWidth: systemTrayState.activeApplet ? Kirigami.Units.gridUnit * 24 : 320"),
    ("Layout.minimumHeight: Kirigami.Units.gridUnit * 24",
     "Layout.minimumHeight: systemTrayState.activeApplet ? Kirigami.Units.gridUnit * 24 : Math.max(1, hiddenLayout.itemCount) * hiddenLayout.cellHeight + 72\n    Layout.maximumWidth: systemTrayState.activeApplet ? -1 : Layout.minimumWidth\n    Layout.maximumHeight: systemTrayState.activeApplet ? -1 : Layout.minimumHeight"),
    ('i18n("Status and Notifications")', '"Em segundo plano"'),
    ("                level: 1\n", "                level: 1\n                font.pixelSize: 20\n                font.weight: Font.DemiBold\n"),
    ('icon.name: "configure"\n', 'icon.name: "configure"\n                icon.width: 18\n                icon.height: 18\n'),
    ('icon.name: "window-pin"\n', 'icon.name: "window-pin"\n                icon.width: 18\n                icon.height: 18\n'),
])
patch("ExpanderArrow.qml", [
    ('"arrow-up-symbolic"', '"tray-chevron-up-symbolic"'),
    ('"arrow-down-symbolic"', '"tray-chevron-down-symbolic"'),
    ("    Kirigami.Icon {\n        anchors.fill: parent\n", "    Kirigami.Icon {\n        anchors.centerIn: parent\n        width: 18\n        height: 18\n"),
    ("    property bool wasExpanded\n", """    property bool wasExpanded

    HoverHandler { id: hover }
    Rectangle {
        anchors.centerIn: parent
        width: 34
        height: 34
        radius: 17
        color: systemTrayState.expanded ? "#34324f" : hover.hovered ? "#24ffffff" : "transparent"
        border.width: tooltip.activeFocus ? 2 : 0
        border.color: "#b0aeff"
    }
"""),
])
PY

new="$work/package"
mkdir -p "$new/contents/config" "$new/contents/ui"
cp -r "$work/raw/." "$new/contents/ui/"
rm -f "$new/contents/ui/qmldir"
mkdir -p "$new/contents/applet"
sed '0,/^import /s//import "..\/ui"\nimport /' "$work/raw/CompactApplet.qml" > "$new/contents/applet/CompactApplet.qml"
cp "$work/raw/main.xml" "$new/contents/config/main.xml"
cp "$work/raw/config.qml" "$new/contents/config/config.qml"
qtplugininfo6 --full-json "$SO" > "$work/meta" 2>/dev/null || /usr/lib/qt6/bin/qtplugininfo --full-json "$SO" > "$work/meta" \
    || stock "metadados da bandeja nao encontrados"
python3 - "$work/meta" "$new/metadata.json" "$ID" <<'PY' || stock "metadados da bandeja nao encontrados"
import json
import sys

data = json.load(open(sys.argv[1]))["MetaData"]
data["KPackageStructure"] = "Plasma/Applet"
data["KPlugin"]["Id"] = sys.argv[3]
json.dump(data, open(sys.argv[2], "w"), ensure_ascii=False, indent=4)
PY
printf '%s\n' "$stamp" > "$new/.stamp"
mkdir -p "$(dirname "$PACKAGE")" "$(dirname "$PLUGIN")" "$(dirname "$LOCALE")"
ln -sfn "$SO" "$PLUGIN"
ln -sfn "/usr/share/locale/pt_BR/LC_MESSAGES/plasma_applet_$STOCK.mo" "$LOCALE"
[[ -d $PACKAGE ]] && rm -r -- "$PACKAGE"
mv "$new" "$PACKAGE"
use_tray "$ID"
