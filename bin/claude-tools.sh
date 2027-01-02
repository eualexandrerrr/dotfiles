#!/usr/bin/env bash
set -uo pipefail

NPM_PREFIX="${NPM_CONFIG_PREFIX:-$HOME/.npm-global}"
VENV="${CRAWL4AI_VENV:-$HOME/.local/share/crawl4ai/venv}"
PACOTES=(chrome-devtools-mcp @playwright/mcp obsidian-mcp @kaptionai/mcp-extension firebase-tools shadcn @google-cloud/spannercg)
falhou=0

ok()    { printf '  ok %s\n' "$*"; }
aviso() { printf '  !! %s\n' "$*"; falhou=1; }

faltando=()
for p in "${PACOTES[@]}"; do
    [[ -f "$NPM_PREFIX/lib/node_modules/$p/package.json" ]] || faltando+=("$p")
done
if (( ${#faltando[@]} == 0 )); then
    ok "MCPs do npm ja presentes"
elif NPM_CONFIG_PREFIX="$NPM_PREFIX" npm install -g --no-fund --no-audit "${faltando[@]}" >/dev/null; then
    ok "MCPs do npm instalados: ${faltando[*]}"
else
    aviso "npm nao instalou: ${faltando[*]}"
fi

if [[ -x $VENV/bin/python ]] && "$VENV/bin/python" -c 'import importlib.util as u,sys; sys.exit(not (u.find_spec("crawl4ai") and u.find_spec("mcp")))'; then
    ok "crawl4ai ja presente"
elif command -v uv >/dev/null 2>&1 \
    && uv venv --quiet --allow-existing --python 3.13 "$VENV" \
    && uv pip install --quiet --python "$VENV/bin/python" crawl4ai mcp \
    && "$VENV/bin/python" -m playwright install chromium >/dev/null; then
    ok "crawl4ai instalado em $VENV"
else
    aviso "crawl4ai nao instalado"
fi

exit "$falhou"
