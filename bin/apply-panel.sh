#!/usr/bin/env bash
# Barra de tarefas embaixo: menu e icones no centro, painel rapido, relogio e bandeja a direita. Monta uma vez por maquina; --force monta de novo.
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

"$(dirname "$(readlink -f "$0")")/apply-widgets.sh"
avisos=org.kde.plasma.notifications
"$(dirname "$(readlink -f "$0")")/apply-notifications.sh" && [[ -d "${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/$avisos.expressive" ]] && avisos+=.expressive

js=$(cat <<'JS'
function semMidia(bandeja) {
    bandeja.currentConfigGroup = ["General"];
    bandeja.writeConfig("extraItems", String(bandeja.readConfig("extraItems")).split(",").filter(id => id && id !== "org.kde.plasma.mediacontroller" && id.indexOf("org.kde.plasma.notifications") !== 0).concat("AVISOS"));
}
var antigos = panels();
var barra = new Panel;
barra.location = "bottom";
barra.height = 48;
barra.lengthMode = "fill";
barra.hiding = "none";
barra.floating = false;
barra.opacity = "translucent";
barra.addWidget("org.kde.plasma.panelspacer");
barra.addWidget("org.kde.expressive.menu");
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
barra.addWidget("org.kde.expressive.quicksettings");
barra.addWidget("org.kde.expressive.casa");
barra.addWidget("org.kde.expressive.clock");
semMidia(barra.addWidget("org.kde.plasma.systemtray"));
barra.addWidget("org.kde.expressive.corner");
if (tarefas && barra.widgetIds.length >= 8) {
    for (var i = 0; i < antigos.length; i++) antigos[i].remove();
    print("barra montada");
} else {
    barra.remove();
}
JS
)
js="${js//AVISOS/$avisos}"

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
