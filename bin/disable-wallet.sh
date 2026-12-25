#!/usr/bin/env bash
set -uo pipefail

command -v kwriteconfig6 >/dev/null 2>&1 || exit 1

kwriteconfig6 --file kwalletrc --group Wallet --key Enabled --type bool false
kwriteconfig6 --file kwalletrc --group Wallet --key "First Use" --type bool false
kwriteconfig6 --file kwalletrc --group KSecretD --key Enabled --type bool false
kwriteconfig6 --file kwalletrc --group org.freedesktop.secrets --key apiEnabled --type bool false

servicos="${XDG_DATA_HOME:-$HOME/.local/share}/dbus-1/services"
mkdir -p "$servicos"
for nome in org.kde.kwalletd6 org.kde.secretservicecompat org.kde.secretprompter \
    org.freedesktop.impl.portal.desktop.kwallet; do
    printf '[D-BUS Service]\nName=%s\nExec=/usr/bin/false\n' "$nome" > "$servicos/$nome.service"
done

busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig >/dev/null 2>&1
pkill -x ksecretd
pkill -x kwalletd6
exit 0
