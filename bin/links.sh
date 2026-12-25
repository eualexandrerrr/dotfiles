# Liga os pacotes do repo na home com o stow. Usado pelo install.sh e pelo setup.sh links;
# quem carrega define ok, warn e DOTFILES_DIR.
# shellcheck shell=bash

LINKS=0

backup_conflict() {
    # Limpa o caminho de um link que o stow vai criar. Tres casos:
    #   symlink pro repo que ainda resolve -> e o proprio stow, deixa
    #   symlink pro repo que nao resolve   -> resto de esquema antigo (links/, stow/), remove
    #   arquivo real ou link pra fora      -> backup com carimbo
    # Sobe pelos diretorios pais tambem: ~/.config/ghostty era symlink de DIRETORIO no
    # esquema antigo, e o stow precisa dele como diretorio de verdade pra por o link dentro.
    #
    # Roda uma vez por arquivo de cada pacote: aqui nada de $(...) no caminho comum, senao sao
    # centenas de milhares de processos e a etapa passa minutos parecendo travada.
    local target="$1" origem="$2" repo="$3"
    [[ $target -ef $origem ]] && return 0

    local caminho="$target"
    while [[ $caminho != "$HOME" && $caminho == "$HOME"/* ]]; do
        if [[ -L $caminho ]]; then
            local alvo
            alvo="$(readlink "$caminho")"
            [[ $alvo != /* ]] && alvo="$(dirname "$caminho")/$alvo"
            alvo="$(readlink -m "$alvo")"
            if [[ $alvo == "$repo"/* ]]; then
                if [[ -e $alvo ]]; then
                    return 0
                fi
                rm -f "$caminho"
                ok "$(basename "$caminho") era link de esquema antigo, removido"
            else
                local stamp
                stamp="$(date +%Y%m%d%H%M%S)"
                mv "$caminho" "$caminho.bak-$stamp"
                warn "$(basename "$caminho") era link pra fora do repo, movido para .bak-$stamp"
            fi
        elif [[ -f $caminho ]]; then
            local stamp
            stamp="$(date +%Y%m%d%H%M%S)"
            mv "$caminho" "$caminho.bak-$stamp"
            warn "$(basename "$caminho") existia, movido para $(basename "$caminho").bak-$stamp"
        fi
        caminho="${caminho%/*}"
    done
}

# Os pacotes ficam na raiz do repo, um por programa, e espelham o $HOME: zsh/.zshrc vira
# ~/.zshrc, git/.gitconfig vira ~/.gitconfig. O que distingue um pacote de uma
# pasta de ferramenta (bin, vm, wallpaper, perfil) e ter uma entrada com ponto na
# raiz -- .config, .local, .zshrc -- porque isso e o que o stow vai espelhar.
#
# --no-folding e obrigatorio: sem ele o stow linka o DIRETORIO inteiro quando ele nao
# existe no destino, e ai ~/.local/share/applications viraria um symlink pro repo -- o
# Chrome e os apps escrevem la, e essas gravacoes cairiam dentro do git. Com --no-folding
# ele cria os diretorios de verdade e linka so os arquivos, que e o comportamento antigo.
#
# -R (restow) desfaz e refaz: arquivo que saiu do repo perde o link, arquivo novo ganha.
link_packages() {
    local pkg nome repo src erro n falhou=0
    repo="$(readlink -f "$DOTFILES_DIR")"
    LINKS=0
    for pkg in "$DOTFILES_DIR"/*/; do
        nome="$(basename "$pkg")"
        [[ -n "$(find "$pkg" -mindepth 1 -maxdepth 1 -name '.*' -print -quit 2>/dev/null)" ]] || continue
        while IFS= read -r -d '' src; do
            backup_conflict "$HOME/${src#"$pkg"}" "$src" "$repo"
        done < <(find "$pkg" -type f -print0)

        if erro="$(stow --no-folding --restow --target="$HOME" --dir="$DOTFILES_DIR" "$nome" 2>&1)"; then
            n="$(find "$pkg" -type f | wc -l)"
            LINKS=$((LINKS+n))
            ok "$nome ($n arquivos)"
        else
            warn "stow falhou em $nome: ${erro//$'\n'/ }"
            falhou=1
        fi
    done
    update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true
    return "$falhou"
}
