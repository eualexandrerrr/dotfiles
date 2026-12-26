#!/usr/bin/env bash
set -uo pipefail

HERE="$(cd "$(dirname "$(readlink -f "$0")")/../widgets" && pwd)"
TARGET="${WIDGETS_TARGET:-${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids}"
changed=1

for source in "$HERE"/*/metadata.json; do
    source="$(dirname "$source")"
    id="$(python3 -Ic 'import json, sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$source/metadata.json")" || exit 2
    stamp="$(find "$source" "$HERE/common" -type f -print0 | sort -z | xargs -0 cat | sha256sum | cut -d' ' -f1)"
    package="$TARGET/$id"
    [[ -f $package/.stamp && "$(<"$package/.stamp")" == "$stamp" ]] && continue
    mkdir -p "$TARGET"
    work="$(mktemp -d "$TARGET/.new-XXXXXX")"
    chmod 755 "$work"
    cp -r "$source/." "$work/"
    mkdir -p "$work/contents/ui/common"
    cp "$HERE"/common/*.qml "$work/contents/ui/common/"
    printf '%s\n' "$stamp" > "$work/.stamp"
    [[ -d $package ]] && rm -r -- "$package"
    mv "$work" "$package"
    printf 'apply-widgets: %s\n' "$id"
    changed=0
done
exit "$changed"
