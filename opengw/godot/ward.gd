extends "res://well.gd"
## WR-1 (docs/RULES.md "Wards", wiki "Ward spell"): a ward (the skill table's type 11) is a stationary area at the
## caster's location (self-targeting, rangeless), "in the area" (the table's area, 312), for the skill's duration; it
## affects allies or foes, never both, and can't be removed. Built on well.gd's area node (inside checked every 0.25 s,
## the effect renewed while inside and gone on leaving). What it does, from the description ("non-spirit allies / foes in
## this area", "foes within the ward"):
##   +N armor against elemental damage / +N armor (AM-1's typed armor), +N health regeneration, N health degeneration,
##   N% chance to block melee attacks (effects block_melee), move N% slower, cannot be knocked down, "weakened foes
##   attack N% slower".

const WARD_TYPE := 11

var armor_elem := 0
var armor_all := 0
var block_melee := 0.0
var slow := 0.0
var no_knockdown := false
var weak_attack_slow := 0.0
var block_all := 0.0  # WR-1: 810 "allies adjacent to you have a N% chance to block incoming attacks"
var ends_on_move := false  # WR-1: 810 "ends if you move" (the area follows nothing: it ends instead)
var _from := Vector3.ZERO


static func aura(caster, sk: Dictionary, rank: int, secs: float, pct: int) -> Node3D:
	## WR-1 (810): a block for allies adjacent to the caster that ends when the caster moves: a ward of adjacent radius
	## on the caster's spot (ward.gd's checks), ended by the caster's first step.
	var e = load("res://ward.gd").new()
	e.skill_id = int(sk.id)
	e.skill_name = String(sk.name)
	e.centre = caster.global_position
	e._from = caster.global_position
	e.radius = Content.range_in("adjacent", 156.0)
	e.source = caster
	e.allies = true
	e.block_all = pct / 100.0
	e.ends_on_move = true
	var now: float = preload("res://actor.gd").game_s()
	e.ends_at = now + secs
	e._next = now
	e.add_to_group("wards")
	caster.get_tree().current_scene.add_child(e)
	e.global_position = e.centre
	print("opengw skills: %s: allies adjacent to %s block %d%% of attacks for %.0f s, until it moves (WR-1)" % [sk.name, preload("res://generic_skill.gd")._name(caster), pct, secs])
	return e


func _physics_process(dt: float) -> void:
	if ends_on_move and is_instance_valid(source) and Vector2(source.global_position.x - _from.x, source.global_position.z - _from.z).length() / Game.SCALE > 5.0:
		ends_at = 0.0  # 810: "ends if you move"
	super._physics_process(dt)


static func ward(caster, sk: Dictionary, rank: int, secs: float) -> Node3D:
	var id := int(sk.id)
	var t := Content.text_id(int(Content._ref("skills").get(str(id), {}).get("name_text", -1)) + 1).to_lower()
	var Desc := preload("res://desc_rules.gd")
	var val := func(pat: String) -> int:  # the first match: a %strN% pair at rank, or a plain number
		var m := RegEx.create_from_string(pat).search(t)
		if m == null:
			return 0
		var g := m.get_string(1)
		return Desc.value(id, int(g.substr(4, 1)), rank) if g.begins_with("%str") else int(g)
	var e = load("res://ward.gd").new()
	e.skill_id = id
	e.skill_name = String(sk.name)
	e.centre = caster.global_position  # the caster's original location
	e.radius = float(Content.file_skill(id).get("area", 312.0))
	e.source = caster
	e.allies = not ("foes in this area" in t or "foes within the ward" in t)
	e.armor_elem = val.call("\\+(%str\\d%|\\d+) armor against elemental damage")
	e.armor_all = val.call("\\+(%str\\d%|\\d+) armor(?! against)")
	var regen: int = val.call("\\+(%str\\d%|\\d+) health regeneration")
	var degen: int = val.call("(%str\\d%|\\d+) health degeneration")
	e.pips = mini(10, regen) if regen else -mini(10, degen)
	e.block_melee = val.call("(%str\\d%|\\d+)%+ chance to block melee attacks") / 100.0
	e.slow = val.call("move (%str\\d%|\\d+)%+ slower") / 100.0
	e.no_knockdown = "cannot be knocked down" in t
	e.weak_attack_slow = val.call("weakened foes attack (%str\\d%|\\d+)%+ slower") / 100.0
	var now: float = preload("res://actor.gd").game_s()
	e.ends_at = now + secs
	e._next = now
	e.add_to_group("wards")
	caster.get_tree().current_scene.add_child(e)
	e.global_position = e.centre
	print("opengw skills: %s: a ward for %.0f s within %.0f on %s: armor +%d (+%d vs elemental), %+d pips, block melee %.0f%%, slow %.0f%%%s%s (WR-1)" % [
		sk.name, secs, e.radius, "allies" if e.allies else "foes", e.armor_all, e.armor_elem, e.pips, e.block_melee * 100.0, e.slow * 100.0,
		", no knockdown" if e.no_knockdown else "", ", weakened attack %.0f%% slower" % (e.weak_attack_slow * 100.0) if e.weak_attack_slow else ""])
	return e


func key() -> String:
	return "ward:%d" % skill_id


func _enter(o) -> void:
	if o.is_in_group("spirits"):
		return  # "non-spirit allies / foes"
	if ends_on_move and o == source:
		return  # 810: "allies adjacent to you" (the others)
	super._enter(o)
	var until: float = preload("res://actor.gd").game_s() + REFRESH * 2.0
	var entries := []
	if armor_all:
		entries.append({pts = armor_all, vs = "", gate = []})
	if armor_elem:
		entries.append({pts = armor_elem, vs = "elemental", gate = []})
	if entries:
		o.effects.skill_armor[key()] = {entries = entries, until = until}
	if block_melee > 0.0:
		_boost(o.effects, "block_melee", block_melee)
	if block_all > 0.0:
		_boost(o.effects, "block", block_all)
	if slow > 0.0:
		_boost(o.effects, "slow", slow)
	if no_knockdown:
		o.set_meta("no_knockdown_until", until)
	if weak_attack_slow > 0.0:
		if o.effects.conditions.has("weakness"):
			_boost(o.effects, "attack", -weak_attack_slow)
		elif o.effects.boosts.has("attack"):
			o.effects.boosts.attack.erase(key())


func _leave(o) -> void:
	super._leave(o)
	if not is_instance_valid(o):
		return
	o.effects.skill_armor.erase(key())
	for b in ["block_melee", "block", "slow", "attack"]:
		if o.effects.boosts.has(b):
			o.effects.boosts[b].erase(key())
	if o.has_meta("no_knockdown_until"):
		o.remove_meta("no_knockdown_until")
