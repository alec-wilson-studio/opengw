#!/bin/bash
# namecheck fails closed: a missing outside list, a wrong name cache or an empty wiki dir exits 1 with "missing" (never 0),
# and only OPENGW_NAMECHECK_NO_LISTS=1 lets the run go on (it prints "NOT FOUND"). usage: namecheck_test.sh <worktree> <cache>
wt=$1; cache=$2; nc="$wt/opengw/tools/namecheck.py"; bad=0; empty=$(mktemp -d)
fails() {  # <label> <env...>: must exit 1 and say "missing"
	local l=$1; shift; out=$(env "$@" python3 -I "$nc" "$wt" "$cache" 2>&1); rc=$?
	[ $rc -eq 1 ] && grep -q "source is missing" <<<"$out" || { echo "FAIL $l: rc $rc"; bad=1; }
}
fails "hero list missing" OPENGW_HERO_NAMES=/nonexistent
fails "names_extra missing" OPENGW_NAMES=/nonexistent
fails "pending list missing" OPENGW_PENDING_SCRUB=/nonexistent
fails "wiki dir empty" OPENGW_WIKI="$empty"
out=$(python3 -I "$nc" "$wt" /nonexistent 2>&1); rc=$?; { [ $rc -eq 1 ] && grep -q "source is missing" <<<"$out"; } || { echo "FAIL wrong cache: rc $rc"; bad=1; }
out=$(OPENGW_HERO_NAMES=/nonexistent OPENGW_NAMECHECK_NO_LISTS=1 python3 -I "$nc" "$wt" "$cache" 2>&1); grep -q "NOT FOUND" <<<"$out" && ! grep -q "source is missing" <<<"$out" || { echo "FAIL skip flag"; bad=1; }
rmdir "$empty"; [ $bad -eq 0 ] && echo "namecheck_test: ok"; exit $bad
