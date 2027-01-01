# zsh: plugins dos repos oficiais + starship. Sem oh-my-zsh.

HISTFILE="$HOME/.zsh_history"
HISTSIZE=1000000
SAVEHIST=$HISTSIZE
setopt EXTENDED_HISTORY HIST_IGNORE_DUPS SHARE_HISTORY AUTO_CD

autoload -Uz compinit
() {
    setopt local_options extended_glob
    if [[ -n $HOME/.zcompdump(#qN.mh-24) ]]; then compinit -C; else compinit && touch "$HOME/.zcompdump"; fi
}
zstyle ':completion:*' menu select
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{yellow}%B%d%b%f'
zstyle ':completion:*' special-dirs true
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$HOME/.cache/zsh/compcache"

# Tab progressivo: tenta exato, depois ignorando maiuscula, depois o pedaco digitado como
# prefixo de qualquer trecho separado por . _ -, e por fim como substring em qualquer
# posicao. So passa pro proximo quando o anterior nao acha nada, entao o match exato
# continua ganhando quando existe.
zstyle ':completion:*' matcher-list '' 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'

# Arquivos ocultos entram no Tab sem precisar digitar o ponto: "dot<Tab>" acha .dotfiles.
# So na completion -- setopt globdots seria global e faria "rm *" pegar oculto tambem.
_comp_options+=(globdots)

source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
[[ -f /usr/share/fzf/key-bindings.zsh ]] && source /usr/share/fzf/key-bindings.zsh
[[ -f /usr/share/fzf/completion.zsh ]]   && source /usr/share/fzf/completion.zsh

export BROWSER="google-chrome-stable"
export TERMINAL="ghostty"
export EDITOR="micro"
export CLAUDE_CODE_TMPDIR="/var/tmp/claude-$UID"

# Aliases
alias poweroff="sudo poweroff"
alias reboot="sudo reboot"
alias pacman="sudo pacman"
alias pacman-key="sudo pacman-key"
alias mkinitcpio="sudo mkinitcpio"
# Funcao, nao alias: `systemctl --user` com sudo vira o gerenciador do ROOT, que nao
# enxerga as units da sessao -- dai `--user list-units` devolver zero no terminal e o
# numero certo quando chamado por caminho absoluto. Aqui o sudo so entra quando o comando
# e de sistema E realmente muda estado.
systemctl() {
    local arg
    for arg in "$@"; do
        case "$arg" in
            --user|--machine=*) command systemctl "$@"; return ;;
        esac
    done
    case "${1:-}" in
        status|list-*|show|cat|is-*|get-default|help|--help|--version|"")
            command systemctl "$@" ;;
        *)  sudo systemctl "$@" ;;
    esac
}
alias rsync="sudo rsync"
alias dd="sudo dd"
alias dot="$HOME/.dotfiles/bin/dot.sh"

# Deploy do servidor Michigan Roleplay. `noglob` deixa passar os alvos do script
# sem aspas: deploy [peds], deploy alx_*, deploy ALL configs --ler
[[ -f "$HOME/MichiganRoleplay/DeployFiles/deploy.mjs" ]] && \
    alias deploy="noglob node $HOME/MichiganRoleplay/DeployFiles/deploy.mjs"

if [[ -t 0 ]]; then
    command -v eza     >/dev/null 2>&1 && alias ls="eza --icons --group-directories-first"
    command -v eza     >/dev/null 2>&1 && alias ll="eza -lah --icons --group-directories-first --git"
    command -v eza     >/dev/null 2>&1 && alias lt="eza --tree --level=2 --icons"
    command -v bat     >/dev/null 2>&1 && alias cat="bat --plain"
    command -v lazygit >/dev/null 2>&1 && alias lg="lazygit"
    command -v dust    >/dev/null 2>&1 && alias du="dust"
    command -v duf     >/dev/null 2>&1 && alias df="duf"
    command -v procs   >/dev/null 2>&1 && alias ps="procs"
fi

# x: Claude Code sem parar pra pedir permissao a cada ferramenta. Sem --model de
# proposito: assim obedece o "model" do ~/.claude/settings.json (hoje opus[1m],
# Opus 5 com 1M de contexto) e o que for escolhido no /model.
if command -v claude >/dev/null 2>&1; then
    _claude_sync() { node "$HOME/Claude/ferramentas/sincroniza-contas-claude.cjs" --quieto 2>/dev/null; node "$HOME/.dotfiles/bin/claude-trust.mjs" "$PWD"; }
    x()  { _claude_sync; CLAUDE_CONFIG_DIR="$HOME/.claude1" claude --dangerously-skip-permissions --effort medium "$@"; _claude_sync; }
    x1() { x "$@"; }
    x2() { _claude_sync; env -u CLAUDE_CONFIG_DIR claude --dangerously-skip-permissions --effort medium "$@"; _claude_sync; }
fi
if command -v codex >/dev/null 2>&1; then
    codex() {
        (( ${@[(I)--no-daemon]} )) && { command codex "$@"; return; }
        case "$1" in
            resume|fork) command codex "$1" --no-daemon "${@:2}" ;;
            agents|exec|e|review|login|logout|mcp|plugin|app-server|remote-control|completion|update|doctor|sandbox|debug|queue|archive|delete|unarchive|migrate-*|exec-server|features|help|-h|--help|-V|--version) command codex "$@" ;;
            *) command codex --no-daemon "$@" ;;
        esac
    }
    g() { codex "$@"; }
fi
command -v zoxide  >/dev/null 2>&1 && eval "$(zoxide init zsh)"
command -v mise    >/dev/null 2>&1 && eval "$(mise activate zsh)"
# Depois do fzf de proposito: o atuin fica com o Ctrl+R, o fzf com o Ctrl+T.
command -v atuin   >/dev/null 2>&1 && eval "$(atuin init zsh --disable-up-arrow)"
command -v starship >/dev/null 2>&1 && eval "$(starship init zsh)"

# Terminal aberto por uma sessão do Claude Code herda CLAUDE_CODE_CHILD_SESSION=1,
# e um `claude` iniciado aqui vira "sessão filha": não grava transcript e some do
# /resume. Num shell interativo essa marca é sempre falsa — limpar.
[[ -o interactive && -n "$CLAUDE_CODE_CHILD_SESSION" ]] && unset CLAUDE_CODE_CHILD_SESSION

# Ctrl+Backspace: o ghostty manda Alt+Backspace (\e\x7f). O keymap emacs ja resolve,
# mas o atuin e o fzf reescrevem bindings, entao amarrar depois deles garante.
bindkey '^[^?' backward-kill-word
bindkey '^H'   backward-kill-word
# Ctrl+Delete apaga a palavra pra frente: ghostty e o terminal do VS Code
# mandam \e[3;5~, que o zsh nao conhece de fabrica (e Delete puro, \e[3~, tambem nao).
bindkey '^[[3~'   delete-char
bindkey '^[[3;5~' kill-word

# Seta pra cima filtra o historico pelo que ja esta escrito: "cd" + seta so passeia pelos
# cd anteriores. Com o cursor no meio de um comando de varias linhas, anda entre as linhas.
# O atuin sobe com --disable-up-arrow justamente pra deixar a seta livre pra isso; o Ctrl+R
# continua sendo dele.
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search

# No menu do Tab com varios candidatos, as setas navegam a lista.
zmodload zsh/complist
bindkey -M menuselect '^[[A' up-line-or-history
bindkey -M menuselect '^[[B' down-line-or-history
bindkey -M menuselect '^[[C' forward-char
bindkey -M menuselect '^[[D' backward-char

source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
