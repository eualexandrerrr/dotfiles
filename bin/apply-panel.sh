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
barra.opacity = "opaque";
barra.addWidget("org.kde.plasma.panelspacer");
barra.addWidget("org.kde.plasma.kickoff");
var tarefas = barra.addWidget("org.kde.plasma.icontasks");
tarefas.currentConfigGroup = ["General"];
tarefas.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:google-chrome.desktop",
    "applications:discord.desktop",
    "applications:code-oss.desktop"
]);
tarefas.writeConfig("fill", false);
tarefas.writeConfig("indicateAudioStreams", false);
barra.addWidget("org.kde.plasma.panelspacer");
barra.addWidget("org.kde.plasma.systemtray");
barra.addWidget("org.kde.plasma.digitalclock");
barra.addWidget("org.kde.plasma.showdesktop");
if (tarefas && barra.widgetIds.length >= 7) {
    for (var i = 0; i < antigos.length; i++) antigos[i].remove();
    print("barra montada");
} else {
    barra.remove();
}
JS
)

[[ "$(plasma "$js")" == *"barra montada"* ]] || { printf 'apply-panel: o Plasma nao montou a barra\n' >&2; exit 1; }
mkdir -p "$ESTADO"
: > "$FEITO"
