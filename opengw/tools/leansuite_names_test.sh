#!/bin/bash
# An unknown row name given to leansuite.sh is an error that runs nothing (a typo must not read green).
# usage: bash leansuite_names_test.sh   (no engine: the check happens before any row starts; the temp dir is left for the system)
d=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); t=$(mktemp -d); bad=0; mkdir -p "$t/opengw/godot/modules"
check() {  # <label> <pattern the output must hold> <args after the three dirs>
	local out rc label=$1 pat=$2; shift 2
	out=$(GRUN=/bin/false bash "$d/leansuite.sh" "$t" "$t" "$t/out" "$@" 2>&1); rc=$?
	if [ "$rc" -ne 0 ] && grep -q -- "$pat" <<< "$out"; then echo "PASS $label"
	else echo "FAIL $label (rc $rc): $out" | head -3; bad=1; fi
}
check "one unknown name" "unknown row name: devtset" 1 devtset
check "a valid name and a typo" "unknown row name: knobstets" 1 devtest knobstets
check "two unknown names are both named" "unknown row name: aa bb" 1 aa bb
exit $bad
