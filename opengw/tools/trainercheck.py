"""Fails (rc 1) when the skill trainer's tables (godot/modules/bridge/constants.json: skill_trainer, trainer_stock; spec) are not whole:
every zone the trainer stands in has a stock row; a row is profession (1-10, the client exe numbering) -> skill ids, each a positive whole
number once per row, never the signet (it is always sold); the signet is a positive whole number; the price is the client's table: positive whole numbers that never fall
(index = the points spent this run, its last from there on). usage: trainercheck.py [godot dir]. Reads the repo's own data only."""
import json, sys
from pathlib import Path

g = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "godot"
cfg = next(r["value"] for r in json.loads((g / "modules/bridge/constants.json").read_text()) if r.get("id") == "bridge")
t, stock = cfg.get("skill_trainer", {}), cfg.get("trainer_stock", {})
whole = lambda v: type(v) is int
bad = []
signet = t.get("signet")
if not whole(signet) or signet <= 0:
    bad.append(f"skill_trainer.signet {signet!r} is not a skill id")
p = t.get("price")
if not isinstance(p, list) or not p or not all(whole(v) and v > 0 for v in p):
    bad.append(f"skill_trainer.price {p!r} is not a list of positive whole numbers")
elif p != sorted(p):
    bad.append(f"skill_trainer.price {p!r}: falls somewhere")
for z in t.get("zones", []):
    if z not in stock:
        bad.append(f"trainer_stock: no row for {z} (the trainer stands there)")
for z, row in stock.items():
    if z in ("source", "note"):
        continue
    if not isinstance(row, dict) or not row:
        bad.append(f"trainer_stock.{z}: not a profession -> skills row")
        continue
    for prof, ids in row.items():
        if not prof.isdigit() or not 1 <= int(prof) <= 10:
            bad.append(f"trainer_stock.{z}: profession {prof!r} is not 1-10")
        if not isinstance(ids, list) or not ids:
            bad.append(f"trainer_stock.{z}.{prof}: no skills")
            continue
        for i in ids:
            if not whole(i) or i <= 0 or ids.count(i) > 1 or i == signet:
                bad.append(f"trainer_stock.{z}.{prof}: {i!r} is not a skill id once (the signet is sold apart)")
rows = [z for z in stock if z not in ("source", "note")]
print(f"trainercheck: {len(rows)} stock rows, {sum(len(v) for z, r in stock.items() if z in rows and isinstance(r, dict) for v in r.values() if isinstance(v, list))} skills, {len(bad)} problems")
for b in bad:
    print("  " + b)
sys.exit(1 if bad or not rows else 0)
