extends SceneTree
## The item tables check (opengw-core/item_effects.json "insignias", "glyphs" and "runes", read by insignias.gd, glyph.gd and runes.gd;
## items_sourced.json, read by content.gd): every row uses only fields the engine reads, with the right types, and names
## only states, counts and table pairs the engine knows. Headless:
##   godot --headless --audio-driver Dummy --path godot --script res://tests/item_effects_test.gd
## Bad fixtures (an unknown field, an unknown state, a pair name that is not one) must be refused (the last checks).

const NUM := "number"
const INS_FIELDS := {"armor": NUM, "vs": "strings", "when": "state", "steps": "count", "at": "numbers", "per": NUM,
	"health": "numbers3", "energy": "numbers3", "holy_more": "numbers3", "physical_less": NUM, "hex_less": NUM,
	"deal_less": NUM, "knockdown_more": NUM, "corpse_cast": NUM, "per_signet": NUM, "element": "string", "prismatic": NUM,
	"plus": "dict", "note": "string"}
const RUNE_FIELDS := {"each_attr": "bool", "hero_head": NUM, "value": NUM, "health": NUM, "best": "bool", "energy": NUM, "absorb": NUM, "conds": "strings", "less": NUM,
	"prof": NUM, "label": "string", "note": "string"}  # runes.gd
const STATES := ["attacking", "activating", "enchanted", "not_enchanted", "holding", "stance", "preparation", "weapon_spell",
	"shout", "pet", "condition", "hexed", "strength13"]  # insignias.gd _state
const COUNTS := ["recharging", "minions", "spirits", "enchantments", "low_health"]  # insignias.gd _count
const PAIRS := ["scale", "bonus", "duration"]
const GLY_NUM := ["charges", "less", "attrs", "more_recharge", "heal", "heal_pct", "faster", "burn", "cast_s", "secs"]
const GLY_FLAGS := ["no_overcast", "steady", "spells_only", "renew", "drain", "spent_at_start", "dead_refund"]
var _fails := 0


func _check(name: String, ok: bool) -> void:
	print("item effects test: %s %s" % ["ok  " if ok else "FAIL", name])
	if not ok:
		_fails += 1


static func _num(v) -> bool:
	return v is float or v is int


static func _ins_field(kind: String, v) -> bool:
	match kind:
		NUM: return _num(v)
		"string": return v is String
		"dict": return v is Dictionary
		"state": return v is String and v in STATES
		"count": return v is String and v in COUNTS
		"strings": return v is Array and v.all(func(x): return x is String)
		"numbers": return v is Array and v.size() > 0 and v.all(_num)
		"numbers3": return v is Array and v.size() == 3 and v.all(_num)
		"bool": return v is bool
	return false


static func problems(t: Dictionary) -> Array:
	var out := []
	for key in t.insignias:
		var r = t.insignias[key]
		var parts: PackedStringArray = String(key).split(":")
		if parts.size() != 2 or not parts[0].is_valid_int() or int(parts[0]) < 0 or int(parts[0]) > 10:
			out.append("insignias.%s: key is not <profession 0-10>:<what>" % key)
		if not r is Dictionary or r.is_empty():
			out.append("insignias.%s: not a record" % key)
			continue
		for f in r:
			if not INS_FIELDS.has(f):
				out.append("insignias.%s.%s: unknown field" % [key, f])
			elif not _ins_field(INS_FIELDS[f], r[f]):
				out.append("insignias.%s.%s: wrong type or unknown name" % [key, f])
		if r.has("steps") != r.has("at"):
			out.append("insignias.%s: steps and at go together" % key)
	for key in t.runes:
		var r = t.runes[key]
		if not String(key).begins_with("rune_"):
			out.append("runes.%s: id is not rune_<what>" % key)
		if not r is Dictionary or not r.has("label"):
			out.append("runes.%s: not a record with a label" % key)
			continue
		for f in r:
			if not RUNE_FIELDS.has(f):
				out.append("runes.%s.%s: unknown field" % [key, f])
			elif not _ins_field(RUNE_FIELDS[f], r[f]):
				out.append("runes.%s.%s: wrong type" % [key, f])
		if r.has("conds") != r.has("less") or r.has("best") and not r.has("health"):
			out.append("runes.%s: conds and less go together; best needs health" % key)
	for key in t.glyphs:
		var r = t.glyphs[key]
		if not String(key).is_valid_int() or not r is Dictionary or not r.has("charges"):
			out.append("glyphs.%s: key is not an id, or no charges" % key)
			continue
		for f in r:
			if f in GLY_NUM:
				if not (_num(r[f]) or (r[f] is String and r[f] in PAIRS)):
					out.append("glyphs.%s.%s: not a number or a table pair (scale, bonus, duration)" % [key, f])
			elif f in GLY_FLAGS:
				if not r[f] is bool:
					out.append("glyphs.%s.%s: not a bool" % [key, f])
			elif f != "note":
				out.append("glyphs.%s.%s: unknown field" % [key, f])
	return out


func _init() -> void:
	var t = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/item_effects.json"))
	_check("item_effects.json parses to a dict with insignias, glyphs and runes", t is Dictionary and t.has("insignias") and t.has("glyphs") and t.has("runes"))
	if t is Dictionary:
		var bad := problems(t)
		for b in bad:
			print("item effects test: ", b)
		_check("%d insignias, %d glyphs, %d runes, none refused" % [t.insignias.size(), t.glyphs.size(), t.runes.size()], bad.is_empty())
		var f: Dictionary = t.duplicate(true)
		f.insignias["0:health"].bogus = 1
		_check("fixture: an unknown field is refused", problems(f).any(func(p): return p == "insignias.0:health.bogus: unknown field"))
		f = t.duplicate(true)
		f.insignias["0:attacking"].when = "sneezing"
		_check("fixture: an unknown state is refused", problems(f).any(func(p): return p.begins_with("insignias.0:attacking.when")))
		f = t.duplicate(true)
		f.runes["rune_hps"].bogus = 1
		f.runes["rune_cond1"].erase("less")
		f.runes["rune_attr2"].bogus = 3
		_check("fixture: a rune row with an unknown field (twice) or conds without less is refused", problems(f).size() == 3)
		f = t.duplicate(true)
		f.glyphs["198"].secs = "length"
		_check("fixture: a pair name that is not one is refused", problems(f).any(func(p): return p.begins_with("glyphs.198.secs")))
	var core = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/items.json"))
	var src = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/items_sourced.json"))
	var ids: Array = core.map(func(r): return r.id)
	var ok := true
	for r in src:
		if r.get("_patch", false):
			ok = ok and r.id in ids
		else:
			ok = ok and r.has("name") and r.has("slot") and not r.id in ids
			ids.append(r.id)
	_check("items_sourced.json: patch rows name a core item, new rows carry name and slot and a new id", ok)
	var cons = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/constants.json"))
	var sw: Dictionary = cons.filter(func(c): return c.id == "starter_weapon")[0].value
	_check("constants starter_weapon: every profession's item exists", sw.values().all(func(i): return i in ids))
	print("item effects test: %d failed" % _fails)
	quit(1 if _fails else 0)
