#!/usr/bin/env bash
set -euo pipefail

SOURCE="$(dirname "$(dirname "$(readlink -f "$0")")")/dolphin-plugin"
NAME=expressivepadding.so
TARGET="${1:-/usr/lib/qt6/plugins/kf6/overlayicon}"

work="$(mktemp -d)"
trap 'rm -r -- "$work"' EXIT
cp "$SOURCE"/expressive.{cpp,json} "$work/"
flags=(-I"$work" -I/usr/include/KF6/KIOCore -I/usr/include/KF6/KIO -I/usr/include/KF6/KCoreAddons)
read -ra qt < <(pkg-config --cflags --libs Qt6Widgets)
/usr/lib/qt6/moc "${flags[@]}" -I/usr/include/qt6 -I/usr/include/qt6/QtCore "$work/expressive.cpp" -o "$work/expressive.moc"
g++ -std=c++20 -O2 -fPIC -shared -Wall "${flags[@]}" "$work/expressive.cpp" -o "$work/$NAME" \
    "${qt[@]}" -lKF6KIOCore -lKF6CoreAddons -Wl,--no-undefined
if [[ -w $TARGET ]]; then
    install -Dm755 "$work/$NAME" "$TARGET/$NAME.new" && mv -f "$TARGET/$NAME.new" "$TARGET/$NAME"
else
    sudo -n install -Dm755 "$work/$NAME" "$TARGET/$NAME.new" && sudo -n mv -f "$TARGET/$NAME.new" "$TARGET/$NAME"
fi
