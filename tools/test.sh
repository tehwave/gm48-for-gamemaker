#!/usr/bin/env bash
# Run the GML test suites headless and pass only on "GM48TESTS PASS".
#
# usage: tools/test.sh [--room rm_tests] [--marker GM48TESTS] [--attempts 5]
#
# The repo is copied to a temp folder with the test room first, so the example
# project keeps its own start room. GameMaker writes part of its build output to
# ./output under the current directory, so the run happens inside the copy.
#
# macOS: gm-cli runs Igor, which crashes now and then on this Mac (a .NET access
# violation, or the runner failing to read options.ini). Each attempt starts
# from a clean cache. Windows: run this from Git Bash on the desktop, never over
# SSH: the runner needs a desktop session to open its window.
set -u

ROOM="rm_tests"
MARKER="GM48TESTS"
ATTEMPTS=5
while [ $# -gt 0 ]; do
  case "$1" in
    --room) ROOM="$2"; shift 2 ;;
    --marker) MARKER="$2"; shift 2 ;;
    --attempts) ATTEMPTS="$2"; shift 2 ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
done

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/gm48-tests.XXXXXX")"
LOG="${GM48_TEST_LOG:-$WORK/run.log}" # GM48_TEST_LOG lets a caller watch the run while it happens
# Each run copies the project and runtime (about 650 MB). Keep only the log afterwards.
trap 'rm -rf "$WORK/project" "$WORK/cache"' EXIT

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) TARGET="windows" ;;
  Darwin) TARGET="mac" ;;
  *) TARGET="linux" ;;
esac

if [ "$TARGET" = "windows" ] && [ -n "${SSH_CONNECTION:-}" ]; then
  echo "Run this on the Windows desktop, not over SSH: the GameMaker runner needs a desktop session." >&2
  exit 2
fi

rsync -a --exclude .git --exclude output --exclude dist --exclude .gmcache "$ROOT/" "$WORK/project/"
python3 "$ROOT/tools/set_first_room.py" "$WORK/project/gm48-for-gamemaker.yyp" "$ROOM"
# GM48_TEST_PREPARE runs inside the temp copy before building, e.g. to write minted tickets.
if [ -n "${GM48_TEST_PREPARE:-}" ]; then
  (cd "$WORK/project" && eval "$GM48_TEST_PREPARE") || exit 2
fi

# Use the signed-in GameMaker user's licence file, so a run never waits on the licence server.
LICENSE_ARGS=()
case "$TARGET" in
  windows) LICENSE_GLOB="$APPDATA/GameMakerStudio2-LTS2026" ;;
  mac) LICENSE_GLOB="$HOME/Library/Application Support/GameMakerStudio2-LTS2026" ;;
  *) LICENSE_GLOB="$HOME/.config/GameMakerStudio2-LTS2026" ;;
esac
LICENSE_FILE="$(ls -d "$LICENSE_GLOB"/*_*/licence.plist 2>/dev/null | head -1)"
[ -n "$LICENSE_FILE" ] && LICENSE_ARGS=(--license "$LICENSE_FILE")

cd "$WORK/project" || exit 2
for attempt in $(seq 1 "$ATTEMPTS"); do
  rm -rf "$WORK/cache" output
  # perl's alarm gives each attempt a time limit; macOS has no `timeout`.
  DOTNET_EnableWriteXorExecute=0 DOTNET_PROCESSOR_COUNT=1 \
    perl -e 'alarm shift; exec @ARGV' "${ATTEMPT_SECONDS:-300}" gm-cli run --target "$TARGET" --cache-dir "$WORK/cache" ${LICENSE_ARGS[@]+"${LICENSE_ARGS[@]}"} gm48-for-gamemaker.yyp > "$LOG" 2>&1
  if grep -a -q '"source":"AssetCompiler"' "$LOG"; then
    grep -a -o 'Error : [^"]*' "$LOG" | sort -u | head -10 >&2
    echo "Compile errors. Log: $LOG" >&2
    exit 1
  fi
  line="$(grep -a -o "$MARKER [A-Z].*" "$LOG" | tail -1)"
  if [ -n "$line" ]; then
    echo "$line"
    case "$line" in
      "$MARKER PASS"*) exit 0 ;;
      *) echo "log: $LOG" >&2; exit 1 ;;
    esac
  fi
  pkill -f "$WORK/cache" 2>/dev/null
  echo "attempt $attempt: no result line ($(grep -a -c 'AccessViolation\|exited with non-zero' "$LOG") crash lines)" >&2
done
echo "No result after $ATTEMPTS attempts. Log: $LOG" >&2
echo "Fallback: open the project in GameMaker, move $ROOM to the top of the room order and press F5." >&2
exit 1
