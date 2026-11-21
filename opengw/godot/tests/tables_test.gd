extends SceneTree
## The data tables check: opengw-core/<kind>.json for the tables read through Content.data (chat_commands, weapons,
## offhands, minions, settings_ranges, body_sizes), and each module's dev_verbs.json (devmenu dev.gd problems). SPECS gives each table's shape; one loop checks every table
## against it and refuses one bad fixture per table. The special checks cover what a shape cannot: unique ids,
## names for every weapon type, duplicates in the raw text, the degeneration cap, the order the game relies on, and the
## nostalgia tables (skill_history.json, eras.json: dates, skill ids, fields, statuses, knob names).
## maps.json: exits against the placements.json portals, and (with --cache) zone types against the client exe map table.
## Headless:
##   godot --headless --audio-driver Dummy --path godot --script res://tests/tables_test.gd
## Reads the files directly (no Content autoload). A bad fixture must be refused (the fixture checks).

const SPECS := {
	"chat_commands": {"map": "str", "keys": "word"},
	"weapons": {"fields": {"types": {"map": "weapon", "keys": "word"}, "caster_dtype": {"map": "dtypes", "keys": "any"},
		"names": {"map": "str", "keys": "any"}}},
	"offhands": {"fields": {"focus_attributes": "names"}},
	"minions": {"fields": {"health_base": "num", "health_per_level": "num", "damage_mult": "num", "degen_pips": "num",
		"degen_step_s": "num", "degen_cap": "num", "armor_base": "num", "armor_per_level": "num", "attack_interval_s": "num",
		"cap_base": "num", "cap_ranks_per": "num"}},
	"settings_ranges": {"map": "range", "keys": "id"},
	"body_sizes": {"map": "size", "keys": "any"},
}
const BAD := {
	"chat_commands": {"Stuck": "x"},
	"weapons": {"types": {"sword": {"weapon_type": "sword", "attack_interval_s": "x", "range_inches": 144}},
		"caster_dtype": {"Fire Magic": []}, "names": {"sword": "Sword"}},
	"offhands": {"focus_attributes": ["Divine Favor", ""]},
	"minions": {"health_base": "80"},
	"settings_ranges": {"audio/master": [100, 0, 1]},
	"body_sizes": {"130139": [14.4, 0]},
}
const BAD_FOES := [{"id": "a", "skill_ids": []}, {"id": "b", "boss": false}]  # foes.json rows special_foes must refuse
const BAD_DEMO := {"placed_off": ["1"], "level_cap": {"146": -1}, "health_mult": {"146": 0}, "group_size": {"146": [3, 2]}, "no_healers": ["999"],
	"looks": {"146": ["nonesuch"]}, "boss": {"146": {"creatures": [1], "spots": 4, "level": 5}}, "healer_professions": [0], "waves": {"budget": {"999": 5}, "spots": {"146": 0}} }  # rows demo_foe_problems must refuse (one problem each)
const BAD_VERBS := [{"id": "x", "group": "g", "label": "l", "fn": "nope"}, {"id": "y", "group": "g", "label": "l", "fn": "god", "args": ["int 5 1 3"]},
	{"id": "Bad"}, {"id": "z", "group": "g", "label": "l", "fn": "_ready"}, {"id": "w", "group": "g", "label": "l", "fn": "no_module.x"},
	{"id": "v", "group": "g", "label": "l", "fn": "god", "args": ["bool maybe"]}, {"id": "u", "group": "g", "label": "l", "fn": "set_level", "args": ["int 1 nonesuch 3"]}]
	# dev_verbs.json rows Dev.problems must refuse (one problem each)
const ORDER := {"weapons": ["axe", "sword", "hammer"], "chat_commands": ["help", "stuck", "clear"]}  # the game reads these in order

var _fails := 0


func fx_problems(rows, cache_ids: Dictionary) -> Array:  # skill_fx.json: delivery and src in their enums, each key a skill id in the cache's skills.json (when --cache is given)
	return (rows.keys() if rows is Dictionary else ["skill_fx.json missing or not an object"]).filter(func(k):
		var r = rows[k] if rows is Dictionary else null
		return not (r is Dictionary and r.get("delivery") in ["projectile", "bolt", "burst", "ring", "beam", "self", "none"] \
			and r.get("src") in ["slot", "wiki", "slot+wiki", "area", "target", "attack", "weapon"] and str(k).is_valid_int() and (cache_ids.is_empty() or cache_ids.has(k))))
func portal_problems(portals: Array, tb: Array, maps: Array) -> Array:  # portal rows: a point (its own, or GWToolbox's row for the direction), no arrival within 350 of the portal back (it would zone straight back)
	var ids := {}
	var files := {}
	for m in maps:
		ids[m.id] = m.ref_map_id
		files[m.id] = m.get("ref_file_id")
	var pt := {}
	var arr := {}
	var out := []
	for p in portals:
		var hit := tb.filter(func(c): return c.from_map == ids.get(p.map) and c.to_map == ids.get(p.to))
		if p.has("ref_xy"):
			pt[p.id] = Vector2(p.ref_xy[0], p.ref_xy[1])
		elif hit.is_empty():
			out.append("%s: no ref_xy and no GWToolbox row for its direction" % p.id)
		else:
			pt[p.id] = Vector2(hit[0].from_x, hit[0].from_y)
		if p.has("arrive_xy"):
			arr[p.id] = Vector2(p.arrive_xy[0], p.arrive_xy[1])
		elif hit.is_empty():
			out.append("%s: no arrive_xy and no GWToolbox row for its direction" % p.id)
		else:
			arr[p.id] = Vector2(hit[0].to_x, hit[0].to_y)
	for p in portals:
		var back := "portal_%s_%s" % [p.to, p.map]
		if files.get(p.map) != files.get(p.to) and pt.has(back) and arr.has(p.id) and arr[p.id].distance_to(pt[back]) < 350.0:  # a same-file pair is crossed by its zone line, the portal does not fire
			out.append("%s: arrives within 350 of %s" % [p.id, back])
	return out


func exit_problems(maps: Array, portals: Array) -> Array:  # maps.json exits (where a zone leads): every placements.json portal's `to` is in its zone's exits; an exit between two zones runs both ways
	var ex := {}
	for m in maps:
		ex[m.id] = m.get("exits", [])
	var back := maps.map(func(m): return m.get("exits", []).filter(func(e): return ex.has(e) and not m.id in ex[e]).map(func(e): return "%s -> %s: no exit back" % [m.id, e]))
	return portals.filter(func(p): return not p.to in ex.get(p.map, [])).map(func(p): return "%s: %s not in %s exits" % [p.id, p.to, p.map]) + back.reduce(func(a, b): return a + b, [])
func type_problems(maps: Array, exe: Dictionary, types: Dictionary) -> Array:  # maps.json type = constants map_types of the client exe map table's type (CACHE/maps.json, MECHANICS.md §5), per zone with a client map id
	return maps.filter(func(m): return m.get("ref_map_id") != null and types.get(str(int(exe.get(str(int(m.ref_map_id)), {}).get("type", -1)))) != m.type).map(func(m): return str(m.id))


const ERA_FIELDS := ["energy", "recharge", "activation", "duration", "damage", "adrenaline", "health_sacrifice"]  # skill_history.json note
const ERA_STATUS := ["exact", "undated", "inferred", "gap"]  # eras.json note
const BAD_HISTORY := {"released": {"2005-13-01": [1, -5]}, "changes": {"1": [{"date": "2004-12-31", "field": "armor", "value": 1}, {"date": "2005-05-01", "field": "energy", "value": [1]}]}}
const BAD_ERAS := {"eras": [{"id": "a", "from": "2005-12-31", "to": "2005-01-01"}, {"id": "b", "from": "2005-01-01", "to": "2005-12-31",
	"overrides": [{"knob": "nonesuch", "value": [1, "x"], "date": "2006-01-01", "status": "pending"}]}]}


func era_problems(hist: Dictionary, eras: Dictionary, skills: Dictionary, knobs: Dictionary) -> Array:
	## skill_history.json and eras.json (each file's note): ISO dates inside an era, skill ids in the cache (when one is given),
	## change fields and statuses in their sets, a [lo, hi] value two numbers, an override's knob a constants.json row unless missing.
	var out := []
	var iso := RegEx.create_from_string("^\\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\\d|3[01])$")
	var ok_date := func(d, from: String, to: String) -> bool: return d is String and iso.search(d) != null and from <= d and d <= to
	var ok_pair := func(v) -> bool: return not v is Array or (v.size() == 2 and v.all(func(x): return num(x)))
	var spans := []
	for e in eras.get("eras", []):
		if not (ok_date.call(e.get("from"), "0000", "9999") and ok_date.call(e.get("to"), e.from, "9999")):
			out.append("eras %s: from and to are not ISO dates in order" % e.get("id"))
			continue
		spans.append([e.from, e.to])
		for o in e.get("overrides", []):
			var at := "eras %s %s: " % [e.id, str(o.get("knob"))]
			if not (o.get("knob") is String and (o.get("missing") == true or knobs.has(o.knob))):
				out.append(at + "knob is no constants.json row and not missing")
			if not (ok_date.call(o.get("date"), e.from, e.to) and (not o.has("until") or ok_date.call(o.until, e.from, e.to))):
				out.append(at + "date or until outside the era")
			if not (o.get("status") in ERA_STATUS):
				out.append(at + "status not in %s" % str(ERA_STATUS))
			if not (ok_pair.call(o.get("value")) and ok_pair.call(o.get("then"))):
				out.append(at + "a [lo, hi] value is not two numbers")
	var in_era := func(d) -> bool: return spans.any(func(sp): return ok_date.call(d, sp[0], sp[1]))
	for d in hist.get("released", {}):
		if not in_era.call(d):
			out.append("skill_history released %s: not an ISO date in an era" % d)
		out.append_array(hist.released[d].filter(func(i): return not skills.is_empty() and not (num(i) and skills.has(str(int(i))))).map(func(i): return "skill_history: %s is no skill" % str(i)))
	for id in hist.get("changes", {}):
		if not skills.is_empty() and not skills.has(id):
			out.append("skill_history: %s is no skill" % id)
		for c in hist.changes[id]:
			if not in_era.call(c.get("date")):
				out.append("skill_history %s: %s is not an ISO date in an era" % [id, str(c.get("date"))])
			if not (c.get("text_only") == true and c.size() == 2 or c.get("field") in ERA_FIELDS and (num(c.get("value")) or c.get("value") is Array) and ok_pair.call(c.value)):
				out.append("skill_history %s: not {date, field in %s, value number or [lo, hi]} nor {date, text_only}" % [id, str(ERA_FIELDS)])
	return out
func _rows_problems(t, what: String, ids: Array) -> Array:  # shared by the alforged tables: rows is a list of objects with a unique lowercase id
	var out := []
	if not (t is Dictionary and t.get("rows") is Array and not t.rows.is_empty()):
		return ["%s: not an object with a non-empty rows list" % what]
	for r in t.rows:
		if not (r is Dictionary and r.get("id") is String and RegEx.create_from_string("^[a-z][a-z0-9_]*$").search(r.id) != null):
			out.append("%s: a row with no lowercase id" % what)
		elif r.id in ids:
			out.append("%s: id %s twice" % [what, r.id])
		else:
			ids.append(r.id)
	return out
func _whole(x, lo := 1) -> bool:
	return num(x) and x == floor(x) and x >= lo
func waves_problems(t, foes: Dictionary) -> Array:  # modules/alforged/waves.json: pick_cap, boss_divisor, rows {id, foe a creatures.json monster, count, cost}
	var out := _rows_problems(t, "waves", [])
	if not out.is_empty():
		return out
	for k in ["pick_cap", "boss_divisor"]:
		if not _whole(t.get(k)):
			out.append("waves: %s is a whole number from 1" % k)
	for r in t.rows:
		if not (foes.has(str(r.get("foe"))) and _whole(r.get("count")) and _whole(r.get("cost"))):
			out.append("waves %s: foe must be a creature, count and cost whole numbers from 1" % r.id)
	return out
func waves_map_problems(t, map_list: Array, monsters: Dictionary, g: Dictionary, map: String) -> Array:  # modules/alforged/waves_<map>.json: the shape of waves.json, every row's foe a creature of that map's own list, and none a healer (demo_foes healer_professions, whose group heals itself) or the map's boss creature
	var own := {}
	for e in map_list:
		own[str(int(e[0]))] = true
	var out := waves_problems(t, own)
	if not out.is_empty():
		return out
	var boss: Array = g.get("boss", {}).get(map, {}).get("creatures", []).map(func(x): return int(x))
	for r in t.rows:
		var prof: int = int(monsters.get(str(int(r.foe)), {}).get("prof", [0])[0])
		if prof in g.get("healer_professions", []).map(func(x): return int(x)) or int(r.foe) in boss:
			out.append("waves %s: foe is a healer or the map's boss creature" % r.id)
	return out


func modifiers_problems(t, knobs: Dictionary) -> Array:  # modules/alforged/modifiers.json: rows {id, reward_multiplier > 0, knobs {knob id: number inside its lo..hi}}
	var out := _rows_problems(t, "modifiers", [])
	if not out.is_empty():
		return out
	for r in t.rows:
		var kn = r.get("knobs")
		if not (num(r.get("reward_multiplier")) and r.reward_multiplier > 0 and kn is Dictionary and not kn.is_empty()):
			out.append("modifiers %s: reward_multiplier above 0 and a non-empty knobs object" % r.id)
			continue
		for k in kn:
			var row: Dictionary = knobs.get(k, {})
			if row.is_empty() or not num(kn[k]) or (row.has("lo") and not (kn[k] >= row.lo and kn[k] <= row.hi)):
				out.append("modifiers %s: %s is no numeric knob row or the value is outside lo..hi" % [r.id, k])
	return out
func counters_problems(t) -> Array:  # modules/alforged/counters.json: counters (unique names), rows {id, requirements [{kind STAT_AT_LEAST, key in counters, amount}], requires_all, reward}
	var out := _rows_problems(t, "counters", [])
	var names: Array = t.get("counters", []) if t.get("counters") is Array else []
	if not out.is_empty() or names.is_empty() or names.any(func(c): return not c is String) or names.size() != names.filter(func(c): return names.count(c) == 1).size():
		return out + ["counters: a non-empty list of unique counter names"]
	var rewards := []
	for r in t.rows:
		var q = r.get("requirements")
		if not (q is Array and not q.is_empty() and r.get("requires_all") is bool and r.get("reward") is String and r.reward != "" and not r.reward in rewards):
			out.append("counters %s: requirements, requires_all true or false, a reward id used once" % r.id)
			continue
		rewards.append(r.reward)
		for x in q:
			if not (x is Dictionary and x.get("kind") == "STAT_AT_LEAST" and x.get("key") in t.counters and _whole(x.get("amount"))):
				out.append("counters %s: a requirement is {kind STAT_AT_LEAST, key a counter, amount whole from 1}" % r.id)
	return out
func vault_problems(t) -> Array:  # modules/alforged/vault.json: rows {id, stat, modifier additive|multiplicative, max_level, value_per_level > 0, costs: max_level whole prices}
	var out := _rows_problems(t, "vault", [])
	if not out.is_empty():
		return out
	for r in t.rows:
		if not (r.get("stat") is String and r.get("modifier") in ["additive", "multiplicative"] and _whole(r.get("max_level")) and num(r.get("value_per_level")) and r.value_per_level > 0
				and r.get("costs") is Array and r.costs.size() == r.max_level and r.costs.all(func(c): return _whole(c))):
			out.append("vault %s: stat, modifier, max_level, value_per_level above 0, one cost per level" % r.id)
	return out
func offers_problems(t, rewards: Array) -> Array:  # modules/alforged/offers.json: draw, rerolls, pool and growth ids are rows, growth unlocks are counters.json rewards, rows {id, max_quantity, weights {common, rare >= 0}}
	var out := _rows_problems(t, "offers", [])
	if not out.is_empty():
		return out
	var ids: Array = t.rows.map(func(r): return r.id)
	if not (_whole(t.get("draw")) and _whole(t.get("rerolls"), 0) and t.get("pool") is Array and t.get("growth") is Array and t.pool.all(func(i): return i in ids)):
		return ["offers: draw from 1, rerolls from 0, pool ids that are rows, a growth list"]
	for g in t.growth:
		if not (g is Dictionary and g.get("unlock") in rewards and g.get("add") is Array and g.add.all(func(i): return i in ids)):
			out.append("offers: a growth entry is {unlock a counters.json reward, add row ids}")
	for r in t.rows:
		var w = r.get("weights")
		if not (_whole(r.get("max_quantity")) and w is Dictionary and w.keys().size() == 2 and num(w.get("common")) and num(w.get("rare")) and w.common >= 0 and w.rare >= 0 and w.common + w.rare > 0):
			out.append("offers %s: max_quantity from 1, weights {common, rare} not negative and not both 0" % r.id)
	return out
func _check(name: String, ok: bool) -> void:
	print("tables test: %s %s" % ["ok  " if ok else "FAIL", name])
	if not ok:
		_fails += 1


func report(name: String, problems: Array) -> void:
	for p in problems:
		print("tables test:   ", p)
	_check(name, problems.is_empty())


func num(v) -> bool:
	return v is float or v is int


func key_ok(k, kind: String) -> bool:
	match kind:
		"id":
			return k is String and k.count("/") == 1
		"word":
			return k is String and k.is_valid_identifier() and k == k.to_lower()
	return true


func value_ok(v, t: String) -> bool:
	match t:
		"str":
			return v is String and v != ""
		"num":
			return num(v)
		"row4":
			return v is Array and v.size() == 4 and v.all(func(x): return x is String)
		"range":
			return v is Array and v.size() == 3 and v.all(func(x): return num(x)) and v[0] <= v[1] and v[2] > 0
		"size":
			return v is Array and v.size() == 2 and v.all(func(x): return num(x) and x > 0)
		"names":
			return v is Array and not v.is_empty() and v.all(func(x): return x is String and x != "")
		"dtypes":
			return v is Array and not v.is_empty() and v.all(func(x): return x is String)
		"weapon":
			return v is Dictionary and v.get("weapon_type") is String and num(v.get("attack_interval_s")) and num(v.get("range_inches"))
	return false


func check(v, t) -> Array:
	## Problems with v against t: a type name, or a dict with "fields" (an object), "map" + "keys" (an object of one type), or
	## "rows" (a non-empty list of one type).
	var out := []
	if not t is Dictionary:
		return [] if value_ok(v, t) else ["not %s" % t]
	if t.has("fields"):
		if not v is Dictionary:
			return ["not an object"]
		for f in t.fields:
			for p in check(v.get(f), t.fields[f]):
				out.append("%s: %s" % [f, p])
	elif t.has("map"):
		if not (v is Dictionary and not v.is_empty()):
			return ["not a non-empty object"]
		for k in v:
			if str(k) == "_note":
				continue
			if not key_ok(k, t.keys):
				out.append("%s: bad key" % str(k))
			for p in check(v[k], t.map):
				out.append("%s: %s" % [str(k), p])
	elif t.has("rows"):
		if not (v is Array and not v.is_empty()):
			return ["not a non-empty list"]
		for i in v.size():
			for p in check(v[i], t.rows):
				out.append("row %d: %s" % [i, p])
	return out


func special_names(w: Dictionary) -> Array:
	## weapons: every type, wand and staff has a name.
	var out := []
	for t in w.types.keys() + ["wand", "staff"]:
		if not w.names.has(t):
			out.append("weapons: no name for %s" % t)
	return out


func special_order(kind: String, keys: Array) -> Array:
	var want: Array = ORDER[kind]
	if keys.slice(0, want.size()) != want:
		return ["%s: starts %s, want %s" % [kind, str(keys.slice(0, want.size())), str(want)]]
	return []


func special_dupes(list: Array) -> Array:
	## offhands: a focus attribute listed twice (a focus item is made once per attribute).
	var out := []
	var seen := {}
	for a in list:
		if seen.has(a):
			out.append("offhands: %s listed twice" % a)
		seen[a] = true
	return out


func special_foes(rows: Array) -> Array:
	## foes: a row's skill_ids, if present, a non-empty list of positive whole numbers; natural_resistance and boss, if present, true.
	var out := []
	for r in rows:
		if r.has("skill_ids") and not (r.skill_ids is Array and not r.skill_ids.is_empty() and r.skill_ids.all(func(x): return num(x) and x > 0 and x == floor(x))):
			out.append("foes: %s skill_ids is not a non-empty list of positive whole numbers" % r.id)
		for k in ["natural_resistance", "boss"]:
			if r.has(k) and r[k] != true:
				out.append("foes: %s %s is not true" % [r.id, k])
	return out


func npc_live_problems(rows: Array, foes: Array, monsters := {}, creature_foe := {}) -> Array:
	## npc_live.json (protocol notes): rows {id, live npc id (whole, once), level whole, attack_interval 0.5..6 s, damage [lo <= hi] above 0}; foes.json and npc_live.json rows: move_speed, if present, a number above 0 and at most 600 (absent = 288).
	var out := []
	var seen := []
	for r in rows:
		if not (_whole(r.get("npc")) and not int(r.npc) in seen):
			out.append("npc_live: %s npc is not a whole number, or is listed twice" % str(r.get("id")))
		seen.append(int(r.get("npc", 0)))
		if not _whole(r.get("level"), 0):
			out.append("npc_live: %s level is not a whole number" % str(r.get("id")))
		if r.has("attack_interval") and not (num(r.attack_interval) and r.attack_interval >= 0.5 and r.attack_interval <= 6.0):
			out.append("npc_live: %s attack_interval is not 0.5..6 s" % str(r.get("id")))
		if r.has("foes") and not (r.foes is Array and not r.foes.is_empty() and r.foes.all(func(f): return foes.any(func(x): return x.id == f))):
			out.append("npc_live: %s foes is not a non-empty list of foes.json ids" % str(r.get("id")))
		if r.has("damage") and not (r.damage is Array and r.damage.size() == 2 and r.damage.all(func(x): return num(x) and x > 0) and r.damage[0] <= r.damage[1]):
			out.append("npc_live: %s damage is not [lo, hi] above 0" % str(r.get("id")))
		if r.has("creatures") and not (r.creatures is Array and not r.creatures.is_empty() and r.creatures.all(func(c): return _whole(c, 1) and (monsters.is_empty() or monsters.has(str(int(c)))))):
			out.append("npc_live: %s creatures is not a non-empty list of creatures.json ids" % str(r.get("id")))  # B1-4
		var named := false
		var kinds := {}  # spec: a row's foes and the foe rows its creatures map to (creature_foe) are one species
		for f in (r.get("foes", []) if r.get("foes") is Array else []) + (r.get("creatures", []) if r.get("creatures") is Array else []).map(func(c): return creature_foe.get(str(int(c)), "")):
			var fr: Array = foes.filter(func(x): return x.id == f)
			if not fr.is_empty():
				kinds[str(fr[0].get("species"))] = true
				named = named or fr[0].get("wiki") != null
		if kinds.size() > 1:
			out.append("npc_live: %s foes and creatures map to more than one species %s" % [str(r.get("id")), str(kinds.keys())])
		if not creature_foe.is_empty() and (r.has("foes") or r.has("creatures")) and not named:  # spec item 4: a linked live npc shows a name (a wiki row installs one)
			out.append("npc_live: %s links no foe row with a wiki id (no name installs)" % str(r.get("id")))
	var claimed := {}  # B1-4: a foe row or a creature belongs to one live npc
	for r in rows:
		for k in ["foes", "creatures"]:
			for x in (r.get(k, []) if r.get(k) is Array else []):
				var key := "%s %s" % [k, str(x)]
				if claimed.has(key):
					out.append("npc_live: %s is claimed by %s and %s" % [key, claimed[key], str(r.get("id"))])
				claimed[key] = str(r.get("id"))
	for r in rows + foes:
		if r.has("move_speed") and not (num(r.move_speed) and r.move_speed > 0 and r.move_speed <= 600):
			out.append("%s: move_speed is not a number above 0 and at most 600" % str(r.get("id")))
	return out


func scenario_problems(rows: Array, groups: Dictionary, looks: Dictionary, verbs: Array = []) -> Array:
	## scenarios.json (modules/devmenu): every foe a spawn step names (a foe id, or a group id's members) is on the demo_foes looks list of the row's map (the foes the client draws; a foe without a model is removed at spawn, one off the list can draw as a white box).
	var out := []
	for r in rows:
		for s in r.steps.filter(func(s): return not verbs.is_empty() and not s.verb in verbs):
			out.append("%s: no such dev verb %s" % [r.id, s.verb])  # rev stagehop: a bad verb failed only on a client run
		for s in r.steps.filter(func(s): return s.verb == "spawn"):
			for id in groups.get(s.args[0], [s.args[0]]):
				if not id in looks.get(str(int(r.map)), []):
					out.append("%s: %s is not on the looks list of map %s" % [r.id, id, int(r.map)])
	return out


func demo_foe_problems(g: Dictionary, cr: Dictionary, cf: Dictionary, models: Dictionary) -> Array:
	## the demo_foes row (constants.json of modules/foes): every key a map the creature table lists; placed_off and no_healers lists of
	## such maps; level_cap and health_mult positive numbers; group_size [lo, hi] whole numbers 1 <= lo <= hi; looks lists of foe ids that
	## creature_foe (generated_foes) maps and that have a models.json model (the bridge sends no foe without one); boss {creatures, spots, level}: bosses or creatures of that map's list; healer_professions whole numbers 1..10.
	var out := []
	var maps: Dictionary = cr.get("maps", {})
	var whole := func(x) -> bool: return num(x) and x == floor(x)
	var scen: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://modules/devmenu/scenarios.json")) as Array).map(func(r): return str(int(r.map)))  # a scenario's map (the city) has looks, not a creature list
	for k in ["level_cap", "health_mult", "group_size", "looks", "boss"]:
		for m in g.get(k, {}):
			if not maps.has(m) and not (k == "looks" and m in scen):
				out.append("%s: map %s is not in the creature table" % [k, m])
	for k in ["placed_off", "no_healers", "aggressive"]:
		for m in g.get(k, []):
			if not maps.has(str(m)):
				out.append("%s: map %s is not in the creature table" % [k, m])
	for m in g.get("level_cap", {}):
		if not (whole.call(g.level_cap[m]) and g.level_cap[m] >= 0):
			out.append("level_cap %s: not a whole number >= 0" % m)
	for m in g.get("health_mult", {}):
		if not (num(g.health_mult[m]) and g.health_mult[m] > 0 and g.health_mult[m] <= 5):  # B1-3: in (0, 5], the foe_health_mult knob's own ceiling
			out.append("health_mult %s: not a number in (0, 5]" % m)
	for m in g.get("group_size", {}):
		var v = g.group_size[m]
		if not (v is Array and v.size() == 2 and v.all(whole) and 1 <= v[0] and v[0] <= v[1]):
			out.append("group_size %s: not [lo, hi] whole numbers 1 <= lo <= hi" % m)
	for m in g.get("looks", {}):
		var ids: Array = cf.values()
		if not (g.looks[m] is Array and not g.looks[m].is_empty() and g.looks[m].all(func(x): return x in ids and models.get(x) is Dictionary and models[x].has("model"))):
			out.append("looks %s: not a non-empty list of foe ids creature_foe maps, each with a models.json model" % m)
	for m in g.get("boss", {}):
		var b = g.boss[m]
		if not (b is Dictionary and b.get("creatures") is Array and not b.creatures.is_empty() and whole.call(b.get("spots")) and b.spots >= 1 and num(b.get("level")) and maps.has(m)
				and b.creatures.all(func(c): return num(c) and (int(cr.monsters.get(str(int(c)), {}).get("boss", 0)) or maps[m].any(func(e): return int(e[0]) == int(c))))) or (b.has("health_mult") and not (num(b.health_mult) and b.health_mult > 0 and b.health_mult <= 5)):
			out.append("boss %s: not a {creatures (bosses, or of that map's creature list), spots from 1, level, optional health_mult above 0}" % m)
	var wv = g.get("waves", {})  # WV-1: budget and spots are whole numbers from 1, keyed by maps the creature table lists
	for k in ["budget", "spots", "groups"]:
		for m in wv.get(k, {}):
			if not (maps.has(m) and whole.call(wv[k][m]) and wv[k][m] >= 1):
				out.append("waves %s %s: not a map of the creature table with a whole number >= 1" % [k, m])
	for m in wv.get("groups", {}):
		if wv.get("spots", {}).has(m) and whole.call(wv.spots[m]) and whole.call(wv.groups[m]) and wv.spots[m] <= wv.groups[m]:
			out.append("waves groups %s: the spots (%s) leave no room for the boss group besides the %s wave groups" % [m, str(wv.spots[m]), str(wv.groups[m])])
	if not g.get("healer_professions", []).all(func(x): return whole.call(x) and 1 <= x and x <= 10):
		out.append("healer_professions: not whole numbers 1..10")
	return out


func ledger_checks(brows: Array) -> void:  # L1: the starter_pool row through its gate (modules/bridge/ledger.gd)
	var L = preload("res://modules/bridge/ledger.gd")
	var cache := "".join(Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--cache="))).trim_prefix("--cache=")
	if cache == "":
		return  # the gate reads the client skill table: with --cache only
	var tab: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("skills.json")))
	var PS = preload("res://presearing.gd")
	var v: Dictionary = brows.filter(func(r): return r.id == "starter_pool")[0].value
	var pre: Dictionary = v.sets.filter(func(s): return s.id == "pre_searing")[0].skills
	var same: bool = PS.POOL.keys().all(func(p): return pre.get(str(p), []).map(func(i): return int(i)) == PS.POOL[p])
	var miss := L.problems(brows, tab)
	if not same:
		miss.append("pre_searing is not presearing.gd's POOL")
	if not (v.sets.size() == 3 and v.sets.filter(func(s): return s.id != "pre_searing").all(func(s): return not s.skills.is_empty()) and v.elites.skills.size() == 10 and v.elites.skills.values().all(func(l): return l.size() == 3)):
		miss.append("Istan or Shing Jea are not sourced (spec: from data), or the starter elites are not three of each of the ten professions")
	report("starter_pool: the row is clean through its gate; pre_searing is presearing.gd's POOL; Istan and Shing Jea are filled (spec), the elites are three of each of ten professions", miss)
	var bad: Array = [{"id": "starter_pool", "value": {"sets": [{"id": "a", "source": "x", "skills": {"1": [999999]}}, {"id": "a", "source": "", "skills": {"1": [1]}}, {"id": "b", "source": "x", "skills": {"1": [346, 2], "2": [346]}}], "elites": {"source": "x", "skills": {"1": [1]}}}}]
	var got := L.problems(bad, tab)
	report("starter_pool gate refuses: a skill not in the table, a set twice, no source, a skill of another profession, a non-elite among the elites, nine professions missing from the elites and the tenth short (%d problems)" % got.size(), [] if got.size() == 15 else ["%d problems: %s" % [got.size(), str(got)]])


func stage_checks(brows: Array) -> void:  # CG: the stage rows through their table gate (modules/bridge/stages.gd): every stage main has, a stage added by rows alone, a refusal each
	var st = preload("res://modules/bridge/stages.gd")
	var rows: Array = brows.filter(func(r): return r.id == "stages")[0].value
	var tiers: Array = brows.filter(func(r): return r.id == "tiers")[0].value
	var t: Dictionary = st.tables()
	report("stages: 146, 161 and 145 through the one table gate (fields, zone, demo_foes rows, boss with a spot, waves naming foes the map has, an act, one tier)", st.problems(rows, tiers, t))
	var one: Array = [{"tier": 1, "maps": ["map161"]}]  # a row with its own tier: the only refusal left is the one the case makes
	_check("stages: a whole row with its tier is accepted (the control for the cases below)", st.problems([rows[1]], one, t).is_empty())
	var refused := func(change: Callable, line: String, tt := t) -> bool:  # map161's row changed, in the real tables: the loader names this refusal
		var r: Dictionary = rows[1].duplicate()
		change.call(r)
		var got: Array = st.problems([r], [{"tier": 1, "maps": [r.id]}], tt)
		return got.any(func(p): return p.contains(line))
	_check("stages: a missing field is refused", refused.call(func(r): r.erase("act"), "missing field act"))
	_check("stages: a zone that is not in maps.json is refused", refused.call(func(r): r.id = "map999", "no such zone"))
	_check("stages: a foes key with no demo_foes rows is refused", refused.call(func(r): r.foes = "999", "demo_foes.level_cap has no row 999") and refused.call(func(r): r.foes = "999", "demo_foes.waves.spots has no row 999"))
	_check("stages: a foes key with no demo_foes.spacing row is refused (CJ: a stage map's spacing is its own row)", refused.call(func(r): r.foes = "999", "demo_foes.spacing has no row 999"))
	var sp: Dictionary = t.demo.get("spacing", {})
	_check("stages: 162 and 161 keep the 2500 FO-1 gave them, 146 has packs about 1100 apart (CJ)", sp.get("162") == 2500 and sp.get("161") == 2500 and sp.get("146") == 1100)
	for bad in [["share", 2.0], ["max", 100.0], ["exempt", ["cook"]], ["road_packs", "sideways"], ["wait_s", -1.0]]:
		var tp := t.duplicate(true)
		tp.demo.patrol["161"][bad[0]] = bad[1]
		_check("stages: a patrol row with %s %s is refused (CR: one validator on the row)" % [bad[0], str(bad[1])], refused.call(func(_r): pass, "demo_foes.patrol is", tp))
	_check("stages: a foes key with no demo_foes.patrol row is refused (CR)", refused.call(func(r): r.foes = "999", "demo_foes.patrol has no row 999"))
	var pace: Dictionary = {"reach": 1000, "max_s": 120, "gap_s": 120, "merge_s": 40, "packs": 2}
	_check("stages: a pace ceiling with no min_s is accepted, with moving (CR: a faster stage must not fail)", not refused.call(func(r): r["pace"] = pace.merged({"moving": true}), "pace is {") and not refused.call(func(r): r["pace"] = pace.merged({"moving": false}), "pace is {"))
	_check("stages: a pace row with no moving flag is refused", refused.call(func(r): r["pace"] = pace.duplicate(), "pace is {"))
	_check("stages: a pace row with max_s 0 is refused", refused.call(func(r): r["pace"] = pace.merged({"moving": true, "max_s": 0}, true), "pace is {"))
	var gf = preload("res://modules/foes/gen_foes.gd")
	var poly: Array = [Vector2(0, 0), Vector2(1000, 0), Vector2(1000, 500)]  # 1500 u at 300 u/s = 5 s a leg, 5 s wait at each end
	_check("patrol_at: sets off at once, stands at the far end for the wait, and walks back (CR, Patrol's clock)", gf.patrol_at(poly, 5.0, 300.0, 0.0).is_equal_approx(Vector2(0, 0)) and gf.patrol_at(poly, 5.0, 300.0, 2.0).is_equal_approx(Vector2(600, 0)) \
		and gf.patrol_at(poly, 5.0, 300.0, 4.0).is_equal_approx(Vector2(1000, 200)) and gf.patrol_at(poly, 5.0, 300.0, 7.0).is_equal_approx(Vector2(1000, 500)) and gf.patrol_at(poly, 5.0, 300.0, 11.0).is_equal_approx(Vector2(1000, 200)) \
		and gf.patrol_at(poly, 5.0, 300.0, 20.0).is_equal_approx(Vector2(0, 0)) and gf.patrol_at(poly, 5.0, 300.0, 22.0).is_equal_approx(Vector2(600, 0)))
	var rt: Array = [Vector2(0, 0), Vector2(1000, 0), Vector2(2000, 0), Vector2(3000, 0), Vector2(4000, 0)]
	_check("_along: the points 1500 to 2500 further on from the nearest point (CR: a road pack's far point), else back from the end", gf._along(rt, Vector2(100, 0), 1500.0, 2500.0) == [Vector2(2000, 0)] and gf._along(rt, Vector2(4000, 0), 1500.0, 2500.0) == [Vector2(2000, 0)])
	var hub: Dictionary = brows.filter(func(r): return r.id == "bridge")[0].value.hub if not brows.filter(func(r): return r.id == "bridge").is_empty() else {}
	_check("stages: the Reaper's Onward is the choice of the next tier's stages (Q18): a hub.reaper.choice row {id, text, lead_text, modifier_text}, no hub.reaper.onward row, no hub ladder (CR, rule 3)", not hub.is_empty() and not hub.reaper.has("onward") and not hub.has("ladder") and hub.reaper.buttons[0].zone == ""
		and hub.reaper.get("choice") is Dictionary and int(hub.reaper.choice.get("id", 0)) > 0 and String(hub.reaper.choice.get("text", "")).count("%s") == 1 and String(hub.reaper.choice.get("lead_text", "")).count("%s") == 2 and String(hub.reaper.choice.get("modifier_text", "")).count("%s") == 2)
	_check("choices: after 146 the Reaper offers tier 2's one stage, whatever the seed (26210, 26211: map161)", st.choices("map146", 26210, rows, tiers) == ["map161"] and st.choices("map146", 26211, rows, tiers) == ["map161"])
	_check("choices: the same seed gives the same choices, and next() is the first of them", range(40).all(func(sd): return st.choices("map146", sd, rows, tiers) == st.choices("map146", sd, rows, tiers) and st.next("map146", sd, rows, tiers) == st.choices("map146", sd, rows, tiers)[0]))
	_check("choices: a tier with one stage offers that one (146: map161; 161: map145), the last tier none", st.choices("map146", 3, rows, tiers) == ["map161"] and st.choices("map161", 3, rows, tiers) == ["map145"] and st.choices("map145", 3, rows, tiers) == [] and st.next("map145", 3, rows, tiers) == "")
	_check("choices: a tier map with no stage row is not offered", st.choices("map146", 26211, rows.filter(func(r): return r.id != "map161"), tiers) == [])
	_check("stages: a modifier that is not text is refused, a text one accepted (Q18: shown on the choice when set)", refused.call(func(r): r["modifier"] = 3, "modifier is text") and not refused.call(func(r): r["modifier"] = "x", "modifier is text"))
	_check("stages: a boss with no row is refused", refused.call(func(r): r.boss = "999", "boss 999 has no creatures or no spot"))
	var noev := t.duplicate(true)
	noev.demo.erase("event")
	_check("stages: a shrine that is not true or false is refused, a shrine with no demo_foes.event row is refused (G9)", refused.call(func(r): r["shrine"] = 1, "shrine is true or false") and refused.call(func(r): r["shrine"] = true, "a shrine needs demo_foes.event", noev)
		and not refused.call(func(r): r["shrine"] = true, "a shrine needs demo_foes.event"))
	var bz := func(ids: Array, tr: Array) -> Array:  # the real rows, these ones named boss zones, in these tiers
		return st.problems(rows.map(func(r): return r.merged({"boss_zone": r.id in ids}, true)), tr, t)
	_check("stages: one boss zone, in the last tier (map145 on main); two are refused, one outside the last tier is refused, one that is not true or false is refused (decision 14)",
		rows.filter(func(r): return r.get("boss_zone", false)).map(func(r): return r.id) == ["map145"] and st.boss_zone("map145", rows) and not st.boss_zone("map161", rows) and bz.call(["map145"], tiers).is_empty()
		and bz.call(["map145", "map161"], tiers).any(func(p): return p.contains("2 boss zones")) and bz.call(["map161"], tiers).any(func(p): return p.contains("the boss zone is not in the last tier"))
		and refused.call(func(r): r["boss_zone"] = 1, "boss_zone is true or false"))
	_check("stages: a waves table that does not exist is refused", refused.call(func(r): r.waves = "waves_999", "waves table waves_999"))
	_check("stages: an act that does not list the zone is refused", refused.call(func(r): r.id = "map163", "no act_party row lists it"))
	var nospot := t.duplicate(true)
	nospot.demo.boss["161"].spots = 0
	_check("stages: a boss with no spot is refused", refused.call(func(_r): pass, "boss 161 has no creatures or no spot", nospot))
	var nofoe := t.duplicate(true)
	nofoe.waves["waves_161"] = [999999]
	_check("stages: a wave naming a foe the map lacks is refused", refused.call(func(_r): pass, "a wave names foe 999999", nofoe))
	_check("stages: a stage in no tier is refused", st.problems([rows[1]], [], t).has("stage map161: in no tier"))
	_check("stages: a map in two tiers is refused", st.problems([], [{"tier": 1, "maps": ["map146"]}, {"tier": 2, "maps": ["map146"]}], t).has("tiers: map146 is in two tiers"))
	_check("stages: a tier number twice is refused", st.problems([], [{"tier": 1, "maps": ["map146"]}, {"tier": 1, "maps": ["map162"]}], t).any(func(p): return p.contains("tier 1 is a whole number")))
	_check("stages: a stage listed twice is refused", st.problems([rows[1], rows[1]], one, t).has("stage map161: listed twice"))
	_check("stages: every tier map has a stage row (GG: 146, 161, 145), and a tier map without one is named", st.unbuilt(rows, tiers) == [] and st.unbuilt(rows.filter(func(r): return r.id != "map145"), tiers) == ["map145"])
	var syn: Dictionary = rows[1].duplicate()  # a stage by rows alone: map161's tables under a new id (the zone, its act row and its demo_foes rows are the same tables, named again)
	syn.id = "map160"
	syn.outpost = "map163"
	var t2 := t.duplicate(true)
	t2.acts[1].maps.append("map160")
	var tiers2: Array = tiers.duplicate(true)
	tiers2[1].maps = ["map160", "map161"]
	var before: Array = rows.filter(func(r): return r.id != "map160")  # the rows as they were before map160 had one
	var all: Array = before + [syn]
	_check("stages: a stage added by a row alone loads (%s)" % str(st.problems(all, tiers2, t2)), st.problems(all, tiers2, t2).is_empty())
	var picked := {}
	for sd in [26210, 26211]:
		picked[st.next("map146", sd, all, tiers2)] = true
	_check("stages: the tier rule picks the new stage for some seed and the old one for another (%s)" % str(picked.keys()), picked.has("map160") and picked.has("map161"))
	_check("stages: seed 26210 picks map161 with 160 unbuilt; 161 goes on to 145; the last stage has no next: \"\"", st.next("map146", 26210, before, tiers) == "map161" and st.next("map161", 26210, rows, tiers) == "map145" and st.next("map145", 26210, rows, tiers) == "")
	# spec: a stage row's optional outpost, the stop before it on the run path (an outpost zone of maps.json, one stage each)
	var parked: Array = brows.filter(func(r): return r.id == "stages_parked")[0].value  # GG: 160, 162, 147 off the chain, their rows kept
	var by_id := func(z: String) -> Dictionary: return (rows + parked).filter(func(r): return r.id == z)[0]
	_check("outposts: g7: 161 is entered by map165, 145 by map164, 146 goes straight; parked 160 by map163", st.entry("map161", rows) == "map165" and st.entry("map145", rows) == "map164" and st.entry("map146", rows) == "map146" and st.entry("map160", parked) == "map163")
	_check("outposts: map165's stage is 161, map164's is 145, parked map163's is none on the chain, a stage map and a stranger are none", st.outpost_stage("map163", rows) == "" and st.outpost_stage("map164", rows) == "map145" and st.outpost_stage("map165", rows) == "map161" and st.outpost_stage("map161", rows) == "" and st.outpost_stage("map148", rows) == "")
	_check("outposts: the rows' outposts pass the gate (the real tables name map163, map164 and map165 as outposts)", t.get("outposts", []).has("map163") and t.outposts.has("map164") and t.outposts.has("map165") and st.problems(rows, tiers, t).is_empty())
	_check("outposts: an outpost that is no zone is refused", refused.call(func(r): r["outpost"] = "map999", "outpost map999 is no outpost zone"))
	_check("outposts: an outpost that is an explorable zone is refused", refused.call(func(r): r["outpost"] = "map146", "outpost map146 is no outpost zone"))
	_check("outposts: an outpost that is not text is refused", refused.call(func(r): r["outpost"] = 3, "outpost is a zone id"))
	var dup: Dictionary = by_id.call("map162").duplicate()
	dup["outpost"] = "map163"
	_check("outposts: one outpost on two stages is refused", st.problems([by_id.call("map160"), dup], [{"tier": 2, "maps": ["map160", "map162"]}], t).any(func(p): return p.contains("outpost map163 is on two stages")))
	var bad_syn: Dictionary = syn.duplicate()
	bad_syn.erase("boss")
	_check("stages: the synthetic stage with a field cut is refused", st.problems(rows + [bad_syn], tiers2, t2).has("stage map160: missing field boss"))


func tome_problems(v: Dictionary, skills: Dictionary) -> Array:  # modules/bridge constants.json tomes: offer a whole number no more than a pool, weights positive, each pool id once overall, in the cache's skills.json (when given) and of the pool's profession, none of the left-out ids
	var out := []
	var seen := []
	for prof in v.pool:
		if not (v.pool[prof] is Array) or v.pool[prof].size() < int(v.offer):
			out.append("tomes: profession %s has fewer skills than the offer" % prof)
			continue
		for id in v.pool[prof]:
			if int(id) in seen or int(id) in [2, 83, 411, 436]:
				out.append("tomes: skill %s twice or left out" % str(id))
			seen.append(int(id))
			if not skills.is_empty() and not (skills.has(str(int(id))) and int(skills[str(int(id))].profession) == int(prof)):
				out.append("tomes: skill %s is not a %s skill in the cache" % [str(id), prof])
			if float(v.weights.get(str(int(id)), v.weight_default)) <= 0.0:
				out.append("tomes: skill %s has no weight" % str(id))
	return out


func party_kit_problems(party, kits: Dictionary, heroes: Array, items: Dictionary, zones := []) -> Array:  # modules/heroes constants.json act_party rows {id once, party_size whole 1..8, source, maps: zones, each in one act}, and modules/bridge starter_kits: a kit per look hero id, a profession 1..10, a bar of whole skill ids, a weapon that is an item
	var out := []
	var ids := []
	var seen := []
	for r in party:
		var mp = r.get("maps")
		if not (r.get("id") is String and not r.id in ids and _whole(r.get("party_size")) and r.party_size <= 8 and r.get("source") is String and r.source != ""
				and mp is Array and mp.all(func(z): return z in zones and not z in seen)):
			out.append("act_party %s: an id once, party_size whole 1..8, a source, maps that are zones in no other act" % str(r.get("id")))
		ids.append(r.get("id"))
		seen.append_array(mp if mp is Array else [])
	var known := heroes.map(func(h): return h.id)
	for k in kits:
		var kit: Dictionary = kits[k]
		if not (k in known and _whole(kit.get("profession")) and kit.profession <= 10 and kit.get("bar") is Array and kit.bar.all(func(s): return _whole(s)) and items.has(kit.get("weapon", ""))):
			out.append("starter_kits %s: a hero id, a profession 1..10, a bar of skill ids, a weapon that is an item" % k)
	return out


func bridge_problems(b: Dictionary, items: Dictionary, sw: Dictionary) -> Array:
	## modules/bridge constants.json: the bridge row (ports, in_sizes, death_mode, clear_channel 0..7, npc_name in F14's form, start_level) and the starter_weapon override (every id an item with a reach, the Warrior's the starter_sword row).
	var out := []
	var whole := func(x) -> bool: return num(x) and x == floor(x)
	if not (whole.call(b.get("relay_port")) and 1 <= b["relay_port"] and b["relay_port"] <= 65535):
		out.append("relay_port: not a port 1..65535")
	var sizes = b.get("in_sizes")
	if not (sizes is Dictionary and not sizes.is_empty() and sizes.keys().all(func(k): return String(k).is_valid_int()) and sizes.values().all(func(x): return whole.call(x) and x >= 2) and sizes.has(str(int(b.get("ready_header", -1))))):
		out.append("in_sizes: not {header: bytes >= 2} with the ready_header in it")
	if not b.get("death_mode") in ["restart", "shrine", "run"]:
		out.append("death_mode: not restart, shrine or run")
	if not (whole.call(b.get("clear_channel")) and 0 <= b.clear_channel and b.clear_channel <= 7):
		out.append("clear_channel: not a channel 0..7")
	var nm = b.get("npc_name")
	if not (nm is Array and 1 <= nm.size() and nm.size() <= 7 and nm.all(whole) and (int(nm[0]) & 0x7FFF) >= 0x100):
		out.append("npc_name: not 1..7 whole numbers with the first word >= 0x100 (F14)")
	if not (whole.call(b.get("start_level")) and b.start_level >= 1):
		out.append("start_level: not a whole number >= 1")
	if not (whole.call(b.get("start_gold")) and b.start_gold >= 0):
		out.append("start_gold: not a whole number >= 0")
	if not (b.get("loop_line") is String and String(b.loop_line).count("%d") == 1):
		out.append("loop_line: not a text with one %d")
	if not (b.get("wipe_line") is String and String(b.wipe_line) != "" and b.get("death_countdown") is Dictionary and b.death_countdown.get("wipe_text") is String and String(b.death_countdown.wipe_text) != ""):
		out.append("wipe_line, death_countdown.wipe_text: not texts")  # B1-6: the wipe's chat line and its countdown label
	var sh = b.get("shrine")  # G9, G5, G6: a stage's shrines, one row per kind
	if not (sh is Dictionary and sh.get("rows") is Array and whole.call(sh.get("base")) and num(sh.get("range")) and sh.range > 0):
		out.append("shrine: not {rows, base a whole number, range above 0}")
	else:
		var text := func(r: Dictionary, k: String, marks := 0) -> bool: return r.get(k) is String and String(r[k]) != "" and String(r[k]).count("%d") == marks
		for r in sh.rows:
			var k = r.get("kind") if r is Dictionary else null
			if not k in ["boss", "chance", "blood"]:
				out.append("shrine row: kind is boss, chance or blood (%s)" % str(k))
			elif not (whole.call(r.get("npc")) and r.get("name") is Array and 1 <= r.name.size() and r.name.size() <= 8):
				out.append("shrine row %s: an npc id and a name of 1..8 words" % k)
			elif k == "boss" and not text.call(r, "line"):
				out.append("shrine row boss: its line")
			elif k == "chance" and not (whole.call(r.get("price")) and r.price >= 0 and whole.call(r.get("rise")) and r.rise >= 0 and num(r.get("tome")) and num(r.get("rune")) and r.tome >= 0 and r.rune >= 0 and r.tome + r.rune <= 1
					and text.call(r, "text", 1) and text.call(r, "button", 1) and text.call(r, "poor", 2) and text.call(r, "got_tome") and text.call(r, "got_rune") and text.call(r, "got_none")):
				out.append("shrine row chance: price and rise whole from 0, tome and rune shares from 0 with a sum of at most 1, its texts")
			elif k == "blood" and not (whole.call(r.get("dp")) and 1 <= r.dp and r.dp <= 100 and text.call(r, "text", 1) and text.call(r, "button") and text.call(r, "full") and text.call(r, "took")):
				out.append("shrine row blood: dp a whole percent 1..100, its texts")
		var good: Array = sh.rows.filter(func(r): return r is Dictionary)
		if good.filter(func(r): return r.get("kind") == "boss").size() != 1:
			out.append("shrine: not one boss row")
		var npcs: Array = good.map(func(r): return r.get("npc"))
		if npcs.any(func(x): return npcs.count(x) > 1):
			out.append("shrine: an npc id twice")
	var rows = b.get("shot_rows")  # the ranged verb: weapon type -> the client's projectile row (F15: at most 0x81C); no spear (Paragon)
	if not (rows is Dictionary and not rows.is_empty() and rows.keys().all(func(k): return items.values().any(func(it): return it is Dictionary and it.get("weapon_type") == k) or k == "caster") and rows.values().all(func(x): return whole.call(x) and 0 < x and x <= 0x81C) and not rows.has("spear")):
		out.append("shot_rows: not {weapon type: row 1..0x81C} with no spear")
	if not (num(b.get("shot_min")) and num(b.get("shot_max")) and 12 <= b.shot_min and b.shot_min < b.shot_max and b.shot_max <= 5000):
		out.append("shot_min, shot_max: not 12 <= min < max <= 5000 (the client draws nothing outside)")
	for k in sw:
		var it = items.get(sw[k])
		if not (it is Dictionary and num(it.get("range_inches")) and it.range_inches > 0):
			out.append("starter_weapon %s: %s is not an item with a reach" % [k, sw[k]])
	var sword = items.get("starter_sword")
	if sw.get("1") != "starter_sword" or not (sword is Dictionary and sword.get("weapon_type") == "sword" and sword.get("damage_type") == "slashing" and sword.get("two_handed") == false):
		out.append("starter_sword: class 1 must point at a one-handed slashing sword row")
	return out


func client_hero_problems(l: Dictionary) -> Array:  # modules/heroes constants.json roster: the client's own hero list (GWCA HeroID) and each row's client_hero
	var out := []
	var whole := func(x) -> bool: return num(x) and x == floor(x) and x >= 0
	var rows: Array = l.get("heroes", []).filter(func(r): return not r.has("tbd"))
	var ch = l.get("client_heroes")  # the client's own hero list (GWCA HeroID): ids once each, a profession 1..10; a row's client_hero is one of them, of the row's profession
	if not (ch is Array and not ch.is_empty() and ch.all(func(c): return c is Dictionary and whole.call(c.get("id")) and c.id >= 1 and whole.call(c.get("profession")) and 1 <= c.profession and c.profession <= 10)):
		out.append("client_heroes: not rows of an id 1.. and a profession 1..10")
	else:
		var cids: Array = ch.map(func(c): return int(c.id))
		if cids.size() != cids.filter(func(i): return cids.count(i) == 1).size():
			out.append("client_heroes: an id twice")
		if not rows.all(func(r): return not r.has("client_hero") or ch.any(func(c): return int(c.id) == int(r.client_hero) and int(c.profession) == int(r.profession))):
			out.append("heroes: a client_hero the client list lacks, or of another profession than the row")
		var pins: Array = rows.filter(func(r): return r.has("client_hero")).map(func(r): return int(r.client_hero))
		if pins.size() != pins.filter(func(i): return pins.count(i) == 1).size():
			out.append("heroes: a client_hero on two rows (a party wears each once)")
	return out


func hero_name_problems(l: Dictionary, names_path: String) -> Array:  # modules/heroes constants.json: each heroes row's id is a key of the launcher's hero-names.txt "<id> <name>" (names are outside git); checked when the file is there
	var out := []
	if not names_path.is_empty() and FileAccess.file_exists(names_path):
		var have: Array = Array(FileAccess.get_file_as_string(names_path).split("\n")).map(func(ln): return ln.get_slice(" ", 0))
		if not l.get("heroes", []).filter(func(r): return not r.has("tbd")).all(func(r): return have.has(r.id)):
			out.append("heroes: a row id the names list lacks")
	return out


func look_problems(l: Dictionary) -> Array:
	## modules/heroes constants.json "roster": GG's heroes, the one the player plays and the bridge ally. Heroes: ids hero_01..hero_99 once each, a profession 1..10, an appearance id
	## the appearances table has or else a body, an optional bar of 1..8 skill ids (each 1..0xFFF: F6, F7), an optional weapon (text). Appearances: an id once each, six whole numbers
	## (sex, height, skin, hair, face, hair style) and items of seven whole numbers each (slot, dye_tint, dye_colors, model_id, file_id, flags, item_type),
	## one in slot 0: the weapon its npc carries (protocol notes, 5: every hero npc's 0x161 and 0x6D; the player's own item draws it on the body, ro3).
	var out := []
	var whole := func(x) -> bool: return num(x) and x == floor(x) and x >= 0
	var rows = l.get("heroes")
	var apps = l.get("appearances")
	if not (rows is Array and not rows.is_empty() and rows.all(func(r): return r is Dictionary) and apps is Array and not apps.is_empty() and apps.all(func(r): return r is Dictionary)):
		return ["heroes, appearances: not lists of rows"]
	var rx := RegEx.create_from_string("^hero_(0[1-9]|[1-9][0-9])$")
	if not rows.all(func(r): return r.get("id") is String and rx.search(r.id) != null):
		out.append("heroes: an id is not hero_01..hero_99")
	var ids: Array = rows.map(func(r): return str(r.get("id")))
	if ids.size() != ids.filter(func(i): return ids.count(i) == 1).size():
		out.append("heroes: an id twice")
	rows = rows.filter(func(r): return not r.has("tbd"))  # a default hero author has yet to record: an id and its flag
	if not rows.all(func(r): return whole.call(r.get("profession")) and 1 <= r.profession and r.profession <= 10):
		out.append("heroes: a profession not 1..10")
	var aids: Array = apps.map(func(r): return str(r.get("id")))
	if aids.size() != aids.filter(func(i): return aids.count(i) == 1).size():
		out.append("appearances: an id twice")
	if not rows.all(func(r): return (r.get("appearance") is String and r.appearance in aids) or (not r.has("appearance") and not r.get("body", {}).is_empty())):
		out.append("heroes: an appearance the appearances table lacks, or neither one nor a body")
	if not rows.all(func(r): var b = r.get("bar", [1]); return b is Array and not b.is_empty() and b.size() <= 8 and b.all(func(x): return whole.call(x) and 1 <= x and x < 0x1000)):
		out.append("heroes: a bar is not 1..8 skill ids, each 1..0xFFF (F6, F7)")
	if not rows.all(func(r): return not r.has("weapon") or (r.weapon is String and r.weapon != "")):
		out.append("heroes: a weapon that is not text")
	if not rows.all(func(r): var b = r.get("body", {}); return b is Dictionary and (b.is_empty() or (["file", "flags", "level"].all(func(k): return whole.call(b.get(k))) and whole.call(b.get("scale", 0))
			and b.get("files") is Array and b.files.size() <= 8 and b.files.all(func(x): return whole.call(x))))):
		out.append("heroes: a body is not a file, flags, level, up to 8 files (0x57) and an optional scale")
	elif not rows.all(func(r): var b: Dictionary = r.get("body", {}); return b.is_empty() or b.files.is_empty() or int(b.flags) & 4):
		out.append("heroes: a body's files need flag 4 (F20: without it the 0x57 goes unread)")
	if not apps.all(func(r): return ["sex", "height", "skin_color", "hair_color", "face_style", "hair_style"].all(func(k): return whole.call(r.get(k)))):
		out.append("appearances: sex, height, skin_color, hair_color, face_style or hair_style is not a whole number")
	if not apps.all(func(r): var it = r.get("items"); return it is Array and it.all(func(x): return x is Array and x.size() == 7 and x.all(func(v): return whole.call(v)))):
		out.append("appearances: an item is not seven whole numbers")
	elif not apps.all(func(r): return r.items.any(func(x): return x[0] == 0)):
		out.append("appearances: no weapon (slot 0)")
	elif not apps.all(func(r): return r.items.all(func(x): return x[0] < 2 or x[0] > 6 or (x[1] == 0 and x[2] == 0) or int(x[4]) & 0xFFFF != 0)):
		out.append("appearances: an armour piece (slots 2-6) with a dye has file 0 (the 0x74 would send a dye on no item: CH)")
	return out


func _dressed(a: Dictionary) -> bool:  # g15 cs: an appearances row the character screen draws whole
	var slots: Array = a.items.map(func(i): return int(i[0]))
	slots.sort()
	return slots == [0, 2, 3, 4, 5, 6] and int(a.sex) == (1 if String(a.id).ends_with("_f") else 0) and a.items.all(func(i): return int(i[0]) < 2 or (int(i[4]) & 0x80000000 and int(i[4]) & 0xFFFF and int(i[6]) == [7, 19, 16, 4, 13][int(i[0]) - 2]))


func chests_problems(c: Dictionary, items: Dictionary) -> Array:  # modules/chests/constants.json: counts, bag_slots >= bag_stop, kind_rows = weapon items each with a weapons wire row, the chest's gadget row
	var out := []
	for k in ["count", "spacing", "clear_foe", "clear_start", "drop_offset", "reach", "bag_slots", "bag_stop"]:
		if not _whole(c.get(k), 0):
			out.append("chests: %s is a whole number from 0" % k)
	if out.is_empty() and int(c.bag_stop) > int(c.bag_slots):
		out.append("chests: bag_stop is at most bag_slots")
	if not _whole(c.get("first_agent"), 1000) or int(c.get("first_agent", 0)) >= 0x10000:
		out.append("chests: first_agent is a whole number from 1000, below 0x10000")
	if not _whole(c.get("first_item"), 20100) or int(c.get("first_item", 0)) >= 0x10000:
		out.append("chests: first_item is 20100 up, below 0x10000")
	var g = c.get("gadget")  # the 0x107 row (F27: file id not 0) and the 0x115 states, closed first
	if not (g is Dictionary and ["index", "flags", "kind", "field10"].all(func(k): return _whole(g.get(k), 0)) and _whole(g.get("file"), 1) and _whole(g.get("scale"), 1) and int(g.scale) < 256 and g.get("states") is Array and g.states.size() >= 2 and g.states.all(func(x): return _whole(x, 0))):
		out.append("chests: gadget has index, file (not 0), flags, scale 1-255, kind, field10, states (closed, then the open ones)")
	if not (c.get("kind_rows") is Dictionary) or c.kind_rows.is_empty():
		return out + ["chests: kind_rows is a non-empty map"]
	var rows: Dictionary = c.get("weapons", {})
	var looks := {}  # g3: each row a drop kind shows by, once
	for k in c.kind_rows:
		if k != "source":
			looks[String(c.kind_rows[k])] = true
	for i in looks:
		var w = rows.get(i)  # the wire row: GW1 weapon/offhand 0x161 types (2 axe, 5 bow, 12 focus, 15 hammer, 22 wand, 24 shield, 26 staff, 27 sword, 32 daggers, 35 scythe, 36 spear)
		if not items.has(i) or not (items[i].get("weapon_type") or items[i].get("slot") == "offhand"):
			out.append("chests: kind row %s is a weapon or offhand in items.json" % str(i))
		if not (w is Dictionary and int(w.get("type", 0)) in [2, 5, 12, 15, 22, 24, 26, 27, 32, 35, 36] and ["file", "model", "flags", "tint"].all(func(k): return _whole(w.get(k), 0))):
			out.append("chests: %s has no weapons row of valid weapon/offhand type, file, model, flags, tint" % str(i))
	return out
func drop_rows_problems(c: Dictionary, items: Dictionary) -> Array:  # milestone: every weapon main.gd _drop can roll (a weapon_type item, not a wp_ one) has a weapons wire row, or it stays engine-side and never shows
	var rows: Dictionary = c.get("weapons", {})
	return items.keys().filter(func(i): return items[i].get("weapon_type") and not String(i).begins_with("wp_") and not rows.has(i)).map(func(i): return "chests: the rolled weapon %s has no weapons wire row" % str(i))
func ally_problems(a: Dictionary, b: Dictionary, l := {}) -> Array:
	## modules/bridge constants.json "ally": the one hero. Ids that cannot meet the foes' (agent under first_agent, npc clear of the foe kinds),
	## a hero id the client's table takes (F16: under 0x100), a heroes row of the look to be, a level, three distinct modes the engine knows,
	## and the in_sizes of the four client messages it answers (0x15 10, 0x16 10, 0x1A 18, 0x1B 14).
	var out := []
	var whole := func(x) -> bool: return num(x) and x == floor(x)
	if not (whole.call(a.get("agent")) and 1 <= a.agent and a.agent < b.get("first_agent", 0) and a.agent != b.get("player_agent")):
		out.append("agent: not a whole number under first_agent and not the player's")
	if not (whole.call(a.get("npc")) and a.npc >= 900):
		out.append("npc: not a whole number >= 900")
	if not (whole.call(a.get("hench_npc")) and a.hench_npc > int(a.get("npc", 0)) + 1 and int(a.get("first_item", 0)) + 10 * 8 <= 20100):
		out.append("hench_npc: not a whole number past the ally's npc and the look's (npc + 1; a henchman's is hench_npc + its seat; its items first_item + 10 x seat, under the chests' 20100)")
	if not (whole.call(a.get("token")) and a.token >= 0 and a.token <= 0xFFFFFFFF):
		out.append("token: not a whole number (a u32 team token)")
	if not (a.get("record") is String and a.record != "" and a.get("row") is String and a.row != ""):
		out.append("record, row: not text")
	if not l.is_empty() and not l.heroes.any(func(r): return r.id == a.get("row") and not r.has("tbd") and r.has("body") and r.has("bar") and l.appearances.any(func(x): return x.id == r.get("appearance"))):
		out.append("row: not a heroes row of the look with a body, an appearance and a bar (ally.gd reads all three; a tbd row has none)")
	if not (whole.call(a.get("level")) and a.level >= 1):
		out.append("level: not a level >= 1")
	var md = a.get("modes")
	if not (md is Array and md.size() == 3 and md.all(func(x): return x in ["guard", "aggressive", "avoid"]) and md.has("guard") and md.has("aggressive") and md.has("avoid")):
		out.append("modes: not guard, aggressive and avoid, once each")
	var sz = b.get("in_sizes", {})
	if not (sz.get("21") == 10 and sz.get("22") == 10 and sz.get("26") == 18 and sz.get("27") == 14):
		out.append("in_sizes: 0x15, 0x16, 0x1A, 0x1B are not 10, 10, 18, 14")
	return out


func _name_in_cache(cache: String, link) -> bool:
	var blk = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("text/%d.json" % int(link[0])))) if link else null
	return blk is Array and String(blk[int(link[1])]) != ""


func _init() -> void:
	var data := {}
	var shape_ok := {}
	for kind in SPECS:
		var text := FileAccess.get_file_as_string("res://opengw-core/%s.json" % kind)
		data[kind] = JSON.parse_string(text)
		shape_ok[kind] = check(data[kind], SPECS[kind]).is_empty()
		report("%s.json matches its shape" % kind, check(data[kind], SPECS[kind]))
		_check("%s: a bad fixture is refused" % kind, not check(BAD[kind], SPECS[kind]).is_empty())
	if shape_ok.weapons:
		report("weapons: names cover every type, wand and staff", special_names(data.weapons))
		report("weapons: types start axe, sword, hammer", special_order("weapons", data.weapons.types.keys()))
	if shape_ok.chat_commands:
		report("chat_commands: help, stuck, clear come first", special_order("chat_commands", data.chat_commands.keys()))
	if shape_ok.offhands:
		report("offhands: no focus attribute listed twice", special_dupes(data.offhands.focus_attributes))
	var foes = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/foes.json"))
	report("foes: skill_ids are positive whole numbers; natural_resistance and boss are true when present", special_foes(foes))
	_check("foes: a bad fixture is refused", special_foes(BAD_FOES).size() == 2)
	var npcl = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/npc_live.json")) if FileAccess.file_exists("res://opengw-core/npc_live.json") else []
	var monsters_all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/foes/creatures.json")).monsters
	var cf: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://modules/foes/constants.json")) as Array).filter(func(r): return r.id == "generated_foes")[0].value.creature_foe
	report("npc_live: npc ids, intervals, damage ranges, move_speed, foes and creatures that exist and are claimed once, one species per row", npc_live_problems(npcl, foes, monsters_all, cf))
	_check("npc_live (spec): two species in one row, and a row whose links have no wiki id, are refused", npc_live_problems([{"id": "a", "npc": 1, "level": 1, "foes": ["foe18225"], "creatures": [2972]}], foes, {}, {"2972": "foe49998"}).any(func(e): return "species" in e)
		and npc_live_problems([{"id": "b", "npc": 2, "level": 1, "foes": ["foex1"]}], foes, {}, cf).any(func(e): return "wiki" in e))
	_check("npc_live: a creature that is not there, and a foe or creature claimed twice, are refused", npc_live_problems([{"id": "a", "npc": 1, "level": 1, "foes": ["f"], "creatures": [999999999]}, {"id": "b", "npc": 2, "level": 1, "foes": ["f"], "creatures": [5]}, {"id": "c", "npc": 3, "level": 1, "creatures": [5]}], [{"id": "f"}], {"5": {}}).size() == 3)
	_check("npc_live: a bad fixture is refused", npc_live_problems([{"id": "a", "npc": 1.5, "level": 1.5, "attack_interval": 0.1, "damage": [5, 2], "move_speed": 0}, {"id": "b", "npc": 1437, "level": 1, "foes": ["nonesuch"]}, {"id": "c", "npc": 1437, "level": 1}], [{"id": "f", "move_speed": 700}]).size() == 8)
	var pfd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/preforged_foes.json")) if FileAccess.file_exists("res://opengw-core/preforged_foes.json") else {}  # CmonMeow/preforged e78d2b7, its own format
	var pfn := {}
	for pr in [pfd.foes] + pfd.other_maps.values():
		for r in pr:
			pfn[int(r.npc)] = r
	var dup: Array = npcl.filter(func(r): return r.has("attack_interval") and pfn.has(int(r.npc)) and pfn[int(r.npc)].get("weapon_interval_declared_s") != null)
	_check("preforged_foes: the declared interval is read from it, so no npc_live row it covers repeats one (%d do)" % dup.size(), dup.is_empty())
	var act = load("res://actor.gd")
	_check("preforged_foes: the most often measured key is taken (interval 2.0 of 21 over 1.9 of 4; health 120; none -> fallback)", act._modal({"(2.0, 1.0)": 21, "(1.9, 1.0)": 4}, 0.0) == 2.0 and act._modal({"120": 7, "80": 1}, 0.0) == 120.0 and act._modal(null, 5.0) == 5.0)
	var gfr: Array = JSON.parse_string(FileAccess.get_file_as_string("res://modules/foes/constants.json"))
	var gf: Dictionary = gfr.filter(func(r): return r.id == "demo_foes")[0].value
	var cfoe: Dictionary = gfr.filter(func(r): return r.id == "generated_foes")[0].value.creature_foe
	var crt: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/foes/creatures.json"))
	crt.maps.merge(gfr.filter(func(r): return r.id == "generated_foes")[0].value.extra_maps)  # the maps the creature table lacks (gen_foes.creatures merges them the same way)
	var mdl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/models.json"))
	report("foes constants: the demo_foes row (placed_off, level_cap, health_mult, group_size, no_healers, looks, boss) name maps and creatures that exist, looks have models", demo_foe_problems(gf, crt, cfoe, mdl))
	_check("foes constants: a bad fixture is refused", demo_foe_problems(BAD_DEMO, crt, {"450": "foe19374"}, mdl).size() == 10)
	var big := gf.duplicate(true)
	big.health_mult["146"] = 6
	_check("foes constants: a map health_mult above 5 is refused (B1-3)", demo_foe_problems(big, crt, cfoe, mdl).size() == 1)
	var bigb := gf.duplicate(true)
	bigb.boss["146"].health_mult = 6
	_check("foes constants: a boss health_mult above 5 is refused (B1-3)", demo_foe_problems(bigb, crt, cfoe, mdl).size() == 1)
	_check("foes constants: waves spots no more than the groups (no room for the boss group) is refused", demo_foe_problems({"waves": {"spots": {"146": 6}, "groups": {"146": 6}}}, crt, {"450": "foe19374"}, mdl).size() == 1)
	_check("foes constants: a look with no models.json model is refused", demo_foe_problems({"looks": {"146": ["foe19374", "foe22603"]}}, crt, {"450": "foe19374", "651": "foe22603"}, {"foe19374": {"model": 1}}).size() == 1)
	var pl: Array = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/placements.json")).placements.filter(func(p): return p.has("members"))
	var grp := {}
	for p in pl:
		grp[p.id] = p.members.map(func(x): return x[0])
	var scn: Array = JSON.parse_string(FileAccess.get_file_as_string("res://modules/devmenu/scenarios.json"))
	var dvb: Array = JSON.parse_string(FileAccess.get_file_as_string("res://modules/devmenu/dev_verbs.json")).map(func(v): return v.id)
	report("scenarios: every spawned foe is on its map's demo_foes looks list, every step a dev verb", scenario_problems(scn, grp, gf.get("looks", {}), dvb))
	_check("scenarios: a step with no such dev verb is refused", scenario_problems([{"id": "x", "map": 148, "steps": [{"verb": "foes", "args": ["kill", "all"]}]}], grp, gf.get("looks", {}), dvb).size() == 1)
	_check("scenarios: a foe off the looks list is refused", scenario_problems([{"id": "x", "map": 148, "steps": [{"verb": "spawn", "args": ["foe49996", 1, 1, 8, 0]}]}], grp, gf.get("looks", {})).size() == 1)
	_check("load prints: the spots line carries each spot's x y and kind (a walker reads it)", preload("res://game.gd").spots_text([[Vector2(1.4, 2.6), "chest"], [Vector2(-5, 7), "boss"]]) == "1 3 chest; -5 7 boss" and preload("res://game.gd").spots_text([]) == "")
	var dm := preload("res://modules/devmenu/devmenu.gd")
	var first_id: String = dm.pending(["--x", "--scenario=casters_three"])
	var again_id: String = dm.pending(["--scenario=casters_three"])  # a zone hop reloads the scene: the hook runs again
	_check("scenarios: one --scenario runs once per launch, not again after a hop (%s, then '%s')" % [first_id, again_id], first_id == "casters_three" and again_id == "")
	dm._scenario_ran = false
	var brows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://modules/bridge/constants.json"))
	var items := {}
	for f in ["res://opengw-core/items.json", "res://opengw-core/items_sourced.json", "res://modules/bridge/items.json"]:  # later rows patch earlier ones
		for r in JSON.parse_string(FileAccess.get_file_as_string(f)):
			items[r.id] = items.get(r.id, {}).merged(r, true)
	var bb: Dictionary = brows.filter(func(r): return r.id == "bridge")[0].value
	var bsw: Dictionary = brows.filter(func(r): return r.id == "starter_weapon")[0].value
	bsw = bsw.duplicate()
	bsw.erase("default")
	report("bridge constants: the bridge row, the starter_weapon override and the starter_sword row", bridge_problems(bb, items, bsw))
	var zone_ids: Array = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/maps.json")).map(func(z): return z.id)
	var hrows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://modules/heroes/constants.json"))
	stage_checks(brows)
	ledger_checks(brows)
	var ap: Array = hrows.filter(func(r): return r.id == "act_party")[0].value
	var sk: Dictionary = brows.filter(func(r): return r.id == "starter_kits")[0].value
	var look: Dictionary = hrows.filter(func(r): return r.id == "roster")[0].value
	var lk: Array = look.heroes
	report("bridge act_party and starter_kits: sizes whole to 8 with a source, kits for known heroes with a bar and an item weapon", party_kit_problems(ap, sk.kits, lk, items, zone_ids))
	_check("bridge act_party and starter_kits: a bad row is refused", party_kit_problems([{"id": "a", "party_size": 9, "source": "", "maps": []}, {"id": "b", "party_size": 2, "source": "x", "maps": ["map999"]}], {"hero_99": {"profession": 1, "bar": [], "weapon": "nonesuch"}}, lk, items, zone_ids).size() == 3)
	var bad := bb.duplicate()
	bad.merge({"relay_port": 0, "in_sizes": {"x": 1}, "death_mode": "no", "clear_channel": 8, "npc_name": [1], "start_level": 0, "start_gold": -1, "wipe_line": 1, "shot_rows": {"spear": 143}, "shot_min": 5, "shot_max": 9000, "loop_line": "no"}, true)
	_check("bridge constants: a bad fixture is refused", bridge_problems(bad, items, {"1": "nonesuch"}).size() == 13)
	var sh_refused := func(f: Callable, want: String) -> bool:
		var b2: Dictionary = bb.duplicate(true)
		f.call(b2.shrine.rows)
		return bridge_problems(b2, items, bsw).any(func(x): return want in x)
	_check("bridge constants: a shrine row of an unknown kind is refused, a chance row with shares above 1, a blood row with no dp, a second boss row (G5, G6)",
		sh_refused.call(func(r): r[1]["kind"] = "luck", "kind is boss, chance or blood") and sh_refused.call(func(r): r[1]["tome"] = 0.9, "shrine row chance")
		and sh_refused.call(func(r): r[2].erase("dp"), "shrine row blood") and sh_refused.call(func(r): r[1]["kind"] = "boss", "shrine row boss")
		and sh_refused.call(func(r): r.append(r[0].duplicate()), "not one boss row") and not sh_refused.call(func(_r): pass, "shrine"))
	var was := {"bridge_ready_settle_s": 0.0, "bridge_poll_s": 0.1, "bridge_move_hold_s": 6.0, "bridge_despawn_after_s": 8.0, "bridge_shot_slack_s": 0.2, "bridge_prime_flight_s": 0.1, "bridge_hub_grace_s": 1.5, "bridge_note_every_s": 0.25, "ally_model_wait_s": 0.0, "ally_row_wait_s": 0.0, "foes_patrol_wait": 5.0}  # the values they had as keys of a value dict (c6b466b5; bridge_poll_s tuned to 0.1 in g8)
	var trows := {}  # id -> row, the bridge's and the foes' constants.json
	for r in brows + JSON.parse_string(FileAccess.get_file_as_string("res://modules/foes/constants.json")):
		trows[r.id] = r
	_check("timer rows: 11 rows, each the value it had as a key, in its bounds, with a status and a source note", was.keys().all(func(id): return trows.has(id) and is_equal_approx(float(trows[id].value), was[id]) and float(trows[id].lo) <= was[id] and was[id] <= float(trows[id].hi) and String(trows[id].get("note", "")) != "" and trows[id].get("status") in ["guess", "ours", "inferred", "exact"]))
	var ally: Dictionary = brows.filter(func(r): return r.id == "ally")[0].value
	report("bridge constants: the ally row (ids clear of the foes', her heroes row, modes, the four in_sizes)", ally_problems(ally, bb, look))
	report("heroes constants: the roster row (the heroes table, its appearances, the bars)", look_problems(look))
	report("heroes constants: the client hero list (ids once, a class each) and each row's client_hero (in the list, of the row's class, once)", client_hero_problems(look))
	report("heroes constants: every heroes row id is in the names list (hero-names.txt at OPENGW_HERO_NAMES, outside git; read when it is there)", hero_name_problems(look, OS.get_environment("OPENGW_HERO_NAMES")))
	var tmp := "user://hero_names_check.txt"  # a names list of its own, so the red case runs with or without the real one
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("hero_02 X\n")
	f.close()
	_check("heroes constants: a row id the names list lacks is refused, one it has passes", hero_name_problems({"heroes": [{"id": "hero_zz"}]}, ProjectSettings.globalize_path(tmp)).size() == 1 and hero_name_problems({"heroes": [{"id": "hero_02"}]}, ProjectSettings.globalize_path(tmp)).is_empty())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	var wrong := look.duplicate(true)
	wrong.heroes[1].client_hero = 38  # the Mesmer hero pinned to the Warrior hero's client hero (a Warrior), and the Warrior hero's row pinned to the same id
	_check("heroes constants: a client_hero of another class, or on two rows, is refused", client_hero_problems(wrong).size() == 2)
	_check("heroes constants: default_unlocked on every heroes row, six true (author 23:43Z)", look.heroes.all(func(r): return r.get("default_unlocked") is bool) and look.heroes.filter(func(r): return r.default_unlocked).size() == 6)
	var dressed: Array = look.heroes.filter(func(r): return r.get("default_unlocked", false)).map(func(r): return look.appearances.filter(func(a): return a.id == r.get("appearance"))[0])  # g15 cs: the character screen draws a character from its row's items, so each of the six selectable heroes is whole
	_check("heroes constants: the six default heroes' appearances each carry a weapon and all five armour pieces (slots 0, 2-6, once each), every armour file a 0x8000xxxx id with a low word and its slot's item type, and a sex matching the row id's _f or _m (%s)" % str(dressed.map(func(a): return a.id)), dressed.size() == 6 and dressed.all(_dressed))
	var good := {"id": "hero_02", "profession": 1, "appearance": "a", "bar": [1], "body": {"file": 1, "flags": 4, "level": 5, "files": [2]}}
	var app := {"id": "a", "sex": 1, "height": 1, "skin_color": 1, "hair_color": 1, "face_style": 1, "hair_style": 1, "items": [[0, 0, 0, 1, 1, 0, 15]]}
	_check("bridge constants: a body with flag 4 and its files passes", look_problems({"heroes": [good], "appearances": [app]}).is_empty())
	var nof4: Dictionary = good.duplicate(true)
	nof4.body.flags = 0
	_check("bridge constants: a body's files without flag 4 are refused", look_problems({"heroes": [nof4], "appearances": [app]}) == ["heroes: a body's files need flag 4 (F20: without it the 0x57 goes unread)"])
	var bare := {"id": "hero_45", "profession": 1, "body": {"file": 1, "flags": 0, "level": 1, "files": [], "scale": 1006632960}}  # a roster row: a body, no look or bar
	_check("bridge constants: a roster row of a body alone passes; with neither a look nor a body it is refused", look_problems({"heroes": [good, bare], "appearances": [app]}).is_empty()
		and look_problems({"heroes": [{"id": "hero_46", "profession": 1}], "appearances": [app]}) == ["heroes: an appearance the appearances table lacks, or neither one nor a body"])
	_check("bridge constants: a bad look fixture is refused", look_problems({"heroes": [{"id": "hero_00", "profession": 11, "appearance": "x", "bar": [0], "weapon": ""}, {"id": "hero_00", "profession": 11, "appearance": "y", "bar": []}], "appearances": [{"id": "y", "sex": -1, "height": 1, "skin_color": 1, "hair_color": 1, "face_style": 1, "hair_style": 1, "items": [[1]]}, {"id": "y"}]}).size() == 9)
	app.items = [[0, 0, 0, 1, 1, 0, 15], [2, 19, 11, 1, 0x80000000, 0, 7]]
	_check("bridge constants: an armour piece with a dye and file 0 is refused", look_problems({"heroes": [good], "appearances": [app]}) == ["appearances: an armour piece (slots 2-6) with a dye has file 0 (the 0x74 would send a dye on no item: CH)"])
	app.items = []
	_check("bridge constants: an appearance with no weapon (slot 0) is refused", look_problems({"heroes": [good], "appearances": [app]}) == ["appearances: no weapon (slot 0)"])
	var crow: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/chests/constants.json"))[0].value
	var bosses: Array = gf.boss.keys().map(func(m): return "map" + m)  # the task rows (chests/quests.json): a kill objective is "boss" (BS-1: the run draws it) on a demo_foes boss map, once
	var tasks: Array = JSON.parse_string(FileAccess.get_file_as_string("res://modules/chests/quests.json"))
	var kills: Array = tasks.map(func(q): return q.objectives[0]).filter(func(o): return o.type == "kill").map(func(o): return String(o.get("kill_map", "")) if str(o.target) == "boss" else "")
	report("chests quests: every kill task is the boss of a demo_foes boss map, once, and every reward item is an item", [] if kills.all(func(k): return k in bosses and kills.count(k) == 1) and tasks.all(func(q): return q.rewards.get("items", []).all(func(i): return items.has(i))) else ["a kill task names no boss, twice, or rewards an item that does not exist"])
	report("chests constants: counts, spacings, the bag stop, loot that are weapons", chests_problems(crow, items))
	report("chests constants: every weapon the drop roll can pick has a weapons wire row (milestone)", drop_rows_problems(crow, items))
	var nobow: Dictionary = crow.duplicate(true)
	nobow.weapons.erase("starter_bow")
	nobow.weapons.erase("starter_scythe")
	_check("chests constants: a rolled weapon with no wire row is refused", drop_rows_problems(nobow, items).size() == 2)
	_check("chests constants: a bad fixture is refused", chests_problems({"count": -1, "spacing": 1.5, "clear_foe": 1, "clear_start": 1, "drop_offset": 1, "reach": 1, "bag_slots": 20, "bag_stop": 21, "first_agent": 1000, "first_item": 20100, "kind_rows": {"sword": "nonesuch"}, "gadget": {"index": 5, "file": 0}}, items).size() == 5)
	var wbad: Dictionary = crow.duplicate(true)  # an invalid item type 99, a missing file, a gadget with one state
	wbad.weapons.starter_hammer.type = 99
	wbad.weapons.starter_sword.erase("file")
	wbad.gadget.states = [0]
	_check("chests constants: a weapons row of a bad type or with no file, a gadget with no open state is refused", chests_problems(wbad, items).size() == 3)
	var bad_ally := ally.duplicate()
	bad_ally.merge({"agent": 100, "npc": 5, "token": -1, "record": "", "level": 0, "modes": ["guard", "guard", "fight"]}, true)
	_check("bridge constants: a bad ally fixture is refused", ally_problems(bad_ally, bb).size() == 6)
	var tlook: Dictionary = look.duplicate(true)  # g5: no roster row is tbd now (hero_46..49 have bodies): one made here
	tlook.heroes.append({"id": "hero_tbd", "tbd": true})
	_check("bridge constants: an ally row naming a tbd heroes row is refused", ally_problems(ally.merged({"row": "hero_tbd"}, true), bb, tlook).size() == 1)
	_check("bridge constants: an ally row with a missing in_size is refused", ally_problems(ally, {"first_agent": 100, "player_agent": 1, "in_sizes": {"21": 10, "22": 10, "26": 18}}).size() == 1)
	var Dev := load("res://modules/devmenu/dev.gd")
	for m in DirAccess.get_directories_at("res://modules"):  # a module's dev verbs (modules/devmenu/dev.gd problems)
		if FileAccess.file_exists("res://modules/%s/dev_verbs.json" % m):
			report("%s/dev_verbs.json: ids, fields, arguments, fn a dev menu method" % m, Dev.problems(JSON.parse_string(FileAccess.get_file_as_string("res://modules/%s/dev_verbs.json" % m))))
	var fx = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/skill_fx.json"))
	var cache := "".join(Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--cache="))).trim_prefix("--cache=")
	var ids = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("skills.json"))) if cache != "" else {}
	report("skill_fx.json: delivery and src in their enums, every key a skill id in the cache", fx_problems(fx, ids if ids is Dictionary else {}))
	var tomes: Dictionary = brows.filter(func(r): return r.id == "tomes")[0].value
	report("bridge tomes: the pool per profession, each id once, of that profession in the cache, weights above 0", tome_problems(tomes, ids if ids is Dictionary else {}))
	_check("bridge tomes: a bad pool is refused", tome_problems({"offer": 3, "weight_default": 1, "weights": {"5": 0}, "pool": {"1": [5, 5, 2], "2": [7]}}, {}).size() == 5)
	var crows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/constants.json"))
	var zones: Array = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/maps.json"))
	var af := func(n: String): return JSON.parse_string(FileAccess.get_file_as_string("res://modules/alforged/%s.json" % n))
	var knob_rows := {}
	for r in crows:
		knob_rows[r.id] = r
	var aw: Dictionary = af.call("waves")
	var am: Dictionary = af.call("modifiers")
	var ac: Dictionary = af.call("counters")
	var av: Dictionary = af.call("vault")
	var ao: Dictionary = af.call("offers")
	report("alforged waves.json: ids, foes that are creatures, counts, costs, pick_cap, boss_divisor", waves_problems(aw, crt.monsters))
	_check("alforged waves: a bad fixture is refused", waves_problems({"pick_cap": 0, "boss_divisor": 1, "rows": [{"id": "a", "foe": "nonesuch", "count": 1, "cost": 1}, {"id": "b", "foe": "1", "count": 0, "cost": 1}]}, crt.monsters).size() == 3)
	var h146: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/alforged/hunt_146.json"))
	report("alforged hunt_146.json: settings rows, roles' creatures on map 146, encounter rows (B2-4)", preload("res://modules/bridge/stages.gd").hunt_problems("map146", "hunt_146", h146, crt.maps["146"].map(func(c): return int(c[0]))))
	for hbad in [["gap_end_s", 99.0], ["gap_start_s", 0.0], ["wave_size", 0], ["breather_every", 0], ["late_from", 2.0]]:
		var hb := h146.duplicate(true)
		hb.settings[1][hbad[0]] = hbad[1]
		_check("hunt: a settings row with %s %s is refused" % [hbad[0], str(hbad[1])], not preload("res://modules/bridge/stages.gd").hunt_problems("map146", "hunt_146", hb, crt.maps["146"].map(func(c): return int(c[0]))).is_empty())
	var hb2 := h146.duplicate(true)
	hb2.roles.melee = [{"foe": 999999}]
	_check("hunt: a role naming a creature the map lacks is refused", not preload("res://modules/bridge/stages.gd").hunt_problems("map146", "hunt_146", hb2, crt.maps["146"].map(func(c): return int(c[0]))).is_empty())
	var hb3 := h146.duplicate(true)
	hb3.roles.ranged = []
	_check("hunt: a role with no creature is refused", not preload("res://modules/bridge/stages.gd").hunt_problems("map146", "hunt_146", hb3, crt.maps["146"].map(func(c): return int(c[0]))).is_empty())
	var w162: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/alforged/waves_162.json"))
	report("alforged waves_162.json: map 162's own creatures, counts, costs", waves_map_problems(w162, crt.maps["162"], crt.monsters, gf, "162"))
	var w161: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/alforged/waves_161.json"))
	report("alforged waves_161.json: map 161's own creatures, counts, costs", waves_map_problems(w161, crt.maps["161"], crt.monsters, gf, "161"))
	for wm in ["160", "147", "145"]:  # Q17; GG: 145
		var wt: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/alforged/waves_%s.json" % wm))
		report("alforged waves_%s.json: map %s's own creatures, counts, costs" % [wm, wm], waves_map_problems(wt, crt.maps[wm], crt.monsters, gf, wm))
		_check("alforged waves_%s: no row is one of the map's own boss creatures, each cost is count x (the map's level + 1)" % wm, wt.rows.all(func(r): return not int(crt.monsters[str(int(r.foe))].boss) and int(r.cost) == int(r.count) * (int(crt.maps[wm].filter(func(e): return int(e[0]) == int(r.foe))[0][1]) + 1)))
	_check("alforged waves_146: a bad fixture is refused", waves_map_problems({"pick_cap": 4, "boss_divisor": 2, "rows": [{"id": "a", "foe": "1", "count": 1, "cost": 1}, {"id": "b", "foe": "450", "count": 0, "cost": 1}]}, crt.maps["146"], crt.monsters, gf, "146").size() == 2)
	_check("alforged waves_146: a healer row and the boss creature are refused", waves_map_problems({"pick_cap": 4, "boss_divisor": 2, "rows": [{"id": "a", "foe": "651", "count": 1, "cost": 1}, {"id": "b", "foe": "848", "count": 1, "cost": 1}, {"id": "c", "foe": "450", "count": 1, "cost": 1}]}, crt.maps["146"], crt.monsters, gf.merged({"boss": {"146": {"creatures": [848]}}}, true), "146").size() == 2)  # a pool creature of the map's own list
	report("alforged modifiers.json: knob rows that exist, values inside lo..hi, reward_multiplier above 0", modifiers_problems(am, knob_rows))
	_check("alforged modifiers: a bad fixture is refused", modifiers_problems({"rows": [{"id": "a", "reward_multiplier": 0, "knobs": {"run_speed": 1}}, {"id": "b", "reward_multiplier": 1, "knobs": {"nonesuch": 1}}, {"id": "c", "reward_multiplier": 1, "knobs": {"run_speed": 1}}]}, knob_rows).size() == 3)
	report("alforged counters.json: unique counters, requirements on counters, a reward id each", counters_problems(ac))
	_check("alforged counters: a bad fixture is refused", counters_problems({"counters": ["a"], "rows": [{"id": "u", "requirements": [{"kind": "x", "key": "a", "amount": 1}], "requires_all": true, "reward": "r"}, {"id": "v", "requirements": [{"kind": "STAT_AT_LEAST", "key": "b", "amount": 1}], "requires_all": "yes", "reward": "s"}]}).size() == 2)
	report("alforged vault.json: stat, modifier, max_level, value_per_level, one cost per level", vault_problems(av))
	_check("alforged vault: a bad fixture is refused", vault_problems({"rows": [{"id": "a", "stat": "s", "modifier": "x", "max_level": 1, "value_per_level": 1, "costs": [1]}, {"id": "b", "stat": "s", "modifier": "additive", "max_level": 2, "value_per_level": 1, "costs": [1]}]}).size() == 2)
	report("alforged offers.json: weights, max_quantity, pool and growth ids are rows, growth unlocks are rewards", offers_problems(ao, ac.rows.map(func(r): return r.reward)))
	_check("alforged offers: a bad fixture is refused", offers_problems({"draw": 3, "rerolls": 0, "pool": ["a"], "growth": [{"unlock": "none", "add": ["a"]}], "rows": [{"id": "a", "max_quantity": 0, "weights": {"common": 0, "rare": 0}}]}, ["r"]).size() == 2)
	var places: Array = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/placements.json")).placements
	report("maps: exits cover every portal's destination and run both ways", exit_problems(zones, places.filter(func(r): return r.kind == "portal")))
	var tbd: Array = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/portal_connections.json")).connections
	report("portals: each has a point (its own or GWToolbox's) and no arrival within 350 of the portal back", portal_problems(places.filter(func(r): return r.kind == "portal"), tbd, zones))
	_check("portals: a bad fixture is refused", portal_problems([{"id": "portal_a_b", "map": "a", "to": "b", "ref_xy": [0, 0], "arrive_xy": [0, 0]}, {"id": "portal_b_a", "map": "b", "to": "a", "ref_xy": [100, 0], "arrive_xy": [9, 9]}, {"id": "portal_a_c", "map": "a", "to": "c", "arrive_xy": [0, 0]}], [], [{"id": "a", "ref_map_id": 1, "ref_file_id": 1}, {"id": "b", "ref_map_id": 2, "ref_file_id": 2}]).size() == 3)
	_check("maps exits: a bad fixture is refused", exit_problems([{"id": "a", "exits": ["b"]}, {"id": "b"}], [{"id": "p", "map": "a", "to": "c"}]).size() == 2)
	_check("maps type: a bad fixture is refused", type_problems([{"id": "a", "type": "outpost", "ref_map_id": 1}], {"1": {"type": 2}}, {"2": "explorable"}).size() == 1)
	var knob_ids := {}
	for r in crows:
		knob_ids[r.id] = true
	report("skill_history.json, eras.json: ISO dates in an era, known skill ids, fields and statuses in their sets, [lo, hi] pairs, knobs exist unless missing",
		era_problems(JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/skill_history.json")),
			JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/eras.json")), ids if ids is Dictionary else {}, knob_ids))
	_check("skill_history: a bad fixture is refused", era_problems(BAD_HISTORY, {"eras": [{"id": "x", "from": "2005-01-01", "to": "2005-12-31"}]}, {"1": {}}, {}).size() == 5)
	_check("eras: a bad fixture is refused", era_problems({}, BAD_ERAS, {}, {}).size() == 5)
	if cache != "":  # maps.json and skills.json keep no names: each is a text_ids.json link into the cache's text
		var links: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/text_ids.json"))
		var unnamed := []
		for m in zones:
			if not _name_in_cache(cache, links.maps.get(m.id)):
				unnamed.append(m.id)
		report("maps: every zone's name resolves from the cache text (names print nowhere)", unnamed)
		var exe = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("maps.json")))
		report("maps: every zone's type is the client exe's (constants map_types; a cache older than maps part 2 fails: convert it)",
			type_problems(zones, exe if exe is Dictionary else {}, crows.filter(func(r): return r.id == "map_types")[0].value))
		report("skills: every linked skill's name resolves from the cache text (names print nowhere)",
			links.skills.keys().filter(func(k): return not _name_in_cache(cache, links.skills[k])))
	_check("skill_fx: a bad fixture is refused", fx_problems({"1": {"delivery": "fly", "src": "slot"}, "x": {"delivery": "none", "src": "target"}}, {}).size() == 2)
	_check("dev_verbs: a bad fixture is refused", Dev.problems(BAD_VERBS).size() == BAD_VERBS.size())
	if shape_ok.minions:
		_check("minions: the degeneration cap is at least its starting pips", data.minions.degen_cap >= data.minions.degen_pips)
	print("tables test: %d failed" % _fails)
	quit(1 if _fails else 0)
