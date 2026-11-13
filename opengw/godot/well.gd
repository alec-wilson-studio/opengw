extends "res://area_dot.gd"
## NW-1 (docs/RULES.md "Wells", wiki "Well"): a well spell (the skill table's type 9) exploits the nearest unused
## corpse in casting range (minion.gd corpse_near: no party member's or yours; CD-1, and can't raise a minion
## or another well) and leaves a ground effect around that corpse (AO-1's area: centre, radius = the table's area,
## ends_at) for the skill's duration. With no corpse the caster sacrifices 66% of its maximum health and the well sits
## at the caster (the client description; HS-1's health loss rule). What it does, from the description:
##   allies (the caster's side) inside: +N health regeneration (pair), "+N energy regeneration" (fixed)
##   foes inside: -N health degeneration (pair); "stripped of all enchantments and cannot be the target of further
##   enchantments" (type 6 skills end and can't be put on them while inside)
##   NW-2: "-N energy degeneration" (fixed); "hexed foes ... miss %strN%% of the time" (only while hexed);
##   "cannot use shouts or chants" (the table's shout and chant types, skills.gd SHOUT_TYPES)
## A creature that leaves loses it at once. One well of a skill counts once on a creature (key "well:<id>").
## Not in groups "area_dot" (AI-6 scatter is for area damage; GUESSES.md).

const Fx := preload("res://fx.gd")  # FX-1
const Content := preload("res://content.gd")
const SACRIFICE_PCT := 66  # the client description: "or sacrifice 66% health"
const REFRESH := 0.25  # game seconds between checks of who is inside

var allies := true
var pips := 0
var energy := 0.0
var profane := false
var energy_degen := 0.0  # NW-2
var hexed_miss := 0.0
var no_shouts := false
var _on := {}  # creature -> true: what this well put its effect on


static func well(caster, sk: Dictionary, rank: int, secs: float) -> Node3D:
	## Cast skill sk at attribute rank for secs. -> the well, or null when the description's failure chance hits.
	var id := int(sk.id)
	var t := Content.text_id(int(Content._ref("skills").get(str(id), {}).get("name_text", -1)) + 1).to_lower()
	# SC-13: its failure chance is rolled for every skill in skills.gd finish (fails_low_attribute)
	var Minion := preload("res://minion.gd")
	var corpse = Minion.corpse_near(caster)
	var at: Vector3 = caster.global_position
	if corpse != null:
		corpse.set_meta("exploited", true)
		at = corpse.global_position
	else:
		var cost := roundi(float(caster.max_health) * SACRIFICE_PCT / 100.0)
		print("opengw skills: %s: no corpse: sacrifices %d%% health" % [sk.name, SACRIFICE_PCT])
		if caster.health > cost:
			caster.health -= cost
		else:
			Fx.damage(caster, caster.health, null)  # HS-1: not enough health: it still goes and the caster dies
	var e = load("res://well.gd").new()
	e.skill_id = id
	e.skill_name = String(sk.name)
	e.centre = at
	e.radius = float(Content.file_skill(id).get("area", 312.0))
	e.source = caster
	e.allies = not ("foes" in t or "enemies" in t)
	var r: Dictionary = preload("res://skill_defs.gd").rules(id)
	var Desc := preload("res://desc_rules.gd")
	if r.has("regen"):
		e.pips = mini(10, Desc.value(id, r.regen, rank))
	elif r.has("degen"):
		e.pips = -mini(10, Desc.value(id, r.degen, rank))
	e.energy = float(r.get("energy_regen_flat", 0))
	e.profane = "stripped of all enchantments" in t
	var ed := RegEx.create_from_string("-(\\d+) energy degeneration").search(t)
	e.energy_degen = float(ed.get_string(1)) if ed else 0.0  # NW-2
	var hm := RegEx.create_from_string("hexed foes [^.]*miss %str(\\d)%").search(t)
	e.hexed_miss = Desc.value(id, int(hm.get_string(1)), rank) / 100.0 if hm else 0.0
	e.no_shouts = "cannot use shouts or chants" in t
	var now: float = preload("res://actor.gd").game_s()
	e.ends_at = now + secs
	e._next = now
	e.add_to_group("wells")
	caster.get_tree().current_scene.add_child(e)
	e.global_position = at
	print("opengw skills: %s: a well at %s for %.0f s within %.0f: %s %+d pips%s%s" % [sk.name, ("%s's corpse" % corpse.display_name) if corpse else "the caster",
		secs, e.radius, "allies" if e.allies else "foes", e.pips, ", +%.0f energy pips" % e.energy if e.energy else "", ", strips enchantments" if e.profane else ""] +
		("%s%s%s" % [", -%.0f energy pips" % e.energy_degen if e.energy_degen else "", ", hexed miss %.0f%%" % (e.hexed_miss * 100.0) if e.hexed_miss else "",
		", no shouts or chants" if e.no_shouts else ""]))
	return e


func key() -> String:
	return "well:%d" % skill_id


func _physics_process(_dt: float) -> void:
	var now: float = preload("res://actor.gd").game_s()
	if now >= ends_at or not is_instance_valid(source):
		for o in _on.keys():  # RV-4: _leave erases from _on; a copy keeps the loop going
			_leave(o)
		print("opengw skills: %s ends" % skill_name)
		queue_free()
		return
	if now < _next:
		return
	_next += REFRESH
	var side: bool = source.get("hostile") == true
	for o in get_tree().get_nodes_in_group("actors") + get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(o) or o.get("effects") == null:
			continue
		var mine: bool = (o.get("hostile") == true) == side
		var inside: bool = o.alive() and mine == allies and \
			Vector2(o.global_position.x - centre.x, o.global_position.z - centre.z).length() / Game.SCALE <= radius
		if inside:
			_enter(o)
		elif _on.has(o):
			_leave(o)


func _enter(o) -> void:
	if not _on.has(o):
		_on[o] = true
		print("opengw skills: %s: inside: %s" % [skill_name, preload("res://generic_skill.gd")._name(o)])
		if pips != 0:
			preload("res://generic_skill.gd").start_effect(o, skill_id, source)  # EF-2: starts when a creature first enters (_enter runs each tick)
	if pips != 0:
		o.effects.sources[key()] = pips
	if energy > 0.0:
		_boost(o.effects, "energy_regen", energy)
	var ef = o.effects
	if energy_degen > 0.0:  # NW-2
		_boost(ef, "energy_degen", energy_degen)
	if hexed_miss > 0.0:
		if hexed(o):
			_boost(ef, "miss", hexed_miss)
		elif ef.boosts.has("miss"):
			ef.boosts.miss.erase(key())
	if no_shouts:
		o.set_meta("no_shouts_until", preload("res://actor.gd").game_s() + REFRESH * 2.0)
	if profane:
		o.set_meta("no_enchant_until", preload("res://actor.gd").game_s() + REFRESH * 2.0)
		var held: Array = o.effects.sources.keys()
		for b in o.effects.boosts:
			held.append_array(o.effects.boosts[b].keys())
		for id in held:
			if id is int and o.effects.skill_type(id) == 6 and o.effects.has_skill(id):
				Fx.end_effect(o, id)
				print("opengw skills: %s strips %s from %s" % [skill_name, Content.skill_name(id), preload("res://generic_skill.gd")._name(o)])


func _leave(o) -> void:
	_on.erase(o)
	if not is_instance_valid(o):
		return
	o.effects.sources.erase(key())
	for b in ["energy_regen", "energy_degen", "miss"]:
		if o.effects.boosts.has(b):
			o.effects.boosts[b].erase(key())
	if o.has_meta("no_shouts_until"):
		o.remove_meta("no_shouts_until")


func _boost(fx, what: String, v: float) -> void:
	if not fx.boosts.has(what):
		fx.boosts[what] = {}
	fx.boosts[what][key()] = [v, REFRESH * 2.0]  # lapses on its own once it stops being renewed


static func hexed(o) -> bool:
	## NW-2: a hex skill (the table's hex types, generic.json kinds "hex") is on o now.
	for id in o.effects.sources:
		if id is int and int(o.effects.sources[id]) < 0 and o.effects.skill_type(id) in HEX_TYPES:
			return true
	return false


const HEX_TYPES := [4, 8]  # the kinds map's hex types (constants.json generic_skills)


static func silenced(who, sk: Dictionary) -> bool:
	## NW-2: who stands in a well that keeps shouts and chants off, and sk is one.
	return int(sk.get("type", -1)) in preload("res://skills.gd").SHOUT_TYPES and float(who.get_meta("no_shouts_until", -1.0)) > preload("res://actor.gd").game_s()


static func blocks_enchant(on, id: int) -> bool:
	## NW-1: a well of the profane keeps type 6 skills off a creature inside it.
	return is_instance_valid(on) and on.effects.skill_type(id) == 6 and float(on.get_meta("no_enchant_until", -1.0)) > preload("res://actor.gd").game_s()
