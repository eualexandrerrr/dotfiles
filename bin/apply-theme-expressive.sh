#!/usr/bin/env bash
set -uo pipefail

command -v kwriteconfig6 >/dev/null 2>&1 || exit 0
DOTFILES_DIR="$(dirname "$(dirname "$(readlink -f "$0")")")"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
set_key() { kwriteconfig6 --file "$1" --group "$2" --key "$3" "$4"; }

[[ -d "$HOME/.local/state/dotfiles/looks/windows11" ]] || "$DOTFILES_DIR/bin/desktop-look.sh" save windows11

mkdir -p "$DATA/fonts/google-sans-flex"
cp -u "$DOTFILES_DIR"/vendor/google-sans-flex/* "$DATA/fonts/google-sans-flex/"
fc-cache "$DATA/fonts" >/dev/null 2>&1
python3 -I "$DOTFILES_DIR/bin/expressive-icons.py" "$DOTFILES_DIR/vendor/material-symbols/symbols.json" "$DATA/icons/Expressive"
"$DOTFILES_DIR/bin/build-decoration.sh" && decoration=org.kde.expressive.frame || decoration=org.kde.breeze
"$DOTFILES_DIR/bin/build-dolphin-plugin.sh" || true

plasma-apply-colorscheme Expressive >/dev/null 2>&1
set_key kdeglobals Colors:View BackgroundAlternate 24,24,24,0
"$DOTFILES_DIR/bin/apply-monitor-colors.py"
set_key kdeglobals General ColorScheme Expressive
set_key kdeglobals General AccentColorFromWallpaper false
kwriteconfig6 --file kdeglobals --group General --key AccentColor --delete
set_key kdeglobals KDE contrast 0
set_key kdeglobals KDE frameContrast 0
set_key kdeglobals KDE widgetStyle Union
set_key kdeglobals KDE unionStyle expressive
set_key kdeglobals Icons Theme Expressive

face="Google Sans Flex"
set_key kdeglobals General font "$face,10.5,-1,5,50,0,0,0,0,0"
set_key kdeglobals General menuFont "$face,10.5,-1,5,50,0,0,0,0,0"
set_key kdeglobals General toolBarFont "$face,10,-1,5,50,0,0,0,0,0"
set_key kdeglobals General smallestReadableFont "$face,9,-1,5,50,0,0,0,0,0"
set_key kdeglobals WM activeFont "$face,10.5,-1,5,57,0,0,0,0,0"

plasma-apply-cursortheme --size 24 W11-Tail-Cursor-light >/dev/null 2>&1
set_key kcminputrc Mouse cursorTheme W11-Tail-Cursor-light

for gtk in "$CONFIG/gtk-3.0/settings.ini" "$CONFIG/gtk-4.0/settings.ini"; do
    set_key "$gtk" Settings gtk-theme-name Breeze-Dark
    set_key "$gtk" Settings gtk-icon-theme-name Expressive
    set_key "$gtk" Settings gtk-cursor-theme-name W11-Tail-Cursor-light
    set_key "$gtk" Settings gtk-font-name "$face 10.5"
done
gsettings set org.gnome.desktop.interface icon-theme Expressive 2>/dev/null
gsettings set org.gnome.desktop.interface font-name "$face 10.5" 2>/dev/null
gsettings set org.gnome.desktop.interface cursor-theme W11-Tail-Cursor-light 2>/dev/null

set_key kwinrc Plugins blurEnabled true
set_key kwinrc Effect-blur BlurStrength 11
set_key kwinrc Effect-blur NoiseStrength 2
set_key kwinrc Plugins contrastEnabled false
set_key kwinrc org.kde.kdecoration2 library "$decoration"
set_key kwinrc org.kde.kdecoration2 theme Expressive
set_key kwinrc org.kde.expressive Radius 12
set_key kwinrc org.kde.kdecoration2 ButtonsOnLeft ""
set_key kwinrc org.kde.kdecoration2 ButtonsOnRight IAX
set_key kwinrc Windows BorderlessMaximizedWindows false

set_key plasmarc Theme name expressive

while read -r panel; do
    kwriteconfig6 --file plasmashellrc --group PlasmaViews --group "$panel" --group Defaults --key panelOpacity 2
done < <(awk -F'[][]' '/^\[PlasmaViews\]\[Panel [0-9]+\]$/ { print $4 }' "$CONFIG/plasmashellrc" 2>/dev/null | sort -u)

for kind in 0 1 2 3 4 5; do
    dbus-send --session --type=signal /KGlobalSettings org.kde.KGlobalSettings.notifyChange int32:$kind int32:0
done
dbus-send --session --type=signal /KIconLoader org.kde.KIconLoader.iconChanged int32:0
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1

if /usr/bin/systemctl --user is-active --quiet plasma-plasmashell.service; then
    /usr/bin/systemctl --user reset-failed plasma-plasmashell.service
    /usr/bin/systemctl --user restart plasma-plasmashell.service
fi
