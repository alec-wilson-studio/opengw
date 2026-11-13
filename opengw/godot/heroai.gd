extends RefCounted
## M1: HeroAI's decision loop ported from Py4GW_Reforged (commit 8aac606, THIRD-PARTY.md), keeping its names and structure: combat.py PrioritizeSkills (the band order), FindCastableSkill, IsReadyToCast,
## GetAppropiateTarget, AreCastConditionsMet (features counted == features met), targeting.py's target rules, interrupt.py's is_interrupt_feasible. Its per-skill table is heroai_table.gd. The Py4GW
## game reads (Agent., Routines., Party.) become reads of our actors; what Py4GW needs a client for (ping, the cast observer's elapsed time) is known directly here (no ping; the target's cast left).
## `ai` is the driver (party_ai.gd or foe_ai.gd): ai.who, ai.skills (skill_user.gd), ai.members(), ai.foe_side().
## One change from the source: a skill that names HasCondition counts as a feature met when the target has any condition (the source counts the feature but never tests it, so those skills never cast).

const Content := preload("res://content.gd")
const Table := preload("res://heroai_table.gd")
const SkillUser := preload("res://skill_user.gd")

const PRIORITIES := [11, 10, 12, 1, 13, 2, 14, 9, 15, 3, 16, 4, 17, 8, 18, 6, 19, 5, 20, 25, 21, 26, 22, 27, 23, 0, 24]  # SkillNature: CustomA, Interrupt, CustomB, Enchantment_Removal, CustomC, Healing, CustomD, Resurrection, ...
const TYPE_ORDER := [26, 6, 28, 25, 27, 19, 22, 11, 9, 3, 15, 12, 7, 4, 21, 5, 10, 20, 14]  # Form, Enchantment, EchoRefrain, WeaponSpell, Chant, Preparation, Ritual, Ward, Well, Stance, Shout, Glyph, Signet, Hex, Trap, Spell, Skill, PetAttack, Attack
const REACTION_MARGIN_S := 0.05  # interrupt.py _DEFAULT_REACTION_MARGIN_MS
const TOUCH := 144.0  # interrupt.py _MELEE_TOUCH_RANGE_GW
const SPELLCAST := 1248.0  # Range.Spellcast
const EARSHOT := 1012.0  # Range.Earshot


static func data(id: int) -> Dictionary:
	## HeroAI's CustomSkill for a skill: the table's block, else an empty CustomSkill (an enemy-targeted offensive skill with no conditions).
	var t: Dictionary = Table.load_all()
	if t.has(id):
		return t[id]
	return {"SkillID": id, "SkillType": 10, "TargetAllegiance": 0, "Nature": 0, "Conditions": Table.conditions_default()}


static func order(ai) -> Array:
	## PrioritizeSkills: the bar's skill ids by nature, then by type, then by combo (dual 3, off-hand 2, lead 1), then the rest.
	var bar: Array = ai.skills.bar.filter(func(id): return int(id) > 0)
	var out := []
	for nat in PRIORITIES:
		for id in bar:
			if not id in out and int(data(int(id)).Nature) == nat:
				out.append(id)
	for ty in TYPE_ORDER:
		for id in bar:
			if not id in out and int(data(int(id)).SkillType) == ty:
				out.append(id)
	for combo in [3, 2, 1]:
		for id in bar:
			if not id in out and int(Content._ref("skills").get(str(id), {}).get("combo", 0)) == combo:
				out.append(id)
	for id in bar:
		if not id in out:
			out.append(id)
	return out


static func is_ooc_skill(id: int) -> bool:
	## IsOOCSkill: out-of-combat flagged, or a heal, hex removal, cleanse, energy buff or resurrection.
	var d := data(id)
	return d.Conditions.IsOutOfCombat or int(d.Nature) in [2, 3, 4, 6, 9]


static func find_castable(ai, ooc := false) -> Array:
	## FindCastableSkill: [skill id, target] of the first castable skill in order, or [0, null].
	for id in order(ai):
		if ai.disabled.has(id) or not ai.skills.ready_to(int(id)):
			continue
		if ooc and not is_ooc_skill(int(id)):
			continue
		var t = target_for(ai, int(id))
		if t == null or not is_instance_valid(t) or not ready_for(ai, int(id), t):
			continue
		return [int(id), t]
	return [0, null]


static func step(ai, ooc := false) -> bool:
	## HandleCombat: cast the first castable skill. True once one is used.
	var r := find_castable(ai, ooc)
	return r[0] > 0 and ai.skills.use(r[0], r[1])


# --- the world, as Py4GW asks for it ---

static func combat_distance(ai) -> float:
	return Content.knob("aggro_range") if ai.foe_side() else SPELLCAST  # get_combat_distance: the scan range


static func enemies(ai, dist: float) -> Array:
	## The living enemies of the driven actor within dist, nearest first.
	var me = ai.who
	var tr = ai.get_tree()
	if not ai.foe_side() and ai.mode == "avoid":
		return []  # a hero in Avoid Combat fights nothing
	var pool: Array
	if ai.foe_side():
		pool = tr.get_nodes_in_group("players") + tr.get_nodes_in_group("party")
	else:
		pool = tr.get_nodes_in_group("actors").filter(func(a): return a.get("hostile") == true and a.visible)
	pool = pool.filter(func(a): return is_instance_valid(a) and a.alive() and me.dist(a) <= dist)
	pool.sort_custom(func(a, b): return me.dist(a) < me.dist(b))
	return pool


static func allies(ai, dist: float, other := false, lacking := 0) -> Array:
	## The driven actor's side alive within dist, lowest health first (SortAlliesByLowestHp); other drops itself, lacking drops those already under that skill (FilterAllyArray).
	var me = ai.who
	var pool: Array = ai.members().filter(func(a): return is_instance_valid(a) and a.alive() and me.dist(a) <= dist and not (other and a == me) and not (lacking > 0 and has_effect(a, lacking)))
	pool.sort_custom(func(a, b): return health(a) < health(b))
	return pool


static func health(a) -> float:
	return float(a.health) / maxf(1.0, float(a.max_health))


static func has_effect(a, id: int) -> bool:
	return a.effects.has_skill(id)


static func condition(a, id: String) -> bool:
	return float(a.effects.conditions.get(id, 0.0)) > 0.0


static func conditioned(a) -> bool:
	return a.effects.conditions.keys().any(func(k): return float(a.effects.conditions[k]) > 0.0)


static func casting_id(a) -> int:
	var su = a.get_node_or_null("Skills")
	return int(su._cast.get("id", 0)) if su != null and su.casting() else 0


static func attacking(a) -> bool:
	return a.get("target") != null or a.get("foe") != null


static func moving(a) -> bool:
	return Vector2(a.velocity.x, a.velocity.z).length() > 0.1


static func is_martial(a) -> bool:
	return preload("res://actor.gd").wearer_profession(a) in [1, 2, 7, 9, 10]


static func attack_kind(a) -> String:
	## An actor's own answer; the player's body by its weapon's reach.
	if a.has_method("attack_kind"):
		return a.attack_kind()
	return "ranged" if a.weapon().range_inches > Content.knob("combat_ranged_min_reach") else "melee"


static func is_melee(a) -> bool:
	return is_martial(a) and attack_kind(a) == "melee"


static func energy(a) -> float:
	return float(a.energy) / maxf(1.0, float(a.max_energy))


static func clustered(pool: Array):
	## TargetClusteredEnemy: the enemy with the most others within earshot of it.
	var best = null
	var most := -1
	for a in pool:
		var n := 0
		for b in pool:
			if a != b and a.dist(b) <= EARSHOT:
				n += 1
		if n > most:
			most = n
			best = a
	return best


static func _first(pool: Array, pred: Callable):
	for a in pool:
		if pred.call(a):
			return a
	return null


static func _group(ai, name: String) -> Array:
	return ai.get_tree().get_nodes_in_group(name).filter(func(a): return is_instance_valid(a) and ai.who.dist(a) <= SPELLCAST)


# --- GetAppropiateTarget ---

static func target_for(ai, id: int):
	var d := data(id)
	var strict: bool = d.Conditions.TargetingStrict
	var me = ai.who
	var dist := combat_distance(ai)
	var foes: Array = enemies(ai, dist)
	var lead = null
	if not ai.foe_side():
		lead = ai.pick_target(ai.leader_target(ai.get_tree().get_first_node_in_group("player")))
	elif me.target != null and is_instance_valid(me.target):
		lead = me.target
	var preferred = lead if lead != null and is_instance_valid(lead) and lead.alive() and me.dist(lead) <= dist else null
	var nearest = foes[0] if not foes.is_empty() else null
	var lowest = _first(allies(ai, SPELLCAST, false, id), func(a): return true)
	var kind := int(d.TargetAllegiance)
	var foe_pred = {1: func(a): return not is_martial(a), 2: func(a): return is_martial(a), 3: func(a): return is_melee(a), 4: func(a): return is_martial(a) and not is_melee(a),
		23: func(a): return attacking(a), 24: func(a): return casting_id(a) > 0,
		25: func(a): return casting_id(a) > 0 and preload("res://generic_skill.gd").is_spell(SkillUser.skill(casting_id(a))),
		37: func(a): return casting_id(a) > 0 and int(data(casting_id(a)).SkillType) in [5, 27], 26: func(a): return health(a) < 0.9, 27: func(a): return conditioned(a),
		28: func(a): return a.effects.hexed(), 30: func(a): return a.effects.enchanted(), 31: func(a): return moving(a), 32: func(a): return a.effects.knocked_down(),
		33: func(a): return condition(a, "bleeding"), 34: func(a): return condition(a, "poisoned"), 35: func(a): return condition(a, "crippled"), 36: func(a): return health(a) >= 0.9,
		42: func(a): return me.dist(a) > 252.0}
	var ally_pred = {6: func(a): return not is_martial(a), 7: func(a): return is_martial(a), 8: func(a): return is_melee(a), 9: func(a): return is_martial(a) and not is_melee(a)}
	var v = null
	if kind == 0:
		v = preferred if preferred != null else nearest
	elif foe_pred.has(kind):
		v = _first(foes, foe_pred[kind])
		v = v if v != null or strict else nearest
	elif kind == 22:
		v = preferred if preferred != null else clustered(foes)
		v = v if v != null or strict else nearest
	elif kind == 5:
		v = lowest
	elif ally_pred.has(kind):
		v = _first(allies(ai, SPELLCAST, false, id), ally_pred[kind])
		v = v if v != null or strict else lowest
	elif kind == 10:
		var others: Array = allies(ai, SPELLCAST, true, id)
		if int(d.Nature) == 6:  # TargetLowestAllyEnergy: an energy buff goes to the other ally lowest on energy, at or under the skill's LessEnergy
			others = others.filter(func(a): return energy(a) <= d.Conditions.LessEnergy)
			others.sort_custom(func(a, b): return energy(a) < energy(b) or (energy(a) == energy(b) and me.dist(a) < me.dist(b)))
		v = _first(others, func(a): return true)
	elif kind == 12 or kind == 39:
		v = me
	elif kind == 11 or kind == 40:
		v = _first(ai.members().filter(func(a): return is_instance_valid(a) and a != me and not a.alive() and me.dist(a) <= SPELLCAST), func(a): return true)
	elif kind == 41:
		v = _first(allies(ai, SPELLCAST, false, id), func(a): return a.effects.hexed())
	elif kind == 15:
		v = _first(_group(ai, "spirits").filter(func(a): return a.alive()), func(a): return true)
	elif kind == 14:
		v = _first(_group(ai, "minions").filter(func(a): return a.alive()), func(a): return true)
	elif kind == 16:
		var pet = me.get("pet")
		v = pet if pet != null and is_instance_valid(pet) and pet.alive() else null
	elif kind == 38:
		v = _first(allies(ai, SPELLCAST, false, id), func(a): return a.effects.has_type(25))
	elif kind == 13 or kind == 21:
		v = _first(_group(ai, "actors").filter(func(a): return not a.alive()), func(a): return true)
	else:
		v = preferred if preferred != null else nearest
	return v


# --- IsReadyToCast and AreCastConditionsMet ---

static func ready_for(ai, id: int, t) -> bool:
	## IsReadyToCast past the cheap checks (SkillUser.ready_to has done recharge, adrenaline, energy, casting): the sacrifice floor, no hex on a spirit, the effect not already on the target, the cast conditions.
	var d := data(id)
	var c: Dictionary = d.Conditions
	if c.SacrificeHealth > 0.0 and int(Content._ref("skills").get(str(id), {}).get("sacrifice", 0)) > 0 and health(ai.who) < c.SacrificeHealth:
		return false
	var tags: Array = preload("res://party_ai.gd").ai_tags(id)
	if ("well" in tags or "minion" in tags) and preload("res://minion.gd").corpse_near(ai.who) == null:
		return false  # the game refuses a corpse skill with no corpse in reach (the client's answer, which HeroAI leans on)
	if int(d.SkillType) == 4 and t.is_in_group("spirits"):
		return false  # hex spells are never cast on spirits
	if int(d.TargetAllegiance) != 39 and has_effect(t, id) and not (int(d.SkillType) == 25 and c.AllowOverlapWeaponSpell):
		return false
	return cast_conditions(ai, id, t, d)


static func cast_conditions(ai, id: int, t, d: Dictionary) -> bool:
	## AreCastConditionsMet: every condition the skill names must hold on the target (features counted == features met).
	var c: Dictionary = d.Conditions
	var me = ai.who
	if int(d.Nature) == 9:
		return not t.alive() and t in ai.members()
	if c.UniqueProperty:
		return unique_property(ai, c)
	var tests := [
		[c.IsAlive, t.alive()], [c.HasCondition, conditioned(t)], [c.HasBleeding, condition(t, "bleeding")], [c.HasBlindness, condition(t, "blind")], [c.HasBurning, condition(t, "burning")],
		[c.HasCrackedArmor, condition(t, "cracked_armor")], [c.HasCrippled, condition(t, "crippled")], [c.HasDazed, condition(t, "dazed")], [c.HasDeepWound, condition(t, "deep_wound")],
		[c.HasDisease, condition(t, "disease")], [c.HasPoison, condition(t, "poisoned")], [c.HasWeakness, condition(t, "weakness")],
		[c.HasWeaponSpell, t.effects.has_type(25)], [c.HasEnchantment, t.effects.enchanted()], [c.HasHex, t.effects.hexed()],
		[c.IsKnockedDown, t.effects.knocked_down()], [c.IsMoving, moving(t)], [c.IsAttacking, attacking(t)],
		[c.LessLife != 0.0, health(t) < c.LessLife], [c.MoreLife != 0.0, health(t) > c.MoreLife],
		[c.LessEnergy != 0.0, (energy(t) < c.LessEnergy) if t in ai.members() else true],
		[c.LessSelfEnergyPercentage > 0.0, energy(me) <= c.LessSelfEnergyPercentage],
		[c.RequiresSpiritInEarshot, _group(ai, "spirits").any(func(s): return s.alive() and me.dist(s) <= EARSHOT)],
	]
	var want := 0
	var got := 0
	for tst in tests:
		if tst[0]:
			want += 1
			got += 1 if tst[1] else 0
	if c.IsCasting:
		want += 1
		var cs := casting_id(t)
		var listed: bool = c.CastingSkillList.is_empty() or cs in c.CastingSkillList
		var at = SkillUser.skill(cs).get("activation_time") if cs > 0 else null
		if cs > 0 and listed and (interrupt_ok(ai, id, t) if int(d.Nature) == 10 else (at != null and float(at) >= 0.25)):
			got += 1
	if c.IsPartyWide:
		want += 1
		var area: float = 4800.0 if c.PartyWideArea == 0 else float(c.PartyWideArea)
		var near: Array = ai.members().filter(func(a): return is_instance_valid(a) and a.alive() and me.dist(a) <= area)
		if not near.is_empty() and near.reduce(func(s, a): return s + health(a), 0.0) / near.size() < c.LessLife:
			got += 1
	if c.EnemyCount != 0:  # a count that is not met refuses the skill outright
		if enemies(ai, c.EnemiesInRange).size() < c.EnemyCount:
			return false
		want += 1
		got += 1
	if c.AlliesInRange != 0:
		if allies(ai, c.AlliesInRangeArea, true).size() < c.AlliesInRange:
			return false
		want += 1
		got += 1
	if c.RequireWeapon != "":
		if not weapon_matches(me, str(c.RequireWeapon)):
			return false
		want += 1
		got += 1
	return want == got


static func weapon_matches(me, required: String) -> bool:
	## _matches_required_weapon: the wielded weapon's type against the table's ("Bow", "Daggers", "Hammer", ...), as an item type name.
	var w = me.weapon() if me.has_method("weapon") else me.get("weapon")
	var ty := Content.txt(w.get("weapon_type", "")).to_lower() if w is Dictionary else str(me.get("weapon_type") if me.get("weapon_type") != null else "").to_lower()
	return ty.trim_suffix("s") == required.to_lower().trim_suffix("s")


static func unique_property(ai, c: Dictionary) -> bool:
	## combat.py tests each UniqueProperty skill by its id; here by what the skill names: LessEnergy tests the caster's energy, LessLife the caster's health, else it may be cast.
	var me = ai.who
	if c.LessEnergy > 0.0:
		return energy(me) < c.LessEnergy
	if c.LessLife > 0.0:
		return health(me) < c.LessLife
	return true


# --- interrupt.py ---

static func interrupt_ok(ai, id: int, t) -> bool:
	## is_interrupt_feasible: the target is casting a timed skill whose cast has more left than ours needs (our activation under our cast multipliers) plus the reaction margin, inside our reach
	## (touch for a melee attack skill, spellcast otherwise).
	var su = t.get_node_or_null("Skills") if is_instance_valid(t) else null
	if su == null or not su.casting():
		return false
	var sk := SkillUser.skill(id)
	var reach := TOUCH if SkillUser.is_attack(sk) and attack_kind(ai.who) == "melee" else SPELLCAST
	if ai.who.dist(t) > reach:
		return false
	var theirs = SkillUser.skill(int(su._cast.get("id", 0))).get("activation_time")
	if theirs == null or float(theirs) <= 0.0:
		return false  # instant: nothing to interrupt
	var at = sk.get("activation_time")
	return float(su._cast.get("left", 0.0)) >= (float(at) if at != null else 0.0) * ai.who.effects.cast_mult() + REACTION_MARGIN_S
