#!/usr/bin/env bash
# Barra de tarefas no estilo do Windows 11: embaixo, menu e icones no centro, bandeja e
# relogio a direita. Monta uma vez por maquina; --force monta de novo.
set -uo pipefail

ESTADO="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
FEITO="$ESTADO/panel-v1"
[[ ${1:-} != --force && -f $FEITO ]] && exit 0
command -v qdbus6 >/dev/null 2>&1 || exit 1

plasma() { qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$1" 2>/dev/null; }

for _ in $(seq 1 60); do
    [[ "$(plasma 'print("pronto " + panels().length)')" == *"pronto "[1-9]* ]] && break
    sleep 1
done

js=$(cat <<'JS'
var antigos = panels();
var barra = new Panel;
barra.location = "bottom";
barra.height = 48;
barra.lengthMode = "fill";
barra.hiding = "none";
barra.floating = false;
barra.opacity = "translucent";
barra.addWidget("org.kde.plasma.panelspacer");
var menu = barra.addWidget("org.kde.plasma.kickoff");
menu.currentConfigGroup = ["General"];
menu.writeConfig("showActionButtonCaptions", false);
menu.currentConfigGroup = [];
menu.writeConfig("popupWidth", 900);
menu.writeConfig("popupHeight", 780);
var tarefas = barra.addWidget("org.kde.plasma.icontasks");
tarefas.currentConfigGroup = ["General"];
tarefas.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:google-chrome.desktop",
    "applications:discord.desktop",
    "applications:termax.desktop",
    "applications:com.mitchellh.ghostty.desktop",
    "applications:code-oss.desktop"
]);
tarefas.writeConfig("iconSpacing", 1);
tarefas.writeConfig("fill", false);
tarefas.writeConfig("indicateAudioStreams", false);
barra.addWidget("org.kde.plasma.panelspacer");
var bandeja = barra.addWidget("org.kde.plasma.systemtray");
bandeja.currentConfigGroup = ["General"];
bandeja.writeConfig("hiddenItems", ["org.kde.plasma.mediacontroller"]);
var relogio = barra.addWidget("org.kde.plasma.digitalclock");
relogio.currentConfigGroup = ["Appearance"];
relogio.writeConfig("autoFontAndSize", false);
relogio.writeConfig("fontSize", 12);
relogio.writeConfig("fontWeight", 400);
var ponta = barra.addWidget("org.kde.plasma.minimizeall");
ponta.currentConfigGroup = ["General"];
ponta.writeConfig("icon", "tray-show-desktop-symbolic");
if (tarefas && barra.widgetIds.length >= 7) {
    for (var i = 0; i < antigos.length; i++) antigos[i].remove();
    print("barra montada");
} else {
    barra.remove();
}
JS
)

[[ "$(plasma "$js")" == *"barra montada"* ]] || { printf 'apply-panel: o Plasma nao montou a barra\n' >&2; exit 1; }
# Favoritos do menu: o Plasma guarda no kactivitymanagerd, nao na configuracao do widget.
favoritos() {
    local agente=org.kde.plasma.favorites.applications app
    local lig=(qdbus6 org.kde.ActivityManager /ActivityManager/Resources/Linking)
    for app in preferred://browser org.kde.kontact.desktop applications:org.kde.kontact.desktop; do
        "${lig[@]}" org.kde.ActivityManager.ResourcesLinking.UnlinkResourceFromActivity "$agente" "$app" :global
    done
    for app in google-chrome org.kde.dolphin discord code-oss termax com.mitchellh.ghostty obsidian \
        org.kde.spectacle org.kde.gwenview mpv org.kde.plasma-systemmonitor org.kde.discover systemsettings; do
        "${lig[@]}" org.kde.ActivityManager.ResourcesLinking.LinkResourceToActivity \
            "$agente" "applications:$app.desktop" :global
    done
}
favoritos >/dev/null 2>&1 || true

mkdir -p "$ESTADO"
: > "$FEITO"
