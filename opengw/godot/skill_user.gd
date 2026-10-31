extends Node
## Skills for a character the engine drives (actor.gd: pets, allies): a bar, an energy pool, recharges and casting
## time, and generic effects from each skill's tags (opengw-core/skill_tags.json). PartyAI picks what to use; this
## node checks energy/recharge/range and resolves it. The player's own skills stay in player.gd.

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")

var who  # the actor using the skills
var bar: Array = []  # skill ids
var energy := 0.0
var overcast := 0.0  # EX-1: max energy exhaustion skills have taken away for now (as player.gd)
var _recharge := {}  # id -> seconds left
var _cast := {}  # {id, target, left} while casting
var _after := 0.0  # aftercast left (AC-1)
var uses := {}  # skill id -> times used (tests, and later the party window)
var adrenaline := {}  # adrenal skill id -> points gained (AD-2: the player's rule, skills.gd adrenaline_points)
var _adr_idle := 0.0  # seconds since the last hit landed
var approach := {}  # TR-2: {id, target, left}: walking into touch range for a touch skill (actor.gd walks to walk_goal)
var _gave_up := {}  # TR-2: {id, target, left} after a give-up: that skill on that target is refused for skill_touch_give_up_s


func _init(a, skill_ids: Array) -> void:
	who = a
	bar = skill_ids.map(func(i): return int(i))
	name = "Skills"
	energy = energy_max()


static func cfg() -> Dictionary:
	return Content.value("party_ai", {})


func _creature() -> int:
	## RE-1: a foe's profession (actor.gd creature_profession), 0 for allies and foes without one.
	return int(who.get_meta("creature_profession", 0)) if who != null and who.get("hostile") else 0


func _ally_profession() -> int:
	## EN-2: a hero's or henchman's primary profession (party_ai.gd generated members), 0 for pets, spirits, minions, foes.
	return int(who.get_meta("profession", 0)) if who != null and not who.get("hostile") else 0


func energy_max() -> float:
	## RE-1 (docs/RULES.md "Creature energy"): a foe with a profession has that profession's pool. EN-2: a hero or
	## henchman has the player's pool for its profession (player.gd energy_for, EN-1); others the AI's.
	var p := _creature()
	if p > 0:
		return Content.knob("creature_energy_p%d" % p)
	var a := _ally_profession()
	var S := preload("res://skills.gd")
	var full := float(preload("res://player.gd").energy_for(a)[0] + S.ENERGY_STORAGE * S.primary_rank(who, 6)) if a > 0 else float(cfg().energy_max)  # PA-1 Energy Storage
	var mo_base := full  # MO-2: the boost is on base energy and Energy Storage, not a focus's
	if who != null and who.has_method("offhand_energy"):
		full += who.offhand_energy()  # WP-5: a hero's focus item
	return (who.effects.energy_max_bonus() if who != null and who.get("effects") != null else 0.0) + roundf(full * (100 - who.vit.dp) / 100.0) + roundf(mo_base * who.vit.morale / 100.0) \
		+ (float(preload("res://runes.gd").energy(who) + preload("res://insignias.gd").energy(who)) if who.has_meta("runes") or who.has_meta("insignias") else 0.0) if who != null else full  # DP-2, MO-2, RN-4


func energy_cap() -> float:
	## EX-1: the energy it can have now: its maximum less any overcast (never below 0); WP-4: its weapon's energy.
	return maxf(energy_max() + preload("res://mods.gd").max_energy(who) + preload("res://mods.gd").energy_now(who) + preload("res://bundle.gd").max_energy(who) - overcast, 0.0)  # WP-4d; BU-1


func energy_pips() -> float:
	if _creature() > 0:
		return float(preload("res://actor.gd").CREATURE_PIPS)
	var a := _ally_profession()
	return float(preload("res://player.gd").energy_for(a)[1]) if a > 0 else float(cfg().energy_pips)


static func tags(id: int) -> Dictionary:
	return Content.data("skill_tags").get(str(id), {})


static func skill(id: int) -> Dictionary:
	return preload("res://skills.gd").skill(id)


func rank() -> int:
	return preload("res://skills.gd").rank(who, null)


func cost(sk: Dictionary) -> int:
	return preload("res://skills.gd").effective_energy(who, sk)  # a hero's Expertise (formulas.json expertise)


func scaled(sk: Dictionary, i := 0) -> int:
	return preload("res://skills.gd").scaled(who, sk, i)


func casting() -> bool:
	return not _cast.is_empty()


func ready_to(id: int) -> bool:
	var sk := skill(id)
	return not casting() and _after <= 0.0 and _recharge.get(id, 0.0) <= 0.0 and energy >= float(cost(sk)) \
		and adrenaline.get(id, 0) >= preload("res://skills.gd").adrenaline_points(sk) and not (who.effects.knocked_down() and not preload("res://skills.gd").usable_while_down(sk)) \
		and not (is_attack(sk) and float(who.get("_cooldown") if who.get("_cooldown") != null else 0.0) > 0.0 \
			and not (float(sk.get("activation_time", 0.0) if sk.get("activation_time") != null else 0.0) > 0.0 and who.get("_swinging") == false))  # KD-3; AS-1; AS-2: an attack skill with an activation time skips an attack's second half (wiki "Attack speed")


static func is_attack(sk: Dictionary) -> bool:
	## AS-1: an attack skill (as the player's: the generic "attack" kind, else "attack" in the type); it is the next
	## weapon attack, so it waits for the attack interval and restarts it, like the player's (player.gd _next).
	if sk.get("generic", false):
		return preload("res://generic_skill.gd").kind(sk) == "attack"
	return "attack" in Content.txt(sk.get("type", "")).to_lower()


func gain_adrenaline(points := -1) -> void:
	## A hit landed (actor.gd _strike), or damage taken (points given, RULES.md): every adrenal skill on the bar gains
	## points, up to its cost (as player.gd).
	if not who.effects.boosts.get("no_adrenaline", {}).is_empty():
		return  # EM-2d Soothing Images
	_adr_idle = 0.0
	for id in bar:
		var c: int = preload("res://skills.gd").adrenaline_points(skill(id))
		if c > 0 and _recharge.get(id, 0.0) <= 0.0:  # AD-3: not while recharging (as player.gd)
			adrenaline[id] = mini(adrenaline.get(id, 0) + preload("res://generic_skill.gd").adrenaline_gain(who, points if points >= 0 else preload("res://skills.gd").points_per_hit()), c)  # TG-5 G


func use(id: int, target) -> bool:
	## Start using a skill on a target (a member or a foe). False if not ready or out of range. TR-2: a touch skill out of
	## touch range is true and walks up first (approach); just after giving up on that target, false.
	if not ready_to(id) or target == null or who.dist(target) > Content.range_in("casting", float(cfg().cast_range)):  # RG-1: formulas.json ranges
		return false
	if target != who and Content.touch(id) and not preload("res://game.gd").reaches(who, target, Content.range_in("touch", 144.0)):
		if _gave_up.get("id") == id and _gave_up.get("target") == target:
			return false  # TR-2: just gave up on reaching it: other skills (or targets) first
		if approach.get("id") != id or approach.get("target") != target:  # TR-2: walk up first, then use it
			approach = {id = id, target = target, left = Content.knob("skill_touch_give_up_s")}
			print("opengw party: %s walks up to %s for %s (touch)" % [who.display_name, _name(target), skill(id).get("name", str(id))])
		return true
	var sk := skill(id)
	if preload("res://well.gd").silenced(who, sk):
		return false  # NW-2: a well keeps its shouts and chants off
	if preload("res://generic_skill.gd").cannot_use(who, sk, target) != "":
		return false  # CA-1: a "cannot ..." effect, or a target that can't be the target of spells
	if preload("res://generic_skill.gd").kind(sk) == "minion" and preload("res://minion.gd").refusal(who, sk):
		return false  # MN-1: nothing to animate (MN-4: or at its minion cap)
	uses[id] = uses.get(id, 0) + 1
	energy -= float(cost(sk))
	preload("res://generic_skill.gd").self_disable(who, id, preload("res://skills.gd").rank(who, sk.get("attribute")))  # SC-6
	var Glyph := preload("res://glyph.gd")  # GY-1
	var oc: int = 0 if Glyph.no_overcast(who, sk) else preload("res://spirit.gd").extra_overcast(who, preload("res://skills.gd").overcast(sk))  # GY-1 Glyph of Energy; NR-1 Equinox
	if oc > 0:  # EX-1: exhaustion, from the start of the activation (as player.gd)
		overcast += oc
		energy = minf(energy, energy_cap())
		print("opengw party: %s: %s exhaustion, %d overcast (max energy %.0f of %.0f)" % [who.display_name, sk.get("name", str(id)), oc, energy_cap(), energy_max()])
	preload("res://skills.gd").sacrifice(who, sk)  # HS-1: its health cost, once it activates
	preload("res://generic_skill.gd").used_skill(who, id)  # PR-1: a "next time you use a ..." charge
	preload("res://events.gd").emit("cast_start", who, {skill_id = id, target = target})  # FX-2
	var adr: int = adrenaline.get(id, 0)
	if adrenaline.has(id):
		adrenaline[id] = 0  # using it spends all of its adrenaline
		for k in adrenaline:  # RULES.md: and every other adrenal skill loses one strike
			adrenaline[k] = maxi(adrenaline[k] - preload("res://skills.gd").points_per_hit(), 0)
	_recharge[id] = float(sk.recharge_time) if sk.get("recharge_time") != null else 0.0
	_recharge[id] = preload("res://skills.gd").fast_recharge(who, sk, _recharge[id])  # PA-1 Fast Casting
	_recharge[id] = preload("res://generic_skill.gd").near_spirit_recharge(who, sk, _recharge[id])  # RT-2 Ghostly Haste
	preload("res://generic_skill.gd").next_attr_start(who, sk)  # RT-2b Ritual Lord
	_recharge[id] = Glyph.recharge(who, sk, _recharge[id], Content.knob("skill_halved_recharge_mult") if preload("res://mods.gd").halves_recharge(who, sk) else 1.0)  # GY-1; WP-4 halving; RC-1 cap
	_recharge[id] = preload("res://cost_mod.gd").recharge(who, sk, _recharge[id])  # SC-1 #24
	_recharge[id] = preload("res://generic_skill.gd").next_recharge(who, id, _recharge[id])  # NT-1
	_recharge[id] = preload("res://generic_skill.gd").morale_lock(who, id, _recharge[id])  # MO-4
	var act = sk.get("activation_time")
	_cast = {id = id, target = target, left = float(act if act != null else 0.0), steady = Glyph.steady(who, sk)}
	if preload("res://generic_skill.gd").is_spell(sk) and not _cast.steady:  # GY-1 Concentration
		_cast.left *= who.effects.cast_mult()  # CR-1 dazed
	if who.effects.skill_type(id) == preload("res://skills.gd").SIGNET_TYPE:
		_cast.left *= who.effects.signet_mult()  # EL-2: Rust
	_cast.left *= preload("res://skills.gd").cast_mult(who, sk, target)  # PA-1 Fast Casting; EM-1 the target's
	_cast.left *= Content.knob("skill_halved_cast_mult") if preload("res://mods.gd").halves_cast(who, sk) else 1.0  # WP-4
	_cast.left = Glyph.cast_time(who, sk, _cast.left)  # GY-1 Sacrifice, Essence
	_cast.left = preload("res://cost_mod.gd").cast_time(who, sk, _cast.left)  # SC-1 #24
	Glyph.cast_start(who, sk)  # GY-1
	preload("res://cost_mod.gd").cast_start(who, sk)  # SC-1 #24
	preload("res://generic_skill.gd").attuned_use(who, sk)  # TG-3: attunements
	var tt := int(sk.get("target_type", 0))  # TG-2: a skill that targets a foe (5) or an ally (3), and that target
	who.effects.on_action(["skill", "id:%d" % id] + (["spell"] if preload("res://generic_skill.gd").is_spell(sk) else []) + (["attack"] if is_attack(sk) else [])
		+ (["skill_foe"] if tt == 5 else (["skill_ally"] if tt == 3 else [])) + (["ally_attr:" + Content.txt(sk.get("attribute", "")).to_lower()] if tt == 3 and sk.get("attribute") != null else []) + preload("res://generic_skill.gd").use_kinds(sk), target)  # TG-1; TG-5 B
	preload("res://actor.gd").skill_aggro(who, target, _cast.left)  # AG-2: an ally's cast on a foe aggroes it
	preload("res://mods.gd").attr_roll(who, sk)  # WP-4d
	if tt == 5 and target != null and is_instance_valid(target) and target.get("effects") != null and int(sk.get("profession", 0)) == 5 and preload("res://generic_skill.gd").kind(sk) != "hex":
		target.effects.on_action(["mesmer_target"], who)  # TG-5 H: Mind Wrack
	if is_attack(sk) and who.get("_cooldown") != null:  # AS-1: it takes the place of the next weapon attack
		# RULES.md attack skills: an activation replaces the weapon's attack time, both scaled by attack speed; the
		# hit lands halfway through it
		var mult: float = who.effects.attack_interval_mult()
		who._cooldown = (_cast.left if _cast.left > 0.0 else float(who.get("attack_interval"))) * mult
		_cast.left *= mult * 0.5
	print("opengw party: %s uses %s on %s (energy %.0f%s)" % [who.display_name, sk.get("name", str(id)), _name(target), energy,
		", adrenaline %d points spent" % adr if adr else ""])
	preload("res://skillmon.gd").started(who, id, _cast.left)  # CL-1 skill monitor
	if _cast.left <= 0.0:
		_finish()
	return true


func walk_goal() -> Vector3:
	## TR-2: where the actor walks while closing in for a touch skill, else Vector3.INF.
	return approach.target.global_position if approach and is_instance_valid(approach.target) else Vector3.INF


func cancel(why: String) -> void:
	## UI-L3: stop what it is activating (a forced skill's order, as the player's turn-around cancel: player.gd); the
	## energy and recharge spent at its start stay spent, as an interrupt's (GUESS: wiki "Hero" says only "cancel").
	if casting():
		print("opengw party: %s cancels %s (%s)" % [who.display_name, skill(_cast.id).get("name", ""), why])
		_cast = {}
		preload("res://skillmon.gd").ended(who, "")  # CL-1: cancelled
		preload("res://glyph.gd").cancelled(who)  # GY-1


func interrupt(why: String, real := true) -> void:
	if real and casting() and _cast.get("nx_steady", false):  # NX-2: Song of Concentration (any skill)
		print("opengw party: %s's %s can't be interrupted (%s): its next-skill charge" % [who.display_name, skill(_cast.id).get("name", ""), why])
		return
	if real and casting() and preload("res://generic_skill.gd").pay_steady(who):
		return  # TG-5 E: Mantra of Resolve / Pious Concentration paid for it
	if real and casting() and _cast.get("steady", false):  # RV-4: Concentration stops interrupts only
		print("opengw party: %s's %s can't be interrupted (%s): Glyph of Concentration" % [who.display_name, skill(_cast.id).get("name", ""), why])
		return
	if casting() and real and not who.effects.boosts.get("interrupt_recharge", {}).is_empty() and preload("res://generic_skill.gd").is_spell(skill(_cast.id)):
		_recharge[_cast.id] = 0.0  # EM-2 Persistence of Memory: "that spell is instantly recharged"
		print("opengw skills: %s's %s recharged at once (Persistence of Memory)" % [who.display_name, skill(_cast.id).get("name", "")])
	if casting():  # IR-1 (wiki "Interrupt"): it ends; its recharge (started when it began) runs on
		print("opengw party: %s's %s interrupted (%s), recharging %.0f s" % [who.display_name, skill(_cast.id).get("name", ""), why,
			_recharge.get(_cast.id, 0.0)])
		_cast = {}
		preload("res://skillmon.gd").ended(who, "interrupted")  # CL-1
		preload("res://glyph.gd").cancelled(who)  # GY-1


func _finish() -> void:
	var id: int = _cast.id
	var t = _cast.target
	_cast = {}
	preload("res://skillmon.gd").ended(who, "completed")  # CL-1
	if is_instance_valid(t):
		preload("res://glyph.gd").before_finish(who, skill(id), t)  # GY-1 Immolation, Restoration
		preload("res://skills.gd").finish(who, id, t)  # the one resolver, same as the player's
	preload("res://generic_skill.gd").next_attr_end(who, id)  # RT-2b
	preload("res://glyph.gd").after_finish(who, skill(id), t)  # GY-1: the charge is used (GY-2: not on a target that died)
	who.effects.on_action(["skill_done"])  # GP-2 Panic: "successfully uses a skill" (the use completed)
	preload("res://generic_skill.gd").auspicious_after(who, id)  # EM-2e
	who.set_meta("attr_plus", "")  # WP-4d
	_after = preload("res://skills.gd").aftercast(skill(id))
	if who.get("_cooldown") != null:
		who._cooldown = maxf(who._cooldown, _after)  # no basic attack during it either

func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec() if Game.prof_on else 0
	_su_tick(dt)
	if Game.prof_on:
		Game.lap("skills", t0)


func _su_tick(dt: float) -> void:
	_adr_idle += dt
	_after = maxf(_after - dt, 0.0)
	overcast = maxf(overcast - dt / Content.knob("energy_overcast_recovery_s"), 0.0)  # EX-1: 1 back per 3 s, alive or dead
	if not who.alive():  # formulas.json death: a dead member loses its energy and regains none until it gets up
		energy = 0.0
		adrenaline.clear()
	else:
		energy = clampf(energy + preload("res://generic_skill.gd").upkeep(who, energy, energy_pips() + who.effects.energy_regen() + preload("res://mods.gd").energy_pips(who), dt) / Content.knob("energy_pip_interval_s") * dt, 0.0,
			energy_cap())  # 1 pip = 1 energy per 3 s; UK-1: less upkeep
	if _adr_idle > Content.knob("adrenaline_drain_after_s"):
		adrenaline.clear()  # out of the fight: drains (as player.gd)
	for k in _recharge:
		_recharge[k] = maxf(_recharge[k] - dt, 0.0)
		if _recharge[k] > 0.0 and adrenaline.get(k, 0) > 0:
			adrenaline[k] = 0  # AD-3: a recharging adrenal skill holds no adrenaline (as player.gd)
	if _gave_up:
		_gave_up.left -= dt
		if _gave_up.left <= 0.0:
			_gave_up = {}
	if approach:
		approach.left -= dt
		var t = approach.target
		if not who.alive() or not is_instance_valid(t) or t.alive() == ("resurrect" in preload("res://skills.gd").purpose(approach.id, [])) \
				or approach.left <= 0.0:  # RV-T: a resurrect's target is dead, every other's alive
			print("opengw party: %s gives up walking to %s for %s" % [who.display_name, _name(t) if is_instance_valid(t) else "a gone target",
				skill(approach.id).get("name", str(approach.id))])
			_gave_up = {id = approach.id, target = t, left = Content.knob("skill_touch_give_up_s")}
			approach = {}
		elif preload("res://game.gd").reaches(who, t, Content.range_in("touch", 144.0)):
			var id: int = approach.id
			approach = {}
			use(id, t)  # checks readiness again
	if casting():
		if not who.alive() or who.effects.knocked_down():
			interrupt("down", false)  # RV-4: not an interrupt
			return
		_cast.left -= dt
		if _cast.left <= 0.0:
			_finish()


static func _name(t) -> String:
	return Content.txt(t.get("display_name")) if t.get("display_name") else "the player"
