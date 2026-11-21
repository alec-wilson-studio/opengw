"""Fails (rc 1) when a consumable item row (godot/opengw-core/items.json, slot "consumable": the Py4GW map's model id -> effect name,
plus the effect's skill id) is not whole: a model id and an effect id, each a positive whole number, a model id once, an effect name,
and either an effects record for the effect in godot/skills/records.json or a "listed" reason (never both, never neither).
usage: consumablecheck.py [godot dir]. Reads the repo's own data only."""
import json, sys
from pathlib import Path

g = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "godot"
rows = [r for r in json.loads((g / "opengw-core/items.json").read_text()) if r.get("slot") == "consumable"]
recs = {r.get("id") for r in json.loads((g / "skills/records.json").read_text()) if r.get("run") == "effects"}
bad, seen = [], set()
for r in rows:
    m, e = r.get("model_id"), r.get("effect")
    if type(m) is not int or m <= 0 or m in seen:
        bad.append(f"{r.get('id')}: model_id {m!r} is not a positive whole number used once")
    seen.add(m)
    if type(e) is not int or e <= 0:
        bad.append(f"{r.get('id')}: effect {e!r} is not a skill id")
    if not isinstance(r.get("effect_name"), str) or not r.get("effect_name"):
        bad.append(f"{r.get('id')}: no effect_name")
    if (e in recs) == bool(r.get("listed")):
        bad.append(f"{r.get('id')}: effect {e!r} needs an effects record or a listed reason, one of the two")
print(f"consumablecheck: {len(rows)} rows, {sum(1 for r in rows if not r.get('listed'))} with a record, {len(bad)} problems")
for b in bad:
    print("  " + b)
sys.exit(1 if bad or not rows else 0)
