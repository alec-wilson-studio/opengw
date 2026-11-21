#!/usr/bin/env python3
"""warpspots: derive bridge constants warp_spots' level, attr_points, gear, keys, tomes and gold from the run's rows.

    python3 -I opengw/tools/warpspots.py <tree> [--check]

<tree> is a checkout's root (the folder holding opengw/). What it reads from that tree:
  opengw-core constants.json   kill XP (xp_kill_*, xp_zero_level_*, combat_boss_xp_mult)
  opengw-core progression.json levels, attribute points
  opengw-core drops.json       gold: chance, min, max (the mean)
  drops.gd                     CHANCE, BOSS_CHANCE, CONSUMABLE_SHARE, RUNE_SHARE, UPGRADE_SHARE, RARITY (its const lines,
                               parsed: a line it cannot read stops the script with an error)
  bridge constants.json        run_xp_mult, bridge.tome (chest_nth, chest_every, stage_end), warp_spots (to check)
  chests constants.json        chests: count, locked (count, loot, tome), barrels (count, loot, gold), keys
  chests quests.json           open_chests' and slay_boss' reward XP
  foes constants.json          generated_foes.boss_gold; demo_foes event.waves, boss_group_size (else group_size), opening (g4)
  alforged hunt_146.json       ramp_s (the 34 foes' span: the opening's share of it is born at the opening's level)
Declared here, not in any row (each a constant below, with its source):
  FOUND 0.5      GUESS (warp_spots' note): the share of a zone's chests and barrels an average run opens
  PARTY 2        the player and her, the hunt's party row
  the foe counts measured runs (warp_spots' note): map146 34 L1; map161 16, 22, 15 L1; map145 the H145 level counts
  WAVE           a boss event wave's foes: map146 2.5 (hunt_146's encounter, 2-3), map161 1.5 (waves_161's row, 1-2)
  BOSS_LEVEL 5   the stage boss's level (the bosses placed on 146 and 161)
  TROPHY 0.3     drops.json: most foes' one trophy row has chance 0.3
Modelled, not read (the run's shape as the row note gives it):
  a boss event's waves and escort are level 1 foes; the escort is the boss group's mean size less 1 (the boss)
  a foe's gold is chance x the min-max mean x max(1, level), a boss's x boss_gold (main.gd FO-9)
  each zone's quests: open_chests once, slay_boss once a boss event
--check exits 1 when the derived values differ from the tree's warp_spots row, or it has another number of spots.
Re-run after retuning a count and copy the printed values into the row. Stdlib only, writes nothing.
"""
import json
import re
import sys

FOUND = 0.5  # GUESS (the row note): the share of a zone's chests and barrels an average run opens
PARTY = 2  # the player and her: the hunt's party row
# measured (the row note): map146 hunt 34 foes L1 by ramp_s 435 (demohuntmeterwalk); map161 16, 22, 15 foes L1 on seeds 7, 11, 23;
# map145 the level counts over the same seeds
N161 = (16 + 22 + 15) / 3
H145 = {0: 5, 1: 12, 2: 9, 3: 17, 4: 6}
WAVE = {"146": 2.5, "161": 1.5}  # a boss event wave's foes (hunt_146's encounter 2-3, waves_161's row 1-2)
BOSS_LEVEL = 5  # the stage boss's level
TROPHY = 0.3  # drops.json: most foes' one trophy row
TIERS = ["white", "blue", "purple", "gold"]  # gear 1-4


def drops_gd(path):
    # drops.gd's const lines: CHANCE and the bands as numbers, RARITY as [[name, share]]; a missing or changed form stops here.
    src = open(path).read()
    out = {}
    for name in ("CHANCE", "BOSS_CHANCE", "CONSUMABLE_SHARE", "RUNE_SHARE", "UPGRADE_SHARE"):
        m = re.search(r"^const %s := ([0-9.]+)\s*(#.*)?$" % name, src, re.M)  # a bare number, then only a comment: an expression fails
        if not m:
            sys.exit("warpspots: drops.gd has no 'const %s := <number>' line" % name)
        out[name] = float(m.group(1))
    m = re.search(r"^const RARITY := (\[[^#]*\])\s*(#.*)?$", src, re.M)
    if not m:
        sys.exit("warpspots: drops.gd has no 'const RARITY := [...]' line")
    try:
        out["RARITY"] = json.loads(m.group(1))
    except ValueError:
        sys.exit("warpspots: drops.gd's RARITY is not one plain [[name, share], ...] list")
    if [e[0] for e in out["RARITY"]] != TIERS:
        sys.exit("warpspots: drops.gd RARITY is not %s in order" % TIERS)
    return out


def rows(path):
    return {r["id"]: r["value"] for r in json.load(open(path))}


def derive(root):
    g = root + "/opengw/godot/"
    prog = json.load(open(g + "opengw-core/progression.json"))["levels"]
    k = rows(g + "opengw-core/constants.json")
    b = rows(g + "modules/bridge/constants.json")
    ch = rows(g + "modules/chests/constants.json")["chests"]
    dg = drops_gd(g + "drops.gd")
    gold = json.load(open(g + "opengw-core/drops.json"))["gold"]
    gold_p, gold_mean = gold["chance"], (gold["min"] + gold["max"]) / 2
    wfoe = (1 - gold_p) * (1 - TROPHY) * dg["CHANCE"] * (1 - dg["CONSUMABLE_SHARE"] - dg["RUNE_SHARE"] - dg["UPGRADE_SHARE"])  # nothing else dropped
    better = [sum(e[1] for e in dg["RARITY"][t:]) for t in range(1, 4)]  # blue or better, purple or better, gold
    fo = rows(g + "modules/foes/constants.json")
    boss_gold, demo = fo["generated_foes"]["boss_gold"], fo["demo_foes"]
    escort = {z: sum(demo.get("boss_group_size", {}).get(z, demo["group_size"][z])) / 2 - 1 for z in WAVE}  # the boss group less the boss
    q = {x["id"]: x["rewards"].get("xp", 0) for x in json.load(open(g + "modules/chests/quests.json"))}
    xp_chests, xp_boss = q["open_chests"], q["slay_boss"]
    tome = b["bridge"]["tome"]
    nc, nl, nb = ch["count"], ch["locked"]["count"], ch["barrels"]["count"]
    bg = ch["barrels"].get("gold", {"chance": 0, "min": 0, "max": 0})
    bgold = bg["chance"] * (bg["min"] + bg["max"]) / 2

    def lvl(xp):
        n = 1
        while n + 1 < len(prog) and prog[n + 1]["total_xp"] is not None and xp >= prog[n + 1]["total_xp"]:
            n += 1
        return n

    def xp_kill(fl, cl):  # player.gd xp_for_kill
        if fl == 0:
            return k["xp_zero_level_coeff"] * (k["xp_zero_level_base"] - cl) if cl <= k["xp_zero_level_max_level"] else 0
        d = fl - cl
        if d == 0:
            return k["xp_kill_same_level"]
        if d > 0:
            return min(k["xp_kill_cap"], k["xp_kill_up_base"] + k["xp_kill_up_step"] * d)
        return max(0, k["xp_kill_down_base"] + k["xp_kill_down_step"] * d)

    st = {"xp": 0.0, "gold": 0.0, "keys": 0.0, "tomes": 0.0, "weapons": 0.0}

    def kill(fl, n, boss=False):
        for _ in range(int(round(n * 10))):  # tenths: average counts
            x = xp_kill(fl, lvl(st["xp"])) * b["run_xp_mult"] * (k["combat_boss_xp_mult"] if boss else 1)
            st["xp"] += round(x) / PARTY / 10

    def foes(group):  # [(level, count, boss)]: XP, gold, keys, weapons
        for fl, n, boss in group:
            kill(fl, n, boss)
            st["gold"] += n * gold_p * gold_mean * max(1, fl) * (boss_gold if boss else 1)
            if not boss:
                st["keys"] += ch["keys"]["foe"] * n
                st["weapons"] += n * wfoe
            else:
                st["weapons"] += dg["BOSS_CHANCE"]

    def zone(group):  # a zone up to its boss: the foes, then half its barrels and chests, then the chest quest's XP
        foes(group)
        st["gold"] += nb * FOUND * bgold
        st["keys"] += nb * FOUND * ch["keys"]["barrel"]
        st["weapons"] += nb * FOUND * ch["barrels"]["loot"]
        plain = (nc - nl) * FOUND
        locked = min(nl * FOUND, st["keys"])
        st["keys"] -= locked
        st["weapons"] += plain + locked * ch["locked"]["loot"]  # a shell's made weapon, a locked chest's locked.loot
        opened = plain + locked
        st["tomes"] += (1 if tome["chest_nth"] >= 1 and opened >= tome["chest_nth"] else 0) + (int(opened) // tome["chest_every"] if tome["chest_every"] else 0) + locked * ch["locked"]["tome"]
        st["xp"] += xp_chests  # the open-the-chests quest (no run multiplier)

    def boss_event(z):  # event.waves waves, the boss (x2 XP), its escort, the slay quest; the stage end's tomes
        foes([(1, demo["event"]["waves"] * WAVE[z], False), (BOSS_LEVEL, 1, True), (1, escort[z], False)])
        st["xp"] += xp_boss
        st["tomes"] += tome["stage_end"]

    def tier(nw):
        best = 1 if nw >= 1 else 0
        for t, p in enumerate(better, 2):
            if 1 - (1 - p) ** nw >= 0.5:
                best = t
        return best

    out = []

    def spot():
        n = lvl(st["xp"])
        out.append({"level": n, "attr_points": prog[n]["attribute_points"], "gear": tier(st["weapons"]), "keys": round(st["keys"]), "tomes": round(st["tomes"]), "gold": round(st["gold"]), "weapons": round(st["weapons"], 1)})  # weapons: in hand, shown, not a row field

    spot()  # 1 map146 start
    op = demo.get("opening", {}).get("146")  # g4: the share of the 34 born in the opening window (linear in time: a GUESS, the early gaps are longer)
    n0 = 34 * min(1.0, float(op["window_s"]) / float(json.load(open(g + "modules/alforged/hunt_146.json"))["ramp_s"])) if op else 0.0
    zone([(int(op["level"]), n0, False), (1, 34 - n0, False)] if op else [(1, 34, False)]); spot()  # 2 map146 before its boss
    boss_event("146"); spot()  # 3 map161 entry
    zone([(1, N161, False)]); spot()  # 4 map161 before its boss
    boss_event("161"); spot()  # 5 map145 entry
    zone([(fl, n / 3, False) for fl, n in H145.items()]); spot()  # 6 map145 before its boss
    return out, [r for r in json.load(open(g + "modules/bridge/constants.json")) if r["id"] == "warp_spots"][0]["value"]


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    got, row = derive(argv[1].rstrip("/"))
    bad = 0
    if len(got) != len(row):
        bad += 1
        print("warp_spots has %d spots, the derivation %d" % (len(row), len(got)))
    for i, (d, r) in enumerate(zip(got, row), 1):
        diff = {f: (r.get(f), v) for f, v in d.items() if f != "weapons" and r.get(f) != v}
        bad += bool(diff)
        print("spot %d %s %s  %s" % (i, r["map"], json.dumps(d), "row matches" if not diff else "row differs (row, derived): %s" % diff))
    return 1 if bad and "--check" in argv else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
