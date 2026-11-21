#!/bin/bash
# Godot syntax check (--check-only) of every .gd file under opengw/godot, one file at a time.
# check-only only: this never runs the game and never reads client data.
# usage: /usr/local/bin/heavy.sh opengw/tools/checkall.sh   (paths below are this worktree's repo root)
# Prints the name of each file with errors as it is found, then "N files with errors".
# Exit 1 when N > 0, exit 0 when N == 0.
set -eu
# optional first argument: the worktree root to check (its opengw/godot), e.g. checkall.sh .
repo=${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}
G=${GODOT:-${GODOT:-godot}}
godot_dir="$repo/opengw/godot"
[ -d "$godot_dir" ] || { echo "checkall: no godot dir at $godot_dir"; exit 2; }
[ -x "$G" ] || { echo "checkall: no Godot binary at $G"; exit 2; }
scratch=./local  # private HOME/XDG, reused (no deletes)
mkdir -p "$scratch/home" "$scratch/xdg"
bad=0
while IFS= read -r f; do
	rel=${f#"$repo/opengw/godot/"}
	out=$(env HOME="$scratch/home" XDG_DATA_HOME="$scratch/xdg" \
		"$G" --headless --audio-driver Dummy --path "$godot_dir" --check-only --script "res://$rel" 2>&1 || true)
	if echo "$out" | grep -q 'Parse Error\|SCRIPT ERROR'; then
		echo "$rel"
		bad=$((bad+1))
	fi
done < <(find "$repo/opengw/godot" -name '*.gd' | sort)
echo "$bad files with errors"
[ "$bad" -gt 0 ] && exit 1
if command -v python3 >/dev/null 2>&1; then
	python3 "$(dirname "${BASH_SOURCE[0]}")/doccheck.py" || exit 1
	python3 "$(dirname "${BASH_SOURCE[0]}")/coopgate.py" || exit 1  # co-op seams: no new code reads a single global player
	python3 "$(dirname "${BASH_SOURCE[0]}")/timercheck.py" || exit 1  # timers are rows (Content.knob), not keys of a value dict
	python3 "$(dirname "${BASH_SOURCE[0]}")/splitcheck.py" || exit 1  # the skill code split moves whole functions only
	python3 "$(dirname "${BASH_SOURCE[0]}")/portalcheck.py" || exit 1  # portal points come from the GWToolbox data, not hand fits
	python3 "$(dirname "${BASH_SOURCE[0]}")/servermaps.py" || exit 1  # every map a portal or stage row reaches has a server map row (fix: F51 drops the transfer)
	python3 "$(dirname "${BASH_SOURCE[0]}")/streamcheck.py" || exit 1  # the logic wire writes with put_partial_data only
	python3 "$(dirname "${BASH_SOURCE[0]}")/consumablecheck.py" "$godot_dir" || exit 1  # a consumable row is whole: model id, effect, a record or a listed reason
	python3 "$(dirname "${BASH_SOURCE[0]}")/trainercheck.py" "$godot_dir" || exit 1  # spec: the trainer's stock per outpost and its price row are whole
else
	echo "doccheck skipped: no python3"
fi
exit 0
