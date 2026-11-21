#!/bin/bash
# One headless engine run in a private HOME/XDG (rebuilt in git 2026-11-07: the scratch copy went in the 11-03 clean).
# usage: grun.sh <worktree> <log> [engine args...] [-- game args...]
# Writes the run to <log>, prints "rc=<n> err=<SCRIPT ERROR count> <log>" and exits 0 (the engine's rc is in that line).
# The private home is <log>.home.XXXX next to the log, left in place like leansuite's profile runs.
# GRUN_TIMEOUT (default 900 s); GODOT overrides the engine binary.
set -u
wt=${1:?usage: grun.sh <worktree> <log> [engine args] [-- game args]}; log=${2:?}; shift 2
G=${GODOT:-${GODOT:-godot}}
d=$(mktemp -d "$log.home.XXXX")
env HOME="$d" XDG_DATA_HOME="$d/.local/share" XDG_CONFIG_HOME="$d/.config" XDG_CACHE_HOME="$d/.cache" \
	timeout "${GRUN_TIMEOUT:-900}" "$G" --headless --audio-driver Dummy --path "$wt/opengw/godot" "$@" > "$log" 2>&1
rc=$?
echo "rc=$rc err=$(grep -c 'SCRIPT ERROR' "$log") $log"
