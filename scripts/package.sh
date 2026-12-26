#!/bin/sh
# Build dist/<widget>-<version>.plasmoid for both widgets.
set -eu
cd "$(dirname "$0")/.."

mkdir -p dist
for widget in sysbar ailimits; do
    version=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Version"])' "$widget/metadata.json")
    file="$PWD/dist/$widget-$version.plasmoid"
    rm -f "$file"
    (cd "$widget" && zip -qr -X "$file" metadata.json contents -x '*/__pycache__/*')
    echo "$file"
done
