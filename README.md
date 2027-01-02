[Português](README.pt-BR.md)

# dotfiles

Post-install for my development machine: **Arch Linux + KDE Plasma** on Wayland, with an RTX
3090. Every config in its own package, symlinked by GNU Stow.

The desktop is Plasma styled after Material 3 Expressive: bottom taskbar with the menu and icons centered,
tray and clock on the right, and Dolphin in Details view with tabs and a clickable path. The rest
of the repo covers what Plasma does not do: driver, system tuning, packages and credentials.

```
git clone https://github.com/eualexandrerrr/dotfiles ~/.dotfiles
bash ~/.dotfiles/install.sh
```

Three scripts, that is all. All idempotent:

| | what | when |
|---|---|---|
| `install.sh` | packages, driver, kernel, services, login manager | you touched `packages.txt` |
| `setup.sh` | configures everything; `projetos` clones the missing programs | you touched a config |
| `reload.sh` | reloads the session already running | something drifted just now |

After `install.sh`, reboot: the first graphical login runs the whole `setup.sh` by itself, once
(`first-login.service`, log in `~/.local/state/dotfiles/first-login.log`), and tells you when to
reboot again.

`setup.sh` steps: `links home perfil arquivos sistema graficos wallpaper energia teclado atalhos audio dns console projetos claude chrome ricepanel vscode notificacoes painel janelas carteira tema termax servicos obscura equipe`.

## Kernel

`install.sh` installs `linux-cachyos` built for x86-64-v3 from the
[CachyOS](https://github.com/CachyOS/linux-cachyos) repository, and Arch's `nvidia-open-dkms`
builds the GPU module for it and for `linux-zen`. CachyOS becomes the default boot
entry only if the GPU module is in place; `linux-zen` stays in the menu as a fallback. The
repository goes last in `pacman.conf`, so everything else still comes from Arch.

After a kernel or driver update, `dkms status` must list both as `installed`. If one fails to
build, the other one is still in the boot menu.

## Package cache

Pacman and makepkg keep everything under `/home/.pkgcache/`, which lives on the `Files`
partition and is never formatted. Reinstalling redownloads and rebuilds only what changed
version.

## Taskbar, files and displays

The taskbar is built once, on first login, by `apply-panel.service`. To rebuild it:
`~/.dotfiles/bin/apply-panel.sh --force`.

The display arrangement is written at the top of `bin/apply-screens.sh` and applied by
kscreen-doctor. Which connector is which screen comes from `bin/monitor.sh`, by EDID brand.

The `graficos` step writes `~/.config/environment.d/50-dotfiles.conf` and the same variables to
`/etc/environment`: `GTK_IM_MODULE=simple` for dead keys in GTK apps on ABNT2, `LANGUAGE`, the
cursor and the NVIDIA driver ones.

---

## What I use

| Role | Program |
|---|---|
| Desktop | `plasma-meta` (panel, KRunner, Klipper, powerdevil) |
| Files | `dolphin` |
| Screenshots | `spectacle` (screen, region, annotation and video) |
| Terminal | `ghostty` + zsh with `starship`, `atuin`, `fzf`, `zoxide` |
| Editor | `micro` (terminal) · RCode (GUI) |

---

## The four techniques holding this up

**1. Match monitors by brand, never by connector.** Swapping the motherboard renumbers the
ports, and a rule pinned to `DP-1` starts applying to the wrong screen. No versioned file
holds a connector name: the brand lives in `screens.conf` and is resolved at use time by
`bin/monitor.sh`, which reads the EDID straight from `/sys/class/drm`. Depending on no
compositor, it works the same inside the session, on a tty, or in a systemd
`ExecCondition=`.

**2. The session environment lives in `environment.d`.** `systemd --user` starts the Plasma
session and reads `~/.config/environment.d/`. That is where `GTK_IM_MODULE=simple` fixes dead
keys in GTK apps on an ABNT2 keyboard.

**3. Stow with `--no-folding --restow`.** Without `--no-folding`, stow symlinks the whole
directory and apps start writing inside the repo. A package is any folder with a dotted entry
at its root (`.config`, `.zshrc`); a folder without one is tooling.

**4. The Chrome profile must not depend on a keyring.** On the `basic` backend cookies are
`v10` and self-contained: the profile survives a reinstall without depending on the login
password staying the same. On `v11` the key moves into the keyring, and since login here is
automatic nobody types the password that unlocks it — you would wake up logged out of
everything.

Until 09/2026 this was guaranteed by installing no keyring at all. `plasma-meta` pulls in
`kwallet-pam`, and `pam_kwallet` lands in `/etc/pam.d/sddm` on its own, so now there is one.
What holds the guarantee is `--password-store=basic` in `chrome/.config/chrome-flags.conf`.
`gnome-keyring` stays out of `packages.txt`.

---

## Shortcuts

Plasma's own, out of the box — `Meta` opens the menu, `Meta+Space` KRunner, `Print` Spectacle,
`Meta+L` locks. Change any of them in **System Settings > Shortcuts**, not in a file here.

---

## Hardware

![The machine](docs/img/maquina.jpg)

| Part | Model |
|---|---|
| CPU | Ryzen 7 5700X (8c/16t, no integrated graphics) |
| Motherboard | ASUS TUF Gaming B550M-PLUS — **no wifi, no bluetooth** |
| RAM | 64 GB DDR4 dual channel (4x16 GB) |
| GPU | Gainward RTX 3090 24 GB |
| SSD | Corsair MP700 ELITE 932 GB, single M.2 |
| PSU | 850 W Gold |
| Case | PCYes Forcefield Mini Black Vulcan (GPU up to 310 mm) |
| Monitors | ASUS XG27ACS 1440p180 (main) · LG UltraGear 1080p144 (portrait) |

![Motherboard and the 3090](docs/img/placas.jpg)

Both monitors run off the 3090 over DisplayPort: the ASUS at 2560x1440@180 and the rotated LG at
1920x1080@144. Networking is wired only. `bin/apply-screens.sh` reapplies the layout on a timer
because KWin forgets it after the screen blanks.

---

## When the desktop does not come up

| Command | What it does |
|---|---|
| `dot config` / `dot reload` | runs `setup.sh` / reloads displays, audio, panel and KWin |
| `dot status` | checks Plasma binaries, sddm, autologin, services and the displays |
| `dot telas` | GPUs, driver per `card`, connected outputs, roles from `screens.conf` |
| `dot erros` / `dot log` | warnings from the last install / the whole log (`-f` follows) |
| `dot instalar` / `dot zero` | `git pull` + reinstall / wipe and clone from scratch |

The log lives in `~/.local/state/dotfiles/install.log`. If that is not enough — a desktop
that will not start leaves you on a tty, and a tty with no network has no way out — the answer
is the USB stick: **option 4** in the live menu reinstalls the dotfiles without formatting
anything.

### Gotchas

- The shell is zsh: `for p in $var` does not word-split. Use an array or `bash -c`.
- `pacman -Q` lies about installed packages on this machine. Use `command -v` for a binary and
  `pacman -Si` to check whether one exists in the repos.

## Credits

The current look follows Material 3 Expressive and is built on these projects:

- GPU light registers (`gpu-lights-off`): [OpenRGB](https://gitlab.com/CalcProgrammer1/OpenRGB), GPLv2.
- [Google Sans Flex](https://fonts.google.com/specimen/Google+Sans+Flex) by Google, OFL 1.1, in `vendor/google-sans-flex/`.
- [Material Symbols](https://github.com/google/material-design-icons) by Google, Apache-2.0, in `vendor/material-symbols/`.
- [KDE Plasma](https://invent.kde.org/plasma): the widgets in `widgets/`, the screens in `screens/`
  (lock, logout, login, window switcher, on-screen display) and the Union style in `plasma/` started
  from the Breeze, Kickoff, Task Manager, System Tray, SDDM and KWin sources, GPL/LGPL-2.0-or-later
  and BSD-2-Clause, with the original copyright lines kept in each derived file.

The previous Windows 11 look is still here. The `plasma/` package vendors the dark variant of the [Win11OS KDE theme](https://github.com/yeyushengfan258/Win11OS-kde)
by [yeyushengfan258](https://github.com/yeyushengfan258), licensed GPLv3 (kept in
`vendor/win11os/`): Aurorae window decoration, color scheme, Kvantum style and the Plasma
desktop/splash. Changed here: the panel, title bar, separators and task indicators were
recolored to match Windows 11 dark, and the Kvantum glass effect is off. Windows use the
Breeze widget style with the `Windows11Dark` color scheme, written for this repo.

Icons and cursor come from their own upstream sources:

- [Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme) by
  [yeyushengfan258](https://github.com/yeyushengfan258), GPLv3, credits in
  `vendor/win11-icons/`. Not stored here: `bin/win11-icons.sh` downloads a pinned commit and
  drops the small outline icons so the colored ones are used at every size.
- [Windows 11 Tail Cursor Concept](https://www.deviantart.com/jepricreations/art/Windows-11-Free-Tail-Cursor-Concept-962242647)
  (light, free version) by [jepriCreations](https://www.deviantart.com/jepricreations), agreement in
  `vendor/w11-tail-cursor/`. `bin/build-w11-tail-cursor.py` converts it to the Linux cursor format.
- [Fluent UI System Icons](https://github.com/microsoft/fluentui-system-icons) by Microsoft, MIT, in
  `vendor/fluent-ui-icons/`. `bin/apply-tray.sh` uses them, smaller, in the system tray.
- [Fluent cursors](https://github.com/vinceliuice/Fluent-icon-theme/tree/master/cursors)
  (`Fluent-dark-cursors`, alternative, prebuilt files at commit `c8a244f`) by
  [vinceliuice](https://github.com/vinceliuice), GPLv3, license in `vendor/fluent-cursors/`.
- Alternative wallpaper (`wallpaper/Andromeda_*.jpg`): Andromeda galaxy photo by Taavi Niittee,
  [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Andromeda_galaxy_2023.jpg), CC0,
  cropped to run across both monitors.
