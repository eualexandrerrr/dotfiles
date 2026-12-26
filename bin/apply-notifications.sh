#!/usr/bin/env bash
set -uo pipefail

STOCK=org.kde.plasma.notifications
ID=$STOCK.expressive
SO=/usr/lib/qt6/plugins/plasma/applets/$STOCK.so
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
PACKAGE="$DATA/plasma/plasmoids/$ID"
PLUGIN="${NOTIFICATIONS_PLUGINS:-$HOME/.local/lib/qt6/plugins}/plasma/applets/$ID.so"
LOCALE="$DATA/locale/pt_BR/LC_MESSAGES/plasma_applet_$ID.mo"
PANEL="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
SELF="$(readlink -f "$0")"
HERE="$(dirname "$SELF")"

use_applet() {
    [[ -f $PANEL ]] || return 0
    [[ -z ${NOTIFICATIONS_LIVE:-} ]] && pgrep -u "$UID" -x plasmashell >/dev/null && return 0
    python3 - "$PANEL" "$1" "$STOCK" "$ID" <<'PY'
import sys
from pathlib import Path

path, wanted, stock, own = Path(sys.argv[1]), *sys.argv[2:]
lines = path.read_text().split("\n")
for index, line in enumerate(lines):
    key, _, value = line.partition("=")
    if key == "plugin" and value in (stock, own):
        lines[index] = f"plugin={wanted}"
    elif key in ("extraItems", "knownItems") and stock in value:
        names = [name for name in value.split(",") if name not in (stock, own)]
        names += [wanted] if key == "extraItems" else [stock, own]
        lines[index] = f"{key}={','.join(names)}"
path.write_text("\n".join(lines))
PY
}

stock() {
    use_applet "$STOCK"
    [[ -d $PACKAGE ]] && rm -r -- "$PACKAGE"
    printf 'apply-notifications: %s; avisos originais mantidos\n' "$1" >&2
    exit "${2:-1}"
}

[[ ${1:-} == --remove ]] && stock "ajuste retirado" 0
look="$(cat "${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/look" 2>/dev/null)"
[[ -n $look && $look != expressive* ]] && stock "visual $look em uso" 0
[[ -f $SO ]] || stock "plugin dos avisos nao encontrado"
stamp="$(cat "$SO" "$HERE/dump-plasma-applet.cpp" "$SELF" | sha256sum | cut -d' ' -f1)"
if [[ ${1:-} != --force && -f $PACKAGE/.stamp && -L $PLUGIN && "$(<"$PACKAGE/.stamp")" == "$stamp" ]]; then
    use_applet "$ID"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -r -- "$work"' EXIT
g++ -O1 -fPIC "$HERE/dump-plasma-applet.cpp" -o "$work/dump" \
    $(pkg-config --cflags --libs Qt6Core) 2>"$work/log" || stock "nao compilou o extrator"
"$work/dump" "$SO" :/qt/qml/plasma/applet/org/kde/plasma/notifications "$work/raw" \
    || stock "nao consegui extrair os avisos instalados"

python3 - "$work/raw" <<'PY' || stock "os avisos mudaram e o ajuste nao encaixa"
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])


def patch(name, pairs):
    path = root / name
    text = path.read_text()
    for old, new in pairs:
        if old not in text:
            sys.exit(f"{name}: {old}")
        text = text.replace(old, new, 1)
    path.write_text(text)


def cut(name, start, end):
    path = root / name
    text = path.read_text()
    first = text.find(start)
    last = text.find(end, first)
    if first < 0 or last < 0:
        sys.exit(f"{name}: {start}")
    path.write_text(text[:first] + text[last:])


cut("delegates/DelegatePopup.qml", "    Item {\n        Layout.fillWidth: true\n        Layout.row: 1\n", "    Components.Summary {")
patch("delegates/DelegatePopup.qml", [
    ("readonly property int __firstColumn: modelInterface.urgency === NotificationManager.Notifications.CriticalUrgency ? 1 : 0",
     "readonly property int __firstColumn: 0"),
    ("    Components.Summary {\n", """    Components.Picture {
        id: picture
        Layout.fillWidth: true
        Layout.row: 1
        Layout.columnSpan: 2
        Layout.topMargin: 8
        Layout.bottomMargin: 6
        modelInterface: delegateRoot.modelInterface
    }

    Components.Summary {
"""),
    ("    footer: footerLoader.item as Item\n", "    footer: footerLoader.item as Item\n    picture: picture\n"),
])
patch("delegates/BaseDelegate.qml", [
    ("    property Item footer", "    property Components.Picture picture\n    property Item footer"),
    ("|| Boolean(footer?.menuOpen)", "|| Boolean(footer?.menuOpen) || Boolean(picture?.menuOpen)"),
    ("|| Boolean(footer?.dragging)", "|| Boolean(footer?.dragging) || Boolean(picture?.dragging)"),
])
patch("components/NotificationHeader.qml", [
    ("spacing: Kirigami.Units.smallSpacing", "spacing: 10"),
    ("Layout.preferredWidth: Kirigami.Units.iconSizes.small\n", "Layout.preferredWidth: 24\n"),
    ("Layout.preferredHeight: Kirigami.Units.iconSizes.small\n", "Layout.preferredHeight: 24\n"),
    ("source: notificationHeading.modelInterface.applicationIconSource",
     "source: notificationHeading.modelInterface.applicationIconSource || notificationHeading.modelInterface.icon"),
    ("        Layout.fillWidth: true\n        level: 5\n        opacity: 0.9\n",
     "        Layout.fillWidth: true\n        Layout.maximumWidth: Math.ceil(implicitWidth)\n        level: 4\n        font.weight: Font.DemiBold\n"
     "        color: notificationHeading.modelInterface.urgency === NotificationManager.Notifications.CriticalUrgency ? \"#ffc857\" : Kirigami.Theme.textColor\n"),
    ("maximumLineCount: 2", "maximumLineCount: 1"),
    ("        id: headingButtons\n", "        id: headingButtons\n        Layout.fillWidth: true\n"),
    ("import org.kde.kirigami as Kirigami\n", "import org.kde.kirigami as Kirigami\nimport org.kde.notificationmanager as NotificationManager\n"),
])
patch("components/HeadingButtons.qml", [
    ("""                return headingButtons.modelInterface.inHistory
                    ? i18ndc("plasma_applet_org.kde.plasma.notifications", "Notification was added less than a minute ago, keep short", "Just now")
                    : "";""", '                return "agora";'),
    ("        level: 5\n        opacity: 0.9\n", "        level: 5\n        color: \"#b9b9b9\"\n"),
    ("    PlasmaComponents3.ToolButton {\n        id: configureButton",
     "    Item {\n        Layout.fillWidth: true\n    }\n\n    PlasmaComponents3.ToolButton {\n        id: configureButton"),
])
patch("components/Icon.qml", [
    ("source: modelInterface.icon !== modelInterface.applicationIconSource ? modelInterface.icon : null",
     "source: modelInterface.applicationIconSource && modelInterface.icon !== modelInterface.applicationIconSource ? modelInterface.icon : null"),
])
patch("components/ActionContainer.qml", [
    ("        spacing: 0\n\n        Item {\n            Layout.fillWidth: true\n            Layout.fillHeight: true\n        }\n", "        spacing: 0\n"),
    ("    Component {\n        id: replyFieldComponent", "    Component {\n        id: replyFieldComponent"),
    ("""                    actionContainer.modelInterface.actionInvoked(actionName);
                }
            }
        }
""", """                    actionContainer.modelInterface.actionInvoked(actionName);
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
"""),
    ("Layout.leftMargin: index > 0 ? Kirigami.Units.smallSpacing : 0", "Layout.leftMargin: index > 0 ? 8 : 0"),
])
patch("components/SpeedChart.qml", [
    ("            id: progressBar\n", "            id: progressBar\n\n            Kirigami.Theme.inherit: false\n            Kirigami.Theme.highlightColor: \"#a3a3a3\"\n"),
    ("value: Kirigami.Theme.highlightColor", "value: \"#a3a3a3\""),
    ("value: Qt.lighter(Kirigami.Theme.highlightColor, 1.5)", "value: \"#40a3a3a3\""),
])
patch("components/FooterLoader.qml", [
    ("        ThumbnailStrip {\n            modelInterface: footerLoader.modelInterface\n        }",
     "        PictureActions {\n            modelInterface: footerLoader.modelInterface\n        }"),
])

(root / "components/Picture.qml").write_text('''import QtQuick
import Qt5Compat.GraphicalEffects
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as KQCAddons
import org.kde.notificationmanager as NotificationManager
import plasma.applet.org.kde.plasma.notifications as Notifications
import "../global" as Shared

Item {
    id: picture

    property ModelInterface modelInterface
    readonly property bool shown: modelInterface.notificationType !== NotificationManager.Notifications.JobType && modelInterface.urls.length > 0
    readonly property alias menuOpen: fileMenu.visible
    readonly property alias dragging: dragArea.dragging

    visible: shown
    implicitHeight: thumbnailer.busy || thumbnailer.hasPreview ? 150 : 72

    Notifications.FileMenu {
        id: fileMenu
        url: thumbnailer.url
        visualParent: dragArea
        onActionTriggered: action => picture.modelInterface.fileActionInvoked(action)
    }

    Notifications.Thumbnailer {
        id: thumbnailer
        url: picture.shown ? picture.modelInterface.urls[0] : ""
        size: Qt.size(Shared.Globals.popupWidth * 2, Shared.Globals.popupWidth * 2)
    }

    Rectangle {
        id: rounded
        anchors.fill: parent
        radius: 14
        color: "#242424"
    }

    Item {
        anchors.fill: parent
        visible: thumbnailer.hasPreview
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: rounded
        }

        KQCAddons.QImageItem {
            readonly property real cover: nativeWidth > 0 && nativeHeight > 0 ? Math.max(parent.width / nativeWidth, parent.height / nativeHeight) : 0
            anchors.centerIn: parent
            width: Math.ceil(nativeWidth * cover)
            height: Math.ceil(nativeHeight * cover)
            image: thumbnailer.image
            smooth: true
        }
    }

    Kirigami.Icon {
        id: fileIcon
        anchors.centerIn: parent
        width: 40
        height: 40
        source: !thumbnailer.busy && !thumbnailer.hasPreview ? thumbnailer.iconName : ""
    }

    DraggableFileArea {
        id: dragArea
        anchors.fill: parent
        dragParent: fileIcon
        dragPixmapSize: 64
        dragImage: thumbnailer.hasPreview ? thumbnailer.image : thumbnailer.iconName
        dragUrl: thumbnailer.url
        onActivated: picture.modelInterface.openUrl(thumbnailer.url)
        onContextMenuRequested: pos => fileMenu.open(pos.x, pos.y)
    }
}
''')
(root / "components/PictureActions.qml").write_text('''import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import plasma.applet.org.kde.plasma.notifications as Notifications

RowLayout {
    id: row

    property ModelInterface modelInterface
    readonly property alias menuOpen: fileMenu.visible

    spacing: 8

    Notifications.FileMenu {
        id: fileMenu
        url: row.modelInterface.urls[0]
        visualParent: menuButton
        onActionTriggered: action => row.modelInterface.fileActionInvoked(action)
    }

    ActionContainer {
        Layout.fillWidth: true
        visible: row.modelInterface.actionNames.length > 0 || row.modelInterface.hasReplyAction
        modelInterface: row.modelInterface
    }

    PlasmaComponents3.Button {
        id: menuButton
        text: "Mais opções"
        checkable: true
        onPressedChanged: {
            if (pressed) {
                checked = Qt.binding(() => fileMenu.visible);
                fileMenu.open(-1, -1);
            }
        }
    }

    Item {
        Layout.fillWidth: true
        visible: row.modelInterface.actionNames.length === 0 && !row.modelInterface.hasReplyAction
    }
}
''')
(root / "global/qmldir").write_text("singleton Globals Globals.qml\nPulseAudio PulseAudio.qml\n")

for path in root.rglob("*.qml"):
    text = path.read_text()
    text, found = re.subn(r"\bNotifications(Applet)?\.Globals\b", "Shared.Globals", text)
    if found and '"../global" as Shared' not in text:
        up = "../" * (len(path.relative_to(root).parts) - 1)
        text = re.sub(r"^import ", f'import "{up}global" as Shared\nimport ', text, count=1, flags=re.M)
    path.write_text(text)
PY

new="$work/package"
mkdir -p "$new/contents/ui"
cp -r "$work/raw/." "$new/contents/ui/"
rm -f "$new/contents/ui/qmldir"
if [[ -f $work/raw/main.xml ]]; then
    mkdir -p "$new/contents/config"
    cp "$work/raw/main.xml" "$new/contents/config/main.xml"
fi
qtplugininfo6 --full-json "$SO" > "$work/meta" 2>/dev/null || /usr/lib/qt6/bin/qtplugininfo --full-json "$SO" > "$work/meta" \
    || stock "metadados dos avisos nao encontrados"
python3 - "$work/meta" "$new/metadata.json" "$ID" <<'PY' || stock "metadados dos avisos nao encontrados"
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
use_applet "$ID"
