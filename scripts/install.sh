#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 dan2
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$ROOT/build"

"$ROOT/scripts/build.sh"

# The built plugin is bundled inside "$BUILD/package", so installing the widget
# needs no root privileges or system-wide QML files.
PACKAGE="$BUILD/package"

# Install the KNotification event definitions for the current user.
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
NOTIFYRC_DIR="$DATA_DIR/knotifications6"
SOUNDS_DIR="$DATA_DIR/sounds"
install -Dm644 "$ROOT/ds4control.notifyrc" "$NOTIFYRC_DIR/ds4control.notifyrc"

# Notification sounds are not bundled; remind about any missing user-supplied WAVs.
for wav in ds4control-connected.wav ds4control-charging.wav ds4control-charged.wav; do
    if [ ! -f "$SOUNDS_DIR/$wav" ]; then
        echo "Note: $SOUNDS_DIR/$wav not found; that notification will stay silent until you supply it."
    fi
done

# Install or upgrade the self-contained plasmoid package for the current user.
if kpackagetool6 --type Plasma/Applet --show org.dan2.ds4control >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --upgrade "$PACKAGE"
else
    kpackagetool6 --type Plasma/Applet --install "$PACKAGE"
fi

echo "Installed. Preview with: plasmoidviewer -a org.dan2.ds4control"
