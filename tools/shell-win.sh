#!/usr/bin/env bash
# Runs the Windows Connect IQ shell.exe from WSL, translating Linux paths in the arguments.
source "$(dirname "$0")/ciq-env.sh"
args=()
for a in "$@"; do
  # Java hands paths over wrapped in literal double quotes: unwrap, then translate Linux paths.
  if [[ "$a" == \"*\" ]]; then a="${a:1:${#a}-2}"; fi
  if [[ "$a" == /* && -e "$a" ]]; then a="$(wslpath -w "$a")"; fi
  args+=("$a")
done
echo "$(date +%T) ARGS: ${args[*]}" >> "${SHELLWRAP_LOG:-/dev/null}"
cd "$WIN_HOME" || exit 1
exec "$SDK_BIN/shell.exe" "${args[@]}"
