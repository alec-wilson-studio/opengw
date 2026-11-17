extends RefCounted
## A stage is one row of the "stages" row (id: its maps.json zone; foes: its key in the foes module's demo_foes rows; boss: its key in
## demo_foes.boss; waves: its modules/alforged table; act: the act_party row listing it) and sits in one row of "tiers". The rows point
## at the shared tables, they copy none of them. problems() is the table gate (tables_test): a bad row is refused, never defaulted. choices() is the one
## rule for "the next stage": the Reaper offers them and the player picks (Q18); next() is the first of them. modifier (optional): the stage's text on its choice.
## outpost (optional, spec): the maps.json outpost zone that comes before the stage on the run path: entry() is where a pick of the stage lands, outpost_stage() the stage an outpost leads to.
## boss_zone (optional, decision 14): true = the act's boss zone, the last tier's: its Reaper offers Rest and Again (the bridge's hub.reaper.end row), not Onward. At most one.
## shrine (optional, G9): true = its boss group is not placed at load; the boss event starts at the shrine by the boss spot (demo_foes.event).

const FIELDS := ["id", "foes", "boss", "act"]  # and waves (a modules/alforged table) or hunt (a hunt table, B2-1)
const DEMO_BY_MAP := ["level_cap", "health_mult", "group_size", "looks", "boss", "spacing", "patrol"]
const WAVES_BY_MAP := ["budget", "spots", "groups"]


static func tables() -> Dictionary:
	## The shared tables problems() checks against, read from the module files: the game (a run's first load) and tables_test read them this one way.
	var t := {zones = [], outposts = [], demo = {}, creatures = {}, waves = {}, hunt = {}, acts = []}
	var maps: Array = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/maps.json"))
	t.zones = maps.map(func(z): return z.id)
	t.outposts = maps.filter(func(z): return z.get("type") == "outpost").map(func(z): return z.id)
	var fo := {}
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://modules/foes/constants.json")):
		fo[r.id] = r.value
	t.demo = fo.demo_foes
	var cre: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/foes/creatures.json")).maps.duplicate()
	cre.merge(fo.generated_foes.extra_maps, true)  # DM-1: lists the scrape lacks
	for k in cre:
		t.creatures[k] = cre[k].map(func(c): return int(c[0]))
	for f in DirAccess.get_files_at("res://modules/alforged"):
		if f.begins_with("hunt_"):
			t.hunt[f.get_basename()] = JSON.parse_string(FileAccess.get_file_as_string("res://modules/alforged/" + f))
		if f.begins_with("waves_"):
			t.waves[f.get_basename()] = JSON.parse_string(FileAccess.get_file_as_string("res://modules/alforged/" + f)).rows.map(func(r): return int(r.foe))
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://modules/heroes/constants.json")):
		if r.id == "act_party":
			t.acts = r.value
	return t


static func hunt_problems(id: String, name: String, h, creatures: Array) -> Array:
	## B2-1: a hunt table's refusals (the settings rows, the roles' creatures, the encounter rows).
	if not (h is Dictionary):
		return ["stage %s: hunt table %s is missing" % [id, name]]
	var out := []
	if not (h.get("ramp_s", 0) > 0 and h.get("setting_names") is Array and h.setting_names.size() == 3 and h.get("settings") is Array and h.get("roles") is Dictionary and h.get("encounters") is Array):
		return ["stage %s: hunt %s needs ramp_s above 0, setting_names (3), settings, roles, encounters" % [id, name]]
	for r in h.settings:
		var bad: bool = not (String(r.get("setting", "")) in h.setting_names and int(r.get("party", 0)) in [2, 4] and int(r.get("wave_size", 0)) >= 1 and int(r.get("wave_size_late", 0)) >= int(r.get("wave_size", 0)) \
			and float(r.get("gap_start_s", 0)) > float(r.get("gap_end_s", 0)) and float(r.get("gap_end_s", 0)) > 0 and int(r.get("breather_every", 0)) >= 1 and float(r.get("breather_s", -1)) >= 0 \
			and float(r.get("late_from", -1)) >= 0 and float(r.get("late_from", 2)) <= 1)
		if bad:
			out.append("stage %s: hunt %s settings row %s party %s: gap_start_s above gap_end_s above 0, sizes from 1 (late not smaller), breather_every from 1, late_from 0 to 1" % [id, name, str(r.get("setting")), str(r.get("party"))])
	for role in h.roles:
		if h.roles[role].is_empty():
			out.append("stage %s: hunt %s role %s has no creature" % [id, name, role])
		for c in h.roles[role]:
			if not int(c.get("foe", 0)) in creatures:
				out.append("stage %s: hunt %s role %s names foe %s, which the map's creature list lacks" % [id, name, role, str(c.get("foe"))])
	for e in h.encounters:
		for m in e.get("members", []):
			if not h.roles.has(m) and bool(e.get("on", true)):
				out.append("stage %s: hunt %s encounter %s uses role %s the table does not name" % [id, name, str(e.get("id")), m])
	return out


static func problems(stages: Array, tiers: Array, t: Dictionary) -> Array:
	## t: zones (maps.json ids), demo (the demo_foes value), creatures (map key -> creature ids), waves ({table name: its rows' foe ids}),
	## acts (the act_party rows). Returns every refusal as a line; [] means every row is good.
	var out := []
	var seen := []
	var posts := []
	for r in stages:
		var id := String(r.get("id", "?"))
		var bad := FIELDS.filter(func(f): return not (r.get(f) is String and r[f] != ""))
		if not bad.is_empty():
			out.append("stage %s: missing field %s" % [id, ", ".join(bad)])
			continue
		if id in seen:
			out.append("stage %s: listed twice" % id)
		seen.append(id)
		if (r.get("waves") is String) == (r.get("hunt") is String):
			out.append("stage %s: exactly one of waves (a placed-groups table) and hunt (a hunt table)" % id)
			continue
		var hunt: bool = r.get("hunt") is String
		if r.has("modifier") and not r.modifier is String:
			out.append("stage %s: modifier is text (shown on the Reaper's choice when set)" % id)
		if r.has("shrine") and not r.shrine is bool:
			out.append("stage %s: shrine is true or false (G9: its boss group waits for the event at the shrine)" % id)
		var ev = t.demo.get("event")
		if r.get("shrine") is bool and r.shrine and not (ev is Dictionary and ev.get("waves", -1) >= 0 and ev.get("gap_s", 0) > 0 and ev.get("shrine_off", 0) > 0):
			out.append("stage %s: a shrine needs demo_foes.event {waves from 0, gap_s and shrine_off above 0}" % id)
		var pc = r.get("pace")  # CJ: optional, a stage's headless pace target {reach, max_s, gap_s, merge_s, packs, moving} (GenFoes.pace; demo_test waves asserts it)
		if pc != null and not (pc is Dictionary and pc.get("reach", 0) > 0 and pc.get("max_s", 0) > 0 and pc.get("gap_s", 0) > 0 and pc.get("merge_s", -1) >= 0 and pc.get("packs", 0) > 0 and pc.get("moving") is bool):
			out.append("stage %s: pace is {reach, max_s, gap_s, merge_s, packs, moving}, the numbers above 0 (merge_s from 0), moving true or false (a ceiling: no faster than that is a failure)" % id)
		var pr = t.demo.get("patrol", {}).get(r.foes) if not hunt else null  # a hunt stage has no Patrol  # CR: the stage's groups walk (Patrol, GenFoes.spawn); the row is read by that one class
		if pr != null and not (pr is Dictionary and pr.get("share", -1.0) is float and pr.share >= 0.0 and pr.share <= 1.0 and pr.get("min", 0) > 0 and pr.get("max", 0) > pr.get("min", 0) and pr.get("wait_s", -1) >= 0 \
				and pr.get("exempt") is Array and pr.exempt.all(func(x): return x in ["boss"]) and pr.get("road_packs") in ["along", "off"]):
			out.append("stage %s: demo_foes.patrol is {share 0 to 1, min, max above min, wait_s from 0, exempt (boss), road_packs along|off}" % id)
		var rd = t.demo.get("roads", {}).get(r.foes) if not hunt else null  # CN: optional, the demo route's packs (GenFoes.road_packs)
		if rd != null and not (rd is Dictionary and str(rd.get("exit", "")) != "" and rd.get("every_s", 0) > 0 and rd.get("within", 0) > 0 and rd.get("reach", 0) > 0 and rd.get("off", 0) > 0):
			out.append("stage %s: demo_foes.roads is {exit, every_s, within, reach, off}, the numbers above 0" % id)
		if not id in t.zones:
			out.append("stage %s: no such zone in maps.json" % id)
		if r.has("outpost"):
			if not r.outpost is String:
				out.append("stage %s: outpost is a zone id (the outpost map before the stage)" % id)
			elif not r.outpost in t.get("outposts", []):
				out.append("stage %s: outpost %s is no outpost zone in maps.json" % [id, r.outpost])
			elif r.outpost in posts:
				out.append("stage %s: outpost %s is on two stages" % [id, r.outpost])
			else:
				posts.append(r.outpost)
		for k in DEMO_BY_MAP:
			if hunt and k == "patrol":
				continue
			if not (t.demo.get(k) is Dictionary and t.demo[k].has(r.foes)):
				out.append("stage %s: demo_foes.%s has no row %s" % [id, k, r.foes])
		for k in WAVES_BY_MAP:
			if hunt:
				break
			if not (t.demo.get("waves", {}).get(k) is Dictionary and t.demo.waves[k].has(r.foes)):
				out.append("stage %s: demo_foes.waves.%s has no row %s" % [id, k, r.foes])
		var boss = t.demo.get("boss", {}).get(r.boss)
		if not (boss is Dictionary and boss.get("creatures") is Array and not boss.creatures.is_empty() and int(boss.get("spots", 0)) >= 1):
			out.append("stage %s: boss %s has no creatures or no spot" % [id, r.boss])
		elif boss.has("at") and not (boss.at is Array and boss.at.size() == 2 and boss.at.all(func(v): return v is int or v is float)):  # GG: the optional pin (GenFoes.spawn)
			out.append("stage %s: boss %s at is [x, y] in reference units (the boss group stands on the free spot nearest it)" % [id, r.boss])
		if hunt:
			out.append_array(hunt_problems(id, r.hunt, t.hunt.get(r.hunt), t.creatures.get(r.foes, [])))
		elif not t.waves.has(r.waves) or t.waves[r.waves].is_empty():
			out.append("stage %s: waves table %s is missing or empty" % [id, r.waves])
		else:
			for foe in t.waves[r.waves]:
				if not int(foe) in t.creatures.get(r.foes, []):
					out.append("stage %s: a wave names foe %s, which the map's creature list lacks" % [id, str(foe)])
		if not t.acts.any(func(a): return id in a.maps):
			out.append("stage %s: no act_party row lists it" % id)
	var tier_nums := []
	var placed := []
	for tr in tiers:
		var n = tr.get("tier")
		if not (n is int or n is float) or int(n) < 1 or int(n) in tier_nums:
			out.append("tiers: tier %s is a whole number from 1, once" % str(n))
		tier_nums.append(int(n) if n is int or n is float else 0)
		if not (tr.get("maps") is Array) or tr.maps.is_empty():
			out.append("tiers: tier %s lists no map" % str(n))
			continue
		for m in tr.maps:
			if not String(m) in t.zones:
				out.append("tiers: tier %s names %s, which is no zone" % [str(n), str(m)])
			if String(m) in placed:
				out.append("tiers: %s is in two tiers" % str(m))
			placed.append(String(m))
	for id in seen:
		if not id in placed:
			out.append("stage %s: in no tier" % id)
	for r in stages:
		if r.has("boss_zone") and not r.boss_zone is bool:
			out.append("stage %s: boss_zone is true or false (decision 14: the act's boss zone)" % String(r.get("id", "?")))
	var ends: Array = stages.filter(func(r): return r.get("boss_zone") is bool and r.boss_zone).map(func(r): return String(r.get("id", "?")))
	if ends.size() > 1:
		out.append("stages: %d boss zones (%s), at most one" % [ends.size(), ", ".join(ends)])
	var last: Array = []  # the highest tier's maps
	var top := 0
	for tr in tiers:
		if (tr.get("tier") is int or tr.get("tier") is float) and tr.get("maps") is Array and int(tr.tier) > top:
			top = int(tr.tier)
			last = tr.maps
	for id in ends:
		if not id in last:
			out.append("stage %s: the boss zone is not in the last tier" % id)
	return out


static func boss_zone(zone: String, stages: Array) -> bool:
	## Decision 14: zone is the act's boss zone (its stage row says so).
	return stages.any(func(r): return String(r.get("id", "")) == zone and r.get("boss_zone") is bool and r.boss_zone)


static func act(zone: String, stages: Array) -> String:
	for r in stages:
		if String(r.get("id", "")) == zone:
			return String(r.get("act", ""))
	return ""


static func tier_of(zone: String, tiers: Array) -> int:
	for tr in tiers:
		if zone in tr.maps:
			return int(tr.tier)
	return 0


static func unbuilt(stages: Array, tiers: Array) -> Array:
	## The maps a tier lists that have no stage row yet: the tier rule skips them (the game says so once, at a run's start).
	var built := stages.map(func(r): return String(r.id))
	return tiers.reduce(func(a, tr): return a + tr.maps.filter(func(m): return not m in built), [])


static func choices(zone: String, run_seed: int, stages: Array, tiers: Array) -> Array:
	## Q18: the maps the Reaper offers after zone: the next tier's stages that have a stage row, every one, in the run's order (the tier's row order
	## turned by seed mod how many, so a seed gives the same choices). [] is the last stage. A tier map with no stage row is skipped (unbuilt()).
	var t := tier_of(zone, tiers)
	if t == 0:
		return []
	var built := stages.map(func(r): return String(r.id))
	for tr in tiers:
		if int(tr.tier) != t + 1:
			continue
		var cands: Array = tr.maps.filter(func(m): return m in built).map(func(m): return String(m))
		var at: int = posmod(run_seed, cands.size()) if not cands.is_empty() else 0
		return cands.slice(at) + cands.slice(0, at)
	return []


static func entry(zone: String, stages: Array) -> String:
	## Where a pick of the stage `zone` lands: its outpost when its row has one, else the stage itself.
	for r in stages:
		if String(r.id) == zone and r.get("outpost") is String:
			return String(r.outpost)
	return zone


static func outpost_stage(zone: String, stages: Array) -> String:
	## The stage an outpost leads to ("" when no stage row names zone as its outpost).
	for r in stages:
		if r.get("outpost") == zone:
			return String(r.id)
	return ""


static func modifier(zone: String, stages: Array) -> String:
	## A stage row's modifier text ("" when the row has none).
	for r in stages:
		if String(r.id) == zone:
			return String(r.get("modifier", ""))
	return ""


static func first(run_seed: int, stages: Array, tiers: Array) -> String:
	## The first stage of tier 1 (for Loop 2+ when the act's boss zone loops back to the start of the run). "" when tier 1 has no built stage.
	var built := stages.map(func(r): return String(r.id))
	for tr in tiers:
		if int(tr.tier) != 1:
			continue
		var cands: Array = tr.maps.filter(func(m): return m in built).map(func(m): return String(m))
		if cands.is_empty():
			return ""
		return String(cands[posmod(run_seed, cands.size())])
	return ""


static func next(zone: String, run_seed: int, stages: Array, tiers: Array) -> String:
	## The first of choices(): the seed's own map after zone. "" is the last stage (the Reaper's Onward is then the next loop here).
	var c := choices(zone, run_seed, stages, tiers)
	return "" if c.is_empty() else String(c[0])


static func warp_problems(rows: Array, stages: Array, levels: Array) -> Array:
	## GG warps (warp-spec.md): the warp_spots rows' gate, a line each refusal ([]: every row good). A row is one spot: map (a stage's zone), xy (game units),
	## level (1 to the last of progression.json levels), attr_points (what that level gives: points follow level, so the row says it and never overrides it),
	## gear (0 starter to 4 gold), keys, tomes, gold (0 or more; the chests module grants them).
	var out := []
	var zones := stages.map(func(s): return String(s.get("id", "")))
	for i in rows.size():
		var r = rows[i]
		if not (r is Dictionary) or not String(r.get("map", "")) in zones:
			out.append("warp %d: map %s is no stage's zone" % [i + 1, str(r.get("map") if r is Dictionary else r)])
			continue
		var xy = r.get("xy")
		if not (xy is Array and xy.size() == 2 and xy.all(func(v): return v is float or v is int)):
			out.append("warp %d: xy is not two numbers" % (i + 1))
		var lv := int(r.get("level", 0))
		if lv < 1 or lv >= levels.size():
			out.append("warp %d: level %d is not 1 to %d" % [i + 1, lv, levels.size() - 1])
		elif int(r.get("attr_points", -1)) != int(levels[lv].attribute_points):
			out.append("warp %d: attr_points %s, level %d gives %d" % [i + 1, str(r.get("attr_points")), lv, int(levels[lv].attribute_points)])
		if int(r.get("gear", -1)) < 0 or int(r.get("gear", -1)) > 4:
			out.append("warp %d: gear %s is not 0 to 4" % [i + 1, str(r.get("gear"))])
		for f in ["keys", "tomes", "gold"]:
			if int(r.get(f, -1)) < 0:
				out.append("warp %d: %s %s is not 0 or more" % [i + 1, f, str(r.get(f))])
	return out
