[English](README.md)

# dotfiles

Pós-instalação da máquina de desenvolvimento: **Arch Linux + KDE Plasma** em Wayland, com uma
RTX 3090. Cada configuração no seu pacote, linkada pelo GNU Stow.

O desktop é o Plasma arrumado como o Windows 11: barra embaixo com o menu e os ícones no
centro, bandeja e relógio à direita, e o Dolphin em Detalhes, com abas e caminho clicável. O
resto do repo cuida do que o Plasma não faz: driver, tuning de sistema, pacotes e credenciais.

```
git clone https://github.com/eualexandrerrr/dotfiles ~/.dotfiles
bash ~/.dotfiles/install.sh
```

São três scripts, e só. Todos idempotentes:

| | o quê | quando |
|---|---|---|
| `install.sh` | pacotes, driver, kernel, serviços, gerenciador de login | mexeu no `packages.txt` |
| `setup.sh` | configura tudo — sem rede | mexeu numa config |
| `reload.sh` | recarrega a sessão que já está de pé | algo saiu do lugar agora |

Depois do `install.sh`, reinicie: o primeiro login gráfico roda o `setup.sh` inteiro sozinho, uma
vez (`first-login.service`, registro em `~/.local/state/dotfiles/first-login.log`), e avisa quando
dá para reiniciar de novo.

Etapas do `setup.sh`: `links home perfil arquivos sistema graficos wallpaper energia atalhos audio dns console chrome ricepanel vscode claude notificacoes painel tema servicos`.

## Kernel

O `install.sh` instala o `linux-cachyos` compilado para x86-64-v3, do repositório
[CachyOS](https://github.com/CachyOS/linux-cachyos), e o `nvidia-open-dkms` do Arch compila o
módulo da placa para ele e para o `linux-zen`. O CachyOS vira o boot
padrão só se o módulo da placa estiver no lugar; o `linux-zen` continua no menu como reserva. O
repositório entra por último no `pacman.conf`: o resto do sistema segue vindo do Arch.

Depois de atualizar kernel ou driver, `dkms status` tem que mostrar os dois como `installed`. Se
um não compilar, o outro continua no menu de boot.

## Cache de pacotes

Pacman e makepkg guardam tudo em `/home/.pkgcache/`, que fica na partição `Files` e não é
formatada. Reinstalar não rebaixa nem recompila nada que não mudou de versão.

## Barra, arquivos e telas

A barra é montada uma vez, no primeiro login, pela `apply-panel.service`. Para montar de novo:
`~/.dotfiles/bin/apply-panel.sh --force`.

A disposição das telas está escrita no topo do `bin/apply-screens.sh` e quem aplica é o
kscreen-doctor. Qual conector é qual tela sai do `bin/monitor.sh`, pela marca no EDID.

A etapa `graficos` grava `~/.config/environment.d/50-dotfiles.conf` e as mesmas variáveis em
`/etc/environment`: `GTK_IM_MODULE=simple` para acento em app GTK no ABNT2, `LANGUAGE`, o cursor
e as do driver NVIDIA.

---

## O que eu uso

| Função | Programa |
|---|---|
| Desktop | `plasma-meta` (painel, KRunner, Klipper, powerdevil) |
| Arquivos | `dolphin` |
| Captura | `spectacle` (tela, recorte, anotação e vídeo) |
| Terminal | `ghostty` + zsh com `starship`, `atuin`, `fzf`, `zoxide` |
| Editor | `micro` (terminal) · RCode (gráfico) |

---

## As quatro técnicas que sustentam tudo

**1. Monitor por marca, nunca por conector.** Trocar a placa-mãe renumera as portas, e regra
presa a `DP-1` passa a valer para a tela errada. Nenhum arquivo versionado guarda conector: a
marca mora em `screens.conf` e é resolvida na hora por `bin/monitor.sh`, que lê o EDID direto
de `/sys/class/drm`. Sem depender de compositor, funciona igual dentro da sessão, numa tty ou
num `ExecCondition=` de unit do systemd.

**2. O ambiente da sessão fica no `environment.d`.** Quem sobe a sessão do Plasma é o
`systemd --user`, e ele lê `~/.config/environment.d/`. É lá que `GTK_IM_MODULE=simple` conserta
acento em app GTK no teclado ABNT2.

**3. Stow com `--no-folding --restow`.** Sem o `--no-folding` o stow linka o diretório
inteiro e os apps passam a gravar dentro do repo. Pacote é a pasta com entrada começando em
ponto na raiz (`.config`, `.zshrc`); pasta sem isso é ferramenta.

**4. O perfil do Chrome não pode depender de keyring.** Com o backend `basic` os cookies são
`v10`, autossuficientes: o perfil sobrevive ao format sem depender de a senha de login
continuar a mesma. No `v11` a chave passa a morar no keyring, e como o login aqui é
automático ninguém digita a senha que o destrava — seria acordar deslogado de tudo.

Até 09/2026 isso se garantia não instalando keyring nenhum. O `plasma-meta` trouxe o
`kwallet-pam` como dependência e o `pam_kwallet` entra sozinho no `/etc/pam.d/sddm`, então
agora existe um. Quem segura a garantia é o `--password-store=basic` no
`chrome/.config/chrome-flags.conf`. `gnome-keyring` continua fora do `packages.txt`.

---

## Atalhos

Os do Plasma, de fábrica — `Meta` abre o menu, `Meta+Espaço` o KRunner, `Print` o Spectacle,
`Meta+L` bloqueia. Trocar qualquer um é em **Configurações do sistema > Atalhos**, não em
arquivo deste repo.

---

## Hardware

![Máquina montada](docs/img/maquina.jpg)

| Peça | Modelo |
|---|---|
| CPU | Ryzen 7 5700X (8c/16t, sem vídeo integrado) |
| Placa-mãe | ASUS TUF Gaming B550M-PLUS — **sem wifi e sem bluetooth** |
| RAM | 64 GB DDR4 dual channel (4x16 GB) |
| GPU | Gainward RTX 3090 24 GB |
| SSD | Corsair MP700 ELITE 932 GB, M.2 único |
| Fonte | 850 W Gold |
| Gabinete | PCYes Forcefield Mini Black Vulcan (GPU até 310 mm) |
| Monitores | ASUS XG27ACS 1440p180 (principal) · LG UltraGear 1080p144 (em pé) |

![Placa-mãe e a 3090](docs/img/placas.jpg)

Os dois monitores saem da 3090 por DisplayPort: o ASUS a 2560x1440@180 e o LG, girado, a
1920x1080@144. A rede é só por cabo. O `bin/apply-screens.sh` reaplica o layout de tempos em
tempos porque o KWin esquece sozinho depois de apagar a tela por inatividade.

---

## Quando o desktop não sobe

| Comando | O que faz |
|---|---|
| `dot config` / `dot reload` | roda o `setup.sh` / recarrega telas, áudio, painel e KWin |
| `dot status` | confere binários do Plasma, sddm, autologin, serviços e as telas |
| `dot telas` | GPUs, driver de cada `card`, saídas conectadas, papéis do `screens.conf` |
| `dot erros` / `dot log` | avisos da última instalação / log inteiro (`-f` acompanha) |
| `dot instalar` / `dot zero` | `git pull` + reinstala / apaga tudo e clona do zero |

Log em `~/.local/state/dotfiles/install.log`. Se nem isso resolver — compositor que não sobe
deixa você numa tty, e tty sem rede não tem saída — o caminho é o pendrive: **opção 4** do
menu do live reinstala os dotfiles sem formatar nada.

### Pegadinhas

- O shell é zsh: `for p in $var` não faz word splitting. Use array ou `bash -c`.
- `pacman -Q` mente sobre pacote instalado nesta máquina. Use `command -v` para binário e
  `pacman -Si` para saber se existe nos repos.

## Créditos

O pacote `plasma/` vendoriza a variante escura do [tema Win11OS KDE](https://github.com/yeyushengfan258/Win11OS-kde)
de [yeyushengfan258](https://github.com/yeyushengfan258), licença GPLv3 (mantida em
`vendor/win11os/`). Só entraram a decoração de janela Aurorae, o esquema de cores, o
estilo Kvantum e o tema de desktop/splash do look-and-feel da variante dark; o tema de
ícones e o de cursor que o pacote referencia são downloads separados da KDE Store e não
fazem parte deste repositório, por isso `bin/apply-theme-win11os-dark.sh` nunca mexe nessas
duas chaves. O `.kvconfig` vendorizado tem uma mudança deliberada em relação ao original:
`translucent_windows`, `blurring` e `popup_blurring` viraram `false` (janela e menu opacos
em vez do efeito vidro padrão do tema).

O tema de ícones e o de cursor que faltam no pacote Win11OS entram da fonte original de
cada um:

- [Tela-icon-theme](https://github.com/vinceliuice/Tela-icon-theme) (`Tela-dracula-dark`,
  mais a base `Tela-dracula` de que ele herda) de
  [vinceliuice](https://github.com/vinceliuice), GPLv3, créditos em `vendor/tela-icons/`.
- [Bibata_Cursor](https://github.com/ful1e5/Bibata_Cursor) (`Bibata-Modern-Ice`, pacote
  pré-compilado da release) de [ful1e5](https://github.com/ful1e5), GPLv3, créditos em
  `vendor/bibata-cursor/`.
