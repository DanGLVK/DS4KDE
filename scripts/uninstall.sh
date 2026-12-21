#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 dan2
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail

kpackagetool6 --type Plasma/Applet --remove org.dan2.ds4control 2>/dev/null || true
# The QML plugin is installed system-wide, so removing it needs root.
pkexec rm -rf /usr/lib64/qt6/qml/org/dan2/ds4control
rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/ds4controlrc"
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/knotifications6/ds4control.notifyrc"
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/sounds/ds4control-connected.wav"
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/sounds/ds4control-charging.wav"
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/sounds/ds4control-charged.wav"
echo "Uninstalled."
