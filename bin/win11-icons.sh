#!/usr/bin/env bash
# Icones no estilo do Windows 11 (Win11-icon-theme, de yeyushengfan258, GPL-3.0) em
# ~/.local/share/icons. Baixados num commit fixo, em vez de 35 mil arquivos dentro do repo.
set -euo pipefail

REPO=https://github.com/yeyushengfan258/Win11-icon-theme.git
COMMIT=a5b460a407da143b32f19a503d7fcebb3edf2371
DESTINO="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
MARCA="$DESTINO/Win11-dark/.dotfiles-$COMMIT-v3"
[[ -f $MARCA ]] && exit 0

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git -C "$tmp" init -q
git -C "$tmp" fetch -q --depth 1 "$REPO" "$COMMIT"
git -C "$tmp" checkout -q FETCH_HEAD
mkdir -p "$DESTINO"
bash "$tmp/install.sh" -d "$DESTINO" -n Win11 >/dev/null

# O que faltar no escuro cai no claro do mesmo pacote e depois no Breeze escuro; de fabrica
# cairia no Breeze claro, preto sobre preto.
sed -i 's/^Inherits=.*/Inherits=Win11,breeze-dark,hicolor/' "$DESTINO/Win11-dark/index.theme"

# Nos tamanhos pequenos o pacote usa contorno branco; o Explorer mostra tudo colorido.
# Sem a versao pequena, o KDE reduz a colorida.
for tema in Win11 Win11-dark; do
    for grupo in places devices mimes; do
        for colorido in "$DESTINO/Win11/$grupo/scalable"/*.svg; do
            [[ -e $colorido ]] || continue
            rm -f "$DESTINO/$tema/$grupo"/{16,22,24}/"${colorido##*/}"
        done
    done
    # O Discord tem icone proprio no pacote dele, igual ao do Windows.
    rm -f "$DESTINO/$tema/apps"/*/discord.svg
    # O ghostty e o terminal da barra; entra com o icone de terminal do pacote.
    [[ -d $DESTINO/$tema/apps/scalable ]] \
        && ln -sf utilities-terminal.svg "$DESTINO/$tema/apps/scalable/com.mitchellh.ghostty.svg"
    rm -f "$DESTINO/$tema/icon-theme.cache"
done

# Lateral do Dolphin como a do Explorer: cada local com a propria forma, e nao uma pasta
# colorida. So nos tamanhos pequenos; a casa e a seta nao existem no pacote.
W="$DESTINO/Win11"
casa="$tmp/casa.svg" seta="$tmp/seta.svg"
cat > "$casa" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><path fill="#e8e8e8" d="M3 7.2 8 2.8l5 4.4V14a.8.8 0 0 1-.8.8H3.8A.8.8 0 0 1 3 14z"/><path fill="#0078d4" d="M6.4 9.6h3.2v5.2H6.4z"/><path fill="#f7894a" d="M8 1 .9 7.2l1.2 1.4L8 3.5l5.9 5.1 1.2-1.4z"/></svg>
SVG
cat > "$seta" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><path fill="none" stroke="#1fc28b" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" d="M8 1.6v9M4.2 7.2 8 11l3.8-3.8M2.6 14.2h10.8"/></svg>
SVG
pequeno() {
    local desenho="$1" grupo="$2" nome tema tam; shift 2
    for tema in Win11 Win11-dark; do
        for tam in 16 22 24; do
            mkdir -p "$DESTINO/$tema/$grupo/$tam"
            for nome in "$@"; do
                rm -f "$DESTINO/$tema/$grupo/$tam/$nome.svg"
                cp -L "$desenho" "$DESTINO/$tema/$grupo/$tam/$nome.svg"
            done
        done
    done
}
pequeno "$casa" places user-home go-home folder-home
pequeno "$seta" places folder-download folder-downloads
pequeno "$W/apps/scalable/desktop.svg" places user-desktop folder-desktop
pequeno "$W/mimes/scalable/text-x-generic.svg" places folder-documents
pequeno "$W/apps/scalable/com.deepin.Music.svg" places folder-music folder-sound
pequeno "$W/apps/scalable/com.endlessm.photos.svg" places folder-pictures folder-images
pequeno "$W/mimes/scalable/video-x-generic.svg" places folder-videos folder-video
pequeno "$W/apps/scalable/network-workgroup.svg" places network-workgroup folder-network folder-remote
pequeno "$W/apps/scalable/drive-removable-media.svg" devices drive-harddisk drive-harddisk-root drive-removable-media
: > "$MARCA"
