#!/usr/bin/env bash
# Save a screenshot of every example screen in a faked state, then copy them to a folder.
# usage: tools/shots.sh [output folder, default ./output/shots]
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/output/shots}"
result="$("$ROOT/tools/test.sh" --room rm_example_shots --marker GM48SHOTS --attempts 3)" || { echo "$result"; exit 1; }
echo "$result"
folder="${result#* screens in }"
mkdir -p "$OUT"
for f in "$folder"gm48-shot-*.png; do cp "$f" "$OUT/${f##*gm48-shot-}"; rm -f "$f"; done; ls "$OUT"
