#!/bin/bash
# leansuite's own check: a row whose log holds a FAIL line but whose engine rc is 0 (what a demo test does) is a failed row:
# its result line ends in " FAIL", the summary counts it, and leansuite exits non-zero.
# usage: leansuite_failcheck.sh <worktree> <cache>   (no engine runs: GRUN is a stub; the scratch dir is left under $TMPDIR)
set -u
wt=${1:?} ; cache=${2:?}
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
tmp=$(mktemp -d)
cat > "$tmp/grun.sh" <<'STUB'
#!/bin/bash
echo "opengw demo: (test) FAIL a stubbed assert" > "$2"
echo "rc=0 stub"
STUB
chmod +x "$tmp/grun.sh"
out=$(GRUN="$tmp/grun.sh" bash "$here/leansuite.sh" "$wt" "$cache" "$tmp/out" 1 knobs_test 2>&1); rc=$?
res=$(cat "$tmp/out/knobs_test.1.res" 2>/dev/null)
ok=1
case "$res" in *" FAIL") ;; *) echo "FAIL: a row with a FAIL line and rc 0 is not marked: $res"; ok=0 ;; esac
case "$out" in *"1 ROW(S) FAILED"*) ;; *) echo "FAIL: the summary does not count it: $(echo "$out" | tail -1)"; ok=0 ;; esac
[ "$rc" -ne 0 ] || { echo "FAIL: leansuite exited 0"; ok=0; }
[ "$ok" = 1 ] && echo "leansuite_failcheck: ok (a FAIL line fails its row)"
[ "$ok" = 1 ]
