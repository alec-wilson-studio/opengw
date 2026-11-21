extends SceneTree
## S11 step 1: `opengw skill derive`. Runs the existing rules reading (SkillDefs.rules, which is desc_rules.gd plus the row's rules block)
## for each run: rules skill and writes the equivalent effects row, with what the effects vocabulary cannot say about it.
## usage: --script res://tests/skill_derive.gd -- --cache=<dir> --ids=all|<id>,<id> --out=<file> [--check]
## out: {rows: [effects rows], gaps: {id: [reason class, ...]}}. Nothing in skills/records.json changes. --check: every emitted row passes
## skill_validate.gd (the leansuite row `skill_derive`). A row with gaps is a best effort; skilltest against the rules row decides if it lands.

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Generic := preload("res://generic_skill.gd")
const Defs := preload("res://skill_defs.gd")
const Skills := preload("res://skills.gd")
const Check := preload("res://skill_validate.gd")

const KINDS := ["spell", "hex", "foe", "buff"]  # the generic kinds whose cast the vocabulary covers in part; the rest are a kind gap
const DONE := ["damage", "dtype", "penetration", "area_foes", "condition", "heal", "regen", "degen", "degen_flat", "energy", "steal"]  # rule keys translated below
const ALIVE := [["alive", "target"]]


func _init() -> void:
	var a := {}
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else ""
	Game.cache = a.get("cache", "")
	Game.mods = Content.resolve_mods(["presearing", "presearing_quests", "presearing_traders", "foes", "mounts", "devmenu"])
	Content.reset()
	var ids: Array = []
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://skills/records.json")):
		if r.run == "rules" and (a.ids == "all" or str(int(r.id)) in String(a.ids).split(",")):
			ids.append(int(r.id))
	var rows := []
	var gaps := {}
	for id in ids:
		var g: Array = []
		var row := derive(id, g)
		rows.append(row)
		if not g.is_empty():
			gaps[str(id)] = g
	var bad := 0
	if a.has("check"):
		for row in rows:
			var errs: PackedStringArray = Check.check(row, PackedStringArray(), "res://skills")
			if not errs.is_empty():
				bad += 1
				print("skill_derive: FAIL %d: %s" % [row.id, "; ".join(errs)])
		bad += 1 if rows.is_empty() else 0  # a check of no rows proves nothing
		print("skill_derive: %s %d rows, %d invalid" % ["FAIL" if bad else "PASS", rows.size(), bad])
	if a.has("out"):
		FileAccess.open(a.out, FileAccess.WRITE).store_string(JSON.stringify({rows = rows, gaps = gaps}, "\t"))
	quit(1 if bad else 0)


## The effects row for skill id (the rules row's rules block kept as metadata), gaps appended with a short reason class each.
static func derive(id: int, gaps: Array) -> Dictionary:
	var sk := Skills.skill(id)
	var r: Dictionary = Defs.rules(id)
	var k := Generic.kind(sk)
	var row := {id = id, run = "effects", effects = []}
	if not Defs.rule(id).is_empty():
		row.rules = Defs.rule(id)
	if not k in KINDS:
		gaps.append("kind:" + (k if k != "" else "not generic (tags / table guess)"))
		return row
	for key in r:
		if not key in DONE:
			gaps.append("rule:" + key)
	var fx: Array = row.effects
	var ally: bool = int(sk.get("target_type", 0)) in Generic.ALLY_TARGETS
	if k == "buff":
		var to := "ally" if ally else "caster"
		if r.has("regen"):
			fx.append({do = "timed", to = to, secs = _secs(sk, gaps), regen = {pair = int(r.regen)}})
		if r.has("energy"):
			fx.append({do = "gain_energy", to = "caster", amount = {pair = int(r.energy)}})
		return _left(row, r, ["regen", "energy"], gaps)
	if Generic.heals(sk) and k == "spell":
		var h := {pair = int(r.get("heal", 1))}
		fx.append({do = "heal", to = "target", amount = h, when = [["alive", "target"], ["not", ["hostile", "target"]]]})
		fx.append({do = "heal", to = "caster", amount = h, when = [["hostile", "target"]]})
		fx.append({do = "heal", to = "caster", amount = h, when = [["not", ["alive", "target"]], ["not", ["hostile", "target"]]]})
		return _left(row, r, ["heal"], gaps)
	if r.has("steal"):
		fx.append({do = "steal_health", from = "target", to = "caster", amount = {pair = int(r.steal)}, when = [["alive", "target"], ["opposed", "target"]]})
	if k == "hex":
		var hex := {do = "hex", to = "target", secs = _secs(sk, gaps), when = ALIVE}
		if r.has("degen") or r.has("degen_flat"):
			hex.degen = {pair = int(r.degen)} if r.has("degen") else {flat = int(r.degen_flat)}
		fx.append(hex)
	var used := ["steal"] + (["degen", "degen_flat"] if k == "hex" else [])
	var hit := []
	if r.has("damage"):
		used += ["damage", "dtype", "penetration", "area_foes"]
		var d := {do = "damage", to = "target", amount = {pair = int(r.damage)}}
		if r.get("dtype", "") == "typeless":
			gaps.append("dtype:typeless is not a damage_types token")  # the old spell hit types it; an omitted dtype hits differently
		elif r.get("dtype", "") != "":
			d.dtype = r.dtype
		d.pen = int(r.get("penetration", 0)) / 100.0  # skill_run types the hit like the old spell hit only when pen is there
		if k == "spell":
			d.spell = true
		hit.append(d)
	fx.append_array(hit)
	if r.has("area_foes") and not hit.is_empty():
		fx.append({do = "each", anchor = "target", who = "foes_in_reach", reach = r.area_foes, skip = "target_caster", effects = hit.duplicate(true)})
	var secs: Dictionary = {pair = int(r.condition[1])} if r.has("condition") else {flat = int(Generic.condition_secs(sk))}
	for c in Generic.causes(sk):  # the client table's conditions (CT-3); the described pair, else the sourced seconds
		used.append("condition")
		if Generic.CAUSES.has(c):
			fx.append({do = "condition", to = "target", id = Generic.CAUSES[c], secs = secs, when = ALIVE})
		else:
			gaps.append("condition:" + str(c))
	return _left(row, r, used, gaps)


## A translated rule key this kind's branch did not use is a gap too, so "no gaps" means nothing was dropped.
static func _left(row: Dictionary, r: Dictionary, used: Array, gaps: Array) -> Dictionary:
	for key in r:
		if key in DONE and not key in used:
			gaps.append("unused:" + key)
	return row


## The row's duration: the pair 3 the table gives, else a gap (a sourced or floor length is not a pair).
static func _secs(sk: Dictionary, gaps: Array) -> Dictionary:
	if float(sk.get("duration", 0)) > 0.0 or float(sk.get("duration15", 0)) > 0.0:
		return {pair = 3}
	gaps.append("duration:sourced or floor seconds")
	return {flat = int(Generic._duration(sk, 0))}
