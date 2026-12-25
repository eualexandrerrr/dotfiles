#!/usr/bin/env bash
# Poe o papel de parede do repo no Plasma: a arte deitada no monitor principal e a em pe no
# monitor girado.
set -uo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
DEITADA="$DOTFILES_DIR/wallpaper/Andromeda_landscape.jpg"
EM_PE="$DOTFILES_DIR/wallpaper/Andromeda_portrait.jpg"
[[ -f $DEITADA && -f $EM_PE ]] || exit 0

# A tela de bloqueio usa a mesma arte. O kscreenlocker le isto a cada bloqueio.
if command -v kwriteconfig6 >/dev/null 2>&1; then
    kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.image
    kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image \
        --group General --key Image "file://$DEITADA"
fi

command -v qdbus6 >/dev/null 2>&1 || exit 0

# O plasma-apply-wallpaperimage poe a mesma imagem em tudo. Pra separar por monitor e
# preciso falar com cada containment, e isso so existe na API de script do plasmashell:
# o desktop girado tem altura maior que largura, e e esse que recebe a arte em pe.
# Monitor desligado nao tem medida: ai vale o numero, porque a tela 0 e sempre a principal.
js=$(cat <<JS
var deitada = "file://$DEITADA";
var em_pe = "file://$EM_PE";
for (var i = 0; i < desktops().length; i++) {
    var d = desktops()[i];
    var geo = screenGeometry(d.screen);
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    var ligada = geo && geo.width > 0;
    d.writeConfig("Image", (ligada ? geo.height > geo.width : d.screen != 0) ? em_pe : deitada);
    d.writeConfig("FillMode", 2);
}
JS
)
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$js" >/dev/null 2>&1
exit 0
