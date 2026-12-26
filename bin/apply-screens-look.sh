#!/usr/bin/env bash
set -uo pipefail

HERE="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
SOURCE="$HERE/screens"
DATA="${SCREENS_TARGET:-${XDG_DATA_HOME:-$HOME/.local/share}}"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
QML="${SCREENS_QML:-$HOME/.local/lib/qt6/qml}"
UNITS="$CONFIG/systemd/user"
SERVICE="$DATA/dbus-1/services/org.kde.LogoutPrompt.service"
LOGIN=/etc/sddm.conf.d/10-dotfiles.conf
mode="${1:-all}"

login_theme() {
    [[ -f $LOGIN ]] && sudo -n sed -i "s/^Current=.*/Current=$1/" "$LOGIN"
}

reload() {
    /usr/bin/systemctl --user daemon-reload
    dbus-send --session --dest=org.freedesktop.DBus --type=method_call / org.freedesktop.DBus.ReloadConfig
}

if [[ $mode == --remove ]]; then
    for file in "$SERVICE" "$UNITS/plasma-plasmashell.service.d/screens-look.conf" \
        "$UNITS/plasma-kwin_wayland.service.d/screens-look.conf"; do
        [[ -f $file ]] && rm -- "$file"
    done
    reload
    login_theme breeze
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -r -- "$work"' EXIT
cp -r "$SOURCE/common" "$work/common"
python3 -I - "$HERE/vendor/material-symbols/symbols.json" "$work/common" <<'PY' || exit 1
import json
import re
import sys
from pathlib import Path

paths = json.loads(Path(sys.argv[1]).read_text())["paths"]
common = Path(sys.argv[2])
wanted = set()
for file in common.parents[0].rglob("*.qml"):
    wanted |= set(re.findall(r'"([a-z0-9_]+)"', file.read_text()))
for file in Path(sys.argv[1]).parents[2].joinpath("screens").rglob("*.qml"):
    wanted |= set(re.findall(r'"([a-z0-9_]+)"', file.read_text()))
icons = common / "icons"
icons.mkdir()
for name in wanted & paths.keys():
    (icons / f"expressive-{name}.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#f3f3f3" d="{paths[name]}"/></svg>\n')
PY

place() {
    local source="$1" target="$2" common="$3" new
    mkdir -p "$(dirname "$target")"
    new="$(mktemp -d "$(dirname "$target")/.new-XXXXXX")"
    chmod 755 "$new"
    cp -r "$source/." "$new/"
    cp -r "$work/common" "$new/$common"
    [[ -d $target ]] && rm -r -- "$target"
    mv "$new" "$target"
}

if [[ $mode != --login ]]; then
place "$SOURCE/shell" "$DATA/plasma/shells/org.kde.expressive.shell" contents/common
place "$SOURCE/switcher" "$DATA/kwin/tabbox/org.kde.expressive.switcher" contents/common
place "$SOURCE/osd" "$QML/org/kde/plasma/workspace/osd" common
ln -s /usr/lib/qt6/qml/org/kde/plasma/workspace/osd/libplasmashell_osd.so "$QML/org/kde/plasma/workspace/osd/"
mkdir -p "$DATA/plasma/look-and-feel/org.kde.expressive.splash"
cp -r "$SOURCE/splash/." "$DATA/plasma/look-and-feel/org.kde.expressive.splash/"
[[ -n ${SCREENS_TARGET:-} ]] && exit 0

mkdir -p "$DATA/dbus-1/services"
mkdir -p "$UNITS/plasma-plasmashell.service.d" "$UNITS/plasma-kwin_wayland.service.d"
printf '[Service]\nEnvironment=QML_IMPORT_PATH=%%h/.local/lib/qt6/qml\n' > "$UNITS/plasma-plasmashell.service.d/screens-look.conf"
printf '[Service]\nEnvironment=PLASMA_DEFAULT_SHELL=org.kde.expressive.shell\n' > "$UNITS/plasma-kwin_wayland.service.d/screens-look.conf"
printf '[D-BUS Service]\nName=org.kde.LogoutPrompt\nExec=/usr/bin/env PLASMA_DEFAULT_SHELL=org.kde.expressive.shell /usr/lib/ksmserver-logout-greeter\n' \
    > "$SERVICE"
kwriteconfig6 --file ksplashrc --group KSplash --key Theme org.kde.expressive.splash
kwriteconfig6 --file ksplashrc --group KSplash --key Engine KSplashQML
kwriteconfig6 --file kwinrc --group TabBox --key LayoutName org.kde.expressive.switcher
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1
reload
fi

themes=/usr/share/sddm/themes
if [[ -d $themes ]] && sudo -n true 2>/dev/null; then
    cp -r "$SOURCE/login" "$work/login"
    cp -r "$work/common" "$work/login/common"
    sudo -n rm -rf "$themes/expressive"
    sudo -n cp -r --no-preserve=mode,ownership "$work/login" "$themes/expressive"
    sudo -n mkdir -p /usr/share/fonts/google-sans-flex
    sudo -n cp -r --no-preserve=mode,ownership "$HERE/vendor/google-sans-flex/." /usr/share/fonts/google-sans-flex/
    sudo -n fc-cache /usr/share/fonts >/dev/null 2>&1
    login_theme expressive
else
    printf 'apply-screens-look: sem sudo, a tela de login ficou para depois\n' >&2
fi
