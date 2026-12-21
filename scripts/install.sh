#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 dan2
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$ROOT/build"

"$ROOT/scripts/build.sh"
"$ROOT/scripts/translate.sh"

QMLDIR="/usr/lib64/qt6/qml/org/dan2/ds4control"

# The QML plugin must live in a directory Qt searches for imports. System-wide
# installation needs root; the sudo prompt is provided by pkexec (polkit agent).
pkexec sh -c "install -d '$QMLDIR' \
    && install -m 755 '$BUILD/qml/org/dan2/ds4control/libds4controlplugin.so' '$QMLDIR/libds4controlplugin.so' \
    && install -m 644 '$ROOT/qml/qmldir' '$QMLDIR/qmldir'"

# Install the KNotification event definitions and notification sounds for the current user.
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
NOTIFYRC_DIR="$DATA_DIR/knotifications6"
SOUNDS_DIR="$DATA_DIR/sounds"
install -Dm644 "$ROOT/ds4control.notifyrc" "$NOTIFYRC_DIR/ds4control.notifyrc"
install -Dm644 "$ROOT/sounds/connected.wav" "$SOUNDS_DIR/ds4control-connected.wav"
install -Dm644 "$ROOT/sounds/charging.wav" "$SOUNDS_DIR/ds4control-charging.wav"
install -Dm644 "$ROOT/sounds/charged.wav" "$SOUNDS_DIR/ds4control-charged.wav"

# Install or upgrade the plasmoid package for the current user.
if kpackagetool6 --type Plasma/Applet --show org.dan2.ds4control >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --upgrade "$ROOT/package"
else
    kpackagetool6 --type Plasma/Applet --install "$ROOT/package"
fi

echo "Installed. Preview with: plasmoidviewer -a org.dan2.ds4control"
