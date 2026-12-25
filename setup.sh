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
falha() { printf '%s  !!%s %s\n' "$YEL" "$END" "$*" >&2; FALHAS+=("$*"); }

etapa_links() {
    log "links do stow"
    command -v stow >/dev/null 2>&1 || { falha "stow nao instalado"; return; }
    local pkg nome n=0
    for pkg in "$DOTFILES_DIR"/*/; do
        nome="$(basename "$pkg")"
        [[ $nome == .git ]] && continue
        find "$pkg" -mindepth 1 -maxdepth 1 -name '.*' -print -quit 2>/dev/null | grep -q . || continue
        if stow --no-folding --restow --target="$HOME" --dir="$DOTFILES_DIR" "$nome" 2>/dev/null; then
            n=$((n+1))
        else
            falha "stow recusou o pacote $nome"
        fi
    done
    ok "$n pacote(s) relinkado(s)"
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
        # A tela nunca trava sozinha no meio do trabalho -- Meta+L continua travando a mao.
        kwriteconfig6 --file kscreenlockerrc --group Daemon --key Autolock false
        kwriteconfig6 --file kscreenlockerrc --group Daemon --key LockOnResume false
        ok "bloqueio automatico de tela desligado"

        local tela=(--file powerdevilrc --group AC --group Display)
        kwriteconfig6 "${tela[@]}" --key TurnOffDisplayWhenIdle true
        kwriteconfig6 "${tela[@]}" --key TurnOffDisplayIdleTimeoutSec 300
        kwriteconfig6 "${tela[@]}" --key DimDisplayWhenIdle false
        kwriteconfig6 --file powerdevilrc --group AC --group SuspendAndShutdown --key AutoSuspendAction 0
        ok "monitores apagam em 5 min, sem escurecer antes nem suspender"
    fi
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
    log "DNS mais rapido"
    local sh="$DOTFILES_DIR/bin/dns-fastest.sh"
    [[ -x $sh ]] || { falha "dns-fastest.sh ausente"; return; }
    bash "$sh" || falha "dns-fastest.sh"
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
    for item in CLAUDE.md statusline.js mcp-doctor.js commands skills bin docs; do
        [[ -e "$fonte/$item" ]] || continue
        cp -a "$fonte/$item" "$HOME/.claude/" 2>/dev/null \
            && ok "~/.claude/$item" \
            || falha "~/.claude/$item nao copiado"
    done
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

    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file dolphinrc --group DetailsMode --key ExpandableFolders false \
            && ok "sem seta de expandir pasta no modo Detalhes" \
            || falha "nao consegui desligar as pastas expansiveis do Dolphin"
        kwriteconfig6 --file dolphinrc --group General --key AlwaysShowTabBar true
        kwriteconfig6 --file dolphinrc --group General --key GlobalViewProps true
        kwriteconfig6 --file dolphinrc --group General --key ShowFullPath true
        kwriteconfig6 --file dolphinrc --group General --key ShowStatusBar FullWidth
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

    # A Proton mapeia muita regiao de memoria; o padrao do kernel (65530) estoura e o jogo
    # morre com "out of memory" mesmo com RAM sobrando.
    printf 'vm.max_map_count = 2147483642\n' | sudo tee /etc/sysctl.d/99-jogos.conf >/dev/null \
        && ok "/etc/sysctl.d/99-jogos.conf (max_map_count pra jogo)"

    # zram com zstd: metade da RAM, teto de 8 GB. Os valores de vm.* sao os recomendados
    # quando o swap e comprimido em RAM -- swappiness alto de proposito, porque paginar pro
    # zram custa CPU, nao disco.
    sudo mkdir -p /etc/systemd
    printf '[zram0]\nzram-size = min(ram / 2, 8192)\ncompression-algorithm = zstd\n' \
        | sudo tee /etc/systemd/zram-generator.conf >/dev/null \
        && ok "/etc/systemd/zram-generator.conf (zstd, min(ram/2, 8192))"

    printf 'vm.swappiness = 180\nvm.watermark_boost_factor = 0\nvm.watermark_scale_factor = 125\nvm.page-cluster = 0\n' \
        | sudo tee /etc/sysctl.d/99-zram.conf >/dev/null \
        && ok "/etc/sysctl.d/99-zram.conf"

    printf '%s\n' \
        'vm.vfs_cache_pressure = 50' \
        'vm.dirty_ratio = 10' \
        'vm.dirty_background_ratio = 3' \
        'kernel.nmi_watchdog = 0' \
        'kernel.split_lock_mitigate = 0' \
        | sudo tee /etc/sysctl.d/99-desempenho.conf >/dev/null \
        && ok "/etc/sysctl.d/99-desempenho.conf (cache de arquivos e escrita em disco)"

    printf '%s\n' 'ACTION=="add|change", KERNEL=="nvme[0-9]*n[0-9]*", ENV{DEVTYPE}=="disk", ATTR{queue/scheduler}="none"' \
        | sudo tee /etc/udev/rules.d/60-nvme-scheduler.rules >/dev/null \
        && sudo udevadm control --reload \
        && sudo udevadm trigger --subsystem-match=block --action=change \
        && ok "NVMe sem escalonador no caminho"

    sudo sysctl --system >/dev/null 2>&1

    # Desempenho maximo o tempo todo: esta maquina nunca corre em bateria e o custo de manter
    # a CPU no teto e so consumo. O tmpfiles roda a cada boot, depois que os drivers ja
    # criaram os arquivos em /sys -- por isso aqui, e nao num sysctl.
    printf '%s\n' \
        'w- /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor - - - - performance' \
        'w- /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference - - - - performance' \
        'w- /sys/kernel/mm/transparent_hugepage/defrag - - - - defer+madvise' \
        | sudo tee /etc/tmpfiles.d/99-desempenho.conf >/dev/null \
        && ok "/etc/tmpfiles.d/99-desempenho.conf (CPU no teto e paginas grandes a cada boot)"
    sudo systemd-tmpfiles --create /etc/tmpfiles.d/99-desempenho.conf >/dev/null 2>&1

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
        printf 'XCURSOR_THEME=Bibata-Modern-Ice\nXCURSOR_SIZE=24\n'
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

# RicePanel nativo (12/09/2026): o Mirante em Rust em ~/Apps/desktop/RicePanel/cosmic e a ponte
# com o Chrome. Tudo aqui se refaz a partir do repo e da chave da extensao, que vem do pendrive
# (secrets/list.txt): com a mesma chave o ID nao muda e o Chrome reconhece a extensao de antes.
etapa_ricepanel() {
    log "RicePanel: build, host do Chrome e extensao ponte"
    local repo="$HOME/Apps/desktop/RicePanel/cosmic"
    # So a pasta nao basta: o cofre devolve a chave da extensao aqui dentro antes do codigo vir.
    if [[ ! -f $repo/Cargo.toml ]]; then
        ok "repo do RicePanel ausente, etapa pulada"
        return
    fi

    # A Estacao abre pelo electron fixado no package.json do diretorio de cima.
    if [[ ! -x $repo/../node_modules/electron/dist/electron ]] && command -v npm >/dev/null 2>&1; then
        (cd "$repo/.." && npm install >/dev/null 2>&1) \
            && ok "node_modules da Estacao instalado" \
            || falha "npm install do RicePanel falhou (a Estacao nao abre)"
    fi

    if command -v cargo >/dev/null 2>&1; then
        (cd "$repo" && cargo build --release >/dev/null 2>&1) \
            && ok "ricepanel compilado em release" \
            || falha "cargo build --release do RicePanel falhou"
    else
        falha "cargo ausente: o RicePanel nao compila"
    fi

    # Chave da extensao: sem ela uma nova e gerada, e o ID muda junto (o host acompanha).
    local chave="$repo/.extensao-chave.pem"
    if [[ ! -f $chave ]]; then
        openssl genrsa -out "$chave" 2048 2>/dev/null && chmod 600 "$chave" \
            && ok "chave nova da extensao (ID novo)" || falha "nao consegui gerar a chave da extensao"
    fi
    local pub id
    pub=$(openssl rsa -in "$chave" -pubout -outform DER 2>/dev/null | base64 -w0)
    id=$(openssl rsa -in "$chave" -pubout -outform DER 2>/dev/null | sha256sum | cut -c1-32 | tr '0-9a-f' 'a-p')
    printf '%s\n' "$id" > "$repo/extensao/id.txt"
    # O manifest leva a chave publica: e ela que fixa o ID no carregamento sem compactacao.
    python3 - "$repo/extensao/manifest.json" "$pub" <<'PY'
import json, sys
p, pub = sys.argv[1], sys.argv[2]
m = json.load(open(p)); m["key"] = pub
json.dump(m, open(p, "w"), ensure_ascii=False, indent=2); open(p, "a").write("\n")
PY

    # Host de native messaging: o Chrome sobe o proprio binario do painel com a origem da extensao.
    local hosts="$HOME/.config/google-chrome/NativeMessagingHosts"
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
    ok "host de native messaging registrado para $id"

    # Extensao externa do Chrome no Linux: CRX empacotado + JSON em /usr/share. Na primeira
    # abertura o Chrome avisa que uma extensao foi adicionada e pede para ativar -- um clique.
    local crx_dir="$HOME/.local/share/ricepanel" tmp
    mkdir -p "$crx_dir"
    tmp=$(mktemp -d)
    cp -r "$repo/extensao" "$tmp/ricepanel-ponte"
    rm -f "$tmp/ricepanel-ponte/id.txt"
    if google-chrome-stable --headless=new --user-data-dir="$tmp/perfil" --no-first-run \
        --pack-extension="$tmp/ricepanel-ponte" --pack-extension-key="$chave" >/dev/null 2>&1 \
        && [[ -f $tmp/ricepanel-ponte.crx ]]; then
        cp "$tmp/ricepanel-ponte.crx" "$crx_dir/ricepanel-ponte.crx"
        local versao
        versao=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$repo/extensao/manifest.json")
        printf '{\n  "external_crx": "%s",\n  "external_version": "%s"\n}\n' "$crx_dir/ricepanel-ponte.crx" "$versao" \
            | sudo tee "/usr/share/google-chrome/extensions/$id.json" >/dev/null \
            && ok "extensao ponte instalada como externa (ativar no aviso do Chrome)" \
            || falha "nao consegui gravar /usr/share/google-chrome/extensions/$id.json"
    else
        falha "nao consegui empacotar a extensao ponte"
    fi
    rm -rf "$tmp"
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

    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file plasmarc --group PlasmaToolTips --key Delay 1 \
            && ok "preview ao passar o mouse sem atraso" \
            || falha "nao consegui zerar o atraso do tooltip"

        # A miniatura de janela do hover no icone agrupado nao tem tamanho proprio pra
        # configurar -- escala com Kirigami.Units.gridUnit, que vem da fonte geral. Um ponto
        # a menos encolhe o preview (e o resto da interface, mais discreto).
        local fonte="Noto Sans,9,-1,5,50,0,0,0,0,0"
        kwriteconfig6 --file kdeglobals --group General --key font "$fonte"
        kwriteconfig6 --file kdeglobals --group General --key menuFont "$fonte"
        kwriteconfig6 --file kdeglobals --group General --key toolBarFont "$fonte" \
            && ok "fonte geral em 9pt, preview do hover menor" \
            || falha "nao consegui reduzir a fonte geral"
    fi
}

etapa_tema() {
    log "tema no tom do Windows 11"
    bash "$DOTFILES_DIR/bin/win11-icons.sh" || falha "icones do Windows 11 nao baixados"
    "$DOTFILES_DIR/bin/apply-theme-win11os-dark.sh" \
        && ok "cores, decoracao, icones, cursor, GTK, splash e painel opaco" \
        || falha "nao consegui aplicar o tema"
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

    /usr/bin/systemctl --user enable session-apps.timer >/dev/null 2>&1 \
        && /usr/bin/systemctl --user start session-apps.timer >/dev/null 2>&1 \
        && ok "session-apps.timer habilitado" \
        || falha "session-apps.timer nao habilitado"

    /usr/bin/systemctl --user enable apply-screens.timer >/dev/null 2>&1 \
        && /usr/bin/systemctl --user start apply-screens.timer >/dev/null 2>&1 \
        && ok "apply-screens.timer habilitado" \
        || falha "apply-screens.timer nao habilitado"

    if [[ -f "$HOME/Apps/desktop/RicePanel/cosmic/Cargo.toml" ]]; then
        /usr/bin/systemctl --user enable ricepanel.service >/dev/null 2>&1 \
            && ok "ricepanel.service habilitado" \
            || falha "ricepanel.service nao habilitado"
    else
        falha "~/Apps/desktop/RicePanel ausente, ricepanel.service nao habilitado"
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

    # Deploy da pasta [peds] do Michigan, 3x por dia. Depende do repo de deploy estar clonado.
    if [[ -x "$HOME/MichiganRoleplay/DeployFiles/autosync.sh" ]]; then
        /usr/bin/systemctl --user enable deploy-peds.timer >/dev/null 2>&1 \
            && /usr/bin/systemctl --user start deploy-peds.timer >/dev/null 2>&1 \
            && ok "deploy-peds.timer habilitado" \
            || falha "deploy-peds.timer nao habilitado"
    else
        falha "~/MichiganRoleplay/DeployFiles ausente, deploy-peds.timer nao habilitado"
    fi

    # O drkonqi fica 30 min esperando crash pendente e morre por timeout todo boot, sujando
    # o --failed. Mascarado: o DrKonqi continua abrindo quando um app trava na frente dele.
    /usr/bin/systemctl --user mask drkonqi-coredump-pickup.service >/dev/null 2>&1 \
        && ok "drkonqi-coredump-pickup mascarado" \
        || falha "nao consegui mascarar o drkonqi-coredump-pickup"
}

ETAPAS=(links home perfil arquivos sistema graficos wallpaper energia atalhos audio dns console chrome ricepanel vscode claude notificacoes painel tema servicos)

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
