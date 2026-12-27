#!/usr/bin/env bash
# Visual do Windows 11 escuro no Plasma. Decoracao, painel e splash vem do Win11OS (creditos em
# vendor/win11os/); as cores das janelas sao do Windows11Dark, medido nos prints do Windows do
# dono; os icones, do bin/win11-icons.sh. So gravar o arquivo nao muda nada na tela: cada peca
# tem a propria chave de config. Selecao e cinza, sem azul; janela e barra opacas, e vidro so
# no menu iniciar e nas janelinhas da barra.
set -uo pipefail

command -v kwriteconfig6 >/dev/null 2>&1 || exit 0

kwriteconfig6 --file kdeglobals --group General --key ColorScheme Windows11Dark
# Breeze, e nao Kvantum: ele segue o esquema de cores a risca, e o Win11OS do Kvantum traz uma
# paleta azulada propria. Windows11Dark foi medido nos prints do Windows do dono.
kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle Breeze

kwriteconfig6 --file kdeglobals --group General --key AccentColorFromWallpaper false
# Sem cor de destaque avulsa: ela passaria por cima da selecao cinza do esquema.
kwriteconfig6 --file kdeglobals --group General --key AccentColor --delete
plasma-apply-colorscheme Windows11Dark >/dev/null 2>&1

# Icones do Windows 11 (bin/win11-icons.sh) e cursor W11 Tail (credito em vendor/w11-tail-cursor).
kwriteconfig6 --file kdeglobals --group Icons --key Theme Win11-dark
plasma-apply-cursortheme --size 24 W11-Tail-Cursor-light >/dev/null 2>&1
kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme W11-Tail-Cursor-light
gsettings set org.gnome.desktop.interface cursor-theme W11-Tail-Cursor-light 2>/dev/null

GTK3="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/settings.ini"
kwriteconfig6 --file "$GTK3" --group Settings --key gtk-theme-name Breeze-Dark
kwriteconfig6 --file "$GTK3" --group Settings --key gtk-icon-theme-name Win11-dark
kwriteconfig6 --file "$GTK3" --group Settings --key gtk-cursor-theme-name W11-Tail-Cursor-light

# O vidro do menu iniciar e o desfoque do KWin por tras de um fundo translucido do tema.
kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength 11
kwriteconfig6 --file kwinrc --group Effect-blur --key NoiseStrength 2
kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled false

# O nome depois de __aurorae__svg__ e o da pasta em aurorae/themes/, Win11OS-dark.
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.kwin.aurorae
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme "__aurorae__svg__Win11OS-dark"

# Letras de src/kcms/decoration/utils.cpp do KWin: I=Minimize, A=Maximize, X=Close. O
# default do pacote original poe os tres a esquerda (XAI); o Alexandre quer a direita,
# ordem do Windows.
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft ""
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight "IAX"

# Sem isso, janela maximizada mantem a faixa de borda invisivel do Aurorae e o cursor de
# redimensionar aparece encostado na tela -- sem borda visivel pra redimensionar de verdade.
kwriteconfig6 --file kwinrc --group Windows --key BorderlessMaximizedWindows false

kwriteconfig6 --file plasmarc --group Theme --key name Win11OS-dark
kwriteconfig6 --file ksplashrc --group KSplash --key Theme "com.github.yeyushengfan258.Win11OS-dark"

# panelOpacity=2 (Translucent) mesmo com a barra opaca, que e opaca pelo desenho do tema: com
# 1 o Plasma tira o desfoque de tudo que abre a partir dela, menu iniciar junto. O numero do
# painel muda a cada instalacao limpa, entao acha todo "[PlasmaViews][Panel N]" que existir.
paineis="$(awk -F'[][]' '/^\[PlasmaViews\]\[Panel [0-9]+\]$/ { print $4 }' \
    "${XDG_CONFIG_HOME:-$HOME/.config}/plasmashellrc" 2>/dev/null | sort -u)"
for painel in $paineis; do
    kwriteconfig6 --file plasmashellrc --group PlasmaViews --group "Panel $painel" \
        --group Defaults --key panelOpacity 2
done

# KWin recarrega decoracao e temas com um sinal, sem derrubar o compositor.
if command -v qdbus6 >/dev/null 2>&1; then
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1
    qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect blur >/dev/null 2>&1
fi

# ColorScheme, widgetStyle, o tema do plasmarc e a opacidade do painel so pegam depois
# que o shell recarrega.
if /usr/bin/systemctl --user is-active --quiet plasma-plasmashell.service; then
    /usr/bin/systemctl --user restart plasma-plasmashell.service
fi
