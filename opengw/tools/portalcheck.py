#!/usr/bin/env python3
"""Portals come from GWToolbox's portal_connections.json, not from hand fits (giants batch 5).

placements.json holds portal rows; a row that carries its own ref_xy is a hand-placed portal point. portalcheck.json holds
how many there are today; the gate fails when the count rises (a new portal point goes to the GWToolbox data, or is listed
with a reason) and when it falls below the baseline (--write lowers it; it refuses to raise).
  portalcheck.py                 the gate
  portalcheck.py --write         write the baseline
  portalcheck.py --table TB.json per portal row: takes GWToolbox's point or why it stays hand-placed
A portal row with a ref_xy is hand-placed and says why in "hand"; a row without one needs a direct GWToolbox row (the loader,
Content.placements, fills ref_xy from it)."""
import json, math, os, sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
PLACE = os.path.join(ROOT, "godot", "opengw-core", "placements.json")
BASE = os.path.join(ROOT, "tools", "portalcheck.json")


def rows():
    return [r for r in json.load(open(PLACE))["placements"] if r.get("kind") == "portal"]


def hand_rows():
    return [r for r in rows() if "ref_xy" in r]


def hand_arrivals():
    return [r for r in rows() if "arrive_xy" in r]


BOUNCE = 350.0  # PORTAL_RANGE (main.gd) 300 plus a step: an arrival nearer than this to the portal back zones straight back


def direct(tb, r):
    a, b = int(r["map"][3:]), int(r["to"][3:])
    return next((x for x in tb if x["from_map"] == a and x["to_map"] == b), None)


def verdicts(tb):
    """id -> None (takes GWToolbox's point) or why the row stays hand-placed: the row needs a direct GWToolbox row (the other
    direction's `to` is an arrival spot, not a portal), not map164 (its points are not on its map file's pathing), and its point may
    not put any arrival within BOUNCE of it."""
    allr = {r["id"]: r for r in rows()}
    out = {}
    for r in allr.values():
        x = direct(tb, r)
        back = allr.get("portal_%s_%s" % (r["to"], r["map"]))
        if x is None:
            out[r["id"]] = "no direct GWToolbox row for this direction"
        elif 164 in (int(r["map"][3:]), int(r["to"][3:])):
            out[r["id"]] = "map164: GWToolbox's points for it are off its map file's pathing (76 and 1502 units) and 31000 from ours; kept until a log settles its frame"
        elif back is not None and math.dist(back["arrive_xy"], (x["from_x"], x["from_y"])) < BOUNCE:
            out[r["id"]] = "GWToolbox's point is %.0f units from the arrival of %s: it would zone straight back" % (math.dist(back["arrive_xy"], (x["from_x"], x["from_y"])), back["id"])
        else:
            out[r["id"]] = None
    return out


def _inside(pt, pl):
    x, y = pt
    c = False
    for i in range(len(pl)):
        (a, b), (d, e) = pl[i], pl[i - 1]
        if (b > y) != (e > y) and x < (d - a) * (y - b) / (e - b) + a:
            c = not c
    return c


def arrival_problems(tb):
    """A row that takes GWToolbox's `to` as its arrival: not within BOUNCE of the portal back when that one fires (a different map
    file), and not inside the zone polygon of an outpost on the destination's map file other than the destination (the zone line
    would carry the player straight back)."""
    allp = json.load(open(PLACE))["placements"]
    maps = {m["id"]: m for m in json.load(open(os.path.join(ROOT, "godot", "opengw-core", "maps.json")))}
    zones = [z for z in allp if z.get("kind") == "zone"]
    byid = {r["id"]: r for r in rows()}
    out = []
    for r in rows():
        x = direct(tb, r)
        if "arrive_xy" in r or x is None:
            continue
        to = (x["to_x"], x["to_y"])
        back = byid.get("portal_%s_%s" % (r["to"], r["map"]))
        bx = direct(tb, back) if back else None
        bpt = back.get("ref_xy") if back and "ref_xy" in back else ((bx["from_x"], bx["from_y"]) if bx else None)
        if bpt and maps[r["map"]]["ref_file_id"] != maps[r["to"]]["ref_file_id"] and math.dist(to, bpt) < BOUNCE:
            out.append(f"{r['id']}: GWToolbox's arrival is {math.dist(to, bpt):.0f} from the portal back: it would zone straight back")
        for z in zones:
            if z["map"] != r["to"] and maps[z["map"]]["ref_file_id"] == maps[r["to"]]["ref_file_id"]:
                pl = z.get("ref_poly")
                if not pl:
                    b = z["ref_box"]
                    pl = [[b[0], b[1]], [b[2], b[1]], [b[2], b[3]], [b[0], b[3]]]
                if _inside(to, pl):
                    out.append(f"{r['id']}: GWToolbox's arrival is inside the zone of {z['map']}: it would zone straight back")
    return out


def table(tb_path):
    tb = json.load(open(tb_path))["connections"]
    for k, v in verdicts(tb).items():
        r = next(r for r in rows() if r["id"] == k)
        x = direct(tb, r)
        print(f"{k}: {'takes the GWToolbox point (%.0f from ours)' % math.dist(r['ref_xy'], (x['from_x'], x['from_y'])) if v is None else 'stays: ' + v}" if "ref_xy" in r and x else f"{k}: {'takes the GWToolbox point' if v is None else 'stays: ' + v}")


def main():
    if "--table" in sys.argv:
        table(sys.argv[sys.argv.index("--table") + 1])
        return 0
    tbp = os.path.join(ROOT, "godot", "opengw-core", "portal_connections.json")
    tb = json.load(open(tbp))["connections"]
    n = len(hand_rows())
    na = len(hand_arrivals())
    bad = [f"{r['id']}: a hand-placed point (ref_xy) with no reason in \"hand\"" for r in hand_rows() if not r.get("hand")]
    bad += [f"{r['id']}: a hand-placed arrival (arrive_xy) with no reason in \"hand_arrive\"" for r in hand_arrivals() if not r.get("hand_arrive")]
    bad += [f"{r['id']}: no arrive_xy and no direct GWToolbox row" for r in rows() if "arrive_xy" not in r and direct(tb, r) is None]
    bad += [f"{r['id']}: no ref_xy and no direct GWToolbox row" for r in rows() if "ref_xy" not in r and direct(tb, r) is None]
    bad += [f"{r['id']}: the region radius {r['radius']} is not in (0, {BOUNCE - 50}]: an arrival beside the back portal would be inside it" for r in rows() if "radius" in r and not 0 < r["radius"] <= BOUNCE - 50]  # a row's region is its point and radius (default PORTAL_RANGE 300): the one place the zone changes (main.gd)
    if bad:
        print("portalcheck:\n  " + "\n  ".join(bad))
        return 1
    bad = arrival_problems(tb)
    if bad:
        print("portalcheck:\n  " + "\n  ".join(bad))
        return 1
    cur = {"hand_rows": n, "hand_arrivals": na}
    base = json.load(open(BASE)) if os.path.exists(BASE) else None
    if "--write" in sys.argv:
        if base is not None and any(cur[k] > base.get(k, cur[k]) for k in cur):
            print(f"portalcheck: --write refuses to raise {base} to {cur}")
            return 1
        json.dump(cur, open(BASE, "w"))
        print(f"portalcheck: baseline written, {n} hand-placed portal points, {na} hand-placed arrivals")
        return 0
    for k, what in (("hand_rows", "hand-placed portal points"), ("hand_arrivals", "hand-placed arrivals")):
        if base is None or cur[k] > base.get(k, -1):
            print(f"portalcheck: {cur[k]} {what}, baseline {base and base.get(k)}: it comes from the GWToolbox data (opengw-core/portal_connections.json), or is listed with the reason")
            return 1
        if cur[k] < base[k]:
            print(f"portalcheck: {cur[k]} {what}, baseline {base[k]}: lower it with portalcheck.py --write (a ratchet)")
            return 1
    print(f"portalcheck: ok, {n} hand-placed portal points (baseline {base['hand_rows']}), {na} hand-placed arrivals (baseline {base['hand_arrivals']})")
    return 0

sys.exit(main())
