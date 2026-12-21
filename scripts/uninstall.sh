#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 dan2
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail

kpackagetool6 --type Plasma/Applet --remove org.dan2.ds4control 2>/dev/null || true
# The plugin lives inside the widget package and is removed with it.
rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/ds4controlrc"
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/knotifications6/ds4control.notifyrc"
# Notification WAVs are user-supplied, so uninstall leaves them in place.
echo "Uninstalled."
