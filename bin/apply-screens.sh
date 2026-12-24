#!/usr/bin/env bash
# Reforca a config de monitor no login: taxa, rotacao, posicao e qual tela e primaria.
#
# Quem aplica e o kscreen-doctor, do Plasma. Ele nao sabe qual conector e qual tela: isso vem
# do bin/monitor.sh, que resolve pela marca no EDID.
#
# Cada monitor vai no teto real dele (ver Modes: no kscreen-doctor -o -- nao adianta pedir
# mais que isso): o ASUS em 2560x1440@180 (DisplayPort; cai pra 144 se
# o cabo nao der) e o LG em 1920x1080@144 (143,98 real), que e o
# preferred dele. O LG fica girado a esquerda, entao ocupa 1080x1920 e empurra o ASUS pra
# x=1080; o y=240 alinha o centro dos dois.
#
# Idempotente e silencioso: nao imprime nada quando ja esta certo, so age quando falta.
set -uo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"

for _v in XDG_SESSION_TYPE WAYLAND_DISPLAY DISPLAY; do
    [[ -n ${!_v:-} ]] && continue
    _val="$(/usr/bin/systemctl --user show-environment 2>/dev/null | sed -n "s/^$_v=//p" | head -1)"
    [[ -n $_val ]] && export "$_v=$_val"
done
unset _v _val

PRINC_W=2560; PRINC_H=1440; PRINC_HZ=180; PRINC_X=1080; PRINC_Y=240
VERT_W=1920;  VERT_H=1080;  VERT_HZ=144;  VERT_X=0;     VERT_Y=0

command -v kscreen-doctor >/dev/null 2>&1 || exit 0
principal="$("$DOTFILES_DIR/bin/monitor.sh" principal 2>/dev/null)"
vertical="$("$DOTFILES_DIR/bin/monitor.sh" vertical 2>/dev/null)"
[[ -n $principal && -n $vertical ]] || exit 0

modos="$(kscreen-doctor -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g')"
[[ -n $modos ]] || exit 0
grep -qE "${PRINC_W}x${PRINC_H}@(179|180)" <<<"$modos" || PRINC_HZ=144

kscreen-doctor \
    "output.$vertical.mode.${VERT_W}x${VERT_H}@${VERT_HZ}" \
    "output.$vertical.rotation.left" \
    "output.$vertical.position.$VERT_X,$VERT_Y" \
    "output.$vertical.priority.2" \
    "output.$principal.mode.${PRINC_W}x${PRINC_H}@${PRINC_HZ}" \
    "output.$principal.position.$PRINC_X,$PRINC_Y" \
    "output.$principal.priority.1" \
    >/dev/null 2>&1
exit 0
