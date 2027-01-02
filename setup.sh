#!/usr/bin/env bash
# Reconfigura e recarrega os dotfiles. NAO instala pacote nenhum -- isso e o install.sh.
#
#   ~/.dotfiles/setup.sh                  tudo
#   ~/.dotfiles/setup.sh links chrome     so as etapas citadas
#   ~/.dotfiles/setup.sh --lista          mostra as etapas
#
set -uo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
export DOTFILES_DIR

GRN=$'\e[32m'; YEL=$'\e[33m'; BLU=$'\e[34m'; END=$'\e[0m'
FALHAS=()
N=0
TOTAL=0

log()   { N=$((N+1)); printf '\n%s==>%s [%d/%d] %s\n' "$BLU" "$END" "$N" "$TOTAL" "$*"; }
ok()    { printf '%s  ok%s %s\n' "$GRN" "$END" "$*"; }
warn()  { printf '%s  !!%s %s\n' "$YEL" "$END" "$*" >&2; }
falha() { printf '%s  !!%s %s\n' "$YEL" "$END" "$*" >&2; FALHAS+=("$*"); }

etapa_links() {
    log "links do stow"
    command -v stow >/dev/null 2>&1 || { falha "stow nao instalado"; return; }
    source "$DOTFILES_DIR/bin/links.sh"
    link_packages || falha "algum pacote nao foi linkado, veja o aviso acima"
    ok "$LINKS arquivos linkados"
}

etapa_home() {
    log "home enxuta"
    local removidas=0 d
    for d in Documentos Imagens Modelos "Músicas" "Público" "Vídeos" "Área de trabalho" \
             Documents Pictures Templates Music Public Videos Desktop; do
        [[ -d "$HOME/$d" ]] || continue
        [[ -f "$HOME/$d/.directory" && $(find "$HOME/$d" -mindepth 1 | wc -l) -eq 1 ]] && rm -f "$HOME/$d/.directory"
        rmdir "$HOME/$d" 2>/dev/null && removidas=$((removidas+1)) || falha "$d nao esta vazia, mantida"
    done
    mkdir -p "$HOME/Downloads" "$HOME/.local/share/desktop"

    ok "$removidas pasta(s) padrao removida(s)"
}

etapa_perfil() {
    log "avatar do usuario"
    local origem="$DOTFILES_DIR/profile/avatar.png"
    [[ -f $origem ]] || { falha "profile/avatar.png ausente"; return; }
    install -m 644 "$origem" "$HOME/.face"
    # O bloqueio e o menu leem do AccountsService, que recusa imagem acima de 1 MB.
    busctl call org.freedesktop.Accounts "/org/freedesktop/Accounts/User$(id -u)" \
        org.freedesktop.Accounts.User SetIconFile s "$HOME/.face" >/dev/null 2>&1 \
        || falha "avatar nao registrado no sistema"
    ok "~/.face (sddm e tela de bloqueio do Plasma)"
}

etapa_energia() {
    log "energia: nunca dormir, monitores em 5 min"
    bash "$DOTFILES_DIR/bin/power.sh" || falha "power.sh"

    # O power.sh cuida do lado systemd; daqui pra baixo e Plasma (kscreenlocker e powerdevil).
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        # O PC nunca bloqueia, nem com Meta+L: a ultima chave tira a acao de bloquear do Plasma.
        kwriteconfig6 --file kscreenlockerrc --group Daemon --key Autolock false
        kwriteconfig6 --file kscreenlockerrc --group Daemon --key LockOnResume false
        kwriteconfig6 --file kdeglobals --group "KDE Action Restrictions" --key action/lock_screen false
        ok "bloqueio de tela desligado, automatico e manual"

        local tela=(--file powerdevilrc --group AC --group Display)
        kwriteconfig6 "${tela[@]}" --key TurnOffDisplayWhenIdle true
        kwriteconfig6 "${tela[@]}" --key TurnOffDisplayIdleTimeoutSec 300
        kwriteconfig6 "${tela[@]}" --key DimDisplayWhenIdle false
        kwriteconfig6 --file powerdevilrc --group AC --group SuspendAndShutdown --key AutoSuspendAction 0
        ok "monitores apagam em 5 min, sem escurecer antes nem suspender"
    fi
}

etapa_teclado() {
    log "teclado: repeticao rapida"
    kwriteconfig6 --notify --file kcminputrc --group Keyboard --key KeyRepeat repeat
    kwriteconfig6 --notify --file kcminputrc --group Keyboard --key RepeatDelay 220
    kwriteconfig6 --notify --file kcminputrc --group Keyboard --key RepeatRate 50
    ok "220 ms para comecar, 50 letras por segundo"
}

etapa_atalhos() {
    log "atalhos de teclado do Plasma"
    # Nao entra no stow: o KDE reescreve o kglobalshortcutsrc sozinho quando um atalho muda,
    # e o symlink faria isso sujar o repo. O arquivo do repo e semente, nao espelho -- pra
    # atualizar a semente depois de mexer nos atalhos, copie a mao por cima do de plasma/estado.
    local semente="$DOTFILES_DIR/state/kglobalshortcutsrc"
    [[ -f $semente ]] || { falha "sem semente de atalhos no repo"; return; }

    if [[ -f $HOME/.config/kglobalshortcutsrc ]]; then
        ok "atalhos ja existem, semente do repo nao aplicada por cima"
    else
        cp "$semente" "$HOME/.config/kglobalshortcutsrc" \
            && ok "atalhos restaurados do repo" \
            || falha "nao consegui restaurar os atalhos"
    fi
}

etapa_audio() {
    log "audio: saida analogica 80%, HDMI 50%, mic 80%"
    bash "$DOTFILES_DIR/bin/audio.sh" || falha "audio.sh"
}

etapa_dns() {
    log "DNS criptografado"
    local sh="$DOTFILES_DIR/bin/dns-secure.sh"
    [[ -x $sh ]] || { falha "dns-secure.sh ausente"; return; }
    bash "$sh" || falha "dns-secure.sh"
}

etapa_projetos() {
    log "programas proprios em ~/Apps/desktop"
    bash "$DOTFILES_DIR/bin/desktop-repos.sh" \
        && ok "Termax, extensoes, RicePanel e Obscura no lugar" \
        || falha "faltou baixar algum programa; com o cofre restaurado rode: dot config projetos"
}

etapa_obscura() {
    log "Obscura: navegador das sessoes do Claude"
    local instalador="$HOME/Claude/ferramentas/obscura/instalar.sh"
    [[ -x $HOME/.local/share/obscura/obscura ]] && { ok "Obscura ja instalado"; return; }
    [[ -f $instalador && -d $HOME/Apps/desktop/Obscura ]] || { falha "Obscura ou ~/Claude nao clonado, fica para depois"; return; }
    command -v cargo >/dev/null 2>&1 || { falha "cargo ausente: o Obscura nao compila"; return; }
    bash "$instalador" \
        && ok "Obscura compilado, testado e instalado" \
        || falha "Obscura nao compilou, veja ~/.local/share/obscura/compilacao.log"
}

etapa_chrome() {
    log "Chrome: handler de link"

    # Link vindo de fora (Discord, RCode, terminal) tem de cair como aba na janela que ja
    # existe. Sem declarar http/https aqui, cada app resolve o handler por conta e algum
    # deles acaba abrindo janela nova.
    if command -v xdg-mime >/dev/null 2>&1; then
        local esquema
        for esquema in x-scheme-handler/http x-scheme-handler/https x-scheme-handler/about x-scheme-handler/unknown text/html application/xhtml+xml; do
            xdg-mime default google-chrome.desktop "$esquema" 2>/dev/null
        done
        xdg-settings set default-web-browser google-chrome.desktop 2>/dev/null
        ok "links abrem em aba do Chrome"
        if [[ -f /usr/share/applications/org.qbittorrent.qBittorrent.desktop ]]; then
            xdg-mime default org.qbittorrent.qBittorrent.desktop x-scheme-handler/magnet application/x-bittorrent 2>/dev/null \
                && ok "magnet e .torrent abrem no qBittorrent"
        fi
    else
        falha "xdg-mime nao instalado"
    fi

    # A pagina inicial customizada saiu em 09/09/2026: a politica gerenciada some junto, senao
    # o Chrome continua forcando um file:// que nao existe mais.
    local politica="/etc/opt/chrome/policies/managed/inicio.json"
    if [[ -f $politica ]]; then
        sudo rm -f "$politica" && ok "politica de pagina inicial removida"
    fi

    # A politica que forcava o enhanced-h264ify saiu em 10/09/2026: prendia o YouTube em
    # H.264, que nao tem 1440p, e o video ficava upscalado num monitor de 1440p. Trocar
    # nitidez por CPU tem que ser escolha na hora, pelo popup da extensao -- nao politica.
    local extensoes="/etc/opt/chrome/policies/managed/extensoes.json"
    if [[ -f $extensoes ]]; then
        sudo rm -f "$extensoes" && ok "politica de extensoes removida (h264ify nao e mais forcado)"
    fi

    local rice="$HOME/Apps/desktop/RiceExtension/scripts/instala-linux.sh"
    if [[ -x $rice ]]; then
        local raiz_rice="$HOME/Apps/desktop/RiceExtension"
        local chave_rice="$HOME/Claude/.secrets/rice-extension/chave.pem"
        [[ -f $chave_rice ]] && export RICE_CHAVE="$chave_rice"
        if [[ ! -f $raiz_rice/dist/Chrome/manifest.json ]]; then
            (cd "$raiz_rice" && npm ci --legacy-peer-deps --no-fund --no-audit && npm run build) >/dev/null 2>&1 \
                || falha "RiceExtension nao compilou"
        fi
        "$rice" && ok "RiceExtension instalada no Chrome" || falha "RiceExtension nao instalada (falta npm run build?)"
    fi

    local tchrome="$HOME/Apps/desktop/Termax-Chrome/instalar.sh"
    if [[ -x $tchrome ]]; then
        bash "$tchrome" && ok "Termax-Chrome instalada no Chrome e nas contas do Claude" || falha "Termax-Chrome nao instalada (cofre montado?)"
    fi
}

# Extensao que nao existe no Open VSX: baixa o .vsix do marketplace da Microsoft (uso pessoal)
# pra ~/.cache/dotfiles/vsix e instala do arquivo. O cache sobrevive ao format.
vsix_marketplace() {
    local id="$1" pub="${1%%.*}" nome="${1#*.}" dir="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/vsix"
    mkdir -p "$dir"
    [[ -s $dir/$id.vsix ]] || curl -fsSL --compressed -o "$dir/$id.vsix" \
        "https://marketplace.visualstudio.com/_apis/public/gallery/publishers/$pub/vsextensions/$nome/latest/vspackage" 2>/dev/null \
        || { rm -f "$dir/$id.vsix"; return 1; }
    code --install-extension "$dir/$id.vsix" >/dev/null 2>&1
}

etapa_vscode() {
    log "VS Code: pacote code-rcode do fork, extensoes"

    # O editor e o Code - OSS compilado do fork privado eualexandrerrr/vscode (branch rcode),
    # como pacote code-rcode do pacman. So recompila quando a branch mudou.
    bash "$DOTFILES_DIR/bin/vscode-build.sh" || falha "vscode-build.sh falhou"
    command -v code >/dev/null 2>&1 || { falha "code nao instalado, extensoes ficam pra depois"; return; }

    # settings.json e argv.json vem pelo stow (pacote vscode/). As extensoes vem do Open VSX,
    # uma por linha em vscode/extensions.txt; instala so o que falta.
    local instaladas faltam=0 ext
    instaladas="$(code --list-extensions 2>/dev/null | tr '[:upper:]' '[:lower:]')"
    while IFS= read -r ext; do
        [[ -z $ext || $ext == \#* ]] && continue
        grep -qx "${ext,,}" <<<"$instaladas" && continue
        if code --install-extension "$ext" >/dev/null 2>&1 || vsix_marketplace "$ext"; then
            faltam=$((faltam+1))
        else
            falha "extensao $ext nao instalou (nem Open VSX, nem .vsix do marketplace)"
        fi
    done <"$DOTFILES_DIR/vscode/extensions.txt"
    ok "$faltam extensao(oes) instalada(s), o resto ja estava"

    # Um lancador por projeto no menu, abrindo o .code-workspace de ~/Workspaces.
    bash "$DOTFILES_DIR/bin/vscode-workspaces.sh" || falha "vscode-workspaces.sh falhou"
}

etapa_claude() {
    log "settings do Claude Code"
    # A pasta mora no repo PRIVADO ~/Claude, nunca aqui: skills, comandos e settings sao
    # material dele, e este repositorio e publico. Sem o clone, a etapa avisa e segue.
    local fonte="${CLAUDE_CENTRAL:-$HOME/Claude/maquina}"
    local base="$fonte/settings.json"
    local destino="$HOME/.claude/settings.json"
    if [[ ! -d $fonte ]]; then
        falha "$fonte nao existe -- git clone git@github.com:eualexandrerrr/Claude.git ~/Claude"
        return
    fi
    [[ -f $base ]] || { falha "$base nao existe"; return; }
    command -v jq >/dev/null 2>&1 || { falha "jq nao instalado"; return; }
    mkdir -p "$HOME/.claude"
    [[ -f $destino ]] || printf '{}\n' >"$destino"
    local tmp
    tmp="$(mktemp)"
    # Merge, nunca substituicao: o Claude Code grava escolhas dele nesse arquivo (tema,
    # modelo) e um cp por cima apagaria tudo isso a cada setup.
    if jq -s '.[0] * .[1]' "$destino" "$base" >"$tmp" && [[ -s $tmp ]]; then
        mv "$tmp" "$destino"
        ok "remote control ligado no boot, chaves do repo aplicadas"
    else
        rm -f "$tmp"
        falha "merge do settings.json do Claude falhou"
    fi

    # Autorais dele: memoria global, statusline, comandos e skills proprias. Nao entram no
    # stow porque o ~/.claude e escrito pelo proprio Claude Code o tempo todo -- um symlink
    # ali some no primeiro save atomico. Copia por cima, que e o que o repo manda.
    local item
    for item in CLAUDE.md statusline.js mcp-doctor.js commands skills agents bin docs; do
        [[ -e "$fonte/$item" ]] || continue
        cp -aLu "$fonte/$item" "$HOME/.claude/" 2>/dev/null \
            && ok "~/.claude/$item" \
            || falha "~/.claude/$item nao copiado"
    done

    # Conta 2: tudo que nao e login aponta para a conta 1.
    local conta2="$HOME/.claude1"
    mkdir -p "$HOME/.claude/"{plugins,projects} "$conta2/projects"
    chmod 700 "$HOME/.claude" "$conta2"
    for item in agents bin commands docs mcp-doctor.js plugins skills statusline.js; do
        [[ -e $HOME/.claude/$item && ! -e $conta2/$item && ! -L $conta2/$item ]] || continue
        ln -s "$HOME/.claude/$item" "$conta2/$item" || falha "conta 2: $item nao ligado"
    done
    for item in CLAUDE.md settings.json; do
        [[ -e $conta2/$item ]] || cp "$HOME/.claude/$item" "$conta2/$item"
    done

    local mcp="$HOME/Claude/ferramentas/mcp-contas.mjs"
    if [[ -f $mcp ]]; then
        node "$mcp" aplicar \
            && ok "servidores MCP registrados nas duas contas" \
            || falha "servidores MCP: rode node $mcp aplicar"
    fi

    local mapa="$HOME/Claude/ferramentas/mapa-codigo/mapa"
    if [[ -f $mapa ]]; then
        mkdir -p "$HOME/.local/bin"
        ln -sfn "$mapa" "$HOME/.local/bin/mapa" && ok "comando mapa no lugar"
    fi

    python3 -ISE "$DOTFILES_DIR/bin/mcp-lazy-apply.py" \
        && ok "servidores MCP so ligam quando usados" \
        || falha "mcp-lazy-apply.py falhou"

    local memorias="$HOME/Claude/ferramentas/ligar-memorias.sh"
    if [[ -x $memorias ]]; then
        "$memorias" >/dev/null \
            && ok "memorias do Claude ligadas ao cofre" \
            || falha "memorias do Claude: rode $memorias"
    fi
}

CONSOLE_TIRAR=(quiet nvidia_drm.fbdev=1 nvidia_drm.fbdev=0 loglevel=3 rd.udev.log_level=3)
CONSOLE_POR=(
    fbcon=nodefer
    vt.global_cursor_default=0
    systemd.show_status=yes
    systemd.status_unit_format=name
    vt.default_red=0x1e,0xf3,0xa6,0xf9,0x89,0xf5,0x94,0xba,0x58,0xf3,0xa6,0xf9,0x89,0xf5,0x94,0xa6
    vt.default_grn=0x1e,0x8b,0xe3,0xe2,0xb4,0xc2,0xe2,0xc2,0x5b,0x8b,0xe3,0xe2,0xb4,0xc2,0xe2,0xad
    vt.default_blu=0x2e,0xa8,0xa1,0xaf,0xfa,0xe7,0xd5,0xde,0x70,0xa8,0xa1,0xaf,0xfa,0xe7,0xd5,0xc8
)

console_cmdline() {
    local entry antes depois p n=0
    sudo test -d /boot/loader/entries || { falha "systemd-boot nao encontrado; ajuste a cmdline na mao"; return; }
    while IFS= read -r entry; do
        antes="$(sudo grep -m1 -E '^options ' "$entry" 2>/dev/null)"
        [[ -n $antes ]] || continue
        depois=" $antes "
        for p in "${CONSOLE_TIRAR[@]}"; do depois="${depois// $p / }"; done
        for p in "${CONSOLE_POR[@]}"; do [[ $depois == *" $p "* ]] || depois="$depois$p "; done
        depois="$(printf '%s' "$depois" | tr -s ' ')"
        depois="${depois# }"; depois="${depois% }"
        [[ $depois == "$antes" ]] && continue
        sudo cp -f "$entry" "$entry.bak"
        sudo awk -v nova="$depois" '/^options /{print nova; next}{print}' "$entry" \
            | sudo tee "$entry.novo" >/dev/null && sudo mv -f "$entry.novo" "$entry" \
            && n=$((n+1))
    done < <(sudo find /boot/loader/entries -maxdepth 1 -name '*.conf' 2>/dev/null)
    if (( n )); then
        ok "cmdline ajustada em $n entrada(s), backup em .bak (vale no proximo boot)"
    else
        ok "cmdline ja correta"
    fi
}

etapa_console() {
    log "console do boot"

    local fonte='' f
    for f in ter-132b ter-124b ter-118b; do
        compgen -G "/usr/share/kbd/consolefonts/$f.psf*" >/dev/null && { fonte=$f; break; }
    done
    if [[ -n $fonte ]]; then
        local keymap
        keymap="$(sed -n 's/^KEYMAP=//p' /etc/vconsole.conf 2>/dev/null | head -1)"
        printf 'KEYMAP=%s\nFONT=%s\n' "${keymap:-br-abnt2}" "$fonte" \
            | sudo tee /etc/vconsole.conf >/dev/null \
            && ok "fonte do console: $fonte" || falha "nao gravou /etc/vconsole.conf"
        sudo setfont "$fonte" 2>/dev/null
    else
        falha "terminus-font ausente; rode o install.sh pra ter fonte legivel no console"
    fi

    console_cmdline

    if sudo test -f /boot/loader/loader.conf; then
        sudo sed -i -E 's/^timeout .*/timeout 1/' /boot/loader/loader.conf \
            && ok "menu do boot espera 1 s" || falha "nao ajustei a espera do menu do boot"
    fi
}

etapa_arquivos() {
    log "Dolphin como gerenciador de arquivos, ghostty como terminal"

    # O KDE cai no konsole quando a chave nao existe (o fallback esta compilado na
    # libKF6KIOWidgets), e o konsole nao esta mais instalado -- sem isto o "abrir terminal"
    # do Dolphin e do KRunner nao abre nada.
    if command -v kwriteconfig6 >/dev/null 2>&1 && command -v ghostty >/dev/null 2>&1; then
        kwriteconfig6 --file kdeglobals --group General --key TerminalApplication ghostty
        kwriteconfig6 --file kdeglobals --group General --key TerminalService com.mitchellh.ghostty.desktop
        ok "ghostty e o terminal padrao do Plasma"
    else
        falha "ghostty ou kwriteconfig6 ausente, terminal padrao nao configurado"
    fi

    # O Dolphin e o nativo do Plasma e ja se registra sozinho; isto so garante que nenhum
    # outro app tenha ficado como dono de inode/directory de instalacoes anteriores.
    if command -v xdg-mime >/dev/null 2>&1 && [[ -f /usr/share/applications/org.kde.dolphin.desktop ]]; then
        xdg-mime default org.kde.dolphin.desktop inode/directory 2>/dev/null \
            && ok "Dolphin e o padrao para abrir pasta" \
            || falha "nao consegui registrar o Dolphin em inode/directory"
    else
        falha "dolphin nao instalado"
    fi

    if command -v balooctl6 >/dev/null 2>&1; then
        kwriteconfig6 --file baloofilerc --group General --key "only basic indexing" true \
            && ok "busca de arquivos so pelo nome, sem ler o conteudo" \
            || falha "nao configurei a busca de arquivos"
        local pasta
        for pasta in Android Apps MichiganRoleplay Perfil; do
            [[ -d "$HOME/$pasta" ]] && balooctl6 config add excludeFolders "$HOME/$pasta" >/dev/null 2>&1
        done
        ok "busca de arquivos fora das pastas de codigo"
    fi

    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file dolphinrc --group DetailsMode --key ExpandableFolders false \
            && ok "sem seta de expandir pasta no modo Detalhes" \
            || falha "nao consegui desligar as pastas expansiveis do Dolphin"
        kwriteconfig6 --file dolphinrc --group General --key AlwaysShowTabBar true
        kwriteconfig6 --file dolphinrc --group General --key GlobalViewProps true
        kwriteconfig6 --file dolphinrc --group General --key ShowFullPath true
        kwriteconfig6 --file dolphinrc --group General --key ShowStatusBar FullWidth
        kwriteconfig6 --file dolphinrc --group General --key RememberOpenedTabs false
        kwriteconfig6 --file dolphinrc --group General --key HomeUrl "$HOME"
        kwriteconfig6 --file dolphinrc --group DetailsMode --key IconSize 16
        kwriteconfig6 --file dolphinrc --group DetailsMode --key PreviewSize 16
        kwriteconfig6 --file dolphinrc --group IconsMode --key IconSize 96
        kwriteconfig6 --file dolphinrc --group IconsMode --key PreviewSize 96
        kwriteconfig6 --file dolphinrc --group PlacesPanel --key IconSize 16
        kwriteconfig6 --file dolphinrc --group ContentDisplay --key UseShortRelativeDates false
        ok "Dolphin com abas sempre visiveis e caminho completo clicavel"

        local vista="${XDG_DATA_HOME:-$HOME/.local/share}/dolphin/view_properties/global"
        if [[ -f $vista/.directory ]]; then
            ok "colunas do Dolphin ja definidas, mantidas"
        else
            mkdir -p "$vista"
            printf '[Dolphin]\nVersion=4\nViewMode=1\nVisibleRoles=CustomizedDetails,Details_text,Details_modificationtime,Details_type,Details_size\n' \
                > "$vista/.directory" \
                && ok "Dolphin em Detalhes: Nome, Data, Tipo e Tamanho" \
                || falha "nao consegui gravar as colunas do Dolphin"
        fi
    fi
}

etapa_sistema() {
    log "tuning de sistema: zram, sysctl e desempenho maximo"

    local origem arquivo modo
    while IFS= read -r -d '' origem; do
        arquivo="/${origem#"$DOTFILES_DIR/system/"}"
        modo=644; [[ -x $origem ]] && modo=755
        sudo install -Dm"$modo" "$origem" "$arquivo" && ok "$arquivo" || falha "nao gravou $arquivo"
    done < <(find "$DOTFILES_DIR/system" -type f -print0 | sort -z)

    sudo udevadm control --reload && sudo udevadm trigger --subsystem-match=block --action=change
    sudo sysctl --system >/dev/null 2>&1
    sudo systemd-tmpfiles --create /etc/tmpfiles.d/99-desempenho.conf >/dev/null 2>&1

    if [[ ! -e /swapfile && $(findmnt -no FSTYPE /) == ext4 ]]; then
        sudo fallocate -l 32G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile >/dev/null \
            || { sudo rm -f /swapfile; falha "nao criou /swapfile"; }
    fi
    if [[ -e /swapfile ]]; then
        sudo systemctl daemon-reload
        sudo systemctl enable --now swapfile.swap >/dev/null 2>&1 \
            && ok "reserva de memoria no disco (32 GB, depois do zram)" \
            || falha "swapfile.swap nao ligou"
    fi

    if grep -qsx 0x10de /sys/bus/pci/devices/*/vendor; then
        sudo systemctl daemon-reload
        sudo systemctl enable --now gpu-clocks.service >/dev/null 2>&1 \
            && ok "placa de video com clock minimo (tela sem engasgo)" \
            || falha "gpu-clocks.service nao ligou"
        sudo systemctl enable gpu-lights-off.service >/dev/null 2>&1 \
            && sudo systemctl restart gpu-lights-off.service \
            && ok "luzes da placa de video desligadas" \
            || falha "gpu-lights-off.service nao ligou"
    fi

    # Sem isso o Xwayland nasce com teclado us e o ABNT2 some dentro de app X11 (Wine).
    if command -v localectl >/dev/null 2>&1; then
        sudo localectl set-x11-keymap br >/dev/null 2>&1 \
            && ok "layout br no X11 (/etc/X11/xorg.conf.d/00-keyboard.conf)" \
            || falha "localectl set-x11-keymap br falhou"
    fi
}

etapa_graficos() {
    log "variaveis da sessao grafica e layout de tela"

    # environment.d e lido pelo systemd --user, que e quem sobe a sessao do Plasma. O
    # plasma-workspace/env/dotfiles.sh so faz source deste arquivo.
    local envdir="$HOME/.config/environment.d"
    mkdir -p "$envdir"
    {
        printf '# Gerado por setup.sh graficos -- nao editar a mao.\n'
        # GTK 4.20 parou de fazer dead key sozinho no Wayland sem IME instalado: sem isto o
        # ghostty e qualquer app GTK engolem ' ` ^ ~ e nao sai letra acentuada no ABNT2.
        printf 'GTK_IM_MODULE=simple\n'
        # O Spotify nao olha o LANG: sem LANGUAGE ele abre em ingles mesmo com pt_BR.UTF-8.
        printf 'LANGUAGE=pt_BR:pt\n'
        printf 'XCURSOR_THEME=W11-Tail-Cursor-light\nXCURSOR_SIZE=24\n'
        if grep -qsx 0x10de /sys/bus/pci/devices/*/vendor; then
            printf 'LIBVA_DRIVER_NAME=nvidia\n__GLX_VENDOR_LIBRARY_NAME=nvidia\nNVD_BACKEND=direct\n'
        fi
    } > "$envdir/50-dotfiles.conf"
    ok "~/.config/environment.d/50-dotfiles.conf"

    # Env gravado que so vale no proximo login nao serve: aplica tambem no systemd --user
    # desta sessao, pra todo app aberto daqui pra frente ja nascer com os valores certos.
    local linha
    while read -r linha; do
        [[ $linha == \#* || -z $linha ]] && continue
        /usr/bin/systemctl --user set-environment "$linha" 2>/dev/null
    done < "$envdir/50-dotfiles.conf"
    ok "variaveis aplicadas no systemd --user desta sessao"

    # O SDDM nao le environment.d. O /etc/environment o pam_env le sempre.
    local bloco_ini="# dotfiles: inicio (setup.sh graficos) -- nao editar a mao"
    local bloco_fim="# dotfiles: fim"
    local atual novo
    atual="$(sudo sed "/^$bloco_ini$/,/^$bloco_fim$/d" /etc/environment 2>/dev/null)"
    novo="$atual
$bloco_ini
$(grep -v '^#' "$envdir/50-dotfiles.conf")
$bloco_fim"
    printf '%s\n' "$novo" | sudo tee /etc/environment >/dev/null \
        && ok "/etc/environment (as mesmas variaveis pra sessao aberta pelo sddm)" \
        || falha "nao consegui gravar o /etc/environment"

    # Layout de tela: o mesmo script que a apply-screens.service roda no login. Aqui vale a
    # regra de sempre -- config que so aparece no proximo login nao esta entregue.
    bash "$DOTFILES_DIR/bin/apply-screens.sh" \
        && ok "layout de tela aplicado" \
        || falha "apply-screens.sh nao aplicou o layout"
}

etapa_wallpaper() {
    log "papel de parede nos dois monitores"
    bash "$DOTFILES_DIR/bin/apply-wallpaper.sh" \
        && ok "arte deitada no principal, em pe no girado" \
        || falha "apply-wallpaper.sh falhou"
}

etapa_notificacoes() {
    log "notificacoes do Plasma"
    # Nao entra no stow: o Plasma grava neste arquivo sozinho toda vez que um app novo
    # notifica (`[Applications][x] Seen=true`), e pelo symlink isso sujava o repo a cada
    # sessao. Aqui so a chave que importa e gravada, o resto o Plasma administra.
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file plasmanotifyrc --group DoNotDisturb \
            --key NotificationSoundsMuted true \
            && ok "som de notificacao mudo" \
            || falha "nao consegui gravar o plasmanotifyrc"
    else
        falha "kwriteconfig6 nao instalado"
    fi
}

# RicePanel em Rust (25/12/2026): um binario so, em ~/Apps/desktop/RicePanel/nativo, sem Electron.
# A ponte com o Chrome e a RiceExtension, cujo ID fica preso pela chave publica do manifesto dela.
etapa_ricepanel() {
    log "RicePanel: build e host do Chrome"
    local repo="$HOME/Apps/desktop/RicePanel/nativo"
    local id_txt="$HOME/Apps/desktop/RiceExtension/id.txt"
    if [[ ! -f $repo/Cargo.toml ]]; then
        ok "repo do RicePanel ausente, etapa pulada"
        return
    fi

    if command -v cargo >/dev/null 2>&1; then
        (cd "$repo" && cargo build --release -p ricepanel >/dev/null 2>&1) \
            && ok "ricepanel compilado em release" \
            || falha "cargo build --release do RicePanel falhou"
    else
        falha "cargo ausente: o RicePanel nao compila"
    fi

    if [[ ! -s $id_txt ]]; then
        falha "RiceExtension ausente, o video do Chrome nao chega ao painel"
        return
    fi
    local id hosts="$HOME/.config/google-chrome/NativeMessagingHosts"
    id=$(tr -d '[:space:]' < "$id_txt")
    mkdir -p "$hosts"
    cat > "$hosts/br.com.eualexandre.ricepanel.json" <<JSON
{
  "name": "br.com.eualexandre.ricepanel",
  "description": "RicePanel: abas de video do Chrome",
  "path": "$repo/target/release/ricepanel",
  "type": "stdio",
  "allowed_origins": ["chrome-extension://$id/"]
}
JSON
    ok "host do Chrome registrado para a RiceExtension (carregar RiceExtension/dist/Chrome uma vez em chrome://extensions)"
}

etapa_painel() {
    log "barra de tarefas: lancadores, icone de audio, badge de grupo e fonte"
    if /usr/bin/systemctl --user is-active --quiet plasma-plasmashell.service; then
        "$DOTFILES_DIR/bin/apply-panel.sh" \
            && ok "barra embaixo com menu e icones no centro, Dolphin, Chrome, Discord e VS Code fixados" \
            || falha "nao consegui montar a barra de tarefas"
    else
        ok "sem sessao grafica agora: a barra e montada no primeiro login (apply-panel.service)"
    fi

    "$DOTFILES_DIR/bin/apply-task-group-icon.sh" \
        && ok "badge de + nas janelas agrupadas removido do tema" \
        || falha "nao consegui remover o badge de grupo do tema"

    "$DOTFILES_DIR/bin/apply-taskbar-preview.sh" \
        && ok "previa das janelas menor, mais junta e sem espera" \
        || falha "nao consegui ajustar a previa das janelas"

    "$DOTFILES_DIR/bin/apply-widgets.sh"
    (( $? < 2 )) && ok "painel rapido, relogio com calendario e ponta da barra instalados" \
        || falha "nao consegui instalar os widgets"

    "$DOTFILES_DIR/bin/apply-tray.sh" --force \
        && ok "bandeja so com a setinha dos programas em segundo plano" \
        || falha "nao consegui ajustar a bandeja"

    "$DOTFILES_DIR/bin/apply-notifications.sh" --force \
        && ok "avisos no canto com icone, hora e botoes" \
        || falha "avisos ficaram no padrao do KDE"

    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file plasmarc --group PlasmaToolTips --key Delay 1 \
            && ok "preview ao passar o mouse sem atraso" \
            || falha "nao consegui zerar o atraso do tooltip"
    fi
}

etapa_janelas() {
    log "janelas novas no monitor principal e minimizar tudo menos o RicePanel"
    "$DOTFILES_DIR/bin/apply-windows.sh" \
        && ok "janela nova abre no principal; Meta+D e Alt+D poupam o RicePanel" \
        || falha "script de janelas do KWin nao entrou"
}

etapa_carteira() {
    log "carteira do KDE desligada"
    "$DOTFILES_DIR/bin/disable-wallet.sh" \
        && ok "KWallet desligado, nenhum app consegue abrir" \
        || falha "nao consegui desligar o KWallet"
}

etapa_tema() {
    log "tema no estilo do Android novo (Material 3 Expressive)"
    bash "$DOTFILES_DIR/bin/win11-icons.sh" || falha "icones do Windows 11 nao baixados"
    "$DOTFILES_DIR/bin/apply-tray.sh" --force || falha "icones da bandeja nao entraram"
    "$DOTFILES_DIR/bin/apply-theme-expressive.sh" \
        && ok "cores, janelas, icones, letra, cursor e GTK" \
        || falha "nao consegui aplicar o tema"
    "$DOTFILES_DIR/bin/apply-screens-look.sh" \
        && ok "login, bloqueio, abertura, desligar, Alt+Tab e volume na tela" \
        || falha "telas do sistema ficaram no padrao do KDE"
}

etapa_termax() {
    log "Termax: terminal e painel da equipe de IA"
    local instalador="$HOME/Apps/desktop/Termax/instalar.sh"
    [[ -f "$instalador" ]] || { falha "Termax nao clonado, fica para depois"; return; }
    command -v cargo >/dev/null 2>&1 || { falha "cargo ausente: o Termax nao compila"; return; }
    bash "$instalador" >/dev/null 2>&1 \
        && ok "termax instalado, com icone e lancador no menu" \
        || falha "Termax nao compilou"
}

etapa_equipe() {
    log "equipe de agentes e IA local"
    local instalador="$HOME/Apps/desktop/Termax/equipe/instalar.sh"
    [[ -f "$instalador" ]] || { falha "Termax nao clonado, equipe fica para depois"; return; }
    bash "$instalador" \
        && ok "agentes acordam a cada 5 minutos, IA local so sobe quando usada" \
        || falha "equipe de agentes nao instalada"
}

etapa_servicos() {
    log "servicos de usuario e restauracao da sessao"

    # Desligar e ligar o PC tem que cair no mesmo lugar. Sao duas metades:
    #  - o restore nativo do Plasma, que cobre app que fala o protocolo de sessao;
    #  - o session-apps.service, pros que nao falam (Chrome, Discord, Electron em geral),
    #    que guarda a lista de scopes ao sair e reabre no login.
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file ksmserverrc --group General --key loginMode restorePreviousLogout \
            && ok "Plasma restaura a sessao anterior no login" \
            || falha "nao consegui gravar o ksmserverrc"
    fi

    /usr/bin/systemctl --user daemon-reload >/dev/null 2>&1 || true

    # As tres entram por graphical-session.target: como .desktop de autostart nao davam
    # certo -- o gerador do systemd nao expande $HOME no Exec e as units falhavam todo boot.
    /usr/bin/systemctl --user enable apply-screens.service apply-panel.service session-apps.service >/dev/null 2>&1 \
        && ok "apply-screens, apply-panel e session-apps ligadas na sessao grafica" \
        || falha "units de sessao grafica nao habilitadas"

    /usr/bin/systemctl --user enable termax.service >/dev/null 2>&1 \
        && ok "termax.service habilitado: conversas e agentes voltam no login" \
        || falha "termax.service nao habilitado"

    /usr/bin/systemctl --user enable termax-bridge.service >/dev/null 2>&1 \
        && ok "termax-bridge.service habilitado: conversas do Termax no celular" \
        || falha "termax-bridge.service nao habilitado"

    /usr/bin/systemctl --user enable claude-session.service >/dev/null 2>&1 \
        && ok "claude-session.service habilitado" \
        || falha "claude-session.service nao habilitado"

    /usr/bin/systemctl --user enable session-apps.timer >/dev/null 2>&1 \
        && /usr/bin/systemctl --user start session-apps.timer >/dev/null 2>&1 \
        && ok "session-apps.timer habilitado" \
        || falha "session-apps.timer nao habilitado"

    /usr/bin/systemctl --user enable apply-screens.timer >/dev/null 2>&1 \
        && /usr/bin/systemctl --user start apply-screens.timer >/dev/null 2>&1 \
        && ok "apply-screens.timer habilitado" \
        || falha "apply-screens.timer nao habilitado"

    /usr/bin/systemctl --user enable --now shortcuts-guard.service >/dev/null 2>&1 \
        && ok "Alt+Tab e atalhos do KWin religados sozinhos" \
        || falha "shortcuts-guard.service nao ligou"
    /usr/bin/systemctl --user enable --now screens-off-mute.service >/dev/null 2>&1 \
        && ok "som muda com as telas desligadas" \
        || falha "screens-off-mute.service nao habilitado"
    /usr/bin/systemctl --user enable --now discord-screen.service >/dev/null 2>&1 \
        && ok "Discord com tela e camera: saida so dele ligada" \
        || falha "discord-screen.service nao habilitado"

    if [[ -x "$HOME/Claude/ferramentas/backup-ligafoot-db.sh" ]]; then
        /usr/bin/systemctl --user enable --now backup-ligafoot-db.timer >/dev/null 2>&1 \
            && ok "backup-ligafoot-db.timer habilitado" \
            || falha "backup-ligafoot-db.timer nao habilitado"
    fi

    systemd-tmpfiles --user --create claude-tmp.conf >/dev/null 2>&1
    /usr/bin/systemctl --user enable --now systemd-tmpfiles-setup.service systemd-tmpfiles-clean.timer >/dev/null 2>&1 \
        && ok "temporarios do Claude no disco, limpos apos 3 dias" \
        || falha "limpeza dos temporarios do Claude nao habilitada"

    if [[ -f "$HOME/Claude/ferramentas/temporarios/temporarios.mjs" ]]; then
        /usr/bin/systemctl --user enable --now temp-cleanup.timer >/dev/null 2>&1 \
            && ok "temp-cleanup.timer habilitado" \
            || falha "temp-cleanup.timer nao habilitado"
    fi

    if [[ -f "$HOME/Claude/ferramentas/mapa-codigo/vigia.mjs" ]]; then
        /usr/bin/systemctl --user enable --now mapa-vigia.timer >/dev/null 2>&1 \
            && ok "mapa-vigia.timer habilitado" \
            || falha "mapa-vigia.timer nao habilitado"
    fi

    if [[ -x "$HOME/Claude/ferramentas/guardar-maquina.sh" ]]; then
        /usr/bin/systemctl --user enable --now maquina-guardar.timer >/dev/null 2>&1 \
            && ok "maquina-guardar.timer habilitado" \
            || falha "maquina-guardar.timer nao habilitado"
    fi

    if [[ -f "$HOME/Apps/desktop/RicePanel/nativo/Cargo.toml" ]]; then
        /usr/bin/systemctl --user enable ricepanel.service >/dev/null 2>&1 \
            && ok "ricepanel.service habilitado" \
            || falha "ricepanel.service nao habilitado"
    else
        falha "~/Apps/desktop/RicePanel ausente, ricepanel.service nao habilitado"
    fi

    # Acesso remoto do Google: so liga se o registro deste PC veio do cofre ou da /home.
    if compgen -G "$HOME/.config/chrome-remote-desktop/host#*.json" >/dev/null && [[ -x "$HOME/.config/area-remota/servidor.sh" ]]; then
        /usr/bin/systemctl --user enable --now area-remota.service >/dev/null 2>&1 \
            && sudo /usr/bin/systemctl enable --now "chrome-remote-desktop@$USER.service" >/dev/null 2>&1 \
            && ok "acesso remoto do Google ligado" \
            || falha "acesso remoto do Google nao ligou"
    else
        falha "acesso remoto sem registro: autorize em remotedesktop.google.com/headless"
    fi

    # No Wayland o cliente nao escolhe onde nasce: o setBounds({x,y}) do Electron e
    # aceito pelo app e ignorado pelo compositor -- o painel loga que foi pro vertical
    # e o KWin mantem ele no ASUS. Entao quem prende e a regra de janela, do lado do KWin:
    # plasma/.config/kwinrulesrc, que a etapa `links` ja colocou no lugar. A geometria
    # e a mesma que o apply-screens.sh fixa no vertical (0,0 1080x1920), e a classe da
    # janela e "RicePanel" com maiuscula, apesar do --class=ricepanel -- dai o regex la.
    # Aqui so falta avisar o KWin, que le o arquivo uma vez e nao fica vigiando.
    if [[ -f "$HOME/.config/kwinrulesrc" ]]; then
        qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 \
            && ok "regra de janela do RicePanel recarregada no KWin" \
            || falha "KWin nao recarregou (sessao grafica de pe?)"
    else
        falha "~/.config/kwinrulesrc ausente, rode a etapa links"
    fi

    # O drkonqi fica 30 min esperando crash pendente e morre por timeout todo boot, sujando
    # o --failed. Mascarado: o DrKonqi continua abrindo quando um app trava na frente dele.
    /usr/bin/systemctl --user mask drkonqi-coredump-pickup.service >/dev/null 2>&1 \
        && ok "drkonqi-coredump-pickup mascarado" \
        || falha "nao consegui mascarar o drkonqi-coredump-pickup"
}

ETAPAS=(links home perfil arquivos sistema graficos wallpaper energia teclado atalhos audio dns console projetos claude chrome ricepanel vscode notificacoes painel janelas carteira tema termax servicos obscura equipe)

if [[ ${1:-} == --lista ]]; then
    printf 'etapas: %s\n' "${ETAPAS[*]}"
    exit 0
fi

if (( $# )); then
    pedidas=("$@")
    for p in "${pedidas[@]}"; do
        declare -F "etapa_$p" >/dev/null || { printf 'etapa desconhecida: %s\n' "$p" >&2; printf 'validas: %s\n' "${ETAPAS[*]}" >&2; exit 1; }
    done
else
    pedidas=("${ETAPAS[@]}")
fi

TOTAL=${#pedidas[@]}
printf '%s==>%s setup dos dotfiles em %s\n' "$BLU" "$END" "$(date '+%d/%m/%Y %H:%M:%S')"
for p in "${pedidas[@]}"; do "etapa_$p"; done

printf '\n'
if (( ${#FALHAS[@]} )); then
    printf '%s%d aviso(s):%s\n' "$YEL" "${#FALHAS[@]}" "$END"
    printf '  - %s\n' "${FALHAS[@]}"
    exit 1
fi
printf '%ssetup completo, %d etapa(s).%s\n' "$GRN" "$TOTAL" "$END"
