"""ENC-1: build godot/modules/foes/creatures.json from the gw-optimizer wiki scrape (gw.db, read-only).

Writes IDS AND NUMBERS ONLY (no names):
  maps:     {client map id: [[creature id, level], ...]}  the foes the map's saved wiki page lists, at the level it
            gives for that map (normal mode; a page with no levelled foe list gives no entry; a name two client maps
            and two pages share, before and after the war, gives none: the name can't tell them apart)
  monsters: {creature id: {lvls: [normal-mode levels], prof: [primary, secondary] (1-10, 0 none), boss: 0/1,
             skills: [skill game ids, normal mode], nr: 1 when its page lists Natural Resistance (normal mode),
             ar: [[table level, [blunt, piercing, slashing, cold, earth, fire, lightning]], ...] its page's armor}}
  placed:   {opengw-core foes.json id: creature id}     (FK-1 reads skills through it)
Creature ids are gw.db monster ids: a rescrape renumbers them, so rebuild the whole file (all three blocks) together.
Names are used only to match, at build time: wiki map names against the user's own client map names, wiki profession
names against the user's own, wiki creature names against foes.json. Levels: the infobox "Level(s)" outside brackets
and parentheses (the parenthesised ones are hard mode; gw.db level_max is the hard-mode level).

Usage: python3 tools/gen/creatures.py <gw.db> <user_names.json>   (the saved pages: <gw.db dir>/../raw/gww/)
  user_names.json: from tools/gen/user_names.gd (the user's map and profession names; keep it outside the repo).
"""
import json
import re
import sqlite3
import sys
import urllib.parse
from pathlib import Path

GODOT = Path(__file__).resolve().parents[2] / "godot"
OUT = GODOT / "modules" / "foes" / "creatures.json"


def levels(s):
    """Normal-mode levels of an infobox "Level(s)" value: numbers and ranges outside (...) and [...]."""
    s = re.sub(r"\([^)]*\)|\[[^\]]*\]", " ", s or "")
    out = set()
    for a, b in re.findall(r"(\d+)\s*(?:-|–|\.\.\.)\s*(\d+)", s):
        out.update(range(int(a), int(b) + 1))
    s = re.sub(r"(\d+)\s*(?:-|–|\.\.\.)\s*(\d+)", " ", s)
    out.update(int(x) for x in re.findall(r"\d+", s))
    return sorted(x for x in out if 0 <= x <= 30)


FOE = re.compile(r'<li><a href="/wiki/File:[^>]*>.*?</a>\s*(\d+)(?:\s*\(\d+\))?\s*<a href="(/wiki/[^"#]+)"')


def page_foes(pages, url):
    """[(level, creature page url)] from a saved map page's Foes section (to the next h2): each list item is a
    profession icon, the level on this map (hard mode in parentheses, skipped), then the creature's link."""
    f = pages / (urllib.parse.quote(url, safe="") + ".html")
    if not f.exists():
        return []
    t = f.read_text(encoding="utf-8", errors="ignore")
    i = t.find('id="Foes"')
    if i < 0:
        return []
    j = t.find("<h2", i)
    return [(int(lv), u) for lv, u in FOE.findall(t[i:j if j > 0 else len(t)])]


ARMOR_TYPES = ["blunt", "piercing", "slashing", "cold", "earth", "fire", "lightning"]
TABLE = re.compile(r'<table class="npc-statistics".*?</table>', re.S)
CELL = re.compile(r'title="(\w+) damage".*?</td>\s*<td>\s*(-?\d+)', re.S)


def page_armor(pages, url, lvls):
    """CT-5: [[table level, 7 ratings in ARMOR_TYPES order], ...] from a creature page's Armor ratings section. Each
    table's cells are matched by their damage-type label (not by position); a table must have all seven. A table
    whose header names no level counts only for a creature with one normal-mode level, and only if it is the page's
    only unlevelled table. [] otherwise (the creature keeps the level formula)."""
    f = pages / (urllib.parse.quote(url, safe="") + ".html")
    if not f.exists():
        return []
    t = f.read_text(encoding="utf-8", errors="ignore")
    i = t.find('id="Armor_ratings"')
    if i < 0:
        return []
    j = t.find("<h2", i + 10)
    out, bare = [], []
    for tb in TABLE.findall(t[i:j if j > 0 else len(t)]):
        cells = {a.lower(): int(b) for a, b in CELL.findall(tb)}
        if set(cells) != set(ARMOR_TYPES):
            continue
        lv = re.search(r"Armor ratings at level (\d+)", re.sub(r"<[^>]+>", "", tb))
        row = [cells[k] for k in ARMOR_TYPES]
        (out.append([int(lv.group(1)), row]) if lv else bare.append(row))
    if len(bare) == 1 and len(lvls) == 1 and not any(e[0] == lvls[0] for e in out):
        out.append([lvls[0], bare[0]])
    return sorted(out)


def main(db_path, names_path):
    db = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    user = json.loads(Path(names_path).read_text())
    prof = {v: int(k) for k, v in user["professions"].items() if v}
    client = {}
    for k, v in user["maps"].items():
        if v:
            client.setdefault(v, []).append(int(k))
    monsters = {}
    pages = Path(db_path).resolve().parents[1] / "raw" / "gww"
    for mid, pp, ps, boss, raw, url in db.execute(
            "select id, profession_primary, profession_secondary, is_boss, raw_infobox_json, wiki_url from monsters"):
        lv = levels(json.loads(raw or "{}").get("Level(s)", ""))
        if not lv:
            continue  # no normal-mode level on its page: can't be placed at a sourced level
        skills = sorted({g for (g,) in db.execute(
            "select s.game_id from monster_skills ms join skills s on s.id = ms.skill_id "
            "where ms.monster_id = ? and ms.hard_mode_only = 0 and s.game_id is not null", (mid,))})
        monsters[str(mid)] = {"lvls": lv, "prof": [prof.get(pp or "", 0), prof.get(ps or "", 0)],
                              "boss": int(bool(boss)), "skills": skills}
        ar = page_armor(pages, url or "", lv)
        if ar:
            monsters[str(mid)]["ar"] = ar  # CT-5: its page's armor table(s)
        if db.execute("select 1 from monster_skills where monster_id = ? and skill_name = 'Natural Resistance' "
                      "and hard_mode_only = 0", (mid,)).fetchone():
            monsters[str(mid)]["nr"] = 1  # NR-2: its page lists that passive (normal mode); bosses have it anyway
    by_url = {u: mid for mid, u in db.execute("select id, wiki_url from monsters") if str(mid) in monsters}
    pages_of = {}  # a client map name -> {wiki map id: its foes}
    unmatched = 0
    for wid, wname, wurl in db.execute("select id, name, wiki_url from maps"):
        foes = {(by_url[u], lv) for lv, u in page_foes(pages, wurl or "") if u in by_url and 0 <= lv <= 30}
        if not foes:
            continue
        cname = wname if wname in client else re.sub(r"\s*\([^)]*\)$", "", wname)  # "X (explorable area)" is X
        if cname not in client:
            unmatched += 1
            continue
        pages_of.setdefault(cname, {})[wid] = foes
    maps = {}
    ambiguous = 0
    for cname, by_page in pages_of.items():
        if len(by_page) > 1 and len(client[cname]) > 1:
            ambiguous += 1  # two client maps and two wiki pages share the name (one before the war, one after): skip
            continue
        foes = set().union(*by_page.values())
        for c in client[cname]:
            maps[str(c)] = foes
    maps = {k: [list(x) for x in sorted(v)] for k, v in sorted(maps.items(), key=lambda kv: int(kv[0]))}
    placed = {}
    by_name = {}
    for mid, n in db.execute("select id, name from monsters"):
        by_name.setdefault(n, []).append(mid)
    for f in json.loads((GODOT / "opengw-core" / "foes.json").read_text()):
        hit = [m for m in by_name.get(f.get("name", ""), []) if str(m) in monsters]
        if hit:
            placed[f["id"]] = hit[0]
    OUT.write_text(json.dumps({"maps": maps, "monsters": monsters, "placed": placed}, separators=(",", ":")) + "\n")
    print(f"creatures: {len(monsters)} creatures, {len(maps)} client maps ({unmatched} wiki maps not in the user's files, "
          f"{ambiguous} names shared by two client maps and two pages skipped), "
          f"{len(placed)} placed foes linked -> {OUT}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
