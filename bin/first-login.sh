#!/usr/bin/env bash
# Roda o setup.sh inteiro uma vez, no primeiro login grafico depois da instalacao. Quem chama
# e a first-login.service; para refazer na mao, dot config.
set -uo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
estado="$HOME/.local/state/dotfiles"
feito="$estado/first-login.ok"
registro="$estado/first-login.log"
mkdir -p "$estado"
[[ -f $feito ]] && exit 0

avisar() { command -v notify-send >/dev/null 2>&1 && notify-send -a dotfiles "$1" "$2"; return 0; }

avisar "Terminando a instalação" "Tema, barra e telas estão entrando. A barra pode piscar."
# O VS Code e compilado do fork e leva uns 20 min: fica para o fim, com o desktop ja pronto.
read -ra etapas <<<"$(bash "$DOTFILES_DIR/setup.sh" --lista | sed 's/^etapas: //; s/\bvscode \?//')"
bash "$DOTFILES_DIR/setup.sh" "${etapas[@]}" >"$registro" 2>&1
codigo=$?

# Aviso de etapa (RicePanel ainda sem codigo, por exemplo) sai com 1 e nao impede o resto.
if grep -qE 'setup completo|aviso\(s\):' "$registro"; then
    touch "$feito"
    (( codigo == 0 )) && titulo="Desktop pronto" || titulo="Desktop pronto, com avisos"
    avisar "$titulo" "O VS Code ainda está compilando, uns 20 min. Espere por ele antes de reiniciar."
    if bash "$DOTFILES_DIR/setup.sh" vscode >>"$registro" 2>&1; then titulo="Tudo pronto"; else titulo="Pronto, com aviso no VS Code"; fi
    avisar "$titulo" "Reinicie uma vez para os ajustes de boot valerem. Registro em $registro"
    exit 0
fi
avisar "A configuração parou no meio" "Rode dot config no terminal. Registro em $registro"
exit 1
