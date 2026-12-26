#!/usr/bin/env bash
set -euo pipefail

SOURCE="$(dirname "$(dirname "$(readlink -f "$0")")")/kwin/decoration"
NAME=org.kde.expressive.frame.so
TARGET="${1:-/usr/lib/qt6/plugins/org.kde.kdecoration3}"

work="$(mktemp -d)"
trap 'rm -r -- "$work"' EXIT
cp "$SOURCE"/expressive.{cpp,json} "$work/"
flags=(-I"$work" -I/usr/include/KDecoration3 -I/usr/include/KF6/KCoreAddons)
read -ra qt < <(pkg-config --cflags --libs Qt6Gui)
/usr/lib/qt6/moc "${flags[@]}" -I/usr/include/qt6 -I/usr/include/qt6/QtCore "$work/expressive.cpp" -o "$work/expressive.moc"
g++ -std=c++20 -O2 -fPIC -shared -Wall "${flags[@]}" "$work/expressive.cpp" -o "$work/$NAME" \
    "${qt[@]}" -lkdecorations3 -lKF6CoreAddons -Wl,--no-undefined
if [[ -w $TARGET ]]; then
    install -Dm755 "$work/$NAME" "$TARGET/$NAME.new" && mv -f "$TARGET/$NAME.new" "$TARGET/$NAME"
else
    sudo -n install -Dm755 "$work/$NAME" "$TARGET/$NAME.new" && sudo -n mv -f "$TARGET/$NAME.new" "$TARGET/$NAME"
fi
