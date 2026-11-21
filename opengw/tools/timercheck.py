#!/usr/bin/env python3
"""Timers are rows: no module keeps a time in a value dict (giants batch 4).

A timer is a numeric key ending _s, _wait, _hold, _grace, _every or _interval inside a row's value dict in a module's
constants.json. Such a timer has no status, bounds or source and no /knobs override; it belongs as a row of its own (id, value, lo,
hi, status, where, note) read with Content.knob. timercheck.json holds the count per file today; the gate fails when a file's
count rises or a new file has one, and when it falls below its baseline (--write lowers it; it refuses to raise). A timer row
(an id ending in one of those suffixes) must say where its number comes from: a note naming a run, a log, GUESSES.md or "guess".
Usage: timercheck.py [--write]"""
import glob, json, os, re, sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
BASE = os.path.join(ROOT, "tools", "timercheck.json")
SUF = re.compile(r"(_s|_wait|_hold|_grace|_every|_interval)$")
SOURCED = re.compile(r"run-|log |logs |ledger|GUESS|guess|exact|source|live|bubble|GW |wiki", re.I)


def scan():
    counts, bare = {}, []
    for f in sorted(glob.glob(os.path.join(ROOT, "godot", "modules", "*", "constants.json"))):
        rel = os.path.relpath(f, os.path.join(ROOT, "godot"))
        n = 0
        for r in json.load(open(f)):
            v = r.get("value")
            if isinstance(v, dict):
                n += sum(1 for k, x in v.items() if SUF.search(k) and isinstance(x, (int, float)) and not isinstance(x, bool))
            elif isinstance(v, (int, float)) and SUF.search(r["id"]) and not SOURCED.search(r.get("note", "") + r.get("status", "")):
                bare.append(f"{rel}: row {r['id']} names no source in its note")
        if n:
            counts[rel] = n
    return counts, bare


def main():
    now, bare = scan()
    base = json.load(open(BASE)) if os.path.exists(BASE) else {}
    bad = [f"{f}: {n} timer(s) in value dicts, baseline {base.get(f, 0)}" for f, n in sorted(now.items()) if n > base.get(f, 0)]
    low = [f"{f}: {now.get(f, 0)} timer(s), baseline {n}" for f, n in sorted(base.items()) if now.get(f, 0) < n]
    if "--write" in sys.argv:
        if (bad and base) or bare:
            print("timercheck: --write refuses:\n  " + "\n  ".join(bad + bare))
            return 1
        json.dump(now, open(BASE, "w"), indent=1, sort_keys=True)
        print(f"timercheck: baseline written, {sum(now.values())} timers in {len(now)} files")
        return 0
    if bad or low or bare:
        print("timercheck: a timer belongs in a row of its own (Content.knob), with its source in the note; a lowered count must be written with --write:\n  " + "\n  ".join(bad + low + bare))
        return 1
    print(f"timercheck: ok, {sum(now.values())} timers in value dicts (baseline {sum(base.values())})")
    return 0


sys.exit(main())
