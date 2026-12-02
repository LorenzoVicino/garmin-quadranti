#!/usr/bin/env bash
# Copies a compiled watch face to C: and pushes it to the running Connect IQ simulator (Forerunner 165).
# Usage: carica-simulatore.sh [file.prg]   (default: bin/modulare.prg)
set -e
source "$(dirname "$0")/ciq-env.sh"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
PRG="$(realpath "${1:-$HERE/bin/modulare.prg}")"
WIN_DIR="$WIN_HOME/AppData/Local/Temp/modulare"
mkdir -p "$WIN_DIR"
cp "$PRG" "$WIN_DIR/$(basename "$PRG")"
exec java -classpath "$SDK_BIN/monkeybrains.jar" com.garmin.monkeybrains.monkeydodeux.MonkeyDoDeux \
  -f "$WIN_DIR/$(basename "$PRG")" -d fr165 -s "$HERE/tools/shell-win.sh"
