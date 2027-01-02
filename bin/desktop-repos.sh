#!/usr/bin/env bash
# Baixa os programas proprios que faltarem em ~/Apps/desktop. O que ja existe nunca e tocado.
set -uo pipefail

BASE="$HOME/Apps/desktop"
DONO="${GITHUB_DONO:-eualexandrerrr}"
# pasta|repositorio|ramo
REPOS=(
    "Termax|Termax|main"
    "Termax-Chrome|Termax-Chrome|main"
    "RiceExtension|RiceExtension|main"
    "RicePanel|RicePanel|main"
    "Obscura|obscura|nosso"
)
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15"
export GIT_TERMINAL_PROMPT=0
falhou=0
mkdir -p "$BASE"

for linha in "${REPOS[@]}"; do
    IFS='|' read -r pasta repo ramo <<<"$linha"
    destino="$BASE/$pasta"
    [[ -d $destino/.git ]] && { printf '  ok %s ja clonado\n' "$pasta"; continue; }
    if [[ -d $destino ]] && ! rmdir "$destino" 2>/dev/null; then
        printf '  !! %s existe com arquivos e sem git, nao mexi\n' "$destino"
        falhou=1
        continue
    fi
    parcial="$(mktemp -d "$BASE/.clone.XXXXXX")"
    if git clone --quiet --branch "$ramo" "git@github.com:$DONO/$repo.git" "$parcial/r" 2>/dev/null \
        || git clone --quiet --branch "$ramo" "https://github.com/$DONO/$repo.git" "$parcial/r" 2>/dev/null; then
        mv "$parcial/r" "$destino"
        printf '  ok %s clonado\n' "$pasta"
    else
        printf '  !! %s nao clonado (sem chave do GitHub ou sem rede)\n' "$pasta"
        falhou=1
    fi
    rm -rf "$parcial"
done
exit "$falhou"
