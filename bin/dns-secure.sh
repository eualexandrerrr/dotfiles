#!/usr/bin/env bash
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONF=/etc/systemd/resolved.conf.d/50-dns.conf
STUB=/run/systemd/resolve/stub-resolv.conf

conn="$(nmcli -t -f NAME,TYPE,DEVICE con show --active 2>/dev/null | awk -F: '$2 ~ /ethernet|wireless/ {print; exit}')"
[[ -n $conn ]] || { printf 'dns: nenhuma conexao ativa\n' >&2; exit 1; }
dev="${conn##*:}"; conn="${conn%:*}"; conn="${conn%:*}"

nm() { sudo -n nmcli "$@" >/dev/null 2>&1 || nmcli "$@" >/dev/null 2>&1; }

plain() {
    sudo rm -f "$CONF"
    nm con mod "$conn" ipv4.ignore-auto-dns no ipv4.dns "" ipv6.ignore-auto-dns no ipv6.dns ""
    nm device reapply "$dev"
    sudo systemctl restart systemd-resolved
}

case "${1:-}" in
    --restore) plain; printf 'dns: %s voltou pro DNS do roteador\n' "$conn"; exit 0 ;;
    "") ;;
    *) printf 'uso: dns-secure.sh [--restore]\n' >&2; exit 1 ;;
esac

if ! timeout 5 bash -c '</dev/tcp/1.1.1.1/853' 2>/dev/null && ! timeout 5 bash -c '</dev/tcp/8.8.8.8/853' 2>/dev/null; then
    printf 'dns: a porta 853 esta fechada nesta rede, nada mudou\n' >&2
    exit 1
fi

mtu=auto
if ! ping -4 -M do -s 1472 -c 3 -W 1 1.1.1.1 >/dev/null 2>&1 \
   && ping -4 -M do -s 1464 -c 3 -W 1 1.1.1.1 >/dev/null 2>&1; then
    mtu=1492
    sudo ip link set dev "$dev" mtu 1492
fi

sudo install -Dm644 "$ROOT/system$CONF" "$CONF"
nm con mod "$conn" ipv4.dns "" ipv4.ignore-auto-dns yes ipv6.dns "" ipv6.ignore-auto-dns yes 802-3-ethernet.mtu "${mtu/auto/0}"
sudo ln -sf "$STUB" /etc/resolv.conf
sudo systemctl enable systemd-resolved >/dev/null 2>&1
sudo systemctl restart systemd-resolved
nm general reload
nm device reapply "$dev"

for _ in 1 2 3 4 5; do
    if timeout 5 getent ahosts archlinux.org >/dev/null; then
        printf 'dns: %s com DNS criptografado (Cloudflare e Google), mtu %s\n' "$conn" "$mtu"
        exit 0
    fi
    sleep 1
done
plain
printf 'dns: o DNS criptografado nao respondeu, voltei pro do roteador\n' >&2
exit 1
