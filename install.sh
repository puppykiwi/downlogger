#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_ID="org.kde.downlogger"

if kpackagetool5 --type Plasma/Applet --show "${APP_ID}" >/dev/null 2>&1; then
    echo "Upgrading ${APP_ID}..."
    kpackagetool5 --type Plasma/Applet --upgrade "${SCRIPT_DIR}"
else
    echo "Installing ${APP_ID}..."
    kpackagetool5 --type Plasma/Applet --install "${SCRIPT_DIR}"
fi

echo "Done. You can add 'Downlogger' via KDE's 'Add Widgets...' menu or test with:"
echo "  plasmawindowed ${APP_ID}"
