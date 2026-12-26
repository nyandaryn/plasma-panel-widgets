#!/bin/sh
# Install or upgrade the widgets for the current user.
# Usage: scripts/install.sh [sysbar] [ailimits]     (no widget named: both)
set -eu
cd "$(dirname "$0")/.."

command -v kpackagetool6 >/dev/null || { echo "kpackagetool6 not found: KDE Plasma 6 is required" >&2; exit 1; }
[ $# -gt 0 ] || set -- sysbar ailimits

for widget in "$@"; do
    [ -f "$widget/metadata.json" ] || { echo "unknown widget: $widget" >&2; exit 1; }
    if kpackagetool6 -t Plasma/Applet --show "io.github.nyandaryn.$widget" >/dev/null 2>&1; then
        kpackagetool6 -t Plasma/Applet --upgrade "$widget"
    else
        kpackagetool6 -t Plasma/Applet --install "$widget"
    fi
done
