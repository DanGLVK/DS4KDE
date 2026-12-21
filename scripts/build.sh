#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 dan2
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Refresh .mo files first so the staged package gets current translations.
"$ROOT/scripts/translate.sh"
# Configure once, then build incrementally with Ninja.
cmake -S "$ROOT" -B "$ROOT/build" -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build "$ROOT/build"
