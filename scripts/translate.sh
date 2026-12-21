#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 dan2
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DOMAIN="plasma_applet_org.dan2.ds4control"

# Compile every po/<lang>.po into the plasmoid's locale tree.
shopt -s nullglob
for po in "$ROOT"/po/*.po; do
    lang="$(basename "$po" .po)"
    outdir="$ROOT/package/contents/locale/$lang/LC_MESSAGES"
    mkdir -p "$outdir"
    msgfmt --check -o "$outdir/$DOMAIN.mo" "$po"
    echo "Compiled $lang translation -> $outdir/$DOMAIN.mo"
done
