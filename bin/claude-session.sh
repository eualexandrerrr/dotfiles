#!/usr/bin/env bash
set -uo pipefail

STATE="${XDG_STATE_HOME:-$HOME/.local/state}/claude-session"
NETWORK_TIMEOUT_SEC=60

usage() { printf 'uso: %s pin [id] | unpin | once <nome> [frase] | open | run | status\n' "$(basename "$0")" >&2; exit 1; }

load() {
    [[ -s $STATE/id && -s $STATE/cwd ]] || return 1
    id="$(<"$STATE/id")"
    cwd="$(<"$STATE/cwd")"
}

running() {
    local file pid
    for file in "$HOME"/.claude/sessions/*.json; do
        [[ -f $file ]] || continue
        [[ "$(jq -r .sessionId "$file" 2>/dev/null)" == "$1" ]] || continue
        pid="$(jq -r .pid "$file")"
        [[ "$(cat "/proc/$pid/comm" 2>/dev/null)" == claude ]] && return 0
    done
    return 1
}

pin() {
    local id="${1:-${CLAUDE_CODE_SESSION_ID:-}}" file cwd
    [[ -n $id ]] || usage
    file="$(find "$HOME/.claude/projects" -maxdepth 2 -name "$id.jsonl" -print -quit)"
    [[ -n $file ]] || { printf 'sessao %s nao encontrada\n' "$id" >&2; exit 1; }
    cwd="$(jq -r 'select(.cwd != null) | .cwd' "$file" 2>/dev/null | head -n1)"
    [[ -z $cwd || $cwd == "$HOME" ]] && cwd="$HOME/.dotfiles"
    mkdir -p "$STATE"
    printf '%s\n' "$id" > "$STATE/id"
    printf '%s\n' "$cwd" > "$STATE/cwd"
    printf 'sessao %s volta sozinha no login, em %s\n' "$id" "$cwd"
}

once() {
    local name="${1:-}" prompt="${2:-}" file
    [[ -n $name ]] || usage
    for file in "$HOME"/.claude/sessions/*.json; do
        [[ -f $file && "$(jq -r .name "$file")" == "$name" ]] || continue
        [[ "$(cat "/proc/$(jq -r .pid "$file")/comm" 2>/dev/null)" == claude ]] || continue
        mkdir -p "$STATE"
        jq -c --arg prompt "$prompt" '{id: .sessionId, name, cwd, prompt: $prompt}' "$file" >> "$STATE/once"
        printf '%s volta uma vez, no proximo login\n' "$name"
        return 0
    done
    printf 'sessao aberta com o nome %s nao encontrada\n' "$name" >&2
    exit 1
}

open_once() {
    [[ -s $STATE/once ]] || return 0
    local line id args
    mv "$STATE/once" "$STATE/once.last"
    while IFS= read -r line; do
        id="$(jq -r .id <<<"$line")"
        running "$id" && continue
        args=(--retomar "$id" --nome "$(jq -r .name <<<"$line")" --pasta "$(jq -r .cwd <<<"$line")")
        [[ -n "$(jq -r .prompt <<<"$line")" ]] && args+=(--frase "$(jq -r .prompt <<<"$line")")
        node "$HOME/Claude/ferramentas/termax-abrir.mjs" "${args[@]}" </dev/null
    done < "$STATE/once.last"
}

case "${1:-}" in
    pin) pin "${2:-}" ;;
    unpin) rm -f "$STATE/id" "$STATE/cwd"; printf 'nenhuma sessao volta sozinha\n' ;;
    once) once "${2:-}" "${3:-}" ;;
    status)
        load || { printf 'nenhuma sessao fixada\n'; exit 0; }
        printf '%s em %s\n' "$id" "$cwd"
        if running "$id"; then printf 'aberta agora\n'; else printf 'fechada\n'; fi
        ;;
    open)
        open_once
        load || { printf 'nenhuma sessao fixada\n'; exit 0; }
        running "$id" && { printf 'sessao ja aberta\n'; exit 0; }
        exec ghostty --gtk-single-instance=false --working-directory="$cwd" -e "$(readlink -f "$0")" run
        ;;
    run)
        load || exit 0
        cd "$cwd" || exit 1
        for ((i = 0; i < NETWORK_TIMEOUT_SEC; i++)); do
            curl -s -o /dev/null -m 2 https://api.anthropic.com && break
            sleep 1
        done
        node "$HOME/.dotfiles/bin/claude-trust.mjs" "$cwd"
        prompt=()
        if [[ -s $STATE/prompt ]]; then
            prompt=("$(<"$STATE/prompt")")
            rm -f "$STATE/prompt"
        fi
        "$HOME/.local/bin/claude" --dangerously-skip-permissions --effort medium --resume "$id" "${prompt[@]}"
        exec "${SHELL:-/bin/zsh}" -l
        ;;
    *) usage ;;
esac
