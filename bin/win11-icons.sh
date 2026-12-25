#!/usr/bin/env bash
# Icones no estilo do Windows 11 (Win11-icon-theme, de yeyushengfan258, GPL-3.0) em
# ~/.local/share/icons. Baixados num commit fixo, em vez de 35 mil arquivos dentro do repo.
set -euo pipefail

REPO=https://github.com/yeyushengfan258/Win11-icon-theme.git
COMMIT=a5b460a407da143b32f19a503d7fcebb3edf2371
DESTINO="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
MARCA="$DESTINO/Win11-dark/.dotfiles-$COMMIT-v5"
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
# Botao do menu com o logo do Arch no lugar do logo do Windows, com folga em volta para ficar
# do tamanho dos outros icones da barra.
arch="$tmp/arch.svg"
cat > "$arch" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="-20 -20 296 296"><path fill="#1793d1" fill-rule="evenodd" d="m127.98 12.07c-10.316 25.309-16.543 41.855-28.031 66.41 7.043 7.4609 15.691 16.156 29.734 25.977-15.098-6.207-25.395-12.445-33.094-18.918-14.703 30.68-37.742 74.391-84.492 158.39 36.746-21.219 65.23-34.293 91.773-39.289-1.1406-4.8945-1.7852-10.195-1.7422-15.734l0.042969-1.1719c0.58203-23.551 12.828-41.645 27.336-40.418 14.508 1.2266 25.781 21.316 25.199 44.867-0.10938 4.4219-0.60938 8.6914-1.4805 12.641 26.258 5.1328 54.438 18.18 90.684 39.105-7.1484-13.156-13.527-25.016-19.621-36.316-9.5938-7.4336-19.605-17.117-40.023-27.594 14.035 3.6406 24.082 7.8516 31.914 12.555-61.941-115.32-66.957-130.66-88.199-180.5z"/></svg>
SVG
for tema in Win11 Win11-dark; do
    for menu in "$DESTINO/$tema"/*/*/start-here{,-symbolic,-kde,-kde-symbolic,-kde-plasma,-kde-plasma-symbolic}.svg; do
        [[ -e $menu || -L $menu ]] || continue
        rm -f "$menu"
        cp "$arch" "$menu"
    done
done
for tema in Win11 Win11-dark; do
    rm -f "$DESTINO/$tema/apps/scalable/org.kde.dolphin.svg"
    cp "${DOTFILES_DIR:-$HOME/.dotfiles}/vendor/win11-icons/org.kde.dolphin.svg" "$DESTINO/$tema/apps/scalable/"
done
: > "$MARCA"
