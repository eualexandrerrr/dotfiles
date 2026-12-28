# CLAUDE.md

Pos-instalacao da maquina de desenvolvimento: pacotes, driver, KDE Plasma, servicos e os
arquivos de configuracao que valem versionar, cada um no seu pacote, linkado pelo GNU Stow.
Repo remoto: `github.com/eualexandrerrr/dotfiles`, branch `main`.

## Quem e o que

Xande (`eualexandrerrr`), dev Lua/JS, dono do servidor MichiganRoleplay (RedM). Esta e a
maquina de desenvolvimento dele, Arch Linux com **KDE Plasma** em Wayland. O repo e a
pos-instalacao: pacotes, driver, compositor, servicos e os arquivos de configuracao que
valem versionar, cada um no seu pacote, linkado pelo GNU Stow.

Comunicacao em portugues do Brasil, direto, sem enrolacao. Ele odeia comentario em codigo
novo: mantem so os que ja existem, nunca adiciona. Em troubleshooting, um comando por vez
e espera o resultado antes do proximo. Commits e pushes saem no nome dele, sem co-autor e
sem mencionar Claude na mensagem.

## O que esta acontecendo agora

Em 24/12/2026 ele decidiu sair do Windows e reinstalar pelo instalador proprio
(`github.com/eualexandrerrr/MyArchISO`), que clona este repo e roda o `install.sh`. O objetivo e
o desktop sair configurado inteiro de primeira, sem toque manual.

O desktop e **KDE Plasma no estilo do Android novo (Material 3 Expressive)**, aprovado por ele em
26/12/2026 no lugar da cara de Windows 11: preto neutro, destaque lilas, letra Google Sans Flex. A
barra segue embaixo, 48 px, com menu e icones no centro (`bin/apply-panel.sh`, monta uma vez no
primeiro login; `--force` refaz) e o Dolphin em Detalhes com abas e caminho completo (etapa
`arquivos`). Quem aplica: `bin/apply-theme-expressive.sh` (tema), `bin/apply-widgets.sh` (`widgets/`:
menu, painel rapido, relogio) e `bin/apply-screens-look.sh` (`screens/`: login, bloqueio, abertura,
desligar, Alt+Tab, volume na tela). O visual antigo volta com `bin/desktop-look.sh restore windows11`.
Fonte de widget e de tela entra por copia, nunca por stow: o KPackage recusa link para fora do pacote.

Placa-mae ASUS TUF Gaming B550M-PLUS, sem wifi e sem bluetooth. A **RTX 3090 e a unica placa de
video** e desenha os dois monitores, por DisplayPort. Ele nao gosta
de RGB: a luz dela fica sempre apagada pelo `gpu-lights-off.service` (ao ligar e ao voltar da suspensao). A RX 550, a VM Windows com passthrough e o
RedM local sairam em 24/12/2026, junto com os outros nove desktops e a configuracao do COSMIC.
Se um dia precisar, esta tudo no historico do git, no commit anterior a essa limpeza.

## Tres scripts, e so

| | o que faz | quando roda |
|---|---|---|
| `install.sh` | pacotes, driver, kernel, servicos, SDDM | mexeu no `packages.txt` |
| `setup.sh` | configura tudo -- sem rede, em segundos | mexeu numa config |
| `reload.sh` | recarrega a sessao de pe (telas, audio, plasmashell, KWin) | algo saiu do lugar agora |

```
~/.dotfiles/setup.sh [etapa...]
# links home perfil arquivos sistema graficos wallpaper energia teclado atalhos audio dns console chrome ricepanel vscode claude notificacoes painel janelas carteira tema servicos termax equipe
```

**Nome de pasta, arquivo e unit sempre em ingles.** Este repo e publico: `secrets/`, nao
`segredos/`; `apply-screens.sh`, nao `telas-aplicar.sh`. Vale pra tudo que tem nome no disco,
inclusive comando que ele digita. Comentario e mensagem de saida
continuam em portugues, e o `README.pt-BR.md` fica -- o sufixo diz o idioma do conteudo, nao
e nome em portugues.

Config nova entra como **etapa do `setup.sh`**, nunca como script solto novo na raiz. O que
mora em `bin/` e ferramenta chamada pelas etapas (ou pelo Alexandre a mao), nao ponto de
entrada. Etapa que falha vira aviso e as outras seguem. O `install.sh` so chama a etapa `home`:
as outras precisam do Plasma de pe, e quem roda todas e a `first-login.service`, uma vez, no
primeiro login grafico.

## Kernel

`linux-cachyos` (x86-64-v3) e o boot padrao, `linux-zen` a reserva, e o `nvidia-open-dkms` compila
o modulo para os dois (dai o `linux-cachyos-headers`). Nao instale `linux-cachyos-nvidia-open`: ele
conflita com o `nvidia-open-dkms` (`NVIDIA-MODULE`) e, com `--noconfirm`, o pacman aborta e o
kernel nao entra. Os outros ajustes de desempenho estao na `etapa_sistema`.

Arquivo de `/etc` mora em `system/etc/`, com o mesmo caminho do destino, e a etapa `sistema` copia
todos. Os links da home saem de um lugar so, `bin/links.sh`, usado pelo `install.sh` e pelo `setup.sh`.

## Cache de pacotes

`CacheDir` do pacman e `PKGDEST` do makepkg apontam pra `/home/.pkgcache/` (`pacman/`, do
usuario `alpm`, e `aur/`, do usuario). Fora da home de proposito: o pacman 6.1 baixa como o
`alpm` e `$HOME` e 700, entao dentro dela o download para em permissao negada. Como a `/home`
e a particao `Files`, que a opcao 3 da ISO nao formata, o que ja foi
baixado e o que ja foi compilado atravessam a reinstalacao: o pacman so busca o que mudou de
versao, e o `install_aur` compara a versao publicada no AUR com o `.pkg.tar.zst` guardado e
instala com `pacman -U` quando bate, caindo no `paru` so quando mudou. O `paccache.timer`
ganha um drop-in pra podar esses dois caches em vez de `/var/cache/pacman/pkg`. O drop-in
tambem libera a pasta: o servico original roda com `ProtectHome=yes` e nao enxerga a `/home`.

## Temporarios do Claude

`CLAUDE_CODE_TMPDIR` (no `.zshrc`) aponta pra `/var/tmp/claude-$UID`, no disco do sistema. O padrao
e `/tmp`, que e RAM: em 28/12/2026 as sessoes tinham 18 GB la. A regra fica em
`user-tmpfiles.d/claude-tmp.conf` e apaga o que passar de 3 dias sem gravacao.

`packages.txt` e a base; os pacotes do Plasma ficam em `packages/kde.txt`.

**O editor e o VS Code compilado do fork privado dele** (`github.com/eualexandrerrr/vscode`,
desde 12/09/2026; o RCode, editor proprio em Electron, parou de ser desenvolvido). Duas
branches: `upstream` espelha o microsoft/vscode, `main` tem os patches
rebaseados em cima da tag que o Arch empacota (`1.137.0` hoje), e o produto e o pacote
`code-rcode` -- o PKGBUILD do Arch pro `code`, copiado em `vscode/pkg/` com a fonte trocada,
`provides=('code')`, instalado em `/usr/lib/code` como o original. Quem compila e o
`bin/vscode-build.sh` (etapa `vscode` do `setup.sh`), so quando a `main` mudou desde o
marcador; o build exige Node do major do `.nvmrc` (24) e a maquina tem o 26, entao ele baixa
um Node 24 avulso pra `~/.cache/dotfiles/node` que so entra no PATH do makepkg. O `pkgver()`
le a tag pelo clone do GitHub: a tag tem que estar no fork (`vscode-build.sh rebase <tag>` sobe
ela junto). Config vai por stow: pacote `vscode/` com `settings.json` em `~/.config/Code - OSS`
e `~/.vscode-oss/argv.json` (`password-store: basic`, sem keyring); extensoes do Open VSX em
`vscode/extensions.txt`. `pkg/` e `extensions.txt` estao no `.stow-local-ignore`. O
`bin/vscode-workspaces.sh` so fixa o VS Code como padrao do `.code-workspace` e o logo no
gerenciador de arquivos; **projeto nao aparece no menu de aplicativos** (12/09/2026, "nao quero
que apareca ali"), o script apaga os `workspace-*.desktop` que escrevia antes.

**Telas.** A disposicao esta escrita uma vez so, no topo do `bin/apply-screens.sh`, que aplica
pelo kscreen-doctor; qual conector e qual tela sai do `bin/monitor.sh`, pela marca no EDID.

**Ambiente da sessao.** A etapa `graficos` gera `~/.config/environment.d/50-dotfiles.conf`
(`GTK_IM_MODULE=simple` pra acento em app GTK no ABNT2, `LANGUAGE`, cursor e variaveis da
NVIDIA) e repete no `/etc/environment`, porque o SDDM nao le `environment.d`.

**Toda mudanca de config termina aplicada na sessao real dele.** Ele acompanha olhando a
tela e decide vendo; config gravada que so aparece no proximo login e trabalho nao entregue.
No Plasma isso e `kwriteconfig6` mais o sinal certo, ou a propria GUI -- nunca "reinicia e ve".

**A tela dele nao pode cair.** Ele roda o Claude Code num terminal dentro da sessao grafica:
derrubar o compositor mata a conversa junto. Nada de `uwsm stop`, `systemctl restart sddm` ou
logout sem ele mandar, por escrito, naquela mensagem.

Nesta maquina `systemctl` e `pacman` pelados caem num wrapper com `sudo` que o sandbox
recusa ("sinalizador sem novos privilegios"). Use `/usr/bin/systemctl --user ...`; e nao
confie em `pacman -Q` para saber se um pacote existe -- ele responde "nao instalado" para
pacote instalado. Procure o binario com `command -v`. Para saber se um pacote EXISTE nos
repos, `pacman -Si <nome>` funciona.

O shell padrao e **zsh**: `for p in $var` nao faz word splitting. Em script de uso unico,
rode por `bash -c '...'` ou use array.

## Indice -- ler o arquivo ANTES de mexer no assunto

Os docs desta maquina moram no repositorio **privado** `~/Claude` (`maquina/docs/`), nunca
aqui: este repo e publico. Sem o clone, `git clone git@github.com:eualexandrerrr/Claude.git
~/Claude` -- o `install.sh` ja faz isso na etapa `clonar_central`.


| Vou mexer em... | Ler primeiro |
|---|---|
| Format, o que sobrevive em `/home`, perfil do Chrome, particoes | `~/Claude/maquina/docs/particoes-e-format.md` |
| Pacote do stow, onde um arquivo novo entra, regra do `--no-folding` | `~/Claude/maquina/docs/estrutura-repo.md` |
| Rodar o `install.sh`, entender etapa que falhou | `~/Claude/maquina/docs/install-fluxo.md` |
| Disposicao de telas, marca de cada monitor (`screens.conf`) | `~/Claude/maquina/docs/monitores.md` |
| VS Code: fork privado, pacote `code-rcode`, `bin/vscode-build.sh`, extensoes | `~/Claude/maquina/docs/vscode.md` |
| DNS, keyring, por que NAO instalar gnome-keyring | `~/Claude/maquina/docs/dns-e-keyring.md` |
| Boot lento, initramfs, MariaDB sob demanda, Baloo, desempenho geral | `~/Claude/maquina/docs/desempenho.md` |
| Suspender, hibernar, apagar monitor por inatividade | `~/Claude/maquina/docs/energia.md` |
| Desligar travado ou lento, tela preta no shutdown, fonte e cor do console | `~/Claude/maquina/docs/energia.md` |
| Pastas da home, XDG, onde criar projeto novo | `~/Claude/maquina/docs/home-enxuta.md` |
| Memoria RAM, frequencia, timings, FCLK, DOCP, 4 pentes | `~/Claude/maquina/docs/memoria-ram.md` |
| RDP no servidor Windows, onde a senha mora | `~/Claude/maquina/docs/rdp.md` |
| Radmin VPN, bandeja XEmbed do Wine, icone que nao aparece na bandeja | `~/Claude/maquina/docs/radmin-vpn.md` |
| Pagina inicial do Chrome, politica gerenciada | `~/Claude/maquina/docs/chrome-inicio.md` |
| Algo quebrado depois do format | `~/Claude/maquina/docs/se-quebrar-no-format.md` |
| Saber por que uma correcao foi feita | `~/Claude/maquina/docs/historico-commits.md` |
| Android SDK, AVD, emulador, `bin/android-sdk.sh` | `~/Claude/maquina/docs/android.md` |
| Settings do Claude Code, o que do `~/.claude` e versionado | `~/Claude/maquina/docs/install-fluxo.md` |
