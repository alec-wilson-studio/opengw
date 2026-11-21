#!/usr/bin/env python3
"""Co-op seams gate: no new code reads a single global player (jobs/coop-ready.md).

Counts the reads of Game.me, _player, player_agent and Players.local() (the one local entry; the registry read that should spread is Players.get_entry(id)) per code file under opengw/godot (tests, addons and comment-only lines
aside). coopgate.json holds each file's count today; the gate fails when a file not in it reads any of them (new code reads the
registry, players.gd), when a file's count rises, and when it falls below its baseline (a cleanup must --write the lower number, so
the count cannot drift back up). --write refuses to raise one. Usage: coopgate.py [--write]  (run from anywhere; paths are this checkout's)."""
import json, os, re, subprocess, sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
BASE = os.path.join(ROOT, "opengw", "tools", "coopgate.json")
PAT = re.compile(r"\bGame\.me\b|\b_player\b|\bplayer_agent\b|\bPlayers\.local\(\)")


def counts() -> dict:
    out = {}
    files = subprocess.check_output(["git", "-C", ROOT, "ls-files", "opengw/godot/*.gd"], text=True).split()
    for f in files:
        if "/tests/" in f or "/addons/" in f or not os.path.exists(os.path.join(ROOT, f)):
            continue
        n = sum(len(PAT.findall(l)) for l in open(os.path.join(ROOT, f), errors="ignore") if not l.lstrip().startswith("##"))
        if n:
            out[f[len("opengw/godot/"):]] = n
    return out


def main() -> int:
    now, base = counts(), json.load(open(BASE)) if os.path.exists(BASE) else {}
    bad = [f"{f}: {n} read(s), baseline {base.get(f, 0)}" for f, n in sorted(now.items()) if n > base.get(f, 0)]
    low = [f"{f}: {now.get(f, 0)} read(s), baseline {n}" for f, n in sorted(base.items()) if now.get(f, 0) < n]
    if "--write" in sys.argv:
        if bad and base:  # (an empty baseline is the first write)
            print("coopgate: --write refuses to raise a count:\n  " + "\n  ".join(bad))
            return 1
        json.dump(now, open(BASE, "w"), indent=1, sort_keys=True)
        print(f"coopgate: baseline written, {sum(now.values())} reads in {len(now)} files")
        return 0
    if low:
        print("coopgate: fewer reads than the baseline: lower it with coopgate.py --write (a ratchet):\n  " + "\n  ".join(low))
        return 1
    if bad:
        print("coopgate: code reads the one local player (Game.me, _player, player_agent, Players.local()); look it up by id in the registry (Players.get_entry) instead:\n  " + "\n  ".join(bad))
        return 1
    print(f"coopgate: ok, {sum(now.values())} reads in {len(now)} files (baseline {sum(base.values())})")
    return 0


sys.exit(main())
