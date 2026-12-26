#!/usr/bin/env bash
set -uo pipefail

ID=org.kde.plasma.icontasks
SO=/usr/lib/qt6/plugins/plasma/applets/org.kde.plasma.taskmanager.so
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
PACKAGE="$DATA/plasma/plasmoids/$ID"
PLUGIN="$HOME/.local/lib/qt6/plugins/plasma/applets/$ID.so"
LOCALE="$DATA/locale/pt_BR/LC_MESSAGES/plasma_applet_$ID.mo"
STAMP="$PACKAGE/.stamp"
SELF="$(readlink -f "$0")"
HERE="$(dirname "$SELF")"

stock() {
    [[ -d $PACKAGE ]] && rm -r -- "$PACKAGE"
    printf 'apply-taskbar-preview: %s; barra original mantida\n' "$1" >&2
    exit 1
}

[[ -f $SO ]] || stock "plugin da barra nao encontrado"
CARD="$HERE/../widgets/taskbar/ToolTipInstance.qml"
stamp="$(cat "$SO" "$HERE/dump-plasma-applet.cpp" "$CARD" "$SELF" | sha256sum | cut -d' ' -f1)"
[[ ${1:-} != --force && -f $STAMP && -L $PLUGIN && "$(<"$STAMP")" == "$stamp" ]] && exit 0

work="$(mktemp -d)"
trap 'rm -r -- "$work"' EXIT
g++ -O1 -fPIC "$HERE/dump-plasma-applet.cpp" -o "$work/dump" \
    $(pkg-config --cflags --libs Qt6Core) 2>"$work/log" || stock "nao compilou o extrator"
"$work/dump" "$SO" :/qt/qml/plasma/applet/org/kde/plasma/taskmanager "$work/raw" \
    || stock "nao consegui extrair a barra instalada"

src="$work/raw"
[[ -f $src/main.qml && -f $src/main.xml && -f $src/ToolTipDelegate.qml ]] || stock "a barra mudou de estrutura"

python3 - "$src" <<'PY' || stock "a barra mudou e o ajuste nao encaixa"
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])
unit = "Kirigami.Units.gridUnit"


def patch(name, pairs):
    path = root / name
    text = path.read_text()
    for old, new in pairs:
        if old not in text:
            sys.exit(f"{name}: {old}")
        text = text.replace(old, new)
    path.write_text(text)


patch("ToolTipDelegate.qml", [
    (f"tooltipInstanceMaximumWidth: {unit} * 16", f"tooltipInstanceMaximumWidth: {unit} * 12"),
    ("asynchronous: true", "asynchronous: false"),
    (f"spacing: Plasmoid.configuration.showToolTips ? {unit} : 0", "spacing: 0"),
    ("groupToolTipListView.currentItem?.implicitHeight ?? toolTipDelegate.tooltipInstanceMaximumWidth",
     "Math.max(groupToolTipListView.currentItem?.implicitHeight ?? 0, groupToolTipListView.contentItem.childrenRect.height)"),
    (f"(toolTipDelegate.tooltipInstanceMaximumWidth + {unit}) - {unit}", "toolTipDelegate.tooltipInstanceMaximumWidth"),
])
patch("Task.qml", [
    ("            active: task.highlighted\n", "            active: false\n            scale: task.highlighted ? 1.14 : 1\n\n            Behavior on scale {\n                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }\n            }\n"),
])
patch("TaskBadgeOverlay.qml", [
    ("        id: badgeRect\n", '        id: badgeRect\n\n        customColor: "#b01c2b"\n        customTextColor: "#ffffff"\n        background: Rectangle {\n            radius: height / 2\n            color: badgeRect.customColor\n        }\n        contentItem: Text {\n            text: badgeRect.text\n            color: badgeRect.customTextColor\n            font: badgeRect.font\n            renderType: Text.NativeRendering\n            horizontalAlignment: Text.AlignHCenter\n            verticalAlignment: Text.AlignVCenter\n        }\n        implicitWidth: Math.max(implicitHeight, implicitContentWidth + (text.length > 1 ? 6 : 0))\n        implicitHeight: font.pixelSize + 4\n'),
    ("padding: Math.floor(root.badgeScaleFactor * 2)", "padding: 0"),
    ("font.pointSize: Math.floor((Kirigami.Theme.smallFont.pointSize * root.badgeScaleFactor))",
     "font.pixelSize: Math.max(11, Math.round(root.height * 0.34))\n        font.weight: Font.Bold"),
])

for path in root.glob("*.qml"):
    text = path.read_text()
    imports = ""
    for script in ("LayoutMetrics", "TaskTools"):
        if f"TaskManagerApplet.{script}." in text:
            text = text.replace(f"TaskManagerApplet.{script}.", f"{script}.")
            if not re.search(rf"^import .* as {script}$", text, re.M):
                imports += f'import "{script}.js" as {script}\n'
    if imports:
        text = re.sub(r"^import ", imports + "import ", text, count=1, flags=re.M)
    path.write_text(text)
PY

new="$work/package"
mkdir -p "$new/contents/config" "$new/contents/ui"
cp -r "$src/." "$new/contents/ui/"
cp "$CARD" "$new/contents/ui/ToolTipInstance.qml"
rm -f "$new/contents/ui/qmldir"
cp "$src/main.xml" "$new/contents/config/main.xml"
cp "$src/config.qml" "$new/contents/config/config.qml"
python3 - "/usr/share/plasma/plasmoids/$ID/metadata.json" "$new/metadata.json" "$ID" <<'PY' || stock "metadados da barra nao encontrados"
import json
import sys

data = json.load(open(sys.argv[1]))
data.pop("X-Plasma-RootPath", None)
data["KPlugin"]["Id"] = sys.argv[3]
json.dump(data, open(sys.argv[2], "w"), ensure_ascii=False, indent=4)
PY
printf '%s\n' "$stamp" > "$new/.stamp"

mkdir -p "$(dirname "$PACKAGE")" "$(dirname "$PLUGIN")" "$(dirname "$LOCALE")"
ln -sfn "$SO" "$PLUGIN"
ln -sfn /usr/share/locale/pt_BR/LC_MESSAGES/plasma_applet_org.kde.plasma.taskmanager.mo "$LOCALE"
[[ -d $PACKAGE ]] && rm -r -- "$PACKAGE"
mv "$new" "$PACKAGE"
