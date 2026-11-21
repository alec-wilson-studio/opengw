#!/usr/bin/env python3
"""Every map the engine can send a player to has a server map row (fix, rev's t10c: a transfer to a map with no row is dropped,
GameSrv.c relay_transfer rule F51, and the client stays where it is).

The maps the engine reaches: every portal row's "to" (placements.json) and every map the stage and tier rows name (the bridge constants: the
stages, their outposts, the boss zone). A map the engine starts a player on (placements.json's player row: an outpost) needs
the server row's spawn there too (fix). The server's rows: GmMapsConfig.c on the fork branch (git show), each with the map file the engine's
maps.json ref_file_id names.
  servermaps.py        the gate (env OPENGW_WIRE_REPO, default ${OPENGW_RELAY_REPO:-../OpenTyria}; OPENGW_WIRE_REF, default opengw-wire)
No fork checkout: it says so and passes (the gate is for this machine's stack)."""
import json, os, re, subprocess, sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
CORE = os.path.join(ROOT, "godot", "opengw-core")
BRIDGE = os.path.join(ROOT, "godot", "modules", "bridge", "constants.json")
REPO = os.environ.get("OPENGW_WIRE_REPO", "${OPENGW_RELAY_REPO:-../OpenTyria}")
REF = os.environ.get("OPENGW_WIRE_REF", "opengw-wire")


def reached():
    out = {r["to"] for r in json.load(open(os.path.join(CORE, "placements.json")))["placements"] if r.get("kind") == "portal" and str(r.get("to", "")).startswith("map")}
    rows = [x for x in json.load(open(BRIDGE)) if x.get("id") in ("stages", "tiers")]
    out |= set(re.findall(r'"(map[0-9]+)"', json.dumps([x.get("value") for x in rows])))
    return sorted(int(m[3:]) for m in out)


def files():
    m = json.load(open(os.path.join(CORE, "maps.json")))
    rows = m if isinstance(m, list) else m.get("maps", [])
    return {int(r["id"][3:]): int(r["ref_file_id"]) for r in rows if re.fullmatch(r"map[0-9]+", str(r.get("id", ""))) and r.get("ref_file_id")}


def server():
    def show(path):
        return subprocess.run(["git", "-C", REPO, "show", "%s:%s" % (REF, path)], capture_output=True, text=True).stdout
    cfg, maps = show("code/OpenTyria/GmMapsConfig.c"), show("code/OpenTyria/GmMaps.h")
    if not cfg:
        return None
    named = {n: int(v) for n, v in re.findall(r"X\((MapId_\w+),\s*(\d+)\)", maps)}
    out, spawn = {}, {}
    for ident, body in re.findall(r"GmMapConfig\s+(\w+)\s*=\s*\{(.*?)\};", cfg, re.S):
        mid = re.search(r"\.map_id\s*=\s*(?:\(MapId\)\s*(\d+)|(MapId_\w+))", body)
        fid = re.search(r"\.map_file_id\s*=\s*(0x[0-9A-Fa-f]+|\d+)", body)
        if mid and fid:
            m = int(mid.group(1)) if mid.group(1) else named.get(mid.group(2), -1)
            out[m] = int(fid.group(1), 0)
            sp = re.search(r"\.spawnpoints\s*=\s*\{\s*\{\s*(-?[0-9.]+)f?\s*,\s*(-?[0-9.]+)f?", body)
            if sp:
                spawn[m] = (float(sp.group(1)), float(sp.group(2)))
    cases = {int(c) for c in re.findall(r"case\s+(\d+):", cfg)} | {named.get(n, -1) for n in re.findall(r"case\s+(MapId_\w+):", cfg)}
    return {m: f for m, f in out.items() if m in cases}, spawn


def main():
    got = server()
    srv, spawn = got if got else (None, {})
    if srv is None:
        print("servermaps: no fork at %s (%s): skipped" % (REPO, REF))
        return 0
    want, fid = reached(), files()
    bad = ["map%d: no server row (a transfer there is dropped, F51)" % m for m in want if m not in srv]
    bad += ["map%d: server file %d, maps.json %d" % (m, srv[m], fid[m]) for m in want if m in srv and m in fid and srv[m] != fid[m]]
    starts = {int(r["map"][3:]): tuple(float(v) for v in r["ref_xy"]) for r in json.load(open(os.path.join(CORE, "placements.json")))["placements"]
              if r.get("kind") == "player" and re.fullmatch(r"map[0-9]+", str(r.get("map", ""))) and "ref_xy" in r}
    bad += ["map%d: server spawn %s, the engine's start %s (fix: a straight load puts the client elsewhere)" % (m, spawn.get(m), s)
            for m, s in sorted(starts.items()) if m in srv and spawn.get(m) != s]
    if bad:
        print("servermaps: %s %s:\n  %s" % (REPO, REF, "\n  ".join(bad)))
        return 1
    print("servermaps: ok, %d maps reached, each with a server row and its file (%s)" % (len(want), REF))
    return 0


if __name__ == "__main__":
    sys.exit(main())
