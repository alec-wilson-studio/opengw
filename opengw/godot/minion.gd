extends Node
## MN-1: the minion a corpse skill animates (desc_rules.gd "minion": "exploit nearest corpse to animate a level
## %strN% ..."). The nearest unused corpse in casting range is used up (CD-1); a stand-in creature of the scaled level
## rises there, follows its caster (actor.gd master: the caster's target, else the nearest foe) and loses health over
## time until it dies. What each real minion looks like and does differs per skill and isn't read, so it is
## APPROXIMATE; its numbers are constants.json "minion" (a GUESS; any module may set them), defaults below.
## MN-3: a foe's minion joins the caster's group; a minion gives no XP and drops nothing.

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Grid := preload("res://grid.gd")
# the minion defaults: opengw-core/minions.json
static var DEFAULTS: Dictionary:
	get: return Content.data("minions")
# MN-4 (docs/RULES.md, wiki "Minion"): degeneration starts at degen_pips and gains one pip every degen_step_s up to
# degen_cap; armor armor_base + armor_per_level x level; a melee attack every attack_interval_s; a caster controls at
# most cap_base + (its rank in the skill's attribute) / cap_ranks_per minions, and a new one is refused at the cap.
# Health stays a GUESS (no source gives it).

var who  # the minion (actor.gd)
var _lost := 0.0  # health owed to degeneration, paid in whole points
var _age := 0.0  # seconds since it rose (MN-4: its degeneration grows with it)


func pips() -> float:
	## MN-4: degeneration now: degen_pips, one more every degen_step_s, at most degen_cap.
	var c := cfg()
	return minf(float(c.degen_pips) + floorf(_age / maxf(float(c.degen_step_s), 0.001)), float(c.degen_cap))


static func cfg() -> Dictionary:
	var d: Dictionary = DEFAULTS.duplicate()
	d.merge(Content.value("minion", {}), true)
	return d


static func corpse_near(caster):
	## The nearest corpse in casting range not used yet, or null. MN-2: never a party member's or yours (they wait for
	## a resurrection), nor a minion's.
	var reach := Content.range_in("casting", float(Content.value("party_ai", {}).get("cast_range", 1000)))
	var best = null
	for a in Grid.near(caster.get_tree(), "actors", caster.global_position, reach):
		if not a.alive() and a.visible and not a.has_meta("exploited") and not a.is_in_group("party") and not a.is_in_group("players") \
				and not a.is_in_group("player") and not a.has_meta("minion") and caster.dist(a) <= reach and (best == null or caster.dist(a) < caster.dist(best)):
			best = a
	return best


static func owned(caster) -> int:
	## Living minions this caster controls.
	return caster.get_tree().get_nodes_in_group("minions").filter(func(a): return a.alive() and (a.get_meta("caster") if a.has_meta("caster") else null) == caster).size()


static func cap(caster, sk: Dictionary) -> int:
	## MN-4: cap_base + one per cap_ranks_per ranks of the skill's attribute (skills.gd rank: yours, a hero's, else by level).
	var c := cfg()
	return int(c.cap_base) + preload("res://skills.gd").rank(caster, sk.get("attribute")) / maxi(1, int(c.cap_ranks_per))


static func refusal(caster, sk: Dictionary) -> String:
	## Why this caster can't animate now, or "".
	if corpse_near(caster) == null:
		return "No corpse in range"
	if owned(caster) >= cap(caster, sk):
		return "Too many minions (%d)" % cap(caster, sk)
	return ""


static func raise(caster, sk: Dictionary, level: int):
	## Use up the nearest corpse and animate a minion of this level on the caster's side; null with no corpse.
	var why := refusal(caster, sk)
	if why:
		print("opengw skills: %s: %s" % [sk.name, why.to_lower()])
		return null
	var corpse = corpse_near(caster)
	corpse.set_meta("exploited", true)
	return animate(caster, sk, level, corpse.global_position, corpse.display_name)


static func corpses_in(caster, reach: float) -> Array:
	## GP-1b: every corpse within reach not used yet (corpse_near's rules).
	return caster.get_tree().get_nodes_in_group("actors").filter(func(a): return not a.alive() and a.visible and not a.has_meta("exploited") \
		and not a.is_in_group("party") and not a.is_in_group("players") and not a.is_in_group("player") and not a.has_meta("minion") and caster.dist(a) <= reach)


static func animate(caster, sk: Dictionary, level: int, at: Vector3, from_name := ""):
	## A minion of this level on the caster's side at at (raise: from a corpse; GP-1b Aura of the Lich: one with no corpse).
	var c := cfg()
	var a = load("res://actor.gd").new()
	var armor := roundi(float(c.armor_base) + float(c.armor_per_level) * level)
	a.setup({id = "minion", name = "Minion L%d" % level, level = level, health = roundi((int(c.health_base) + int(c.health_per_level) * level) * preload("res://skills.gd").spawning_mult(caster)),  # PA-1 Spawning Power
		armor = {piercing = armor, blunt = armor, slashing = armor}, attack_interval = float(c.attack_interval_s)}, caster.get("hostile") == true)
	a.damage = a.damage.map(func(x): return x * float(c.damage_mult))
	a.set_meta("minion", true)
	a.set_meta("caster", caster)
	a.add_to_group("minions")  # actor.gd: foes draw on these like on the party
	if caster.get("effects") != null:
		caster.effects.on_action(["create"], a)  # TG-5 B: "whenever you create a creature"
	var m = load("res://minion.gd").new()
	m.name = "Minion"
	m.who = a
	a.add_child(m)
	caster.get_parent().add_child(a)
	a.global_position = at
	a._home = a.global_position
	a._aggro_at = a.global_position
	if not a.hostile:
		a.master = caster  # follows and fights with its caster
		a.collision_layer = 0  # as a pet: never blocks the player or catches clicks meant for foes
	elif caster.get("group") != null:  # MN-3: a foe's minion joins its group (the shared array: heals, aggro, a cleared group)
		if caster.group.is_empty():
			caster.group.append(caster)
		caster.group.append(a)
		a.group = caster.group
		if caster.target != null and is_instance_valid(caster.target) and caster.target.alive():
			a.aggro(caster.target)
	print("opengw skills: %s (approximate: minion) animates %s (%d hp, armor %d, %+d health pips, +1 every %.0f s) %s; %d of %d" % [
		sk.name, a.display_name, a.max_health, armor, -int(c.degen_pips), float(c.degen_step_s), "from %s's corpse" % from_name if from_name else "with no corpse", owned(caster), cap(caster, sk)])
	return a



static func undead(a) -> bool:
	## NE-2: an "animated undead": a minion a corpse skill raised (meta minion), alive.
	return a != null and is_instance_valid(a) and a.alive() and a.has_meta("minion")


static func _leave_group(a) -> void:
	if a.get("group") is Array and a.group.has(a):
		a.group.erase(a)
	a.group = []


static func bind(a, to) -> void:
	## NE-2 (Verata's): minion a becomes to's: on to's side, following it (as make_pet / raise), out of its old group.
	_leave_group(a)
	a.hostile = to.get("hostile") == true
	a.set_meta("caster", to)
	a.target = null
	if a.hostile:
		a.master = null
		a.collision_layer = a.ACTOR_LAYER
		if to.get("group") != null:  # MN-3: a foe's minion joins its group
			if to.group.is_empty():
				to.group.append(to)
			to.group.append(a)
			a.group = to.group
	else:
		a.master = to
		a.collision_layer = 0  # as raise(): a pet-like ally
	print("opengw skills: %s is now bound to %s" % [a.display_name, to.get("display_name") if to.get("display_name") else "you"])


static func free_from(a) -> void:
	## NE-2: its bond to its master is broken: no master, hostile (GUESSES: there is no third side, so it fights only the
	## players' side and its old side's foes leave it alone), out of any group.
	_leave_group(a)
	a.remove_meta("caster")
	a.master = null
	a.target = null
	a.hostile = true
	a.collision_layer = a.ACTOR_LAYER
	print("opengw skills: %s's bond to its master is broken" % a.display_name)


func _physics_process(dt: float) -> void:
	if not who.alive():
		return
	_age += dt
	_lost += pips() * 2.0 * dt  # 1 pip = 2 health/s (constants.json conditions note)
	if _lost >= 1.0:
		var n := int(_lost)
		_lost -= n
		if who.health > n:
			who.health -= n  # quietly (no hurt sound or floater twice a second)
		else:
			who.take_damage(n, null)  # the last point: it dies as any actor does
