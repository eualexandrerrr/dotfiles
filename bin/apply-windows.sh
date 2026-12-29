#!/usr/bin/env bash
set -uo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
ID=dotfiles-windows
destino="${XDG_DATA_HOME:-$HOME/.local/share}/kwin/scripts/$ID"

command -v kwriteconfig6 >/dev/null 2>&1 || exit 1

install -Dm644 "$DOTFILES_DIR/kwin/$ID/metadata.json" "$destino/metadata.json" || exit 1
install -Dm644 "$DOTFILES_DIR/kwin/$ID/contents/code/main.js" "$destino/contents/code/main.js" || exit 1

modelo="$(sed -n 's/^principal=//p' "$DOTFILES_DIR/screens.conf" | head -1)"
kwriteconfig6 --file kwinrc --group "Script-$ID" --key MainModel "${modelo##* }"
painel="$(sed -n 's/^vertical=//p' "$DOTFILES_DIR/screens.conf" | head -1)"
kwriteconfig6 --file kwinrc --group "Script-$ID" --key PanelModel "${painel##* }"
kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" true
kwriteconfig6 --file kwinrc --group Effect-overview --key BorderActivate 9
kwriteconfig6 --file kwinrc --group EdgeBarrier --key EdgeBarrier 0
kwriteconfig6 --file kwinrc --group EdgeBarrier --key CornerBarrier --type bool false

qdbus6 org.kde.KWin /KWin >/dev/null 2>&1 || exit 0

atalho() {
    busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel \
        setForeignShortcut asai 4 kwin "$1" KWin "$2" 1 "$3" >/dev/null
}

atalho "Show Desktop" "Espiar área de trabalho" 0
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$ID" >/dev/null 2>&1
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect overview >/dev/null 2>&1
for _ in $(seq 1 20); do
    [[ "$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded "$ID" 2>/dev/null)" == true ]] && break
    sleep 0.5
done
[[ "$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded "$ID" 2>/dev/null)" == true ]] || exit 1
sleep 1
atalho dotfiles-minimize-all "Minimizar tudo menos o RicePanel" 268435524
atalho dotfiles-minimize-all-alt "Minimizar tudo menos o RicePanel (Alt+D)" 134217796

qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
panels().forEach(function (barra) {
    barra.widgets("org.kde.plasma.showdesktop").forEach(function (w) {
        w.remove();
        barra.addWidget("org.kde.plasma.minimizeall");
    });
});' >/dev/null 2>&1 || true
