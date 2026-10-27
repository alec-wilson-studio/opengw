extends CharacterBody3D
## What player.gd and actor.gd both are: a combatant body (S8). Only code that is the same in both lives here.

const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import
const Content := preload("res://content.gd")
const Insignias := preload("res://insignias.gd")
const ARMOR_SLOTS := ["head", "chest", "hands", "legs", "feet"]
const Hooks := preload("res://hooks.gd")
const Flight := preload("res://projectile_flight.gd")  # the aim height and the same-spot nudge (the rest of the flight look left)
const Generic := preload("res://generic_skill.gd")
const HEIGHT := 74.0 * Game.SCALE  # the stand-in Ranger body is 74 units tall (MODEL.md)

var health := 1
var max_health := 1
var sitting := false  # E-1, E-2: sits until it moves, attacks, casts, is hit or dies (player.gd /sit; a hero or henchman with its leader)
var effects = preload("res://effects.gd").new(self)  # conditions, regen pips, knockdown (effects.gd)
@warning_ignore("unused_signal")
signal died


func alive() -> bool:
	return health > 0


## Ground distance in game units.
func dist(other: Node3D) -> float:
	var d := other.global_position - global_position
	return Vector2(d.x, d.z).length() / Game.SCALE


# spec: live knobs, the one way. A stored number that was built from a knob has a record here by field, {id, k, base, times, seen}:
# its value is (knob id x k, or its own base once other code set it) x every knob in times. A knob write (Content.knob_bus: /knob,
# the knobs window, a reset, /dev reload) builds it again on every body in the tree, so a living foe's next hit has the new number.
var _knobs := {}
var _knobbing := false


func _knob_defaults() -> Dictionary:
	return {}  # field -> [knob id, k]: the fields this script's own initializers read from a knob (actor.gd, player.gd)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and not Content.knob_bus.changed.is_connected(reknob):
		Content.knob_bus.changed.connect(reknob)


func knob_own(field: String, v) -> void:
	## A knob field's setter: other code set it (a weapon's interval, a live row's damage), so it is its own base now and follows no knob.
	if not _knobbing:
		_knobs[field] = {id = "", k = 1.0, base = v, times = {}, seen = v}


func knob_base(field: String, id: String, k := 1.0) -> void:
	## This field is knob id x k from now on, and follows it.
	_knobs[field] = {id = id, k = k, base = null, times = {}, seen = null}
	_knob_put(field)


func knob_times(field: String, id: String, applied := false) -> void:
	## This field is multiplied by knob id (applied: the caller has done so already), and by its new value when it is turned.
	var r := _knob_rec(field)
	if r.times.has(id):
		return
	_knob_rebase(field)
	r.times[id] = Content.knob(id)
	if applied:
		r.id = ""
		r.k = 1.0
		r.seen = null
		_knob_rebase(field)
	else:
		_knob_put(field)


func reknob(id: String) -> void:
	## Knob id changed ("": any of them): every field of this body built from it is built again.
	for f in _knob_defaults():
		_knob_rec(f)
	for f in _knobs:
		var r: Dictionary = _knobs[f]
		if (r.id == "" and r.times.is_empty()) or (id != "" and r.id != id and not r.times.has(id)):
			continue
		_knob_rebase(f)
		_knob_put(f)


func _knob_rec(field: String) -> Dictionary:
	if not _knobs.has(field):  # no setter ran: it still holds what its initializer read (a default's knob), or it is a field with no knob under it
		var d: Array = _knob_defaults().get(field, ["", 1.0])
		_knobs[field] = {id = d[0], k = d[1], base = _knob_get(field), times = {}, seen = _knob_get(field)}
	return _knobs[field]


func _knob_rebase(field: String) -> void:
	## A field with no setter (max_health) that other code set since the record's last write: what it holds, less its knobs, is its base.
	var r: Dictionary = _knobs[field]
	var cur = _knob_get(field)
	if cur == r.seen:
		return
	var s := 1.0
	for t in r.times:
		s *= float(r.times[t])
	r.id = ""
	r.k = 1.0
	r.base = cur if s == 0.0 else cur.map(func(x): return float(x) / s) if cur is Array else float(cur) / s
	r.seen = cur


func _knob_put(field: String) -> void:
	var r: Dictionary = _knobs[field]
	var s: float = r.k
	for t in r.times:
		r.times[t] = Content.knob(t)
		s *= float(r.times[t])
	var b = r.base
	if r.id != "":
		b = Content.value(r.id)  # an array row (creature_damage) as it is; a number through its bounds
		if not b is Array:
			b = Content.knob(r.id)
	_knobbing = true
	_knob_set(field, b.map(func(x): return float(x) * s) if b is Array else float(b) * s)
	_knobbing = false
	r.seen = _knob_get(field)


func _knob_get(field: String):
	return max_health - effects.health_bonus() if field == "max_health" else get(field)  # DS-8: a skill's health bonus sits on top


func _knob_set(field: String, v) -> void:
	if field != "max_health":
		set(field, v)
		return
	var share := float(health) / float(maxi(1, max_health))  # a living body keeps its share of its health
	effects.level_health(maxi(1, roundi(v)), false)
	if health > 0:
		health = clampi(roundi(share * max_health), 1, max_health)


# The one store of the death penalty and the morale boost (percent), for a player (Game.me's dict) and an actor alike.
var vit := {dp = 0, morale = 0}


func _on_vit(_old_dp: int, _old_morale: int, _why: String) -> void:
	pass  # one of them changed: the player and the actor each rescale and report it their own way


func _on_boost(_pct: int) -> void:
	pass  # add_morale got a boost (before it counters anything)


## The one health scale rule (DP-1, MO-1): a base with the death penalty off and the morale boost on; unscaled_health undoes it.
static func scaled_health(full: float, v: Dictionary) -> int:
	return roundi(full * (100 - v.dp) / 100.0) + roundi(full * v.morale / 100.0)


static func unscaled_health(scaled: float, v: Dictionary) -> float:
	return scaled * 100.0 / (100 - v.dp + v.morale)


func set_dp(pct: int, why: String) -> void:
	pct = clampi(pct, 0, int(Content.knob("death_penalty_cap")))
	if pct == vit.dp:
		return
	var old: int = vit.dp
	vit.dp = pct
	_on_vit(old, vit.morale, why)


func set_morale(pct: int, why: String) -> void:
	pct = clampi(pct, 0, int(Content.knob("morale_cap")))
	if pct == vit.morale:
		return
	var old: int = vit.morale
	vit.morale = pct
	_on_vit(vit.dp, old, why)


## MO-1 / MO-2 (wiki "Morale Boost", "Death Penalty"): a boost first counters the death penalty; the rest is morale, up to the cap.
func add_morale(pct: int, why: String) -> void:
	if pct > 0:
		_on_boost(pct)
	var off := mini(pct, vit.dp)
	if off > 0:
		set_dp(vit.dp - off, why)
	if pct - off > 0:
		set_morale(vit.morale + pct - off, why)


# The one armor model: pieces() is slot -> armor rating (an actor's given pieces; the player's worn ones), ARMOR_SLOTS the order,
# slot i holds insignia i (insignias.gd).
var _pieces := {}
var _armor := 0  # an actor's own rating (where no piece is given for a slot)
var _hit_piece := -1  # RN-2: the piece the last basic attack landed on (the player's hit_armor), for insignia_vs


func pieces() -> Dictionary:
	return _pieces


func set_pieces(d: Dictionary) -> void:
	_pieces = d


func insignia_vs(dtype: String, from_hit: bool) -> float:
	## RN-2, RN-4: the insignias' armor that counts only against dtype: the hit piece's (a basic attack), else the five
	## averaged (an actor has no hit location for it: GUESSES).
	if not is_in_group("player") and not has_meta("insignias"):
		return 0.0  # a foe with none: no five lookups per typed hit
	if from_hit and _hit_piece >= 0:
		return float(Insignias.typed_armor(self, _hit_piece, dtype))
	return range(ARMOR_SLOTS.size()).reduce(func(t, i): return t + Insignias.typed_armor(self, i, dtype), 0) / float(ARMOR_SLOTS.size())


# The one damage pipeline; the player and an actor differ only in the virtuals below.
func take_damage(amount: int, from: Node3D, dtype := "") -> void:
	var by_skill: int = preload("res://dmgmon.gd").take()  # CL-1: the skill this damage comes from, if one (a skill hit on someone else never stays pending)
	if amount > 0 and is_instance_valid(from) and from != self and (is_in_group("party") or is_in_group("players")):
		from.set_meta("hit_party_at", Engine.get_physics_frames() / float(Engine.physics_ticks_per_second))  # before _immune: a hit on a god-mode or untouchable member still counts (milestone, p1a). Guard (party_ai pick_target): a foe that has hit the party, not one that only has it in view
	if _immune(amount):
		return
	var loss: bool = Generic.life_loss  # RV-12b: a lethal life steal: health loss, not damage (no hooks below)
	if amount > 0 and not loss and is_instance_valid(from) and from.has_meta("damage_knob"):  # spec 3: the one place a foe's damage knob meets every hit of it, its weapon's and its skills' (rev: Power Attack's +12 did not follow)
		amount = roundi(amount * Content.knob(String(from.get_meta("damage_knob"))))
	if amount > 0 and not loss:
		effects.took_damage()  # CA-1: "ends if the target takes damage"
		amount = Generic.redirect(self, amount)  # RD-1: Life Bond
		amount = Generic.guard(self, amount)  # TG-5 D: Mark of Protection, Protective Bond
	amount = _hit_pre(amount, from, loss)
	if amount > 0:
		Hooks.ask("dismount", [self, "damage" if health > amount else "death"])
	_hit_stand(amount)
	if not loss:
		amount = preload("res://bundle.gd").hit_cap(self, amount)  # BU-2 Defiant Was Xinrae
		amount = Generic.damage_dealt(from, amount)  # SN-2: Shadow Form's per-hit cap
		amount = effects.cap_dps(amount)  # PR-3: Angelic Protection
		preload("res://events.gd").emit("damage_taken", self, {amount = amount, by = from, dtype = dtype})  # FX-2 (dtype: the type the skill dealt, "" if unknown)
		Generic.augury_hit(self, amount)  # SN-3: Augury of Death
		if amount > 0 and effects.damage_to_heal(amount):  # SC-1 #19: the next hit heals instead (Reversal of Fortune)
			return
		if amount > 0 and effects.fatal_save(amount):  # HE-2: a "would take fatal damage" save
			return
		if amount > 0:
			effects.low_save(amount)  # HE-3: "the next time damage drops ... below N%"
	var before := health
	health = maxi(health - amount, 0)
	if not loss:
		Generic.damaged(self, amount, from)  # TG-5 D
	_hit_note(by_skill, amount, loss)
	if amount > 0 and health > 0 and not loss:
		_gain_adrenaline_pct(int((before - health) * 100 / max_health))  # RULES.md: 1 per 1% of max health lost
	_hit_report(amount)
	if amount > 0 and not loss and effects.hit_interrupts() and casting_spell():  # CR-2 dazed
		interrupt("dazed, hit")
	preload("res://events.gd").emit("hp", self, {hp = health, max = max_health, delta = -amount, by = from})  # the client shows the number, the flash and the voice
	if health == 0:
		preload("res://bundle.gd").drop(self, "death")  # BU-1
		_die(from)
		return
	_survived(from)


func _immune(_amount: int) -> bool:
	return false  # untouchable, down, god mode


func _hit_pre(amount: int, _from: Node3D, _loss: bool) -> int:
	return amount  # after the shields: who engaged it, a pet's discount


func _hit_stand(_amount: int) -> void:
	pass  # stands or unsits the target


func _hit_note(_by_skill: int, _amount: int, _loss: bool) -> void:
	pass  # the player's damage monitor


func _gain_adrenaline_pct(_pct: int) -> void:
	pass


func _hit_report(_amount: int) -> void:
	pass  # the log line


func _die(_from: Node3D) -> void:
	pass


func _survived(_from: Node3D) -> void:
	pass  # a hit that did not kill: aggro


func casting_spell() -> bool:
	return false


func interrupt(_why: String, _real := true) -> void:
	pass


## S15: the one projectile flight (player and actors): a shape of `kind` (arrow, spear, bolt) goes from the hand to `to` in `fly`
## seconds; `land` runs on arrival, after a knockdown wait. `in_world`: the timer lives in the world, so a shooter freed in flight still lands.
func launch(t: Node3D, to: Vector3, fly: float, kind: String, land: Callable, in_world := false) -> void:
	preload("res://events.gd").emit("spawn", self, {kind = kind, target = t, to = to, seconds = fly})  # the client draws the shape
	var tw: Tween = (get_parent() if in_world else self).create_tween()
	tw.tween_interval(fly)
	var me: WeakRef = weakref(self)
	tw.tween_callback(func():
		var s = me.get_ref()
		if s and s.effects.knock_left() > 0.0:  # KD-5 (wiki "Knockdown"): shot before the shooter was knocked down, it lands when they'd be up
			await s.get_tree().create_timer(s.effects.knock_left(), false).timeout
		land.call())


# The off-hand family (WP-3, WP-5; docs/RULES.md "Off-hand items"): offhand() is the one thing that differs (the player's is what
# Game.me.equipped holds; an actor's is what set_offhand gave it). The slot is dead while the weapon is two-handed or a bundle is held.
var _offhand := {}  # WP-5: a hero's off-hand item (items.json shield or focus; party_ai.gd give_offhand)


func offhand() -> Dictionary:
	return _offhand


func set_offhand(it: Dictionary) -> void:
	_offhand = it


## The weapon record in hand: an actor's `weapon` field ({} = the creature default); the player's weapon() overrides.
func weapon_rec() -> Dictionary:
	var w = get("weapon")
	return w if w is Dictionary else {}


func offhand_active() -> bool:
	if preload("res://bundle.gd").holding(self):
		return false  # BU-1: holding a bundle disables your weapons and their benefits (wiki "Bundle")
	return not offhand().is_empty() and not weapon_rec().get("two_handed", false)


func active_offhand() -> Dictionary:
	## RV-7: the off-hand item that counts now ({} with none or a two-handed weapon).
	return offhand() if offhand_active() else {}


func offhand_armor() -> int:
	## WP-3 (wiki "Shield", WP-2 requirement.gd): an active shield's armor adds to the overall armor rating, lowered when its attribute requirement isn't met.
	var it := offhand()
	if not offhand_active() or it.get("offhand_type") != "shield":
		return 0
	return preload("res://requirement.gd").shield_armor(self, it, int(it.get("armor", 0)))


func offhand_armor_vs(dtype: String) -> int:
	## WP-3: an active shield's "+N armor vs <damage type>" (items.json armor_vs {type: N}).
	var it := offhand()
	if dtype == "" or not offhand_active() or it.get("offhand_type") != "shield":
		return 0
	return int(it.get("armor_vs", {}).get(dtype, 0))


func offhand_energy() -> int:
	## WP-3 (wiki "Focus", WP-2 requirement.gd): an active focus item's energy adds to max energy, lowered when its requirement isn't met.
	var it := offhand()
	if not offhand_active() or it.get("offhand_type") != "focus":
		return 0
	return preload("res://requirement.gd").focus_energy(self, it, int(it.get("energy", 0)))


var weapon_type := ""  # AI-3: an actor's bow / caster / spear (a party member's weapon, "Shoots arrows"); "" = by profession; the player's: unarmed


func swing_kind() -> String:
	## WA-1: the attack clip's weapon type: the weapon in hand's type (wand / staff for a caster, B16), else weapon_type.
	var w := weapon_rec()
	var wt := String(w.get("weapon_type", ""))
	if wt == "caster" and w.get("caster_type"):
		wt = Content.txt(w.caster_type)
	return wt if wt != "" else weapon_type


## The rank a mastery counts at: an actor's own (party_ai attrs meta; creatures 0); the player's combat_rank overrides.
func combat_rank(attr) -> int:
	return int(get_meta("attrs").get(attr, 0)) if has_meta("attrs") else 0


func weapon_hits(w: Dictionary) -> int:
	## Hits per basic attack: the weapon's (1); daggers double strike 2% + 2% per Dagger Mastery rank (SW-1, SW-2; wiki "Daggers", "Dagger Mastery").
	if w.has("double_strike") and Game.roll() < float(w.double_strike) + Content.knob("combat_dagger_double_strike_per_rank") * combat_rank("Dagger Mastery") + effects._boost("double_strike"):  # EM-2b Locust's Fury
		return 2
	return int(w.get("hits", 1))


static func hit_slot() -> String:
	## AR-1: the location a basic attack lands on, by the armor_hit_weight_<slot> knobs (parity chest 3, legs 2, head, hands, feet 1 of 8).
	var w := {chest = 3.0, legs = 2.0, head = 1.0, hands = 1.0, feet = 1.0}
	var total := 0
	for slot in w:
		w[slot] = maxi(0, int(Content.knob("armor_hit_weight_" + slot)))
		total += w[slot]
	if total <= 0:
		return "chest"
	var roll := Game.roll_int(0, total - 1)
	for slot in w:
		roll -= w[slot]
		if roll < 0:
			return slot
	return "chest"


func hit_armor() -> int:
	## AR-1: a basic attack lands on one location (formulas.json armor_hit_location: chest 3/8, legs 2/8, head, hands and feet 1/8 each)
	## and only that piece's armor counts (docs/RULES.md:149: cracked armor, a described bonus, the piece's insignia, a shield). Without
	## pieces (a creature), armor as before. (The elemental bonus waits for typed attacks.)
	if pieces().is_empty():
		return int(get("armor"))
	var slot := hit_slot()
	_hit_piece = ARMOR_SLOTS.find(slot)
	return effects.armor_after(int(pieces().get(slot, _armor)) + Insignias.piece_armor(self, _hit_piece) + offhand_armor())  # DS-3 CR-1; RN-2 the insignia; WP-3 a shield


static func hit_damage(base_min: float, base_max: float, strike_level: float, target_armor: float) -> int:
	## formulas.json damage_armor: base * 2^((strike_level - armor) / 40), rounded.
	return roundi(Game.roll_range(base_min, base_max) * pow(2.0, (strike_level - target_armor) / Content.knob("combat_damage_armor_scale")))


static func weapon_strike_level(attacker_level: int, rank: int) -> float:
	## formulas.json strike_level_weapon: 5 per mastery rank up to (level + 4) / 2, then 2 per rank; rank < 0 = creature (3 x level).
	if rank < 0:
		return Content.knob("combat_strike_per_level_creature") * attacker_level
	var thr := (attacker_level + Content.knob("combat_strike_mastery_cap_offset")) / 2.0
	return Content.knob("combat_strike_per_mastery_rank") * minf(rank, thr) + Content.knob("combat_strike_per_rank_over_cap") * maxf(0.0, rank - thr)


static func crit_chance(attacker_level: int, rank: int, target_level: int) -> float:
	## formulas.json critical_hit_chance (rank = the weapon's mastery attribute; creatures 0).
	var cap := (attacker_level + int(Content.knob("combat_crit_cap_offset"))) / 2
	var e := (Content.knob("combat_crit_level_coef") * attacker_level + Content.knob("combat_crit_rank_coef") * rank \
		+ Content.knob("combat_crit_rank_capped_coef") * mini(rank, cap) - Content.knob("combat_crit_target_level_coef") * target_level \
		- Content.knob("combat_crit_offset")) / Content.knob("combat_crit_scale")
	var per_rank := Content.knob("combat_crit_chance_per_rank")
	return clampf(Content.knob("combat_crit_base_chance") * pow(2.0, e) * (1.0 - Content.knob("combat_crit_rank_damp") * rank) + per_rank * rank, 0.0, 1.0)


static func weapon_hit(base_min: float, base_max: float, strike_level: float, target_armor: float, chance: float,
		crit_armor := 20.0) -> Array:
	## [damage, critical]: a critical hit is the max damage against armor - 20 (formulas.json critical_hit_damage);
	## a scythe's against armor - 5 (SW-1: x1.09 instead of x1.41).
	if Game.roll() < chance:
		return [hit_damage(base_max, base_max, strike_level, target_armor - crit_armor), true]
	return [hit_damage(base_min, base_max, strike_level, target_armor), false]


func effective_crit_chance(t: Node3D, rank: int) -> float:
	## Effective critical hit chance against t at mastery rank: base crit_chance + crit bonus, scaled by attacker crit_ok and target crit_taken.
	var t_mult: float = t.effects.crit_taken() if t.get("effects") != null else 1.0
	return (crit_chance(int(get("level")), maxi(rank, 0), int(t.level)) + preload("res://skills.gd").crit_bonus(self)) * effects.crit_ok() * t_mult


func attack_pen(w: Dictionary, extra_pen := 0.0, with_attack_pen := true) -> float:
	## RV-5: combined armor penetration from weapon, extra source, weapon mods, armor_pen boost, and optional attack_pen.
	var keep: float = (1.0 - float(w.get("armor_penetration", 0.0))) * (1.0 - extra_pen) \
		* (1.0 - preload("res://mods.gd").pen(self)) * (1.0 - effects._boost("armor_pen"))
	if with_attack_pen:
		keep *= (1.0 - effects.attack_pen())
	return 1.0 - keep


func cleave_targets(t: Node3D, w: Dictionary = {}) -> Array:
	## SW-1 / SW-2: a scythe's extra targets: up to cleave-1 living enemies of this attacker
	## other than t, within adjacent_to_target of t and cleave_reach of the attacker.
	var rec := weapon_rec() if w.is_empty() else w
	var cap := int(rec.get("cleave", 1)) - 1
	if cap <= 0:
		return []
	var is_hostile := bool(get("hostile"))
	var pool: Array = (get_tree().get_nodes_in_group("players") + get_tree().get_nodes_in_group("party")) if is_hostile \
		else get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile)
	var out := []
	for a in pool:
		if out.size() >= cap:
			break
		if a != t and a != self and not out.has(a) and a.alive() and a.dist(t) <= Content.knob("adjacent_to_target") \
				and dist(a) <= float(rec.get("cleave_reach", INF)):
			out.append(a)
	return out


static func emit_swing_start(attacker, target, wt, fly: float, hit_in: float) -> void:
	## Emit swing_start for melee or ranged swings with a single canonical event shape.
	preload("res://events.gd").emit("swing_start", attacker, {attacker = attacker, target = target, wt = wt, fly = fly, hit_in = hit_in})


static func emit_attack_hit(attacker, target, skill_id: int, amount: int, crit := false) -> void:
	## FX-2: emit attack_hit to both attacker and target with a single canonical event shape.
	var ev := preload("res://events.gd")
	ev.emit("attack_hit", attacker, {attacker = attacker, target = target, skill_id = skill_id, amount = amount, crit = crit})
	ev.emit("attack_hit", target, {attacker = attacker, target = target, skill_id = skill_id, amount = amount, crit = crit})


static func emit_attack_miss(attacker, target, skill_id: int, blocked := false) -> void:
	## FX-2: emit attack_blocked or attack_miss to both attacker and target with a single canonical event shape.
	var ev := preload("res://events.gd")
	var name := "attack_blocked" if blocked else "attack_miss"
	ev.emit(name, attacker, {attacker = attacker, target = target, skill_id = skill_id})
	ev.emit(name, target, {attacker = attacker, target = target, skill_id = skill_id})
