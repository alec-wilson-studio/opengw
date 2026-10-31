extends RefCounted
## FX-1: the one set of effect calls every side goes through (you, allies, foes alike: the rule; a side-specific
## rule is a named branch with its source, else a GUESSES row). Thin wrappers over the primitives they replace: no
## behaviour change (a null or freed target is skipped where the old line crashed). Slice 1: heal, energy gain / loss,
## health steal. Slice 2: conditions, knockdown, interrupt. Slice 3: effect end, buffs. Slice 4: held values. Slice 5: damage. Template: hex.
## These calls (with FX-2's events) are the API a later spell-scripting layer builds on: names and arguments stay
## stable and plain.

const Content := preload("res://content.gd")


## Raises the bearer's health by n, capped at its maximum. -> the health change (0 if the target is null or freed).
static func heal(on, n: int) -> int:
	## Health up by n, capped at its maximum (the same arithmetic as the `x.health = mini(x.health + n, x.max_health)`
	## lines it replaces: a negative n lowers it). -> the change.
	if on == null or not is_instance_valid(on):
		return 0
	var was: int = on.health
	on.health = mini(on.health + n, on.max_health)
	if on.health != was:
		preload("res://events.gd").emit("hp", on, {hp = on.health, max = on.max_health, delta = on.health - was, by = null, heal = true})  # the client shows the heal
	return on.health - was


static func _bearer(on):
	return on.get_parent() if on is Node and on.name == "Skills" and on.get_parent() != null else on


## Raises the energy of whoever holds it (you, or an AI character's Skills node) by n, capped at its energy cap.
static func gain_energy(on, n: int) -> void:
	## Energy up by n on whoever holds it (you, or an AI character's Skills node), capped at its energy cap.
	if n <= 0 or on == null or not is_instance_valid(on):
		return
	var gained: float = preload("res://effects.gd")._gain_energy(on, n)
	if gained > 0.0:
		preload("res://events.gd").emit("energy_gain", _bearer(on), {delta = gained})


## Reduces the bearer's energy by up to n. -> the energy lost.
## The shadow step verb (generic_skill.gd shadow_step, the foe, ally and away modes): the caster moves 100 units off the target
## on the caster's side (foe, ally), or the nearby range directly away from it (away). A foe or away with no live target steps off
## the caster's foe. The bundle drops first, as the old step does (BU-4). -> nothing; prints where.
static func step(caster, target, how: String) -> void:
	var G := preload("res://generic_skill.gd")
	var t = target
	if how == "ally":
		t = G.ally_for(caster, target)
		if t == caster:
			t = null
	elif how in ["foe", "away"] and (t == null or not is_instance_valid(t) or t == caster):
		t = caster.get("foe")
	if t == null or not is_instance_valid(t):
		print("opengw skills: nowhere to step to (SH-1)")
		return
	var from: Vector3 = caster.global_position
	var dir: Vector3 = Vector3(from.x - t.global_position.x, 0, from.z - t.global_position.z).normalized()
	if dir == Vector3.ZERO:
		dir = Vector3(1, 0, 0)
	var scale: float = preload("res://game.gd").SCALE
	var to: Vector3 = from + dir * Content.range_in("nearby", 240.0) * scale if how == "away" \
		else t.global_position + dir * 100.0 * scale
	if caster.has_method("nearest_walkable"):
		to = caster.nearest_walkable(to)
	preload("res://bundle.gd").drop(caster, "shadow step")
	caster.global_position = to
	print("opengw skills: %s steps %s (SH-1)" % [str(caster.get("name")), how])


## Takes up to n of a kind off on (a "condition" or a "hex", most recent first, as the old cure and unhex do); a named
## condition (id: "allies lose the Crippled condition") takes only that one. -> how many went.
static func remove(on, kind: String, n: int, id := "") -> int:
	if id != "":
		var had: bool = on.effects.conditions.has(id)
		on.effects.remove_condition(id)
		return 1 if had else 0
	return on.effects.lose(kind, n)


static func lose_energy(on, n: int) -> int:
	## Energy down by up to n. -> how much was lost.
	if n <= 0 or on == null or not is_instance_valid(on):
		return 0
	var lost: int = preload("res://effects.gd")._lose_energy(on, n)
	if lost > 0:
		preload("res://events.gd").emit("energy_loss", _bearer(on), {delta = lost})
	return lost


## DS-8 / SC-2 drain: n energy off a foe's energy pool (generic_skill.gd energy_pool: a foe without one has none to lose).
## -> how much was taken, which the record's per-count reads (energy_lost).
static func drain(on, n: int) -> float:
	if n <= 0 or on == null or not is_instance_valid(on):
		return 0.0
	var su = preload("res://generic_skill.gd").energy_pool(on)
	if su == null:
		return 0.0
	var lost := minf(float(n), su.energy)
	su.energy = maxf(su.energy - n, 0.0)
	if lost > 0.0:
		preload("res://events.gd").emit("energy_loss", _bearer(on), {delta = lost})
	return lost


## Moves n health from `from` to `to` (a transfer, not damage and not healing). -> the health gained.
static func steal_health(from, to, n: int) -> int:
	## RV-12b: health moves from from to to (not damage, not healing). -> gained.
	return preload("res://generic_skill.gd").steal_health(from, to, n)


## Adds the condition id to the bearer for seconds (from = its source; app = the application number).
static func condition(on, id: String, seconds: float, from = null, app := 0) -> void:
	## A condition on on for seconds (effects.gd add_condition: resistance, immunities, the table's set; from = its source).
	if on == null or not is_instance_valid(on) or on.get("effects") == null:
		return
	on.effects.add_condition(id, seconds, from, app)


## Knocks the bearer down for seconds (-1 = the default length; by = who knocked it down).
static func knock_down(on, seconds := -1.0, by = null) -> void:
	## Knocked down (effects.gd knock_down: KD-3 no re-knock, immunities, the instead-effects; -1 = the default length).
	if on == null or not is_instance_valid(on) or on.get("effects") == null:
		return
	on.effects.knock_down(seconds, by)


## Interrupts the action the bearer is in the middle of (why = the reason; real = false: not by the rules).
static func interrupt(on, why: String, real := true) -> void:
	## Interrupt on's action in progress (you, an actor, or an AI character's Skills node; real = false: not an
	## interrupt by the rules, e.g. a knockdown's stop).
	if on == null or not is_instance_valid(on) or not on.has_method("interrupt"):
		return
	var was_cast: float = float(on.get("_casting")) if on.get("_casting") != null else 0.0
	var cast_id: int = int(on.get("_cast_id")) if on.get("_cast_id") != null else 0
	on.interrupt(why, real)
	if was_cast > 0.0:
		preload("res://events.gd").emit("cast_interrupt", on, {skill_id = cast_id, why = why, real = real})


## Ends now everything skill skill_id put on the bearer (its buffs, its timer, a preparation).
static func end_effect(on, skill_id: int) -> void:
	## Everything skill skill_id put on on ends now (its buffs, its timer, a preparation); an early end runs the skill's
	## "when it ends" clause (effects.gd end_skill).
	if on == null or not is_instance_valid(on) or on.get("effects") == null:
		return
	on.effects.end_skill(skill_id)


## A timed buff of kind (speed, attack, armor, ...) from skill skill_id: amount for seconds on the bearer.
static func buff(on, kind: String, skill_id: int, amount: float, seconds: float, enchantment := false) -> void:
	## A timed buff of kind (speed, attack, armor, ...) from skill skill_id on on: amount for seconds; enchantment = it
	## is an enchantment (ends when enchantments are removed). A recast of the same skill renews it (effects.gd boost).
	if on == null or not is_instance_valid(on) or on.get("effects") == null:
		return
	on.effects.boost(kind, skill_id, amount, seconds, enchantment)
	if kind == "energy_max" and on.has_method("refresh_energy_max"):
		on.refresh_energy_max()  # the pool grows now; effects.gd shrinks it back when the boost ends


## Holds a value of kind from skill skill_id on the bearer (a charge, a mark, a cap: [amount, seconds, ...]).
static func hold(on, kind: String, skill_id: int, values: Array) -> void:
	## A held value of kind from skill skill_id on on (a charge, a mark, a cap: [amount, seconds, ...]; it counts down
	## with the effects' own timers); the same skill again replaces it.
	if on == null or not is_instance_valid(on) or on.get("effects") == null:
		return
	if not on.effects.boosts.has(kind):
		on.effects.boosts[kind] = {}
	on.effects.boosts[kind][skill_id] = values
	preload("res://generic_skill.gd").start_effect(on, skill_id, null)  # EF-2: a held value starts it


## GS-1: a record's sound role is played when the effect starts (generic_skill.start_effect); the record's visual field is the client's.
static var sound_log := []  # GS-1: the roles played, most recent last (the test reads it; capped)


## GS-1: a skill's effect started on who: its sound role played (record field; none = nothing).
static func skill_effect_started(who, skill_id: int) -> void:
	var rec: Dictionary = preload("res://skill_defs.gd").record(skill_id)
	if rec.has("sound"):
		sound_play(who, str(rec.sound))


static func sound_play(on, role: String) -> void:
	## GS-1: the record's sound role, logged (the client plays it).
	sound_log.append(role)
	if sound_log.size() > 64:
		sound_log.pop_front()


## Applies amount damage to the bearer (the number that lands, after armor and type; by = who caused it).
static func damage(on, amount: int, by = null, dtype := "") -> void:
	## amount damage to on from by (after armor and type: the number that lands; take_damage then applies the
	## redirects, guards, caps and reductions every side shares, and the named exceptions: a pet's 33% less in PvE).
	## dtype: the damage type the event reports ("" = not named, every existing caller).
	if on == null or not is_instance_valid(on) or not on.has_method("take_damage"):
		return
	on.take_damage(amount, by, dtype)


## Hexes the bearer with skill skill_id for seconds (degen pips of health degeneration; by = the caster).
static func hex(on, skill_id: int, seconds: float, by, degen := 0) -> void:
	## Skill skill_id's hex on on from by for seconds (degen pips of health degeneration while it lasts), with the rules
	## every hex shares: the bearer's Natural Resistance, the caster's longer Illusion hexes (Mantra of Persistence), the
	## bearer's hex-shortening insignia (you and heroes).
	if on == null or not is_instance_valid(on) or on.get("effects") == null:
		return
	var secs: float = seconds * on.effects.resistance()  # NR-1
	var sk: Dictionary = preload("res://skills.gd").skill(skill_id)
	if by != null and is_instance_valid(by) and by.get("effects") != null and by.effects._boost("hex_longer") > 0.0 \
			and Content.txt(sk.get("attribute", "")) == Content.txt(preload("res://skills.gd").skill(14).get("attribute", "")):
		secs *= 1.0 + by.effects._boost("hex_longer")  # EM-2c Mantra of Persistence: an Illusion Magic hex lasts N% longer
	if on.is_in_group("player") or on.has_meta("insignias"):
		secs *= preload("res://insignias.gd").hex_mult(on)  # RN-2 / RN-4
	if on.has_meta("fx_timer_%d" % skill_id):
		on.remove_meta("fx_timer_%d" % skill_id)
	preload("res://generic_skill.gd")._timed(on, skill_id, -degen, secs, by)


## AO-1 ground effect: at the spot of spot_of (the target), once a second for secs, every foe within reach of the spot takes dmg
## of type dtype (area_dot.gd). A dead or freed target gets none (the old branch's alive check).
static func area_dot(by, spot_of, reach: String, secs: float, dmg: int, name: String, dtype: String, pen: float, id: int) -> void:
	if spot_of == null or not is_instance_valid(spot_of) or not spot_of.alive():
		return
	preload("res://area_dot.gd").cast(by, spot_of.global_position, Content.range_in(reach, 0.0), secs, dmg, name, dtype, pen, id)


## A timed effect of skill skill_id on the bearer for seconds (regen_pips of health regeneration meanwhile).
static func timed(on, skill_id: int, seconds: float, by, regen_pips := 0) -> void:
	## A timed effect of skill skill_id on on from by for seconds (regen_pips of health regeneration while it lasts; an
	## enchantment's or a skill's own effect); a recast renews it.
	if on == null or not is_instance_valid(on) or on.get("effects") == null:
		return
	if on == by and on.effects.skill_type(skill_id) in [4, 8]:
		on.set_meta("fx_timer_%d" % skill_id, true)  # caster-side hook timer for a hex skill (e.g. Empathy): not a hex on the caster
	preload("res://generic_skill.gd")._timed(on, skill_id, regen_pips, seconds, by)


## Brings the bearer back to pct percent of its maximum health, if it is down (the bearer's own revive: a pet's, a foe's).
static func revive(on, pct: float, energy: float = -1.0) -> void:
	## health = pct percent of max health (rounded, at least 1: generic_skill.gd res_each and the old per-skill revive). A
	## resurrection's energy (energy >= 0, the res_energy rule) is energy percent of the cap, set after the health (res_energy).
	if on == null or not is_instance_valid(on) or not on.has_method("revive"):
		return
	on.revive(maxi(1, roundi(on.max_health * pct / 100.0)))
	if energy >= 0.0:
		var pool = preload("res://generic_skill.gd").energy_pool(on)
		if pool != null and pool.has_method("energy_cap"):
			pool.energy = pool.energy_cap() * clampf(energy, 0.0, 100.0) / 100.0
			print("opengw party: %s comes back with %d%% energy" % [str(on.get("name")), roundi(energy)])


## The bearer becomes by's pet by taming it (kind "tame"; by must be able to own a pet: it has the charmed signal).
static func summon(on, by, kind: String, level := 0, sk: Dictionary = {}) -> void:
	## by's pet is on (make_pet, then by.pet and the charmed signal, as skill 411 did before records); other kinds do nothing.
	## minion: the nearest unused corpse rises as a minion of level (minion.gd raise, as the old kind did; on is not used).
	if kind == "minion":
		if by != null and is_instance_valid(by):
			preload("res://minion.gd").raise(by, sk, maxi(1, level))
		return
	if on == null or not is_instance_valid(on) or by == null or not is_instance_valid(by):
		return
	if kind != "tame" or not by.has_signal("charmed") or not on.has_method("make_pet"):
		return
	on.make_pet(by)
	by.pet = on
	by.charmed.emit(on)


## The stat boost's effects key (effects.gd boost) for each custom-skill stat (skill_vocab.json stats).
const STAT_KEYS := {"move_speed": "speed", "attack_speed": "attack", "body_scale": "body_scale", "hitbox_scale": "hitbox_scale"}


## One stat of the bearer multiplied by factor for seconds, through the buff path (effects.gd boost): speed and size take
## the strongest, attack speed multiplies its interval. toggle: a cast while it is on turns it off instead.
static func stat(on, which: String, id: int, factor: float, seconds: float, toggle := false) -> void:
	## move_speed x factor: a speed boost of factor - 1. attack_speed x factor: the interval takes 1 - 1/factor off
	## (effects.gd attack_interval_mult holds it to x0.67 .. x1.5). body_scale, hitbox_scale: effects.gd _apply_size.
	if on == null or not is_instance_valid(on) or on.get("effects") == null or not STAT_KEYS.has(which):
		return
	var v: Dictionary = preload("res://skill_validate.gd").vocab()  # the same bounds the validator refuses outside of
	var spec: Dictionary = v.stats[which]
	factor = clampf(factor, spec.min, spec.max)
	seconds = minf(seconds, float(v.stat_max_secs))
	var key: String = STAT_KEYS[which]
	if toggle and on.effects.boosts.get(key, {}).has(id):
		on.effects.spend(key, id)
		return
	var frac := 1.0 - 1.0 / factor if which == "attack_speed" else factor - 1.0
	on.effects.boost(key, id, frac, seconds)
