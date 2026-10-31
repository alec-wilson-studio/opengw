## The one skill resolver (foil engine review 2): what a skill does when its cast finishes, for any caster (the player,
## an ally or pet run by PartyAI, a played character). Hand-written effects by id for the skills opengw-core describes in
## detail; anything else gets its approximate effect from the client exe skill table (generic_skill.gd). Who casts only
## changes the rank: the player's attributes, an AI character's level (constants.json ai_rank_per_level).
## Choosing WHAT to cast stays with the caster (input for the player, PartyAI's tags for allies).

const Fx := preload("res://fx.gd")  # FX-1
const Content := preload("res://content.gd")
const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import
const Generic := preload("res://generic_skill.gd")
## WB-1 (docs/RULES.md weapon-requirement bits, RE-1): a skill table weapon_req bit per weapon, and 185 = any melee
## (axe, daggers, hammer, scythe, sword). Overrides the core constants weapon_bits guess (core stays as it is).
const WEAPON_REQ_BITS := {"axe": 1, "bow": 2, "daggers": 8, "hammer": 16, "scythe": 32, "spear": 64, "sword": 128}
const ANY_MELEE := 185
## The bits each engine weapon type (items.json weapon_type) satisfies; the stand-in "melee" weapon counts as an axe,
## a hammer or a sword (145).
const HELD_BITS := {"axe": 1, "bow": 2, "daggers": 8, "hammer": 16, "scythe": 32, "spear": 64, "sword": 128, "melee": 145}  # hammer: SW-1; axe, sword: WP-1


static func professions_of(who) -> Array:
	## T6: the professions who holds (primary, then secondary); [] = none known (pets, spirits, minions, a foe without one).
	if who.has_meta("profession"):
		return [int(who.get_meta("profession")), int(who.get_meta("secondary", 0))]  # a hero, henchman or played character
	if who.has_meta("creature_profession"):
		return [int(who.get_meta("creature_profession")), int(who.get_meta("creature_profession2", 0))]
	return Game.professions() if who.is_in_group("player") else []


static func profession_ok(who, sk: Dictionary) -> bool:
	## T6 (rule shape OBSERVED, field = the skill's profession INFERRED; client rule: skill record profession 0 is exempt, else it must be the primary or the secondary; 3 = neither,
	## 4 = no profession): same for every side. A skill on the bar that fails is unusable and greyed (INFERRED: the client's
	## block/grey step is not in the dump). A holder with no profession known is not judged (GUESSED).
	var pr = sk.get("profession", 0)  # hand records (opengw-core/skills.json) name it, the cache numbers it
	var need: int = load("res://actor.gd").profession_of(pr) if pr is String else int(pr) if pr is int or pr is float else 0
	if need == 0:
		return true
	var have := professions_of(who)
	return have.is_empty() or have.has(need)


static func weapon_bits() -> Dictionary:
	## WB-1: weapon type -> the weapon_req bits it satisfies.
	return HELD_BITS


static func weapon_req_names(wr: int) -> Array:
	## WB-1: what a weapon requirement asks for, in words ("a melee weapon" for all of 185, then any other bits).
	var names := []
	if wr & ANY_MELEE == ANY_MELEE:
		names.append("a melee weapon")
		wr &= ~ANY_MELEE
	for w in WEAPON_REQ_BITS:
		if wr & int(WEAPON_REQ_BITS[w]):
			names.append(w if w == "daggers" else ("an %s" if w[0] in "aeiou" else "a %s") % w)
	return names


static func def(id: int) -> Dictionary:
	## The skill's record (res://skills/*.json and enabled modules' skills.json; skill_defs.gd), or {} when it has none.
	return preload("res://skill_defs.gd").record(id)


static func skill(id: int) -> Dictionary:
	## opengw-core's record (skills.json), else one built from the client exe table (Content.file_skill); {} if unknown.
	for s in Content.data("skills"):
		if int(s.id) == id:
			return s
	return Content.file_skill(id)


static func purpose(id: int, none = null):
	## AT-2: what the client skill table says the skill is for (skills.json purpose: RULES.md +32, +24 bit 12), or
	## `none` when the cache predates it (VERSION 56) or the skill isn't in the table.
	var s = Content._ref("skills").get(str(id))
	if s is Dictionary and s.get("purpose") is Array and Content.value("resurrect_purpose_extra", []).any(func(x): return int(x) == id) and not "resurrect" in s.purpose:
		return s.purpose + ["resurrect"]  # B1-7: the table's purpose bit is empty for the base game's early resurrection signet (its target byte says a dead ally)
	return s.purpose if s is Dictionary and s.get("purpose") is Array else none


static func signet_fast_casting(caster, id: int) -> bool:
	## EM-2d Symbolic Celerity: while it's on you, a signet you use takes its rank from Fast Casting (ME-2's attr_cast,
	## removed after the signet resolves). -> whether it applies.
	if caster == null or not is_instance_valid(caster) or caster.get("effects") == null or int(skill(id).get("type", -1)) != SIGNET_TYPE \
			or caster.effects.boosts.get("signet_fc", {}).is_empty():
		return false
	caster.set_meta("attr_cast", {from = Content.txt(skill(id).get("attribute", "")), to = "Fast Casting"})
	return true


static func _attr_swap_start(caster, id: int) -> bool:
	## ME-2: a pending "next spell uses <attribute>" (meta attr_next_spell {attr, until}) turns this spell's rank to that
	## attribute for its resolution (meta attr_cast {from, to}); the charge is used up. -> whether it applies.
	if caster == null or not is_instance_valid(caster) or not caster.has_meta("attr_next_spell"):
		return false
	var n: Dictionary = caster.get_meta("attr_next_spell")
	if preload("res://actor.gd").game_s() > float(n.until):
		caster.remove_meta("attr_next_spell")
		return false
	var sk := skill(id)
	if not Generic.is_spell(sk):
		return false
	caster.remove_meta("attr_next_spell")
	caster.set_meta("attr_cast", {from = Content.txt(sk.get("attribute", "")), to = String(n.attr)})
	print("opengw skills: %s uses %s as its attribute (ME-2)" % [sk.get("name", str(id)), n.attr])
	return true


static func rank(caster, attr) -> int:
	if caster != null and is_instance_valid(caster) and caster.get("effects") != null and not caster.effects.boosts.get("attrs_zero", {}).is_empty():
		return 0  # EM-1d Wail of Doom: "all of target foe's attributes are set to 0"
	if caster != null and is_instance_valid(caster) and caster.has_meta("attr_cast") and Content.txt(attr) == Content.txt(caster.get_meta("attr_cast").from):
		attr = caster.get_meta("attr_cast").to  # ME-2: this spell's rank from the swapped-in attribute
	var r := _rank(caster, attr) + preload("res://glyph.gd").attr_bonus(caster, attr) + preload("res://mods.gd").attr_plus(caster, attr)  # GY-1: Elemental Power, Energy; WP-4d
	if caster != null and is_instance_valid(caster) and (caster.has_method("gain_xp") or caster.has_meta("runes")):
		r += preload("res://runes.gd").attr_bonus(attr, caster)  # RN-1: your armor's best rune for it; RN-4 a hero's
		if caster.has_method("gain_xp") and attr != null and Content.txt(caster.worn("head").get("attribute_plus", "")) == Content.txt(attr):  # a skill with no attribute (skill 396): none
			r += 1  # AR-4 (wiki "Attribute bonus"): your headgear's inherent +1 (stacks with a rune)
	if caster != null and is_instance_valid(caster) and caster.get("effects") != null:
		r += caster.effects.attr_bonus(attr)  # TG-4d: Awaken the Blood
		r += Generic.next_attr_bonus(caster, attr)  # RT-2b: Ritual Lord
		r = roundi(r * (1.0 + caster.effects.attr_pct(attr)))  # TG-4d: Mantra of Celerity (rounding: GUESSES)
	return r


static func _rank(caster, attr) -> int:
	var pen: int = caster.effects.attr_penalty() if caster != null and caster.get("effects") != null else 0  # CR-1 weakness
	if caster != null and caster.has_method("gain_xp"):  # the player character: its attributes
		return maxi(0, int(Game.me.attrs.get(attr, 0)) + pen)  # null attribute (skill 396) = 0
	if caster != null and caster.has_meta("attrs"):  # a hero's own ranks (party_ai.gd)
		return maxi(0, int(caster.get_meta("attrs").get(attr, 0)) + pen)
	var lvl: int = int(caster.level) if caster != null else 0
	return maxi(0, mini(12, roundi(lvl * Content.knob("ai_rank_per_level"))) + pen)


static func scaled_at(sk: Dictionary, r: int, i := 0) -> int:
	## Skill number i at rank r: linear through r0 and r12, .5 rounds down as in the progression tables.
	if sk.get("scaling", []).size() <= i:
		return 0
	return ceili(lerpf(sk.scaling[i].r0, sk.scaling[i].r12, r / 12.0) - 0.5)


static func scaled(caster, sk: Dictionary, i := 0) -> int:
	return scaled_at(sk, rank(caster, sk.get("attribute")), i)


static func expertise_applies(sk: Dictionary) -> bool:
	## formulas.json expertise: attacks, rituals, touch skills and Ranger skills. opengw-core records say so in words; the
	## client exe table only gives a profession number (2 = Ranger) and the type numbers generic_skills maps to "attack".
	## (Touch skills are not marked in either; they get no discount here.)
	if sk.get("generic", false):
		return int(sk.get("profession", 0)) == 2 or Generic.kind(sk) == "attack"
	var t := Content.txt(sk.get("type", "")).to_lower()
	return Content.txt(sk.get("profession", "")) == "Ranger" or "attack" in t or "ritual" in t


static func effective_energy(caster, sk: Dictionary) -> int:
	var c := maxi(0, _effective_energy(caster, sk) - preload("res://glyph.gd").cost_less(caster, sk))  # GY-1: Glyph of (Lesser) Energy
	if caster == null:
		return c
	return preload("res://spirit.gd").cost(caster, sk, preload("res://cost_mod.gd").cost(caster, sk, c))  # SC-1 #24; NR-1 nature spirits


static func _effective_energy(caster, sk: Dictionary) -> int:
	## A skill's energy cost for this caster (the HUD tooltip shows it): base cost less 4% per Expertise rank where it applies (formulas.json
	## expertise). Only the player and heroes have attribute ranks; other AI characters pay the base cost.
	var base := int(sk.energy_cost) if sk.get("energy_cost") != null else 0
	var my := primary_rank(caster, 10)  # PA-1 Mysticism: dervish enchantments cost 4% less per rank
	if my > 0 and int(sk.get("profession", 0)) == 10 and int(sk.get("type", -1)) == ENCHANTMENT_TYPE:
		base = roundi(base * (1.0 - Content.knob("skill_enchant_cost_per_rank") * my))
	var ranked: bool = caster != null and (caster.has_method("gain_xp") or caster.has_meta("attrs"))
	if not ranked or not expertise_applies(sk):
		return base
	return roundi(base * (1.0 - Content.knob("skill_expertise_cost_per_rank") * rank(caster, "Expertise")))


static func overcast(sk: Dictionary) -> int:
	## EX-1 (docs/RULES.md "Overcast"): an exhaustion skill's overcast, taken off the user's maximum energy at the start
	## of its activation (an interrupted one still counts); it comes back at 1 per 3 s, alive or dead, and is gone on
	## travel (the scene reloads). 0 for other skills.
	return int(sk.get("overcast", Content.file_skill(int(sk.id)).get("overcast", 0) if sk.has("id") else 0))


static func sacrifice(who, sk: Dictionary) -> int:
	## HS-1 (docs/RULES.md): a skill with a health sacrifice costs that percent of the user's maximum health once it
	## activates. It is health loss, not damage: no armor or reduction, no floater; if the user hasn't that much
	## health, the skill still goes and the user dies. Returns the health taken.
	var pct := int(sk.get("sacrifice", Content.file_skill(int(sk.id)).get("sacrifice", 0) if sk.has("id") else 0))  # core records: the table's
	if pct <= 0 or who == null or not who.alive():
		return 0
	var more := 0.0
	if who.get("effects") != null:
		for id in who.effects.boosts.get("sacrifice_more", {}):
			more += float(who.effects.boosts.sacrifice_more[id][0])  # TG-4d Awaken the Blood: "50% more"
	var cost := roundi(float(who.max_health) * pct / 100.0 * (1.0 + more / 100.0))
	if who.get("effects") != null and not who.effects.boosts.get("sacrifice_twice", {}).is_empty():
		cost = roundi(cost * Content.knob("skill_sacrifice_twice_mult"))  # EM-1d Scourge Sacrifice
	if who.get("effects") != null:
		who.effects.on_action(["sacrifice"])  # TG-4: "whenever target ally sacrifices health" (Dark Aura)
	if who.health > cost:
		who.health -= cost
		print("opengw skills: %s: sacrifices %d health (%d%% of %d) -> %d" % [sk.get("name", "?"), cost, pct, who.max_health, who.health])
	else:
		print("opengw skills: %s: sacrifices %d health (%d%% of %d) with %d left: dies" % [sk.get("name", "?"), cost, pct, who.max_health, who.health])
		Fx.damage(who, who.health, null)
	return cost


## PA-1 primary attributes (docs/RULES.md "Primary attributes", public tables; per-rank numbers as named constants).
const SIGNET_TYPE := 7  # the skill table's signet type
const ENERGY_STORAGE := 3  # max energy per rank
const WEAPON_SPELL_TYPE := 25  # the skill table's weapon spell type
const ENCHANTMENT_TYPE := 6  # the skill table's enchantment type
const SHOUT_TYPES := [15, 27]  # the skill table's shout and chant types


static func leadership(caster, sk: Dictionary, allies: int) -> void:
	## PA-1 Leadership (profession 9): a shout or chant gives 2 energy per ally it reached, at most 1 per 2 ranks.
	var r := primary_rank(caster, 9)
	if r <= 0 or allies <= 0 or not int(sk.get("type", -1)) in SHOUT_TYPES:
		return
	var n := mini(int(Content.knob("skill_leadership_per_ally")) * allies, int(r / Content.knob("skill_shout_ranks_per_energy")))
	var su = caster.get_node_or_null("Skills")
	if su != null:
		su.energy = minf(su.energy + n, su.energy_cap())
	elif caster.has_method("energy_cap"):
		caster.energy = minf(caster.energy + n, caster.energy_cap())
	print("opengw skills: Leadership: %s gains %d energy (%d allies)" % [_name(caster), n, allies])


static func mysticism_armor(who) -> int:
	## PA-1 Mysticism (profession 10): +1 armor per rank while enchanted (an approximate enchantment: a positive skill
	## source on its effects).
	var r := primary_rank(who, 10)
	if r <= 0 or who.get("effects") == null:
		return 0
	var src: Dictionary = who.effects.sources
	return int(Content.knob("skill_mysticism_armor_per_rank")) * r if src.keys().any(func(k): return k is int and int(src[k]) > 0) else 0


static func crit_bonus(caster) -> float:
	## PA-1 Critical Strikes (profession 7): +1% critical hit chance per rank.
	return Content.knob("skill_crit_chance_per_rank") * primary_rank(caster, 7)


static func on_crit(caster, target = null) -> void:
	## PA-1 Critical Strikes: a critical hit gives 1 / 2 / 3 / 4 energy at ranks 3-7 / 8-12 / 13-17 / 18+. target: the
	## foe it struck (AS-1: Dark Apostasy's "from your target").
	if caster != null and caster.get("effects") != null:
		caster.effects.on_action(["crit"], target)  # TG-2: "whenever you score a critical hit"
	var r := primary_rank(caster, 7)
	var tiers := [[Content.knob("skill_crit_tier1_from_rank"), Content.knob("skill_crit_tier1_energy")],
		[Content.knob("skill_crit_tier2_from_rank"), Content.knob("skill_crit_tier2_energy")],
		[Content.knob("skill_crit_tier3_from_rank"), Content.knob("skill_crit_tier3_energy")],
		[Content.knob("skill_crit_tier4_from_rank"), Content.knob("skill_crit_tier4_energy")]]
	for t in tiers:
		if r >= int(t[0]):
			var su = caster.get_node_or_null("Skills")
			if su != null:
				su.energy = minf(su.energy + int(t[1]), su.energy_cap())
			elif caster.has_method("energy_cap"):
				caster.energy = minf(caster.energy + int(t[1]), caster.energy_cap())
			print("opengw skills: Critical Strikes: %s gains %d energy" % [_name(caster), int(t[1])])
			return


static func is_attack_skill(sk: Dictionary) -> bool:
	## An attack skill by the skill table's type (the kinds map's attack types), hand-written ones included.
	return String(Generic.cfg().get("kinds", {}).get(str(int(sk.get("type", -1))), "")) == "attack"


static func strength_pen(caster, sk: Dictionary) -> float:
	## PA-1 Strength (profession 1): an attack skill ignores 1% of the target's armor per rank.
	return Content.knob("skill_armor_pen_per_rank") * primary_rank(caster, 1) if not sk.is_empty() and is_attack_skill(sk) else 0.0


static func spawning_mult(caster) -> float:
	## PA-1 Spawning Power (profession 8): +4% per rank.
	return 1.0 + Content.knob("skill_spawning_power_per_rank") * primary_rank(caster, 8)


static func primary_rank(caster, prof: int) -> int:
	## PA-1: the caster's rank in profession prof's primary attribute (the attribute table's primary, by profession, so
	## no names here), when prof is the caster's primary profession (you: Game.profession(); a hero: its profession);
	## 0 otherwise (henchmen, foes, pets: no ranks).
	if caster == null:
		return 0
	var own := 0
	if caster.has_method("gain_xp"):
		own = Game.profession()
	elif caster.has_meta("attrs"):
		own = int(caster.get_meta("profession", 0))
	if own != prof:
		return 0
	var a: Array = Content.attributes(prof)
	return rank(caster, a[0]) if not a.is_empty() else 0


static func soul_reaping(dead) -> void:
	## PA-1 Soul Reaping (profession 4): a non-spirit creature's death gives every necromancer within spirit range
	## (formulas.json ranges, 2512) 1 energy per rank, at most 3 times per 15 s each. Called where anything dies.
	if dead == null or dead.is_in_group("spirits"):
		return
	var reach := Content.range_in("spirit", 2512.0)
	var window := Content.knob("skill_death_energy_window_s")
	var gain := int(Content.knob("skill_death_energy_per_rank"))
	var most := int(Content.knob("skill_death_energy_max_per_window"))
	var now := float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second  # game time (QA: not wall time)
	for who in preload("res://generic_skill.gd").everyone(dead.get_tree()):
		if not is_instance_valid(who) or who == dead or not who.alive() or who.dist(dead) > reach:
			continue
		var r := primary_rank(who, 4)
		if r <= 0:
			continue
		var times: Array = who.get_meta("soul_reaping", []).filter(func(t): return now - float(t) < window)
		if times.size() >= most:
			continue
		times.append(now)
		who.set_meta("soul_reaping", times)
		var su = who.get_node_or_null("Skills")
		if su != null:
			su.energy = minf(su.energy + gain * r, su.energy_cap())
		else:
			who.energy = minf(who.energy + gain * r, who.energy_cap())
		print("opengw skills: Soul Reaping: %s gains %d energy (%d of %d in %.0f s)" % [_name(who), gain * r, times.size(),
			most, window])


static func target_cast_mult(caster, sk: Dictionary, target) -> float:
	## EM-1 (each skill's own text): Accelerated Growth ("your spells that target corpses and summoned creatures cast N%
	## faster": a spell that exploits a corpse, or one cast on a minion or spirit); "Help!" ("other allies' spells
	## targeting that ally cast N% faster": the ally's boost, a spell from someone else).
	if not Generic.is_spell(sk):
		return 1.0
	var m := 1.0
	var fx = caster.get("effects") if caster != null and is_instance_valid(caster) else null
	if fx != null and not fx.boosts.get("summon_cast", {}).is_empty():
		var on_summon: bool = target != null and is_instance_valid(target) and (target.is_in_group("minions") or target.is_in_group("spirits"))
		if on_summon or preload("res://desc_rules.gd").exploits_corpse(int(sk.get("id", 0))):
			m *= 1.0 - float(fx.boosts.summon_cast.values().map(func(v): return float(v[0])).max())
	if target != null and is_instance_valid(target) and target != caster and target.get("effects") != null \
			and not target.effects.boosts.get("helped_cast", {}).is_empty() and (target.get("hostile") == true) == (caster.get("hostile") == true):
		m *= 1.0 - float(target.effects.boosts.helped_cast.values().map(func(v): return float(v[0])).max())
	return m


static func cast_mult(caster, sk: Dictionary, target = null) -> float:
	## NR-2 Nature's Renewal: enchantments and hexes cast by a creature in its range take twice as long.
	var m := _cast_mult(caster, sk, target)
	if (int(sk.get("type", -1)) == ENCHANTMENT_TYPE or Generic.kind(sk) == "hex") and preload("res://spirit.gd").covering(caster, preload("res://spirit.gd").NATURES_RENEWAL):
		m *= Content.knob("skill_enchant_hex_cast_mult")
	return m


static func _cast_mult(caster, sk: Dictionary, target = null) -> float:
	## PA-1 Fast Casting (profession 5; wiki "Fast Casting"): spells and signets cast in time / 2^(rank / 15); a
	## non-mesmer one only when its base activation is 2 s or more.
	var hh := 1.0  # SN-2 Deadly Haste: a half-ranged spell casts N% faster
	if caster != null and caster.get("effects") != null and not caster.effects.boosts.get("half_haste", {}).is_empty() \
			and preload("res://desc_rules.gd").half_ranged(int(sk.get("id", 0))):
		hh = maxf(0.0, 1.0 - float(caster.effects.boosts.half_haste.values()[0][0]))
	if caster != null and is_instance_valid(caster) and Generic.is_spell(sk) and preload("res://desc_rules.gd").exploits_corpse(int(sk.get("id", 0))) \
			and (caster.is_in_group("player") or caster.has_meta("insignias")):
		hh *= preload("res://insignias.gd").corpse_cast_mult(caster)  # RN-7: the necromancer insignia (you or a hero)
	hh *= target_cast_mult(caster, sk, target)  # EM-1
	var r := primary_rank(caster, 5)
	if r <= 0 or not (Generic.is_spell(sk) or int(sk.get("type", -1)) == SIGNET_TYPE):
		return hh
	var act = sk.get("activation_time")
	if int(sk.get("profession", 0)) != 5 and float(act if act != null else 0.0) < Content.knob("skill_cast_min_activation_s"):
		return hh
	return hh / pow(2.0, r / Content.knob("skill_cast_time_halving_rank"))


static func fast_recharge(caster, sk: Dictionary, base: float) -> float:
	## PA-1 Fast Casting: a mesmer spell (profession 5) recharges 3% faster per rank, rounded to the nearest second.
	if caster != null and caster.get("effects") != null and not caster.effects.boosts.get("half_haste", {}).is_empty() \
			and preload("res://desc_rules.gd").half_ranged(int(sk.get("id", 0))):  # SN-2 Deadly Haste: recharges N% faster
		base *= maxf(0.0, 1.0 - float(caster.get_meta("half_haste_recharge", 0.0)))
	var r := primary_rank(caster, 5)
	if r <= 0 or int(sk.get("profession", 0)) != 5 or not Generic.is_spell(sk):
		return base
	return roundf(base * maxf(0.0, 1.0 - Content.knob("skill_recharge_per_rank") * r))


static func divine_favor(caster, sk: Dictionary) -> int:
	## PA-1 Divine Favor (profession 3): a monk spell aimed at an ally (table target 3) heals its target 3.2 more per rank.
	if int(sk.get("profession", 0)) != 3 or int(sk.get("target_type", 0)) != 3 or not Generic.is_spell(sk):
		return 0
	return floori(Content.knob("skill_ally_heal_per_rank") * primary_rank(caster, 3))


static func outside_queue(sk: Dictionary) -> bool:
	## UI-L2 (wiki "Activation time"): shouts and stances with no activation activate at once, outside the skill queue,
	## even in the middle of another skill (table types 15 shout, 3 stance, UI-L2b 20 pet attack; chants have
	## aftercast and queue).
	var act = sk.get("activation_time")
	return preload("res://effects.gd").skill_type(int(sk.get("id", 0))) in [3, 15, 20] and float(act if act != null else 0.0) <= 0.0 and aftercast(sk) <= 0.0


static func usable_while_down(sk: Dictionary) -> bool:
	## KD-3 (docs/RULES.md "Knockdown"); KD-4 (wiki "Activation time"): only shouts, stances and pet attacks with no
	## activation work while knocked down; flash enchantments and instant signets don't.
	return outside_queue(sk)


static func aftercast(sk: Dictionary) -> float:
	## AC-1: seconds after a cast lands before the caster may use a skill or attack (the client exe table's aftercast;
	## an opengw-core record takes its table row's).
	if sk.has("aftercast"):
		return float(sk.aftercast)
	return float(Content.file_skill(int(sk.id)).get("aftercast", 0.0)) if sk.get("id") != null else 0.0


static func points_per_hit() -> int:
	# GUESS (AD-1): 25 adrenaline points per hit is unsourced; the table's costs (20-250) fit no one strike size.
	# A module may set adrenaline_points_per_hit; opengw-core's adrenaline_per_hit (strikes per hit) multiplies it.
	return int(Content.knob("adrenaline_points_per_hit")) * int(Content.knob("adrenaline_per_hit"))


static func adrenaline_points(sk: Dictionary) -> int:
	## A skill's adrenaline cost in points: the client exe table's number as-is, or opengw-core's strikes x 25.
	if int(sk.get("adrenaline", 0)) > 0:
		return int(sk.adrenaline)
	return int(sk.adrenaline_cost) * 25 if sk.get("adrenaline_cost") != null else 0


static func strikes_of(points: int) -> int:
	return ceili(points / 25.0)  # shown as strikes (AD-1: ceil(points / 25))


static func finish(caster, id: int, target) -> void:
	## A finished cast's effect, then AD-4's adrenaline loss (your attack skills lose it in player.gd _shoot, after their hit).
	var sb := skill(id)
	if Generic.is_spell({type = preload("res://effects.gd").skill_type(id)}) and target != null and is_instance_valid(target) and target != caster and target.get("effects") != null \
			and (target.get("hostile") == true) != (caster.get("hostile") == true) and not target.effects.boosts.get("spell_break", {}).is_empty():
		print("opengw skills: %s: %s can't be the target of enemy spells (Spell Breaker)" % [sb.get("name", "?"), _name(target)])
		return  # EM-1d (every caster, before the AI's tagged spells)
	if Generic.next_spell_fails(caster, id, target):  # NT-1: a hex made this spell fail
		return
	if fails_low_attribute(caster, id):  # SC-13
		return
	preload("res://events.gd").emit("cast_finish", caster, {skill_id = id, target = target})  # FX-2
	var swap := _attr_swap_start(caster, id)  # ME-2: Signet of Illusions' "the next spell you cast uses <attribute>"
	if not swap:
		swap = signet_fast_casting(caster, id)  # EM-2d Symbolic Celerity
	_finish(caster, id, target)
	if swap:
		caster.remove_meta("attr_cast")
	if not (caster != null and caster.has_method("gain_xp") and Generic.kind(skill(id)) == "attack"):
		wipe_adrenaline(caster, id)


static func fails_low_attribute(caster, id: int) -> bool:
	## SC-13 (wiki "Failure"; the client description's "N% failure chance with <attribute> N or less"): at that rank
	## or below the skill can fail at the end of its activation: no effect, its cost stays spent, it recharges at once.
	var f: Array = preload("res://desc_rules.gd").failure(id)
	if f.is_empty() or caster == null or not is_instance_valid(caster):
		return false
	var r := rank(caster, skill(id).get("attribute"))
	if r > int(f[1]) or Game.roll() >= float(f[0]) / 100.0:
		return false
	print("opengw skills: %s fails (%d%% failure chance at rank %d, %d or less)" % [skill(id).get("name", str(id)), f[0], r, f[1]])
	var su = caster if caster.get("_recharge") != null else caster.get_node_or_null("Skills")
	if su != null:
		su._recharge[id] = 0.0  # the page: it recharges instantly
	return true


static func wipe_adrenaline(who, id: int) -> void:
	## AD-4 (RULES.md "Adrenaline"): a skill whose description says "Lose all adrenaline" empties every adrenal skill on the
	## user's bar when it takes effect; an attack's after its own strike (so its hit refills nothing).
	if who == null or not is_instance_valid(who) or not preload("res://desc_rules.gd").wipes_adrenaline(id):
		return
	var pool = who.get_node("Skills").adrenaline if who.has_node("Skills") else who.get("adrenaline")
	if pool is Dictionary and not pool.is_empty():
		print("opengw skills: %s: all adrenaline lost (%s; was %s)" % [skill(id).get("name", str(id)), _name(who), pool.values()])
		for k in pool:
			pool[k] = 0


# PJ-3 / GFX-C1: how a spell travels. opengw-core/skill_fx.json (Content.data) gives a skill its `delivery`; a skill with no row
# takes the effect table's rule (GUESSES GFX-C1): a flight model (slot +0x88, projectile_2; the cache skills.json `effects`) means projectile, else none. Only
# projectile and bolt fly; every other delivery lands at once. projectiles.json
# (skill id -> seconds) is the flight time where the wiki states one; a flier without one takes the knob skill_fx_flight_s.
const SWIFTNESS := 2002  # Glyph of Swiftness: "projectiles from the affected spells move 200% faster" (x3 speed)


static func delivery(id: int) -> String:
	var row: Dictionary = Content.data("skill_fx").get(str(id), {})
	return row.delivery if row.has("delivery") else "projectile" if int(Content._ref("skills").get(str(id), {}).get("effects", {}).get("projectile_2", 0)) > 0 and not is_attack_skill(skill(id)) else "none"


static func spell_flight(caster, id: int) -> float:
	## This spell's flight time for this caster (0: it lands at once).
	if not delivery(id) in ["projectile", "bolt"]:
		return 0.0
	var f := float(Content.data("projectiles").get(str(id), 0.0))
	f = f if f > 0.0 else Content.knob("skill_fx_flight_s")
	if caster != null and caster.get("effects") != null:
		var g = caster.effects.get("glyph")
		if g is Dictionary and int(g.get("id", 0)) == SWIFTNESS and g.get("casting", false):
			f /= Content.knob("skill_projectile_speed_mult")
	return f


static func _fly_spell(caster, id: int, target, fly: float) -> void:
	## PJ-3 (wiki "Projectile"): aimed where the target will be if it keeps its velocity (PJ-1 lead_point); on arrival
	## a target that changed speed or direction dodges it (PJ-1 dodges; a bolt does not), else the spell lands then (_finish).
	## A caster that died meanwhile still lands it (as AI-4's shots); a freed one doesn't.
	var Actor = load("res://actor.gd")
	var to: Vector3 = Actor.lead_point(target, fly)
	preload("res://events.gd").emit("spawn", caster, {kind = "spell", skill_id = id, target = target, to = to, seconds = fly})  # the client draws the flight
	print("opengw skills: %s: a projectile at %s (%.2f s)" % [Content.skill_name(id), _name(target), fly])
	var me: WeakRef = weakref(caster)
	var tw: Tween = caster.get_parent().create_tween()
	tw.tween_interval(fly)
	tw.tween_callback(func():
		var c = me.get_ref()
		if c == null or not is_instance_valid(target) or not target.alive():
			return
		if delivery(id) != "bolt" and Actor.dodges(target, to):  # a bolt is not dodgeable (GUESSES GFX-C1)
			print("opengw combat: %s %s %s %s" % [_name(target), "dodge" if target.has_method("gain_xp") else "dodges", "your" if c.has_method("gain_xp") else _name(c) + "'s", Content.skill_name(id)])
			return
		_finish(c, id, target, true))


static func _finish(caster, id: int, target, landed := false) -> void:
	var fly := 0.0 if landed else spell_flight(caster, id)  # L1: delivery decides; only a projectile or bolt flies, the rest lands at once
	if fly > 0.0 and target != null and is_instance_valid(target) and target != caster and target.get("effects") != null \
			and (target.get("hostile") == true) != (caster.get("hostile") == true):
		_fly_spell(caster, id, target, fly)
		return
	var sk := skill(id)
	if preload("res://skill_defs.gd").cast(id, caster, target, rank(caster, sk.get("attribute"))):
		return  # an effects or script skill (its row's run, skill_defs.gd) runs only that
	if Content.touch(id) and target != null and is_instance_valid(target) and target != caster and target.get("effects") != null \
			and (target.get("hostile") == true) != (caster.get("hostile") == true) and target.effects.touch_fails():
		return  # PR-3: "Can't Touch This!"
	if int(sk.get("type", -1)) == SIGNET_TYPE and caster.get("effects") != null and not caster.effects.boosts.get("keystone", {}).is_empty() \
			and target != null and is_instance_valid(target) and target != caster and (target.get("hostile") == true) != (caster.get("hostile") == true):
		var kb: Dictionary = caster.effects.boosts.keystone  # GP-5 Keystone Signet: a signet that targets a foe
		var kid = kb.keys()[0]
		kb[kid][0] = float(kb[kid][0]) - 1.0
		if float(kb[kid][0]) <= 0.0:
			kb.erase(kid)
		var kd := int(caster.get_meta("keystone_dmg", 0))
		var hit := 0
		for o in Generic.foes_of(caster):
			if o != target and o.dist(target) <= Content.range_in("adjacent", 156.0):
				Fx.damage(o, kd, caster)
				if o.has_method("interrupt"):
					Fx.interrupt(o, Content.skill_name(int(kid)))
				hit += 1
		print("opengw skills: %s: %d foe(s) adjacent to %s take %d and are interrupted (GP-5)" % [Content.skill_name(int(kid)), hit, _name(target), kd])
	if int(sk.get("target_type", 0)) in Generic.ALLY_TARGETS and float(sk.get("activation_time") if sk.get("activation_time") != null else 0.0) > 0.0:
		preload("res://actor.gd").ally_skill_aggro(caster, Generic.ally_for(caster, target))  # AG-5: a skill with a cast time ("instant ... will not take aggro")
	if Generic.kind(sk) == "hex" and target != null and is_instance_valid(target) and target.get("effects") != null \
			and not target.effects.boosts.get("hex_break", {}).is_empty():  # GP-2 Hex Breaker: "that hex fails and the caster takes N damage"
		var hb: Dictionary = target.effects.boosts.hex_break
		var hid = hb.keys()[0]
		var n := int(hb[hid][0])
		target.effects.spend("hex_break", hid)  # FX-LIFE: a one-shot's models go with it
		print("opengw combat: %s on %s fails (%s): %s takes %d damage" % [sk.get("name", "?"), _name(target), Content.skill_name(int(hid)), _name(caster), n])
		Fx.damage(caster, n, target)
		return
	if preload("res://glyph.gd").is_glyph(sk):
		preload("res://glyph.gd").start(caster, sk)  # GY-1: charges for the next spells (not the table's "buff" regen)
		return
	if sk.get("generic", false) and target != null and is_instance_valid(target) and not target.alive() \
			and ("resurrect" in purpose(id, []) or preload("res://skill_defs.gd").rules(id).has("revenge")):  # AT-2: the table's resurrect purpose (+32 bit 3); MK-2: or its text (Vengeance: none in the table)
		if Generic.res_each(caster, sk, target, rank(caster, sk.get("attribute"))):  # PR-2: Signet of Return
			return
		var rh = preload("res://skill_defs.gd").rules(id).get("res_health")  # MK-2: the text's health back, else the guess
		var frac: float = (float(Generic.Desc.value(id, int(rh.pair), rank(caster, sk.get("attribute")))) if rh.has("pair") else float(rh.pct)) / 100.0 if rh != null \
			else Content.knob("ai_res_health_frac")
		target.revive(maxi(1, roundi(target.max_health * frac)))
		print("opengw party: %s resurrects %s at %d/%d" % [_name(caster), _name(target), target.health, target.max_health])
		Generic.res_energy(sk, target, rank(caster, sk.get("attribute")))  # SC-2 phase 3
		Generic.revenge(caster, sk, target)  # MK-2 Vengeance
		return
	if Generic.kind(sk) != "":
		Generic.apply(caster, sk, target, scaled(caster, sk), rank(caster, sk.get("attribute")))
		return
	if _tagged(caster, id, sk, target):
		return  # the skill's own effect from its tags (skill_tags.json), for any caster
	var t := Content.file_skill(id)  # else the skill table's approximate one
	if Generic.kind(t) != "":
		Generic.apply(caster, t, target, scaled(caster, t), rank(caster, t.get("attribute")))


static func _tagged(caster, id: int, sk: Dictionary, t) -> bool:
	## Hand-written effects of opengw-core skills described by tags (skill_tags.json): res, heal (regen or direct),
	## cond (its named condition), attack (damage). False when the skill has no such tags (or only 'self').
	var tg: Dictionary = Content.data("skill_tags").get(str(id), {})
	var tl: Array = tg.get("tags", [])
	var me := _name(caster)
	if t == null or not is_instance_valid(t):
		return not tl.is_empty()
	if "res" in tl and not t.alive():
		var pct := scaled(caster, sk, 1) / 100.0 if sk.get("scaling", []).size() > 1 else Content.knob("ai_res_health_frac")
		t.revive(maxi(1, roundi(t.max_health * pct)))
		print("opengw party: %s resurrects %s at %d/%d" % [me, _name(t), t.health, t.max_health])
		Generic.res_energy(sk, t, rank(caster, sk.get("attribute")))  # SC-2 phase 3
	elif "heal" in tl and t.alive():
		if tg.get("regen", false):
			Generic._timed(t, id, scaled(caster, sk), Content.knob("ai_regen_s"), caster)
			print("opengw party: %s gives %s +%d regen" % [me, _name(t), scaled(caster, sk)])
		else:
			var amount := roundi((scaled(caster, sk) + divine_favor(caster, sk)) * t.effects.heal_mult() * Generic.heal_out(caster, sk))  # PA-1; MK-2 Unyielding Aura
			t.health = mini(t.health + amount, t.max_health)
			preload("res://events.gd").emit("hp", t, {hp = t.health, max = t.max_health, delta = amount, by = caster})
			print("opengw party: %s heals %s for %d (%d/%d)" % [me, _name(t), amount, t.health, t.max_health])
			t.effects.on_action(["healed"], caster)  # MK-1: Scourge Healing on the healed foe
	elif "cond" in tl and t.alive():
		Fx.condition(t, Content.txt(tg.get("condition", "")), float(scaled(caster, sk)), caster)
	elif "attack" in tl and t.alive():
		var wt = caster.get("damage_type")  # DT-1: an attack skill keeps its weapon's type (FW-1); a spell its description's
		var dt: String = (String(wt) if wt != null and String(wt) != "magic" else "") if is_attack_skill(sk) else preload("res://desc_rules.gd").dtype(id)
		var dmg: int = load("res://actor.gd").typed_hit(scaled(caster, sk), scaled(caster, sk), int(Content.knob("combat_damage_per_level")) * caster.level, t, dt,
			preload("res://desc_rules.gd").penetration(id))
		print("opengw party: %s's %s hits %s for %d" % [me, sk.get("name", ""), _name(t), dmg])
		preload("res://dmgmon.gd").by(id)  # CL-1
		Fx.damage(t, dmg, caster)
	else:
		return false
	return true


static func _name(n) -> String:
	return Content.txt(n.get("display_name")) if n != null and n.get("display_name") else "the player"
