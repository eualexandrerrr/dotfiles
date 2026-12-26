#!/usr/bin/env bash
set -uo pipefail

CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
STORE="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/looks"
FILES=(kdeglobals kwinrc plasmarc kcminputrc plasmashellrc plasma-org.kde.plasma.desktop-appletsrc
    ksplashrc kscreenlockerrc breezerc auroraerc unionrc krunnerrc plasmanotifyrc
    gtk-3.0/settings.ini gtk-3.0/gtk.css gtk-3.0/colors.css
    gtk-4.0/settings.ini gtk-4.0/gtk.css gtk-4.0/colors.css xsettingsd/xsettingsd.conf
    environment.d/50-dotfiles.conf fontconfig/fonts.conf)

usage() {
    printf 'uso: desktop-look.sh save|restore <nome>  |  desktop-look.sh list\n' >&2
    exit 2
}

name="${2:-}"
[[ $name =~ ^[a-z0-9-]*$ ]] || usage
case "${1:-}" in
    list)
        /usr/bin/ls -1 "$STORE" 2>/dev/null
        ;;
    save)
        [[ -n $name ]] || usage
        [[ -e $STORE/$name ]] && { printf 'ja existe: %s\n' "$STORE/$name"; exit 0; }
        mkdir -p "$STORE/$name"
        for file in "${FILES[@]}"; do
            [[ -f $CONFIG/$file ]] || continue
            mkdir -p "$STORE/$name/$(dirname "$file")"
            cp -L --preserve=mode "$CONFIG/$file" "$STORE/$name/$file"
        done
        printf 'guardado em %s\n' "$STORE/$name"
        ;;
    restore)
        [[ -n $name && -d $STORE/$name ]] || usage
        /usr/bin/systemctl --user stop plasma-plasmashell.service
        for file in "${FILES[@]}"; do
            if [[ -f $STORE/$name/$file ]]; then
                mkdir -p "$CONFIG/$(dirname "$file")"
                cat "$STORE/$name/$file" > "$CONFIG/$file"
            elif [[ -f $CONFIG/$file && ! -L $CONFIG/$file ]]; then
                mv "$CONFIG/$file" "$CONFIG/$file.before-$name"
            fi
        done
        printf '%s\n' "$name" > "$STORE/../look"
        case "$name" in
            expressive*) "$(dirname "$(readlink -f "$0")")/apply-screens-look.sh" ;;
            *) "$(dirname "$(readlink -f "$0")")/apply-screens-look.sh" --remove ;;
        esac
        qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1
        for signal in 0 1 2 3 4 5; do
            dbus-send --session --type=signal /KGlobalSettings \
                org.kde.KGlobalSettings.notifyChange int32:"$signal" int32:0
        done
        /usr/bin/systemctl --user reset-failed plasma-plasmashell.service 2>/dev/null
        /usr/bin/systemctl --user start plasma-plasmashell.service
        printf 'visual %s de volta; programas ja abertos mudam ao reabrir\n' "$name"
        ;;
    *) usage ;;
esac
