extends Node
## Combat effects on one combatant (player.gd or actor.gd), a child named "Effects": conditions with timers,
## health regeneration/degeneration pips, knockdown, and the multipliers conditions put on movement, hits and
## health. Numbers are constants.json "conditions", "knockdown_s" and formulas.json health_regen (1 pip = 2 health/s,
## net capped at +-10 after summing). The owner asks: speed_mult(), miss_chance(), damage_mult(), knocked_down().

const Fx := preload("res://fx.gd")  # FX-1
const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Desc := preload("res://desc_rules.gd")
const Defs := preload("res://skill_defs.gd")

var owner_node  # the combatant (has health, max_health, take_damage)
var conditions := {}  # condition id -> seconds left
var skill_armor := {}  # AM-1: skill id -> {entries: [{pts, vs, gate}], until (game s)}: fixed / typed armor from descriptions
var nexts := []  # NX-1: [{id, on, uses, until (game s), nx, rank, by}]: "your next attack / attack skill / skill ..." charges
var pending_hit := []  # NX-1: what the attack now under way carries to its hit
var damage_hooks := {}  # TG-5 D: skill id -> {by, od, g}: "when this ally takes damage" parts, while sources has that id
var started := {}  # EF-2: skill id -> the application that last started on this owner (one effect_start each)
var triggers := {}  # TG-1: skill id -> {on, effect, amount, by, adjacent, nearby}: fires while sources has that id
var _refrain_secs := {}  # RF-1: a Refrain's full duration on this bearer (id -> s)
var sources := {}  # extra regen pips by source (a skill id, "natural", ...) -> pips; skills set and clear these
var _knock := 0.0  # knockdown seconds left
var _frac := 0.0  # partial health from pips
var _from = null  # who applied the last degeneration (credited with a kill by degeneration)
var _calm := 0.0  # seconds out of combat (natural regeneration)
var _last_hp := -1
var _hp_bonus := 0  # DS-8: the "health" boost now added to the owner's max health (synced each tick)
var glyph := {}  # GY-1: the bearer's glyph (glyph.gd): {id, charges, left, ...}; {} = none
var boosts := {}  # DS-2: "speed" / "attack" -> {skill id: [extra fraction, seconds left]}; DS-3 "armor": [points, s]


func _init(who) -> void:
	owner_node = who
	name = "Effects"


## CR-1 (docs/RULES.md, RE-1): conditions and keys the core table lacks, filled in under it (a content pack's own entry
## wins key by key). cracked_armor: armor -20, never below 60 (armor already at or under 60 is left alone); dazed:
## spell casting time x2, and any damaging hit interrupts a spell being cast (CR-2); weakness: every attribute -1 (besides its damage).
static var CONDITION_DEFAULTS := {}  # opengw-core/conditions.json "defaults" (CR-1; WA-1 deep_wound; CN-1 disease, poisoned, bleeding)
static var ONE_AT_A_TIME := {}  # ON-1: skill table type (int) -> name, from conditions.json "one_at_a_time"
static var _src = null  # the conditions table the two above were filled from


static func _t() -> void:
	## conditions.json (Content.data): refilled when Content's table changes (a module toggle resets it); its
	## one_at_a_time keys are skill types (strings in JSON).
	var d: Dictionary = Content.data("conditions")
	if is_same(d, _src):
		return
	_src = d
	_table_src = null
	CONDITION_DEFAULTS = d.defaults
	ONE_AT_A_TIME.clear()
	for t in d.one_at_a_time:
		ONE_AT_A_TIME[int(t)] = d.one_at_a_time[t]


## CN-1 (wiki "Disease"): disease spreads to adjacent creatures of the same creature type, each creature at most once
## per application (an application id travels with it); like poison and bleeding it only affects fleshy creatures
## (here: not spirits). Same type: the same body model (as chain aggro), every human (you, heroes, henchmen) alike.
static var _next_app := 1
var _apps := {}  # condition id -> the application this owner carries
var _seen := {}  # condition id -> {application id: true} it has already caught
var _spread_t := 0.0
static var _table := {}
static var _table_src = null


static func table() -> Dictionary:
	_t()
	var base: Dictionary = Content.value("conditions", {})
	if not is_same(base, _table_src):
		_table_src = base
		_table = base.duplicate(true)
		for id in CONDITION_DEFAULTS:
			if not _table.has(id):
				_table[id] = {}
			for k in CONDITION_DEFAULTS[id]:
				if not _table[id].has(k):
					_table[id][k] = CONDITION_DEFAULTS[id][k]
	return _table


func resistance() -> float:
	## NR-1 (wiki "Natural Resistance"): conditions and hexes on a creature with it last half as long; almost all
	## bosses of the first campaign have it (ours: every boss, GUESSES.md), and NR-2: a creature whose page lists it
	## (core foes.json row natural_resistance, or a generated boss). Always on, nothing removes it.
	if owner_node == null:
		return 1.0
	return Content.knob("natural_resist_mult") if owner_node.get_meta("boss", false) or owner_node.get_meta("natural_resistance", false) else 1.0


func add_condition(id: String, seconds: float, from = null, app := 0) -> void:
	if not table().has(id):
		print("opengw combat: unknown condition %s" % id)
		return
	if from != null and is_instance_valid(from) and from.get("effects") != null and not from.effects.boosts.get("cond_longer_bow", {}).is_empty() \
			and String(preload("res://mods.gd").weapon_of(from).get("weapon_type", "")) == "bow":  # EM-1d Archer's Signet
		seconds *= 1.0 + float(from.effects.boosts.cond_longer_bow.values()[0][0])
	if not boosts.get("immune:" + id, {}).is_empty():  # TF-1 Tainted Flesh: "immune to disease"
		print("opengw combat: %s is immune to %s" % [_who(), id])
		return
	if not boosts.get("minion_conditions", {}).is_empty() and owner_node != null:  # TG-4d Infuse Condition: to your closest minion
		var mn = closest_minion()
		if mn != null:
			print("opengw combat: %s's %s goes to %s (Infuse Condition)" % [_who(), id, mn.get("display_name")])
			Fx.condition(mn, id, seconds, from, app)
			return
	if not boosts.get("immune_all", {}).is_empty() or not boosts.get("immune_" + id, {}).is_empty():
		print("opengw combat: %s is immune: no %s" % [_who(), id])  # IM-1
		return
	if table()[id].get("fleshy", false) and owner_node != null and owner_node.is_in_group("spirits"):
		print("opengw combat: %s is not fleshy: no %s" % [_who(), id])  # CN-1
		return
	seconds *= resistance()
	seconds = preload("res://mods.gd").condition_seconds(from, id, seconds, owner_node)  # WP-4: the inflicter's weapon
	seconds = preload("res://mods.gd").condition_on_you(owner_node, id, seconds)  # WP-4c: the bearer's off-hand
	if owner_node != null and (owner_node.is_in_group("player") or owner_node.has_meta("runes")):  # RN-4: a hero's too
		seconds *= preload("res://runes.gd").condition_mult(id, owner_node)  # RN-1: rune_cond1-4 (with an inscription: GUESSES)
	if app == 0:  # CN-1: a fresh application (a skill), not a spread
		app = _next_app
		_next_app += 1
	_apps[id] = app
	if not _seen.has(id):
		_seen[id] = {}
	_seen[id][app] = true
	var fresh := not conditions.has(id)  # TG-5 E: a new condition (not a refresh)
	var was: float = conditions.get(id, 0.0)
	conditions.erase(id)  # SL-2: a reapplied condition counts as the newest (removal takes the newest: wiki "Cover")
	conditions[id] = maxf(was, seconds)  # a new application refreshes, never stacks
	preload("res://events.gd").emit("condition_added", owner_node, {condition = id, seconds = seconds})  # FX-2
	if from != null:
		_from = from
	print("opengw combat: %s is %s for %.0f s (regen %+d pips)" % [_who(), id, seconds, regen_pips()])
	if table()[id].get("hit_interrupts", false) and owner_node.has_method("casting_spell") and owner_node.casting_spell():
		Fx.interrupt(owner_node, id)  # IR-1 (wiki "Interrupt"): dazed interrupts the spell being cast when it is applied
	preload("res://chatlog.gd").post("combat", "%s: %s (%.0f s)" % [_who(), id.replace("_", " "), seconds])
	if fresh:
		preload("res://generic_skill.gd").on_condition(owner_node, id, true, seconds, from)  # TG-5 E: Fragility, Fevered Dreams


static func creature_type(n) -> String:
	## CN-1: what "the same creature type" means here: humans (you, heroes, henchmen) are one type; others their body
	## model, else their record id; "" never matches (spirits).
	if n.is_in_group("spirits"):
		return ""
	if n.has_method("gain_xp") or n.has_meta("profession"):
		return "human"
	var m = n.get_meta("model", "")
	return "model:%s" % m if str(m) != "" else "record:%s" % str(n.get("id"))


func _spread(dt: float) -> void:
	## CN-1: twice a second, a spreading condition jumps to adjacent creatures of this one's type that haven't had it.
	_spread_t -= dt
	if _spread_t > 0.0:
		return
	_spread_t = Content.knob("effect_spread_interval_s")
	for c in conditions.keys():
		var how := String(table()[c].get("spreads", ""))
		if how == "" or not _apps.has(c):
			continue
		var kind := creature_type(owner_node)
		if kind == "":
			continue
		var reach := Content.range_in(how, 156.0)
		var tree = owner_node.get_tree()
		for a in tree.get_nodes_in_group("actors") + tree.get_nodes_in_group("players"):
			if a == owner_node or not is_instance_valid(a) or not a.alive() or a.get("effects") == null:
				continue
			if creature_type(a) != kind or owner_node.dist(a) > reach or a.effects.conditions.has(c) \
					or a.effects._seen.get(c, {}).has(_apps[c]):
				continue
			print("opengw combat: %s spreads from %s to %s (%.0f s)" % [c, _who(), a.effects._who(), conditions[c]])
			Fx.condition(a, c, conditions[c], _from, _apps[c])


func _is_hex(id) -> bool:
	## True for a real hex on this bearer (types 4 and 8), skipping a caster-side Fx.timed() hook timer (fx_timer_<id>).
	return id is int and skill_type(id) in [4, 8] and (owner_node == null or not owner_node.get_meta("fx_timer_%d" % id, false))


func hexed() -> bool:
	## SL-1: under a hex (the skill table's types 4 and 8).
	var held := sources.keys()
	for key in boosts:
		held.append_array(boosts[key].keys())
	return held.any(_is_hex)


func enchanted() -> bool:
	## SL-1: under an enchantment (type 6).
	return has_type(6)


func lose(kind: String, n: int) -> int:
	## SL-1: the one removal path for "loses N conditions / hexes / enchantments": the most recently applied first (wiki
	## "Cover": "the game always removes the most recently applied effect"; a refresh keeps its first place here):
	## conditions by remove_condition, a hex (the table's types 4 / 8: a hex with no degeneration counts too) or an
	## enchantment (6) by end_skill (its buffs and its "when it ends" go with it). -> how many went.
	var gone := 0
	if kind == "condition":
		var cs: Array = conditions.keys()
		cs.reverse()
		for c in cs:
			if gone >= n:
				break
			remove_condition(c)
			gone += 1
		return gone
	var types: Array = [4, 8] if kind == "hex" else ([6] if kind == "enchantment" else [])
	var ids: Array = sources.keys()
	ids.reverse()
	for id in ids:
		if gone >= n:
			break
		if id is int and ((kind == "hex" and _is_hex(id)) or (kind != "hex" and skill_type(id) in types)):
			end_skill(id)
			gone += 1
	return gone


func remove_condition(id: String) -> void:
	if conditions.erase(id):
		print("opengw combat: %s is no longer %s" % [_who(), id])
		preload("res://generic_skill.gd").on_condition(owner_node, id, false, 0.0, null)  # TG-5 E: Fragility (recover)


func clear_on_death() -> void:
	## formulas.json death: most effects are removed. Which ones stay is not stated, so all go: conditions, skill and
	## natural regeneration sources, knockdown (a skill's own timer finds its source gone and does nothing).
	nexts.clear()  # NX-1
	skill_armor.clear()  # AM-1
	pending_hit.clear()
	var n := conditions.size() + sources.size()
	conditions.clear()
	for sid in sources.keys():
		if sid is int:
			preload("res://events.gd").emit("effect_end", owner_node, {skill_id = sid, early = true})  # FX-2: all of them end
	sources.clear()
	boosts.clear()
	glyph = {}  # GY-1
	_knock = 0.0
	_calm = 0.0
	_frac = 0.0
	if n:
		print("opengw death: %s loses %d effect(s)" % [_who(), n])


func knock_back(by) -> bool:
	## EM-1d Balthazar's Pendulum: "the next time target ally would be knocked down by a foe, that foe is knocked down
	## instead" (once, then it ends).
	var held: Dictionary = boosts.get("knock_back", {})
	if held.is_empty() or by == null or not is_instance_valid(by) or by == owner_node or by.get("effects") == null \
			or (by.get("hostile") == true) == (owner_node.get("hostile") == true):
		return false
	var id = held.keys()[0]
	end_skill(int(id))
	print("opengw combat: %s is not knocked down (%s): %s is instead" % [_who(), Content.skill_name(int(id)), by.get("display_name") if by.get("display_name") else "you"])
	Fx.knock_down(by)
	return true


func knock_instead() -> bool:
	## PR-3 "Brace Yourself!": the next knockdown on the bearer doesn't happen; every foe nearby takes the damage instead.
	var held: Dictionary = boosts.get("knock_instead", {})
	if held.is_empty():
		return false
	var id = held.keys()[0]
	var n := int(held[id][0])
	spend("knock_instead", id)
	var hit := 0
	for o in preload("res://generic_skill.gd").foes_of(owner_node):
		if owner_node.dist(o) <= Content.range_in("nearby"):
			Fx.damage(o, n, owner_node)
			hit += 1
	print("opengw combat: %s is not knocked down (%s): %d foe(s) take %d damage instead" % [_who(), Content.skill_name(int(id)), hit, n])
	return true


func cap_dps(amount: int) -> int:
	## PR-3 Angelic Protection: damage past N in one second (a window from the first hit) is healed straight back, so
	## the bearer loses at most N per second.
	var held: Dictionary = boosts.get("dps_cap", {})
	if held.is_empty() or amount <= 0:
		return amount
	var cap := int(held.values()[0][0])
	var now: float = preload("res://actor.gd").game_s()
	var w: Array = owner_node.get_meta("dps_win", [now, 0])
	if now - float(w[0]) >= 1.0:
		w = [now, 0]
	var took := mini(amount, maxi(0, cap - int(w[1])))
	w[1] = int(w[1]) + took
	owner_node.set_meta("dps_win", w)
	if took < amount:
		print("opengw combat: %s is healed for %d over %d/s (%s)" % [_who(), amount - took, cap, Content.skill_name(int(held.keys()[0]))])
	return took


func touch_fails() -> bool:
	## PR-3 "Can't Touch This!": a foe's touch skill on the bearer fails and spends one of the charge's uses.
	var held: Dictionary = boosts.get("touch_fail", {})
	if held.is_empty():
		return false
	var id = held.keys()[0]
	held[id][0] = float(held[id][0]) - 1.0
	if float(held[id][0]) <= 0.0:
		spend("touch_fail", id)
	print("opengw combat: a touch skill on %s fails (%s)" % [_who(), Content.skill_name(int(id))])
	return true


func knock_left() -> float:
	## KD-5: seconds of knockdown left (0 when up).
	return maxf(_knock, 0.0)


func knock_down(seconds := -1.0, by = null) -> void:
	## Knocked down: no moving, attacking or casting until it ends; a cast in progress is interrupted (owner).
	## KD-5: by (who knocks it down) adds its Stonefist Insignia's +1 s, not beyond 3 s (wiki "Knockdown").
	## KD-3 (docs/RULES.md): no new knockdown until it starts to rise: one while already down is ignored.
	if _knock > 0.0:
		print("opengw combat: %s is already down (%.1f s left): knockdown ignored" % [_who(), _knock])
		return
	if not boosts.get("no_knockdown", {}).is_empty():
		print("opengw combat: %s cannot be knocked down (%s)" % [_who(), Content.skill_name(int(boosts.no_knockdown.keys()[0]))])  # IM-1
		return
	if float(owner_node.get_meta("no_knockdown_until", -1.0)) > preload("res://actor.gd").game_s():
		print("opengw combat: %s cannot be knocked down (a ward)" % _who())  # WR-1: Ward of Stability
		return
	if knock_back(by):
		return
	if not boosts.get("kd_gain", {}).is_empty():  # EM-1d Steady Stance: adrenaline and energy instead, once
		var kid = boosts.kd_gain.keys()[0]
		var kr: Dictionary = Defs.rule(int(kid)).kd_gain
		var S0 = load("res://skills.gd")
		var rk: int = S0.rank(owner_node, S0.skill(int(kid)).get("attribute"))
		end_skill(int(kid))
		if owner_node.has_method("gain_adrenaline"):
			owner_node.gain_adrenaline(Desc.value(int(kid), int(kr.adr), rk) * int(Content.knob("adrenaline_per_strike")))
		var pool = preload("res://generic_skill.gd").energy_pool(owner_node)
		if pool != null:
			pool.energy = minf(pool.energy + float(Desc.value(int(kid), int(kr.energy), rk)), pool.energy_cap())
		print("opengw combat: %s is not knocked down (%s): adrenaline and energy instead" % [_who(), Content.skill_name(int(kid))])
		return
	if knock_instead():
		return
	_knock = seconds if seconds > 0.0 else Content.knob("knockdown_s")
	var stack_cap := Content.knob("combat_knockdown_stack_cap_s")
	if by != null and is_instance_valid(by) and by != owner_node and _knock < stack_cap:
		var more := preload("res://insignias.gd").knockdown_more(by) if by.is_in_group("player") or by.has_meta("insignias") else 0.0
		if more > 0.0:
			_knock = minf(_knock + more, stack_cap)
			print("opengw combat: Stonefist Insignia: %s knockdown lasts %.1f s" % ["your" if by.is_in_group("player") else String(by.get("display_name")) + "'s", _knock])
	_knock = preload("res://spirit.gd").on_knockdown(owner_node, _knock)  # SP-1 Earthbind, Brambles
	preload("res://events.gd").emit("knocked_down", owner_node, {by = by})  # FX-2
	print("opengw combat: %s is knocked down for %.1f s" % [_who(), _knock])
	if owner_node.has_method("interrupt"):
		Fx.interrupt(owner_node, "knocked down", false)  # RV-4: wiki "Interrupt": a knockdown isn't an interrupt; Concentration can't stop it


func knocked_down() -> bool:
	return _knock > 0.0


func regen_pips() -> int:
	## Net pips: conditions plus every source. CR-1 (docs/RULES.md): regeneration and degeneration are each capped at
	## cap pips before they are added (+15 and -4 give +6, not +10).
	var up := 0
	var down := 0
	for c in conditions:
		var v := int(table()[c].get("regen", 0))
		if v > 0:
			up += v
		else:
			down += v
	for s in sources:
		var v := int(sources[s])
		if v > 0:
			up += v
		else:
			down += v
	if not boosts.get("regen_per_cond", {}).is_empty():  # GP-1 Melandru's Resilience: per condition and hex on the bearer now
		up += int(_boost("regen_per_cond")) * cond_hex_count()
	down += preload("res://mods.gd").health_pips(owner_node)  # WP-4: the weapon's -1 health regeneration
	var cap := int(Content.knob("regen_cap_pips"))
	return mini(up, cap) + maxi(down, -cap)


func armor_after(base: int) -> int:
	## A rating with this owner's described armor bonus (DS-3) and CR-1 cracked armor (-20, not below its floor).
	var a := base + armor_bonus() + preload("res://skills.gd").mysticism_armor(owner_node)  # PA-1 Mysticism
	for c in conditions:
		var d := int(table()[c].get("armor", 0))
		if d < 0:
			var floor_at := int(table()[c].get("armor_floor", 0))
			a = a if a <= floor_at else maxi(a + d, floor_at)
	return a




func cast_mult() -> float:
	## CR-1 dazed: a spell's casting time multiplier; CA-1: capped (Fast Casting, skills.gd, and glyphs sit outside it).
	var m := _mult("cast", 1.0)
	for id in boosts.get("cast", {}):
		m *= float(boosts["cast"][id][0])  # EM-2 Stolen Speed: a skill's "take 100% longer to cast" (x2)
	return clampf(m, Content.knob("combat_cast_mult_min"), Content.knob("combat_cast_mult_max"))


func hit_interrupts() -> bool:
	## CR-2 dazed: a damaging hit stops the spell this owner is casting.
	for c in conditions:
		if table()[c].get("hit_interrupts", false):
			return true
	return false


func attr_penalty() -> int:
	## CR-1 weakness: added to every attribute rank (negative).
	var n := 0
	for c in conditions:
		n += int(table()[c].get("attrs", 0))
	return n


func _mult(key: String, default: float) -> float:
	var m := 1.0
	for c in conditions:
		m *= float(table()[c].get(key, 1.0))
	return m if conditions else default


func speed_mult() -> float:
	## DS-2 the strongest speed boost; SS-1 the strongest skill slow ("moves N% slower"), with the conditions'.
	if preload("res://spirit.gd").covering(owner_node, preload("res://spirit.gd").MUDDY_TERRAIN):  # NR-2: 10% slower, no speed boosts
		return minf(_mult("speed", 1.0), 1.0) * (1.0 - clampf(_boost("slow"), 0.0, 1.0)) * Content.knob("move_muddy_speed_mult")
	return _mult("speed", 1.0) * (1.0 + _boost("speed")) * (1.0 - clampf(_boost("slow"), 0.0, 1.0))


const PROJECTILE_KINDS := ["bow", "spear", "caster", "ranged"]  # BL-2: attack kinds that fire a projectile (actor attack_kind)


func _shield_ok(id) -> bool:
	## GP-1 Shield Stance "while using a shield": its effects count only with a shield in the off-hand.
	if not (id is int) or not Defs.rule(id).get("shield_gate", false):
		return true
	return owner_node != null and owner_node.has_method("active_offhand") and owner_node.active_offhand().get("offhand_type") == "shield"


func block_chance(kind := "") -> float:
	## BL-1 (wiki "Block"): block chances from several effects multiply, no cap: two 50% give 75% (1 - 0.5 x 0.5).
	## BL-2: "block projectiles" effects count only against a projectile attack (kind: the attacker's weapon kind).
	var pass_through := 1.0
	for id in boosts.get("block", {}):
		if not _shield_ok(id):
			continue
		pass_through *= 1.0 - clampf(float(boosts.block[id][0]), 0.0, 1.0)
	if not kind in PROJECTILE_KINDS:  # WR-1: a ward's "N% chance to block melee attacks"
		for id in boosts.get("block_melee", {}):
			pass_through *= 1.0 - clampf(float(boosts.block_melee[id][0]), 0.0, 1.0)
	if kind in PROJECTILE_KINDS:
		for id in boosts.get("block_projectile", {}):
			pass_through *= 1.0 - clampf(float(boosts.block_projectile[id][0]), 0.0, 1.0)
	return 1.0 - pass_through


func blocks(by = null, skill_id := 0, kind := "") -> bool:
	## DS-4: "N% chance to block" from a skill's description: this attack is blocked (a gameplay roll). Callers roll
	## a miss first (wiki "Block": a miss is resolved before a block); spells never come here (block has no effect on them).
	## UB-1: an attack that can't be blocked (attacker by, its attack skill skill_id, weapon kind) never is.
	if not boosts.get("no_block", {}).is_empty():  # BL-4: "target foe cannot block" (a hex)
		return false
	if by != null and is_instance_valid(by) and by.get("effects") != null and not by.effects.boosts.get("unblock_blind", {}).is_empty() \
			and conditions.has("blind"):  # SN-1 Unseen Fury: a Blinded foe can't block you
		return false
	var c := block_chance(kind)  # BL-2: with projectile-only blocks against a projectile attack
	if unblockable(by, skill_id, kind):  # first: a "next N attacks" effect spends one on every attack that doesn't miss
		if c <= 0.0:
			return false
		print("opengw combat: %s can't block %s's %s (unblockable)" % [owner_node.get("display_name") if owner_node.get("display_name") else "you",
			by.get("display_name") if by != null and by.get("display_name") else "you", Content.skill_name(skill_id) if skill_id else "attack"])
		return false
	if skill_id and not boosts.get("block_skills", {}).is_empty():  # BL-4: "you block any attack skills used against you"
		_block_react(boosts.block_skills.keys()[0], by, kind)
		return true
	if c > 0.0 and Game.roll() < c:  # one roll for every chance block together (BL-1); the reaction is the first effect's that has one
		for key in ["block", "block_projectile"]:
			for id in boosts.get(key, {}):
				if id is int and Defs.rule(id).has("block_react"):
					_block_react(id, by, kind)
					return true
		return true
	return _block_next(by, skill_id, kind)  # BL-3


func _block_react(id: int, by, kind: String) -> void:
	## BL-4: skill id's "whenever you block a melee attack / a projectile / an attack this way" on the block just made.
	var rx: Dictionary = Defs.rule(id).get("block_react", {})
	if rx.is_empty() or (rx.get("kind", "") == "melee" and kind in PROJECTILE_KINDS) or (rx.get("kind", "") == "projectile" and not kind in PROJECTILE_KINDS):
		return
	preload("res://generic_skill.gd").block_reaction4(owner_node, by, id, rx)


func _block_next(by, skill_id: int, kind: String) -> bool:
	## BL-3: a "block the next [melee] attack [skill] against you" effect blocks this attack when it qualifies (melee:
	## not a projectile kind; skill: an attack skill; gate: a shield in the off-hand / a sword in hand), once, then ends.
	for id in boosts.get("block_next", {}).keys():
		var bn: Dictionary = Defs.rule(int(id)).get("block_next", {})
		if bn.get("melee", false) and kind in PROJECTILE_KINDS:
			continue
		if bn.get("skill", false) and not skill_id:
			continue
		if bn.get("gate", "") == "shield" and not (owner_node.has_method("active_offhand") and owner_node.active_offhand().get("offhand_type") == "shield"):  # RV-7
			continue
		if bn.get("gate", "") == "sword" and preload("res://mods.gd").weapon_of(owner_node).get("weapon_type") != "sword":  # RV-7: you or an actor
			continue
		var rank := int(boosts.block_next[id][0])
		spend("block_next", id)
		print("opengw combat: %s blocks %s's %s (%s, then it ends)" % [owner_node.get("display_name") if owner_node.get("display_name") else "you",
			by.get("display_name") if by != null and by.get("display_name") else "you", Content.skill_name(skill_id) if skill_id else "attack", Content.skill_name(int(id))])
		preload("res://generic_skill.gd").block_reaction(owner_node, by, int(id), rank, skill_id)
		return true
	return false


const UNBLOCK_KINDS := ["", "melee", "daggers", "bow", "skill"]  # UB-1: desc_rules unblock kinds (boost key "unblock_<kind>")


func unblockable(by, skill_id := 0, kind := "") -> bool:
	## UB-1 (each skill's own text, desc_rules unblockable / unblock): the attack skill's "cannot be blocked" (with its
	## if-clause, judged on the attacker and this bearer), or the attacker's "your [melee|dagger] attacks / arrows cannot
	## be blocked" effect (kind: the attacker's weapon_type: bow, daggers, ...; a "next N attacks" one spends one).
	var when := Desc.unblockable(skill_id) if skill_id else ""
	match when:
		"always":
			return true
		"self_enchanted":
			return by != null and by.get("effects") != null and by.effects.enchanted()
		"target_enchanted":
			return enchanted()
		"target_weakness":
			return conditions.has("weakness")
		"no_stance":
			return by != null and by.get("effects") != null and not by.effects.has_type(3)
	if by == null or by.get("effects") == null:
		return false
	var melee := kind not in ["bow", "caster", "spear", "ranged"]
	for k in UNBLOCK_KINDS:
		var key: String = "unblock_" + k if k else "unblock"
		if not (k == "" or k == kind or (k == "melee" and melee) or (k == "skill" and skill_id != 0)) or by.effects.boosts.get(key, {}).is_empty():
			continue
		var id = by.effects.boosts[key].keys()[0]
		var left := int(by.effects.boosts[key][id][0])
		if left > 0:  # a "next N attacks" one: this attack spends one
			if left == 1:
				Fx.end_effect(by, id)
			else:
				by.effects.boosts[key][id][0] = left - 1
		return true
	return false


func has_type(t: int) -> bool:
	## UB-1: an effect on this bearer from a skill of skill table type t (6 enchantment, 3 stance; RULES.md).
	var held := sources.keys()
	for key in boosts:
		held.append_array(boosts[key].keys())
	return held.any(func(id): return id is int and skill_type(id) == t)


func armor_bonus() -> int:
	## DS-3: "+N armor" from skills' descriptions, while they last. AB-2 (RULES.md, wiki "Armor rating"): they add up to
	## at most +25; a single skill above 25 still counts in full, and then only the highest one does.
	var cap := Content.knob("combat_armor_bonus_cap")
	var total := 0.0
	var top := 0.0
	for id in boosts.get("armor", {}):
		var v := float(boosts["armor"][id][0])
		total += v
		top = maxf(top, v)
	var now: float = preload("res://actor.gd").game_s()
	for id in skill_armor:  # AM-1: untyped fixed armor from descriptions (gated ones while the gate holds), same cap
		if skill_armor[id].until > now:
			for e in skill_armor[id].entries:
				if e.vs == "" and _armor_on(e):
					total += float(e.pts)
					top = maxf(top, float(e.pts))
	return int(top if top > cap else minf(total, cap))


func attack_interval_mult() -> float:
	## DS-2, AS-1 (RULES.md, attack-speed effects): each "attack N% faster" (slower: negative) multiplies the attack
	## interval by (1 - N%); different effects multiply together, then the total is held to x0.67 (+33%) .. x1.5 (-50%).
	var m := 1.0
	for id in boosts.get("attack", {}):
		m *= 1.0 - float(boosts["attack"][id][0])
	return clampf(m, Content.knob("combat_attack_interval_min_mult"), Content.knob("combat_attack_interval_max_mult"))


static func skill_type(id) -> int:
	## The client skill table's type of skill id (RULES.md "Skill table fields"); -1 when unknown or not a skill id.
	var s = Content._ref("skills").get(str(id)) if id is int else null
	return int(s.get("type", -1)) if s is Dictionary else -1


func claim(id: int) -> void:
	## ON-1 (wiki "Stance", "Preparation", "Weapon spell"): one of each on a bearer; the new one ends the old.
	_t()
	var t := skill_type(id)
	if not ONE_AT_A_TIME.has(t):
		return
	var held := sources.keys()
	for key in boosts:
		held.append_array(boosts[key].keys())
	for other in held:
		if other is int and other != id and skill_type(other) == t:
			end_skill(other)
			print("opengw skills: %s replaces %s on %s (one %s at a time)" % [Content.skill_name(id), Content.skill_name(other),
				owner_node.get("display_name") if owner_node.get("display_name") else "you", ONE_AT_A_TIME[t]])


func cannot(what: String) -> bool:
	## CA-1: a "cannot <what>" effect is on this bearer now (boost key cannot_<what>; also untargetable_all / _enemy).
	var k := what if what.begins_with("untargetable") else "cannot_" + what
	return not boosts.get(k, {}).is_empty()


func took_damage() -> void:
	## CA-1: "this effect ends if the target takes damage" (Pacifism, Amity).
	for id in boosts.get("end_on_damage", {}).keys():
		print("opengw combat: %s's %s ends (took damage)" % [_who(), Content.skill_name(id)])
		end_skill(id)
	if not boosts.get("end_below", {}).is_empty():
		_end_below.call_deferred()  # GP-2: after this damage lands


func _end_below() -> void:
	## GP-2 Illusion of Weakness: "ends if damage drops your health below N% of your maximum".
	for id in boosts.get("end_below", {}).keys():
		if is_instance_valid(owner_node) and owner_node.health < float(boosts.end_below[id][0]) * owner_node.max_health:
			print("opengw combat: %s's %s ends (health below %d%%)" % [_who(), Content.skill_name(id), roundi(float(boosts.end_below[id][0]) * 100.0)])
			end_skill(id)


func reduce_from_holds(from: String, by, spell: bool) -> bool:
	## RED-2: whether a reduce_from condition holds for this hit (by: the attacker, or null when the caller has none).
	match from:
		"spell":
			return spell
		"condition", "burning", "less_health", "water_hex":
			if by == null or not is_instance_valid(by) or by.get("effects") == null:
				return false
			var fx = by.effects
			if from == "condition":
				return not fx.conditions.is_empty()
			if from == "burning":
				return fx.conditions.has("burning")
			if from == "less_health":
				return int(by.health) < int(owner_node.health)
			return fx.sources.keys().any(func(id): return id is int and int(fx.sources[id]) < 0 \
				and Content.attr_name(Content._ref("skills").get(str(id), {}).get("attribute", -1)) == WATER_MAGIC)  # the user's attribute name
	return false


const WATER_MAGIC := "Water Magic"  # Mist Form's "Water Magic hexes": a hex whose attribute has this name (Content.attr_name)


func reduce(dtype: String, dmg: int, by = null, spell := false) -> int:
	## RED-1 (wiki "Damage reduction": percentage reductions stack multiplicatively; "Order of damage modifiers": the
	## percentage ones, mantras among them, come before the subtractive ones such as Stoneflesh Aura): damage this
	## bearer takes of type dtype, after armor. Never below 0.
	if dmg <= 0:
		return dmg
	if dtype == "holy" and owner_node != null and (owner_node.is_in_group("player") or owner_node.has_meta("insignias")):
		dmg += preload("res://insignias.gd").holy_more(owner_node)  # RN-2: holy damage you take is higher (before the reductions: GUESSES)
	var before := dmg
	if not boosts.get("reverse_next", {}).is_empty() and by != null and is_instance_valid(by) and by != owner_node and by.has_method("take_damage"):
		var rid = boosts.reverse_next.keys()[0]  # EM-1d Reversal of Damage (wiki notes: before other reductions; the rest still lands; holy)
		var back := mini(dmg, int(boosts.reverse_next[rid][0]))
		end_skill(int(rid))
		dmg -= back
		print("opengw combat: Reversal of Damage: %s takes %d back (%d still lands)" % [by.get("display_name") if by.get("display_name") else "you", back, dmg])
		Fx.damage(by, preload("res://actor.gd").typed_hit(back, back, 0, by, "holy", 0.0), owner_node)
		if dmg <= 0:
			return 0
	for id in boosts.get("reduce_first", {}):  # Defy Pain's group comes first
		dmg = maxi(0, dmg - int(boosts.reduce_first[id][0]))
	var m := 1.0
	if owner_node != null and owner_node.is_in_group("spirits"):
		m *= float(preload("res://generic_skill.gd").spirit_ward(owner_node)[0])  # RT-2 Armor of Unfeeling (a percentage)
	for key in ["reduce_pct:", "reduce_pct:" + dtype] if dtype != "" else ["reduce_pct:"]:
		for id in boosts.get(key, {}):
			m *= 1.0 - clampf(float(boosts[key][id][0]), 0.0, 1.0)
	var flat := 0
	for id in boosts.get("reduce_flat", {}):
		if _shield_ok(id):
			flat += int(boosts.reduce_flat[id][0])
	if dtype in preload("res://actor.gd").PHYSICAL and owner_node != null and (owner_node.is_in_group("player") or owner_node.has_meta("runes") or owner_node.has_meta("insignias")):
		flat += preload("res://runes.gd").absorb(owner_node) + preload("res://insignias.gd").physical_less(owner_node)  # RN-1 rune_abs1-3, RN-2 insignia: with the subtractive reductions
	if not boosts.get("ench_reduce", {}).is_empty():  # SN-2 Shadow Form (dev-qa): N points per Assassin enchantment on the bearer
		flat += int(boosts.ench_reduce.values()[0][0]) * preload("res://generic_skill.gd").assassin_enchantments(owner_node)
	for key in boosts.keys():  # RED-2: "less damage from <attackers>": joins its group when the attacker fits
		if not String(key).begins_with("reduce_from:"):
			continue
		var parts := String(key).split(":")  # reduce_from:<from>:<pct|flat>
		if not reduce_from_holds(parts[1], by, spell):
			continue
		for id in boosts[key]:
			if parts[2] == "pct":
				m *= 1.0 - clampf(float(boosts[key][id][0]), 0.0, 1.0)
			else:
				flat += int(boosts[key][id][0])
	var out := maxi(0, roundi(dmg * m) - flat)
	if not boosts.get("hit_cap_pct", {}).is_empty() and owner_node != null and owner_node.get("max_health") != null:  # EM-1d Protective Spirit
		out = mini(out, int(ceil(float(owner_node.max_health) * float(boosts.hit_cap_pct.values()[0][0]))))
	if out != before:
		print("opengw combat: %s takes %d of %d (damage reduction)" % [owner_node.get("display_name") if owner_node.get("display_name") else "you", out, before])
	return out


func signet_mult() -> float:
	## EL-2 (Rust): "take twice as long to activate signets" while it lasts; inside CA-1's cap (x2.5).
	var m := 1.0
	for id in boosts.get("signet_slow", {}):
		m = maxf(m, float(boosts.signet_slow[id][0]))
	return minf(m, Content.knob("combat_cast_mult_max"))


func crit_taken() -> float:
	## IM-1: 0 while this bearer is immune to critical hits (Stone Sheath, Stoneflesh Aura, Balanced Stance), else 1.
	if owner_node != null and owner_node.is_in_group("spirits") and preload("res://generic_skill.gd").spirit_ward(owner_node)[1]:
		return 0.0  # RT-2 Armor of Unfeeling
	return 0.0 if not boosts.get("crit_immune", {}).is_empty() else 1.0


func crit_ok() -> float:
	## RED-3 (Dulled Weapon: "cannot achieve a critical hit"): 0 while a no_crit boost is on this bearer, else 1.
	return 0.0 if not boosts.get("no_crit", {}).is_empty() else 1.0


func closest_minion():
	## TG-4d: this bearer's nearest living minion (minion.gd: group "minions", master = its caster), or null.
	var best = null
	var d := INF
	for mn in owner_node.get_tree().get_nodes_in_group("minions"):
		if is_instance_valid(mn) and mn.alive() and mn.get("master") == owner_node:
			var x: float = owner_node.global_position.distance_to(mn.global_position)
			if x < d:
				d = x
				best = mn
	return best


func attr_bonus(attr) -> int:
	## TG-4d: "+N <attribute>" (fixed) and "<attribute> increases by N%" (of the rank before it) effects on this bearer.
	if attr == null:
		return 0
	var a := Content.txt(attr).to_lower()
	var n := 0
	for id in boosts.get("attr_plus:" + a, {}):
		n += int(boosts["attr_plus:" + a][id][0])
	for id in boosts.get("attr_plus:all", {}):  # "+N to all attributes" (a consumable's effect)
		n += int(boosts["attr_plus:all"][id][0])
	return n


func attr_pct(attr) -> float:
	if attr == null:
		return 0.0
	var a := Content.txt(attr).to_lower()
	var p := 0.0
	for id in boosts.get("attr_pct:" + a, {}):
		p += float(boosts["attr_pct:" + a][id][0])
	return p / 100.0


func attack_pen() -> float:
	## MK-1b (Judge's Insight's "+20% armor penetration" on the ally's attacks): the strongest, while it lasts.
	return _boost("attack_pen")


func attack_dtype() -> String:
	## MK-1 (Judge's Insight: "target ally's attacks deal holy damage"): this bearer's attacks' damage type while it
	## lasts ("" = its weapon's).
	for id in boosts.get("attack_dtype", {}):
		return String(owner_node.get_meta("attack_dtype_%d" % id, ""))
	return ""


func deal_less() -> int:
	## PS-1 ("deals N less damage", Empathy, Dulled Weapon): fixed damage off each of this bearer's hits while it lasts.
	var n := 0
	for id in boosts.get("deal_less", {}):
		n += int(boosts.deal_less[id][0])
	return n


var _kinds_now: Array = []  # HX-2c: the kinds of the action being fired (Frustration's "skill_interrupted")


func on_action(kinds: Array, target = null) -> void:
	_kinds_now = kinds
	var Sp := preload("res://spirit.gd")
	if "hit" in kinds and Sp.covering(owner_node, Sp.PREDATORY_SEASON) and owner_node.alive():  # NR-2: "if any of your attacks hit, you gain 5 Health"
		Fx.heal(owner_node, int(Content.knob("skill_predatory_heal")))
	if "dies" in kinds and not conditions.is_empty() and Sp.covering(owner_node, Sp.PESTILENCE):  # NR-2 Pestilence
		var reach := Content.range_in("in_the_area")
		var n := 0
		for o in preload("res://generic_skill.gd").everyone(owner_node.get_tree()):
			if o != owner_node and is_instance_valid(o) and o.alive() and o.get("effects") != null and not o.is_in_group("spirits") \
					and not o.effects.conditions.is_empty() and o.dist(owner_node) <= reach:
				for c in conditions:
					Fx.condition(o, c, float(conditions[c]))
				n += 1
		print("opengw skills: Pestilence: %s's conditions spread to %d creature(s)" % [_who(), n])
	if ("skill" in kinds or "attack" in kinds) and preload("res://spirit.gd").covering(owner_node, preload("res://spirit.gd").QUICKSAND):
		print("opengw skills: Quicksand: %s loses 1 energy" % _who())  # NR-1: "each time they attack or use a skill"
		Fx.lose_energy(owner_node, 1)
	## TG-1 (each skill's own text, desc_rules trigger): this bearer just attacked / hit with an attack / used a skill /
	## cast a spell (kinds); each hex or enchantment on it with a matching "whenever target ..." clause fires once.
	preload("res://generic_skill.gd").next_action(owner_node, kinds, target)  # NX-1
	## AS-3: "<it> ends if you use a skill" (Berserker Stance) ends on any other skill ("id:N" names the one used).
	if "spell" in kinds:  # EL-2: Ether Renewal: +energy and +health for each enchantment on you, per spell you cast
		for id in boosts.get("spell_renew", {}).keys():
			var sr: Dictionary = Defs.rules(id).get("spell_renew", {})
			var rk := int(boosts.spell_renew[id][0])
			var n := 0
			for s in sources.keys():
				if s is int and skill_type(s) == 6 and int(sources[s]) >= 0:
					n += 1
			var D := preload("res://desc_rules.gd")
			var pool = preload("res://generic_skill.gd").energy_pool(owner_node)
			if pool != null:
				pool.energy = clampf(float(pool.energy) + D.value(id, int(sr.energy), rk) * n, 0.0, float(pool.energy_cap()))
			Fx.heal(owner_node, D.value(id, int(sr.health), rk) * n)
			print("opengw combat: %s's %s: %d enchantment(s): +%d energy, +%d health" % [_who(), Content.skill_name(id), n, D.value(id, int(sr.energy), rk) * n, D.value(id, int(sr.health), rk) * n])
	if "miss" in kinds:  # MS-1: one of this bearer's attacks failed to hit (a miss, a block or a dodged shot)
		for id in boosts.get("end_on_miss", {}).keys():
			print("opengw combat: %s's %s ends (an attack failed to hit)" % [_who(), Content.skill_name(id)])
			end_skill(id)
	if "bow" in kinds and ("hit" in kinds or "miss" in kinds):  # MS-1: Marksman's Wager
		for id in boosts.get("arrow_wager", {}).keys():
			var lose := int(Defs.rules(id).get("arrow_wager", {}).get("lose", 0))
			var dv: float = float(boosts["arrow_wager"][id][0]) if "hit" in kinds else -float(lose)
			var su = owner_node.get_node_or_null("Skills")
			var who = su if su != null else owner_node
			who.energy = clampf(float(who.energy) + dv, 0.0, float(who.energy_cap()))
			print("opengw combat: %s's %s: %+.0f energy (arrow %s)" % [_who(), Content.skill_name(id), dv, "hit" if "hit" in kinds else "failed"])
	if "skill_done" in kinds:  # HX-2b Wastrel's Worry: "if that foe successfully uses a skill, [it] ends prematurely and does no damage"
		for id in sources.keys():
			if id is int and Defs.rules(id).get("end_strike", {}).get("cancel_on_skill", false) and owner_node.has_meta("end_strike_%d" % id):
				owner_node.remove_meta("end_strike_%d" % id)
				print("opengw combat: %s used a skill: %s ends, no damage" % [_who(), Content.skill_name(id)])
				end_skill(id)
	if "dies" in kinds and not boosts.get("death_strike", {}).is_empty():  # HX-2b Icy Veins
		var did = boosts.death_strike.keys()[0]
		var dv := int(boosts.death_strike[did][0])
		var dby = owner_node.get_meta("death_strike_by") if owner_node.has_meta("death_strike_by") else null
		var dr: Dictionary = Defs.rules(int(did)).death_strike
		for o in owner_node.get_tree().get_nodes_in_group("actors") + owner_node.get_tree().get_nodes_in_group("players"):
			if o != owner_node and is_instance_valid(o) and o.alive() and (o.get("hostile") == true) == (owner_node.get("hostile") == true) and _units(owner_node, o) <= Content.range_in("nearby"):
				Fx.damage(o, preload("res://actor.gd").typed_hit(dv, dv, 0, o, String(dr.dtype), 0.0, dby if dby != null and is_instance_valid(dby) else null, true), dby if dby != null and is_instance_valid(dby) else null)
		print("opengw combat: %s dies under %s: nearby foes struck for %d" % [_who(), Content.skill_name(int(did)), dv])
	if "skill" in kinds and not boosts.get("elite_drain", {}).is_empty():  # EM-2c Price of Pride: the next elite skill this bearer uses
		for k in kinds:
			if String(k).begins_with("id:") and Content.elite(int(String(k).substr(3))):
				var pid = boosts.elite_drain.keys()[0]
				var lost := Fx.lose_energy(owner_node, int(boosts.elite_drain[pid][0]))
				print("opengw combat: %s uses an elite skill: loses %d energy (%s)" % [_who(), lost, Content.skill_name(int(pid))])
				end_skill(int(pid))
				break
	if "skill" in kinds:
		for id in boosts.get("end_on_skill", {}).keys():
			if not ("id:%d" % id) in kinds:
				print("opengw combat: %s's %s ends (a skill was used)" % [_who(), Content.skill_name(id)])
				end_skill(id)
	if "hit" in kinds:
		_party_hit(target)  # TG-5 C: an Order on a party member of this side
	for id in triggers.keys():
		if not sources.has(id):
			triggers.erase(id)  # its hex or enchantment is gone
			continue
		var tr: Dictionary = triggers[id]
		if tr.get("party", false):
			continue  # (fired for whoever hits: _party_hit)
		if not kinds.any(func(k): return k in tr.on):
			continue
		if tr.get("less_health", false) and (target == null or not is_instance_valid(target) or target.get("health") == null or int(target.health) >= int(owner_node.health)):
			continue
		if tr.has("weapon") and _weapon_type() != String(tr.weapon):
			continue  # TG-2: "whenever you attack with a sword": only with one
		if tr.get("gate") and not (target != null and is_instance_valid(target) and preload("res://generic_skill.gd").target_is(target, String(tr.gate))):
			continue  # TG-5 H: "strikes an attacking foe" / "interrupting spells"
		if tr.has("chance") and Game.roll() >= float(tr.chance):
			continue
		if tr.effect == "mind_wrack" and target != tr.by:
			continue  # TG-5 H: only its caster's Mesmer skills
		if tr.effect == "party_heal_cost":  # TG-5 H: Mist Form: allies in earshot healed N% of the spell's energy cost
			for k in kinds:
				if String(k).begins_with("cost:"):
					var h := roundi(float(String(k).substr(5)) * float(tr.amount) / 100.0)
					var healed := 0
					for o in preload("res://generic_skill.gd").party_of(owner_node):  # GR-1: a foe's party too
						if is_instance_valid(o) and o.alive() and not o.is_in_group("spirits") and (o.get("hostile") == true) == (owner_node.get("hostile") == true) and owner_node.dist(o) <= Content.range_in("earshot_aggro"):
							Fx.heal(o, h)
							healed += 1
					print("opengw skills: %s: %d all(y/ies) healed %d (%d%% of the cost)" % [Content.skill_name(id), healed, h, int(tr.amount)])
			continue
		if tr.effect == "mirror_stance":  # TG-5 G: the stance just used ("id:N" in kinds)
			for k in kinds:
				if String(k).begins_with("id:"):
					preload("res://generic_skill.gd").mirror_stance(tr.by, int(String(k).substr(3)))
			continue
		if tr.get("interrupt_self", false) and owner_node.has_method("interrupt"):
			owner_node.interrupt.call_deferred(Content.skill_name(id))  # GP-2 Clumsiness: this attack (its swing starts after the call)
		_fire(id, tr, target)
		if tr.get("once", false):
			end_skill(id)  # GP-2: "the next time": spent


func _party_hit(target) -> void:
	## TG-5 C: this bearer (a party member or a player) hit with an attack: every "whenever a party member hits ..." on
	## any of its side (its caster's Order) fires for it on that target.
	var me = owner_node
	var side: bool = me.get("hostile") == true
	var Mods := preload("res://mods.gd")
	var physical: bool = Mods.damage_type(Mods.weapon_of(me)) in Mods.PHYSICAL
	var seen := {}
	for n in me.get_tree().get_nodes_in_group("players") + me.get_tree().get_nodes_in_group("party") + me.get_tree().get_nodes_in_group("actors"):
		if seen.has(n) or not is_instance_valid(n) or n.get("effects") == null or (n.get("hostile") == true) != side or not n.alive():
			continue
		seen[n] = true  # (a party member is an actor too: once)
		for id in n.effects.triggers.keys():
			var tr: Dictionary = n.effects.triggers[id]
			if not tr.get("party", false) or not n.effects.sources.has(id):
				continue
			if tr.get("physical", false) and not physical:
				continue
			if tr.get("not_other_necro", false) and sources.keys().any(func(s): return s is int and s != id and skill_type(s) == 6 \
					and int(Content._ref("skills").get(str(s), {}).get("profession", 0)) == 4):
				continue  # "not under the effects of another Necromancer enchantment"
			var n2 := int(tr.amount)
			var who: String = me.get("display_name") if me.get("display_name") else "you"
			match String(tr.effect):
				"party_damage":
					if target != null and is_instance_valid(target) and target.alive():
						Fx.damage(target, n2, me)
					print("opengw skills: %s: %s does +%d damage" % [Content.skill_name(id), who, n2])
				"party_adrenaline":
					var su = me.get_node_or_null("Skills")
					if su != null:
						su.gain_adrenaline()
					elif me.has_method("gain_adrenaline"):
						me.gain_adrenaline()
					print("opengw skills: %s: %s gains a hit of adrenaline" % [Content.skill_name(id), who])
				"party_steal":
					var got := 0
					if target != null and is_instance_valid(target) and target.alive():
						got = preload("res://generic_skill.gd").steal_health(target, me, n2)  # RV-12b: life stealing (not damage)
					print("opengw skills: %s: %s steals %d health" % [Content.skill_name(id), who, got])


func _weapon_type() -> String:
	var w = owner_node.weapon() if owner_node.has_method("weapon") else owner_node.get("weapon")
	return Content.txt(w.get("weapon_type", "")) if w is Dictionary else ""


func _fire(id: int, tr: Dictionary, target = null) -> void:
	var me = owner_node
	var by = tr.by if tr.by != null and is_instance_valid(tr.by) else null
	var n := int(tr.amount)
	if tr.has("per_count"):  # SC-1 #3: N for each <thing> at this moment (Channeling, Arcane Zeal), up to its max
		var cnt: int = preload("res://generic_skill.gd").per_count(me, null, String(tr.per_count), 0.0)
		n *= cnt
		if tr.has("per_max_amount"):
			n = mini(n, int(tr.per_max_amount))
	var who: String = me.get("display_name") if me.get("display_name") else "you"
	var near := func(reach: float) -> Array:  # its own side, around it
		var out := []
		for o in me.get_tree().get_nodes_in_group("actors") + me.get_tree().get_nodes_in_group("players"):
			if o != me and is_instance_valid(o) and o.alive() and (o.get("hostile") == true) == (me.get("hostile") == true) \
					and _units(me, o) <= reach:
				out.append(o)
		return out
	match String(tr.effect):
		"interrupt_near":  # GP-2 Panic: all other nearby foes (the bearer's side) are interrupted
			var hit: Array = near.call(Content.range_in("nearby")).filter(func(o): return o.has_method("interrupt"))
			for o in hit:
				Fx.interrupt(o, Content.skill_name(id))
			print("opengw combat: %s's %s: %s used a skill: %d nearby interrupted" % [who, Content.skill_name(id), who, hit.size()])
		"damage":
			if tr.has("bonus_not_mesmer") and not sources.keys().any(func(s): return s is int and s != id and int(sources[s]) < 0 \
					and int(Content._ref("skills").get(str(s), {}).get("profession", 0)) == 5):
				n += int(tr.get("bonus_amount", 0))  # HX-2c Visions of Regret: no other Mesmer hex on it
			if tr.has("double_on") and String(tr.double_on) in _kinds_now:
				n = roundi(n * Content.knob("skill_interrupted_damage_mult"))  # HX-2c Frustration: a skill was interrupted
			if not tr.get("others_only", false):  # TG-4 Mark of Pain: its foe's adjacent allies only
				Fx.damage(me, n, by)
			if tr.has("then_cond") and me.alive():  # HX-2c Ineptitude: and Blinded (its own text names it, DR-4)
				Fx.condition(me, String(tr.then_cond[0]), float(tr.then_cond[1]), by)
			var also := []
			if tr.get("adjacent", false):
				also = near.call(Content.range_in("adjacent"))
				for o in also:
					Fx.damage(o, n, by)
			print("opengw skills: %s: %s%d damage%s" % [Content.skill_name(id), "" if tr.get("others_only", false) else who + " takes ", n,
				" (to %d adjacent)" % also.size() if also else ""])
		"mistrust":  # HX-2c Mistrust: its spell on one of the hex caster's allies fails (interrupt_self); N to it, 75% to its nearby allies
			if target == null or not is_instance_valid(target) or by == null or not is_instance_valid(by) or (target.get("hostile") == true) != (by.get("hostile") == true):
				return
			Fx.damage(me, n, by)
			var pct := Content.knob("skill_mistrust_nearby_pct")
			var nb: Array = near.call(Content.range_in("nearby"))
			for o in nb:
				Fx.damage(o, roundi(n * pct), by)
			print("opengw skills: %s: %s's spell fails; %d to it, %d to %d nearby" % [Content.skill_name(id), who, n, roundi(n * pct), nb.size()])
		"damage_other":  # HX-2c Scourge Enchantment: the enchantment's caster (target) takes N
			if target != null and is_instance_valid(target) and target.alive():
				Fx.damage(target, n, by)
				print("opengw skills: %s: %s takes %d (it enchanted %s)" % [Content.skill_name(id), target.get("display_name") if target.get("display_name") else "you", n, who])
		"energy_loss":
			var lost := Fx.lose_energy(me, n)
			var other := ""
			if tr.get("nearby", false):
				var ns: Array = near.call(Content.range_in("nearby"))
				if ns:
					Fx.lose_energy(ns[0], n)
					other = " and %s" % ns[0].get("display_name")
			print("opengw skills: %s: %s%s lose%s %d energy" % [Content.skill_name(id), who, other, "" if other else "s", lost])
		"heal":
			Fx.heal(me, n)
			print("opengw skills: %s: %s is healed for %d" % [Content.skill_name(id), who, n])
		"steal":
			var got: int = preload("res://generic_skill.gd").steal_health(me, by, n)  # RV-12b: life stealing (not damage)
			print("opengw skills: %s: steals %d health from %s" % [Content.skill_name(id), got, who])
		"energy":  # PR-2 Energizing Finale: the bearer gains N energy
			Fx.gain_energy(me, n)
			print("opengw skills: %s: %s gains %d energy" % [Content.skill_name(id), who, n])
		"energy_steal":
			var got := Fx.lose_energy(me, n)
			if by:
				Fx.gain_energy(by, got)
			print("opengw skills: %s: steals %d energy from %s" % [Content.skill_name(id), got, who])
		"area_condition":  # TG-4c (DR-4's strict read): the condition on each foe within reach of you, for N seconds
			var hit := 0
			for o in me.get_tree().get_nodes_in_group("actors") + me.get_tree().get_nodes_in_group("players"):
				if o != me and is_instance_valid(o) and o.alive() and (o.get("hostile") == true) != (me.get("hostile") == true) \
						and _units(me, o) <= Content.range_in(Content.txt(tr.get("reach", "adjacent")), 156.0):
					Fx.condition(o, String(tr.condition), float(n), me)
					hit += 1
			print("opengw skills: %s: %d %s foe(s): %s for %d s" % [Content.skill_name(id), hit, tr.get("reach", "adjacent"), tr.condition, n])
		"shivers":  # TG-6 Spinal Shivers: this hexed foe took that damage: interrupted if using a skill; then its caster loses N energy or it ends
			if preload("res://generic_skill.gd").using(me) <= 0 or not me.has_method("interrupt"):
				return
			Fx.interrupt(me, Content.skill_name(id))
			print("opengw skills: %s: %s is interrupted" % [Content.skill_name(id), who])
			var pls = _pool(by) if by != null else null
			if pls != null and pls.get("energy") != null and float(pls.energy) >= n:
				pls.energy -= n
				print("opengw skills: %s: its caster loses %d energy" % [Content.skill_name(id), n])
			else:
				print("opengw skills: %s ends on %s (its caster hasn't %d energy)" % [Content.skill_name(id), who, n])
				end_skill(id)
		"promise":  # AS-2 Assassin's Promise: this hexed foe died: its caster gains N energy and all its skills recharge
			if by == null:
				return
			Fx.gain_energy(by, n)
			var br: Array = preload("res://generic_skill.gd").bar_recharge(by)
			if br:
				for sid in br[1].keys():
					br[1][sid] = 0.0
			print("opengw skills: %s: %s died: %s gains %d energy, all skills recharged" % [Content.skill_name(id), who, by.get("display_name"), n])
		"crit_strip":  # AS-1 Dark Apostasy: the struck foe loses an enchantment; if one went, N energy or it ends
			if target == null or not is_instance_valid(target) or target.get("effects") == null:
				return
			var held: Array = preload("res://generic_skill.gd").enchantments_on(target)  # RV-11: sources and boosts (RV-8's helper)
			if held.is_empty():
				return
			var gone = held[0]  # which one: the first held (GUESSES)
			Fx.end_effect(target, gone)  # RV-11: through end_skill (its on-end, boosts and metas go too)
			print("opengw skills: %s: %s loses %s" % [Content.skill_name(id), target.get("display_name"), Content.skill_name(gone)])
			var plc = _pool(me)
			if plc.get("energy") != null and float(plc.energy) >= n:
				plc.energy -= n
				print("opengw skills: %s: %s loses %d energy" % [Content.skill_name(id), who, n])
			else:
				print("opengw skills: %s ends on %s (not %d energy)" % [Content.skill_name(id), who, n])
				end_skill(id)
		"energy_or_end":  # TG-4d Mantra of Celerity: lose N energy, or it ends
			var pl = _pool(me)
			if pl.get("energy") != null and float(pl.energy) >= n:
				pl.energy -= n
				print("opengw skills: %s: %s loses %d energy" % [Content.skill_name(id), who, n])
			else:
				print("opengw skills: %s ends on %s (not %d energy)" % [Content.skill_name(id), who, n])
				end_skill(id)
		"hit_condition":  # TG-4d Melandru's Arrows: the arrow's target gets the condition; +N if it's enchanted
			if target != null and is_instance_valid(target) and target.alive() and target.get("effects") != null:
				Fx.condition(target, String(tr.condition), float(n), me)
				if tr.has("bonus_amount") and target.effects.enchanted():
					Fx.damage(target, int(tr.bonus_amount), me)
					print("opengw skills: %s: +%d on the enchanted %s" % [Content.skill_name(id), int(tr.bonus_amount), target.get("display_name")])
		"strike_back":  # MK-1 Scourge Healing: the one who healed this foe (target) takes N
			if target != null and is_instance_valid(target) and target.alive() and target != me:
				Fx.damage(target, n, by if by else me)
				print("opengw skills: %s: %s takes %d (healed %s)" % [Content.skill_name(id), target.get("display_name") if target.get("display_name") else "you", n, who])
		"boon":  # MK-2 Divine Boon: your Protection Prayers / Divine Favor spell's ally (target) is healed N; you lose 1 energy
			if target != null and is_instance_valid(target) and target.alive():
				Fx.heal(target, n)
			Fx.lose_energy(me, int(tr.get("lose", 1)))
			print("opengw skills: %s: %s healed for %d, %s loses %d energy" % [Content.skill_name(id), target.get("display_name") if target != null and is_instance_valid(target) and target.get("display_name") else "you", n, who, int(tr.get("lose", 1))])
		"allies_heal":  # TG-4b Avatar of Dwayna: you and allies in earshot (as DS-5's party buffs)
			var all: Array = [me] + near.call(Content.range_in("earshot_aggro"))
			for o in all:
				Fx.heal(o, n)
			print("opengw skills: %s: %d in earshot healed for %d" % [Content.skill_name(id), all.size(), n])
		"area_energy_steal":  # TG-4b Avatar of Lyssa: from each nearby foe
			var got := 0
			for o in me.get_tree().get_nodes_in_group("actors") + me.get_tree().get_nodes_in_group("players"):
				if o != me and is_instance_valid(o) and o.alive() and (o.get("hostile") == true) != (me.get("hostile") == true) \
						and _units(me, o) <= Content.range_in("nearby"):
					got += Fx.lose_energy(o, n)
			Fx.gain_energy(me, got)
			print("opengw skills: %s: %s steals %d energy from nearby foes" % [Content.skill_name(id), who, got])
		"renew":  # TG-4b: the effect starts again for its full duration (its own cast, at the rank it was cast)
			preload("res://generic_skill.gd").apply(by if by else me, preload("res://skills.gd").skill(id), null, 0, int(tr.get("rank", 0)))
			print("opengw skills: %s renews on %s" % [Content.skill_name(id), who])
		"caster_heal":  # TG-4
			if by and by.alive():
				Fx.heal(by, n)
			print("opengw skills: %s: its caster is healed for %d (%s)" % [Content.skill_name(id), n, who])
		"caster_energy":
			if by:
				var pool = _pool(by)
				if tr.has("cap_amount") and pool != null:  # TG-5 B: "cannot raise your energy above N"
					n = clampi(int(tr.cap_amount) - int(pool.energy), 0, n)
				Fx.gain_energy(by, n)
			print("opengw skills: %s: its caster gains %d energy (%s)" % [Content.skill_name(id), n, who])
		"burn_self":  # TG-5 E: Mark of Rodgort: the hexed foe struck for fire damage is set on fire (the table lists burning)
			if "burning" in preload("res://generic_skill.gd").causes(preload("res://skills.gd").skill(id)):
				add_condition("burning", float(n), by)
		"caster_heal", "caster_heal_energy":  # TG-5 B: Mantra of Signets, Boon of Creation
			if by and by.alive():
				Fx.heal(by, n)
				if tr.effect == "caster_heal_energy":
					Fx.gain_energy(by, int(tr.get("amount2", 0)))
			print("opengw skills: %s: %s gains %d health%s" % [Content.skill_name(id), by.get("display_name") if by and by.get("display_name") else "you", n,
				" and %d energy" % int(tr.get("amount2", 0)) if tr.effect == "caster_heal_energy" else ""])
		"creature_damage", "creature_allies":  # TG-5 G: around the creature just made (target)
			if target == null or not is_instance_valid(target):
				return
			var reach := Content.range_in("nearby")
			var foes_side: bool = tr.effect == "creature_damage"
			var hit := 0
			for o in me.get_tree().get_nodes_in_group("actors") + me.get_tree().get_nodes_in_group("players"):
				if o == target or not is_instance_valid(o) or not o.alive() or o.get("effects") == null:
					continue
				if ((o.get("hostile") == true) != (me.get("hostile") == true)) != foes_side or target.dist(o) > reach:
					continue
				if foes_side:
					if hit >= int(tr.get("amount2", 0)):
						break
					Fx.damage(o, load("res://actor.gd").typed_hit(n, n, int(Content.knob("combat_damage_per_level")) * int(me.level), o, Content.txt(tr.get("dtype", ""))), me)
				else:
					Fx.heal(o, n)
					if not o.effects.conditions.is_empty():
						o.effects.remove_condition(o.effects.conditions.keys()[0])
				hit += 1
			print("opengw skills: %s: %d %s near the creature" % [Content.skill_name(id), hit, "foe(s) struck for %d" % n if foes_side else "all(y/ies) healed %d, 1 condition off" % n])
		"caster_energy_loss":  # TG-5 I: Succor: the ally cast a spell: its caster loses N energy
			var lost := Fx.lose_energy(by, n) if by else 0
			print("opengw skills: %s: %s cast a spell: %s loses %d energy" % [Content.skill_name(id), who, by.get("display_name") if by and by.get("display_name") else "you", lost])
		"self_energy":  # RT-1: Weapon of Fury: this bearer gains N energy
			var pool = preload("res://generic_skill.gd").energy_pool(me)
			if pool != null:
				pool.energy = minf(pool.energy + n, pool.energy_cap())
			print("opengw skills: %s: %s gains %d energy" % [Content.skill_name(id), who, n])
		"interrupt_target":  # TG-5 H: Wailing Weapon, Dwarven Battle Stance, Call of Disruption: the foe just hit
			if target != null and is_instance_valid(target) and target.has_method("interrupt"):
				Fx.interrupt(target, Content.skill_name(id))
				print("opengw skills: %s: %s is interrupted" % [Content.skill_name(id), target.get("display_name") if target.get("display_name") else "you"])
		"mind_wrack":  # TG-5 H: 1 energy off, the pair per point lost; at 0 energy it ends with the pair-2 damage
			var lost := Fx.lose_energy(me, 1)
			if lost > 0:
				Fx.damage(me, n * lost, by)
			var pool = _pool(me)
			if pool.get("energy") != null and float(pool.energy) <= 0.0:
				Fx.damage(me, int(tr.get("amount2", 0)), by)
				end_skill(id)
				print("opengw skills: %s ends: %s is out of energy (%d damage)" % [Content.skill_name(id), who, int(tr.get("amount2", 0))])
			else:
				print("opengw skills: %s: %s loses %d energy, takes %d" % [Content.skill_name(id), who, lost, n * lost])
		"self_cure":  # TG-5 F: Purifying Finale: this bearer loses N conditions
			var gone := 0
			for c in conditions.keys().slice(0, n):
				remove_condition(c)
				gone += 1
			print("opengw skills: %s: %s loses %d condition(s)" % [Content.skill_name(id), who, gone])
		"end_self":  # TG-5 F: "Fall Back!" ends on the ally when it hits
			end_skill(id)
			print("opengw skills: %s ends on %s (it hit)" % [Content.skill_name(id), who])
		"party_cure":  # TG-5 F: Avatar of Melandru: all party members in earshot (you too) lose N conditions
			var all: Array = [me] + near.call(Content.range_in("earshot_aggro"))
			var cured := 0
			for o in all:
				if o.get("effects") != null and not o.effects.conditions.is_empty():
					for c in o.effects.conditions.keys().slice(0, n):
						o.effects.remove_condition(c)
					cured += 1
			print("opengw skills: %s: %d in earshot lose a condition" % [Content.skill_name(id), cured])
		"target_cure":  # TG-5 B: Wielder's Remedy: that ally loses N conditions
			var gone := 0
			if target != null and is_instance_valid(target) and target.get("effects") != null:
				for c in target.effects.conditions.keys().slice(0, n):
					target.effects.remove_condition(c)
					gone += 1
			print("opengw skills: %s: %d condition(s) off %s" % [Content.skill_name(id), gone, target.get("display_name") if target and target.get("display_name") else "you"])
		"area_damage":  # TG-2: the foes adjacent to you (or to that target), at the skill's damage type
			var c = target if tr.get("center") == "target" and target != null and is_instance_valid(target) else me
			var reach: float = Content.range_in(Content.txt(tr.get("reach", "adjacent")), 156.0)  # TG-4b Mirage Cloak: nearby
			var hit := 0
			for o in me.get_tree().get_nodes_in_group("actors") + me.get_tree().get_nodes_in_group("players"):
				if o != me and o != c and not (tr.get("other", false) and o == target) and is_instance_valid(o) and o.alive() and (o.get("hostile") == true) != (me.get("hostile") == true) \
						and _units(c, o) <= reach:
					Fx.damage(o, load("res://actor.gd").typed_hit(n, n, int(Content.knob("combat_damage_per_level")) * int(me.level), o, preload("res://desc_rules.gd").dtype(id)), me)
					hit += 1
			if tr.has("caster_loss_amount") and by and by.alive():  # TG-4 Dark Aura: "you lose N health" (health loss, as HS-1)
				var lose := int(tr.caster_loss_amount)
				if by.health > lose:
					by.health -= lose
				else:
					Fx.damage(by, by.health, null)
			var loss := 0
			if tr.has("self_loss"):
				loss = Fx.lose_energy(me, int(tr.self_loss_amount))
			print("opengw skills: %s: %d foe(s) %s %s take %d%s" % [Content.skill_name(id), hit, Content.txt(tr.get("reach", "adjacent")) + " to",
				"the target" if c != me else who, n, ", %s loses %d energy" % [who, loss] if tr.has("self_loss") else ""])


static func _units(a: Node3D, b: Node3D) -> float:
	## TG fix (build-impl4): the distance in game units, as the ranges (Content.range_in) are (was world metres).
	var d := b.global_position - a.global_position
	return Vector2(d.x, d.z).length() / preload("res://game.gd").SCALE  # ground distance, as actor.gd dist()


static func _pool(x):
	return x.get_node("Skills") if x.has_node("Skills") else x


static func _lose_energy(x, n: int) -> int:
	if n <= 0 or x == null or not is_instance_valid(x):
		return 0
	var pl = _pool(x)
	if pl.get("energy") == null:
		return 0
	var got := mini(n, int(pl.energy))
	pl.energy -= got
	return got


static func _gain_energy(x, n: int) -> float:
	if n <= 0 or x == null or not is_instance_valid(x):
		return 0.0
	var pl = _pool(x)
	if pl.get("energy") == null:
		return 0.0
	var was := float(pl.energy)
	var cap := float(pl.energy_cap()) if pl.has_method("energy_cap") else was + float(n)
	pl.energy = minf(was + float(n), cap)
	return maxf(0.0, float(pl.energy) - was)


func _armor_on(e: Dictionary) -> bool:
	## AM-1: an armor entry's gate on this bearer: not moving / suffering from a condition.
	match e.gate:
		["self_not_moving"]:
			return Vector2(owner_node.velocity.x, owner_node.velocity.z).length() <= 0.1
		["self_condition"]:
			return not conditions.is_empty()
	return true


func skill_armor_vs(dtype: String) -> int:
	## AM-1: the typed armor skills give against dtype (physical / elemental group), while they last and their gate holds.
	var now: float = preload("res://actor.gd").game_s()
	var total := 0
	for id in skill_armor.keys():
		if skill_armor[id].until <= now:
			skill_armor.erase(id)
			continue
		for e in skill_armor[id].entries:
			var group: Array = preload("res://actor.gd").PHYSICAL if e.vs == "physical" else (preload("res://actor.gd").ELEMENTAL if e.vs == "elemental" else [])
			if dtype in group and _armor_on(e):
				total += int(e.pts)
	return total


func spend(key: String, id) -> void:
	## FX-LIFE: the one way a boost or held entry ends outside end_skill.
	boosts[key].erase(id)


func end_skill(id: int) -> void:
	## Everything skill id put on this combatant: regen pips, boosts, a bow preparation, the effects bar's timer.
	preload("res://events.gd").emit("effect_end", owner_node, {skill_id = id, early = sources.has(id)})  # FX-2
	skill_armor.erase(id)  # AM-1
	if sources.has(id):  # GC-3: removed before its time: its "when ... ends" still happens; RV-6: at its caster's rank
		var by = (owner_node.get_meta("fx_by_%d" % id) if owner_node.has_meta("fx_by_%d" % id) else null)
		preload("res://generic_skill.gd").on_end(owner_node, id, by if by != null and is_instance_valid(by) else null)
	elif owner_node.has_meta("sh1_from_%d" % id) and owner_node.has_method("alive") and owner_node.alive():
		# SH-2 (its own text: "when Shadow of Haste ends, you return to your original location"): a stance (a boost, not
		# a source) ended early, e.g. by another stance (ON-1), steps back now, not only when its time is up
		owner_node.global_position = owner_node.get_meta("sh1_from_%d" % id)
		owner_node.remove_meta("sh1_from_%d" % id)
		print("opengw skills: %s ends early: %s steps back to where it was cast (SH-2)" % [Content.skill_name(id), _who()])
	sources.erase(id)
	for key in boosts:
		boosts[key].erase(id)
	for m in ["fx_end_%d", "fx_len_%d", "fx_by_%d", "fx_timer_%d", "generic_cast_%d"]:
		if owner_node.has_meta(m % id):
			owner_node.remove_meta(m % id)


func _reapply_refrains() -> void:
	## RF-1 (each Refrain's own text): "this echo is reapplied every time a chant or shout ends on that ally": every
	## Refrain still on this bearer starts its full duration again (its regen source's timer, its timed boosts).
	var D := preload("res://desc_rules.gd")
	for id in sources.keys():
		if id is int and Defs.rules(id).get("refrain", false) and owner_node.has_meta("fx_len_%d" % id):
			var secs := float(owner_node.get_meta("fx_len_%d" % id))
			preload("res://generic_skill.gd")._timed(owner_node, id, int(sources[id]), secs, owner_node.get_meta("fx_by_%d" % id) if owner_node.has_meta("fx_by_%d" % id) else null)
			print("opengw skills: %s on %s is reapplied (%.0f s): a chant or shout ended" % [Content.skill_name(id), _who(), secs])
	for id in _refrain_secs.keys():
		var on := false
		for key in boosts:
			if boosts[key].has(id):
				boosts[key][id][1] = float(_refrain_secs[id])
				on = true
		if on:
			print("opengw skills: %s's effects on %s are reapplied (%.0f s): a chant or shout ended" % [Content.skill_name(int(id)), _who(), float(_refrain_secs[id])])
		else:
			_refrain_secs.erase(id)  # it ran out


func has_skill(id: int) -> bool:
	## PA-6: a skill's own effect (hex, enchantment, weapon spell, boost) is on this bearer now.
	return sources.has(id) or boosts.values().any(func(b): return b.has(id))


func shout_secs(id: int, secs: float) -> float:
	## EM-1 Enduring Harmony: "chants and shouts last N% longer on target non-spirit ally": a shout or chant (table types
	## 15, 27) on this bearer while it has that boost.
	if secs <= 0.0 or boosts.get("shout_longer", {}).is_empty() or not skill_type(id) in [15, 27]:
		return secs
	return secs * (1.0 + float(boosts.shout_longer.values().map(func(v): return float(v[0])).max()))


func boost(key: String, id: int, frac: float, secs: float, enchant := false) -> void:
	secs = shout_secs(id, secs)  # EM-1 Enduring Harmony
	claim(id)
	if enchant or skill_type(id) in [3, 15, 27]:
		preload("res://generic_skill.gd").start_effect(owner_node, id, null)  # EF-2: an enchantment's boost starts it, and a stance's, shout's or chant's (Frenzy; live shows their icons)
	if Defs.rules(id).get("refrain", false):
		_refrain_secs[id] = maxf(float(_refrain_secs.get(id, 0.0)), secs)  # RF-1: its full time, for each reapply
	if not boosts.has(key):
		boosts[key] = {}
	var was: Array = boosts[key].get(id, [])
	if enchant and was.size() >= 2 and float(was[0]) > frac and float(was[1]) > 0.0:
		# RA-1 (RULES.md, wiki "Enchantment spell"): a weaker recast keeps the stronger values until the original would
		# have ended, then its own values for the rest of its duration
		var strong := minf(float(was[1]), secs)  # review: never past the recast's own end
		boosts[key][id] = [was[0], strong, frac, secs - strong]
		print("opengw combat: %s: a weaker recast of %d (%s %.2f < %.2f) keeps the stronger one for %.0f s" % [_who(), id, key, frac, float(was[0]), float(was[1])])
		return
	boosts[key][id] = [frac, secs]  # a recast refreshes, never stacks (RA-1: an enchantment at the same or a higher value acts as newly cast)


func _boost(key: String) -> float:
	var b := 0.0
	for id in boosts.get(key, {}):
		b = maxf(b, float(boosts[key][id][0]))  # the strongest one counts
	return b


func energy_regen() -> float:
	## PA-4: energy regeneration pips a skill gives this bearer for now (the strongest counts, as other boosts); NW-2:
	## less a well's energy degeneration.
	return _boost("energy_regen") - _boost("energy_degen") + _boost("energy_per_cond") * cond_hex_count()  # GP-1


func cond_hex_count() -> int:
	## GP-1: conditions plus hexes on this bearer (a hex: an effect of a skill whose table type is a hex, 4 or 8).
	var ids := {}
	for id in sources:
		ids[id] = true
	for k in boosts:
		for id in boosts[k]:
			ids[id] = true
	return conditions.size() + ids.keys().filter(func(id): return id is int and skill_type(id) in [4, 8]).size()


func damage_mult() -> float:
	## WA-1 weakness (conditions); RED-3: each skill's "deal(s) N% less damage [with attacks]" on its bearer (Flurry,
	## Life Attunement), multiplied in. MK-2: "deals N% more damage" (Vengeance).
	var m := _mult("damage", 1.0)
	for id in boosts.get("deal_more", {}):
		m *= 1.0 + float(boosts.deal_more[id][0])
	for id in boosts.get("deal_pct", {}):
		m *= 1.0 - clampf(float(boosts.deal_pct[id][0]), 0.0, 1.0)
	if owner_node != null and (owner_node.is_in_group("player") or owner_node.has_meta("insignias")):
		m *= preload("res://insignias.gd").deal_mult(owner_node)  # RN-2: 5% less with the hex insignia
	return m


func heal_mult() -> float:
	## WA-1 conditions (deep wound); HE-2: each skill's "N% more / less from healing" (several multiply).
	var m := _mult("heal", 1.0)
	for id in boosts.get("heal_mod", {}):
		m *= maxf(1.0 + float(boosts.heal_mod[id][0]), 0.0)
	if preload("res://spirit.gd").covering(owner_node, preload("res://spirit.gd").PREDATORY_SEASON):
		m *= Content.knob("skill_predatory_heal_mult")  # NR-2 Predatory Season
	return m


func damage_to_heal(amount: int) -> bool:
	## SC-1 #19 (Reversal of Fortune, Life Sheath; desc_rules convert): the next damage or life steal heals the bearer
	## instead, up to the skill's maximum, then the effect ends. true when it took the hit.
	var cv: Dictionary = boosts.get("convert", {})
	if amount <= 0 or cv.is_empty():
		return false
	var id: int = cv.keys()[0]
	var cap := int(cv[id][0])
	spend("convert", id)
	var n := mini(amount, cap)
	owner_node.health = mini(int(owner_node.health) + n, int(owner_node.max_health))
	preload("res://events.gd").emit("hp", owner_node, {hp = owner_node.health, max = owner_node.max_health, delta = n, by = null, heal = true})
	print("opengw combat: %s: %d damage becomes %d health (%s, max %d)" % [_who(), amount, n, Content.skill_name(id), cap])
	return true


func low_save(amount: int) -> void:
	## HE-3 (1504): "the next time damage drops target ally's health below N%, that ally is healed for M": this hit would
	## take the bearer below N% of its maximum: it is healed by M first (at the caster's rank), and the effect ends.
	if boosts.get("low_save", {}).is_empty() or amount <= 0:
		return
	var id: int = boosts.low_save.keys()[0]
	var rank := int(boosts.low_save[id][0])
	var ls: Dictionary = Defs.rule(id).get("low_save", {})
	var below := Desc.value(id, int(ls.get("below", 1)), rank)
	if (int(owner_node.health) - amount) * 100 >= below * int(owner_node.max_health) or int(owner_node.health) * 100 < below * int(owner_node.max_health):
		return
	spend("low_save", id)
	var n := roundi(Desc.value(id, int(ls.get("pair", 2)), rank) * heal_mult())
	owner_node.health = mini(int(owner_node.health) + n, int(owner_node.max_health))
	print("opengw combat: %s drops below %d%%: healed for %d (%s)" % [owner_node.get("display_name") if owner_node.get("display_name") else "you", below, n, Content.skill_name(id)])


func fatal_save(amount: int) -> bool:
	## HE-2: "the next time ... would take fatal damage, it is negated and that ally is healed for N": a lethal hit of
	## amount is cancelled once, the bearer healed at the caster's rank (the skill's pair), and the effect ends.
	if amount < int(owner_node.health) or boosts.get("fatal_save", {}).is_empty():
		return false
	var id: int = boosts.fatal_save.keys()[0]
	var rank := int(boosts.fatal_save[id][0])
	spend("fatal_save", id)
	var n := roundi(Desc.value(id, int(Defs.rule(id).get("fatal_save", 1)), rank) * heal_mult())
	owner_node.health = mini(int(owner_node.health) + n, int(owner_node.max_health))
	print("opengw combat: %s: %d fatal damage negated (%s), healed for %d" % [owner_node.get("display_name") if owner_node.get("display_name") else "you", amount, Content.skill_name(id), n])
	return true


func max_health_mult() -> float:
	return _mult("max_health", 1.0)


func miss_chance() -> float:
	## SC-13 (wiki "Miss"): miss chances stack multiplicatively (two 50% are 75%): conditions (blind 90%), a well's "miss
	## N% of the time" (NW-2) and hexes' "N% chance to miss" (boosts "miss").
	var hit := 1.0
	for c in conditions:
		hit *= 1.0 - float(table()[c].get("miss", 0.0))
	for id in boosts.get("miss", {}):
		hit *= 1.0 - float(boosts["miss"][id][0])
	return 1.0 - hit


func _natural(dt: float) -> void:
	## formulas.json natural_health_regen: the player and its party (not foes), out of combat 5 s: +1 pip, +1 more every
	## 2 s, at most +7. Combat = attacking, casting, fighting a target, or losing health.
	if not (owner_node.has_method("gain_xp") or owner_node.is_in_group("party")):
		return  # foes and town NPCs keep their own (foes.json behaviour)
	var fighting: bool = owner_node.get("attacking") == true or float(owner_node.get("_casting") if owner_node.get("_casting") != null else 0.0) > 0.0 \
		or (owner_node.get("target") != null and not owner_node.has_method("gain_xp")) or owner_node.health < _last_hp
	_last_hp = owner_node.health
	_calm = 0.0 if fighting else _calm + dt
	var delay := Content.knob("combat_natural_regen_delay_s")
	var pips := 0 if _calm < delay else mini(int(Content.knob("combat_natural_regen_max_pips")), 1 + int((_calm - delay) / Content.knob("combat_natural_regen_step_s")))
	if pips != int(sources.get("natural", 0)):
		if pips:
			sources["natural"] = pips
		else:
			sources.erase("natural")
		if pips <= 1 or pips == 7:  # start, end of the climb, and a reset
			print("opengw combat: %s natural regeneration %+d pips (%.0f s out of combat)" % [_who(), pips, _calm])


var _move_dot_acc := 0.0  # SN-2
var _hex_tick_acc := 0.0  # HX-2a


func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec() if Game.prof_on else 0
	_fx_tick(dt)
	if Game.prof_on:
		Game.lap("effects", t0)


func _fx_tick(dt: float) -> void:
	if not boosts.get("end_on_move", {}).is_empty() and owner_node != null and owner_node.get("velocity") != null \
			and Vector2(owner_node.velocity.x, owner_node.velocity.z).length() > 0.1:
		for id in boosts.end_on_move.keys():  # EL-1: Ice Fort "ends if you move"
			print("opengw combat: %s's %s ends (moved)" % [_who(), Content.skill_name(id)])
			end_skill(id)
	if not owner_node.alive():
		conditions.clear()
		_knock = 0.0
		return
	preload("res://glyph.gd").tick(owner_node, dt)  # GY-1: a glyph's duration
	preload("res://events.gd").emit("tick", owner_node, {seconds = dt})  # FX-2
	for wid in sources.keys():  # HX-2c Wither: "if target foe's Energy reaches 0, that foe takes N damage and Wither ends"
		if wid is int and int(sources[wid]) < 0 and Defs.rules(wid).has("zero_energy_damage"):
			var pool = preload("res://generic_skill.gd").energy_pool(owner_node)
			if pool != null and float(pool.energy) <= 0.0:
				var wby = owner_node.get_meta("fx_by_%d" % wid) if owner_node.has_meta("fx_by_%d" % wid) else null
				var wrank: int = int(preload("res://skills.gd").rank(wby, preload("res://skills.gd").skill(wid).get("attribute"))) if wby != null and is_instance_valid(wby) else 0
				var wn: int = preload("res://desc_rules.gd").value(wid, int(Defs.rules(wid).zero_energy_damage), wrank)
				Fx.damage(owner_node, wn, wby if wby != null and is_instance_valid(wby) else null)
				print("opengw skills: %s: %s is out of energy: %d damage, it ends" % [Content.skill_name(wid), _who(), wn])
				end_skill(wid)
	if not boosts.get("move_dot", {}).is_empty():  # SN-2 Shameful Fear: each second it moves, the damage
		_move_dot_acc += dt
		if _move_dot_acc >= 1.0:
			_move_dot_acc -= 1.0
			if Vector2(owner_node.velocity.x, owner_node.velocity.z).length() > 0.1:
				for id in boosts.move_dot.keys():
					var by = (owner_node.get_meta("move_dot_by") if owner_node.has_meta("move_dot_by") else null)
					print("opengw combat: %s moves under %s: %d damage" % [_who(), Content.skill_name(int(id)), int(boosts.move_dot[id][0])])
					Fx.damage(owner_node, int(boosts.move_dot[id][0]), by if by != null and is_instance_valid(by) else null)
	else:
		_move_dot_acc = 0.0
	if not boosts.get("hex_tick", {}).is_empty():  # HX-2a: a hex's N damage each second (gate "cond": while it has a condition)
		_hex_tick_acc += dt
		if _hex_tick_acc >= 1.0:
			_hex_tick_acc -= 1.0
			for id in boosts.hex_tick.keys():
				if String(owner_node.get_meta("hex_tick_gate_%d" % id, "")) == "cond" and conditions.is_empty():
					continue
				var by = owner_node.get_meta("hex_tick_by_%d" % id) if owner_node.has_meta("hex_tick_by_%d" % id) else null
				print("opengw combat: %s's %s: %d damage (each second)" % [_who(), Content.skill_name(int(id)), int(boosts.hex_tick[id][0])])
				Fx.damage(owner_node, int(boosts.hex_tick[id][0]), by if by != null and is_instance_valid(by) else null)
	else:
		_hex_tick_acc = 0.0
	if not boosts.get("wire", {}).is_empty():
		preload("res://generic_skill.gd").wire_tick(owner_node)  # SN-3 Scorpion Wire
	for key in boosts:
		for id in boosts[key].keys():
			boosts[key][id][1] -= dt
			if boosts[key][id][1] <= 0.0:
				var b: Array = boosts[key][id]
				if b.size() >= 4 and float(b[3]) > 0.0:
					boosts[key][id] = [b[2], b[3]]  # RA-1: the weaker recast's own values for the rest of its time
				else:
					spend(key, id)  # expired: its models go unless another source of the skill is up
					if key == "energy_max" and owner_node.has_method("refresh_energy_max"):
						owner_node.refresh_energy_max()  # EM-1e: your pool shrinks back
					if id is int and started.has(id) and not sources.has(id) and not boosts.values().any(func(bk): return bk.has(id)):
						started.erase(id)
						preload("res://events.gd").emit("effect_end", owner_node, {skill_id = id, early = false})  # milestone, T2: a started effect (stance, shout, chant or enchantment) ran out on its own
					if id is int and skill_type(id) in [15, 27] and not sources.has(id) and not boosts.values().any(func(bk): return bk.has(id)):
						on_action(["shout_ended"])  # TG-5 F: a shout or chant (table types 15, 27) ended on this bearer (the Finales)
						_reapply_refrains()  # RF-1
	for id in boosts.get("end_below", {}).keys():  # SC-6 2: "ends if your Health drops below N%" (Serpent's Quickness)
		if float(owner_node.health) / maxf(float(owner_node.max_health), 1.0) < float(boosts.end_below[id][0]):
			print("opengw combat: %s's %s ends (Health below %d%%)" % [_who(), Content.skill_name(id), roundi(float(boosts.end_below[id][0]) * 100.0)])
			end_skill(id)
	_sync_health()
	_apply_size()
	if _knock > 0.0:
		_knock -= dt
		if _knock <= 0.0:
			print("opengw combat: %s gets up" % _who())
	var crate: float = preload("res://spirit.gd").condition_rate(owner_node) if not conditions.is_empty() else 1.0  # EM-1 Recovery
	for c in conditions.keys():
		conditions[c] -= dt * crate
		if conditions[c] <= 0.0:
			remove_condition(c)
	_spread(dt)
	_natural(dt)
	var cap_hp := maxi(roundi(owner_node.max_health * max_health_mult()), 1)  # deep wound lowers the ceiling
	if conditions.has("deep_wound"):
		cap_hp = maxi(cap_hp, owner_node.max_health - int(table().deep_wound.get("max_health_loss_cap", 100)))  # WA-1
	if owner_node.health > cap_hp:
		owner_node.health = cap_hp
	var pips := regen_pips()
	if pips == 0:
		_frac = 0.0
		return
	_frac += pips * Content.knob("combat_regen_health_per_pip_s") * dt  # NR-2 fix: regeneration isn't healing (wiki "Deep Wound", "Predatory Season": neither touches health regeneration)
	var whole := int(_frac)  # toward zero: + and - alike
	_frac -= whole
	if whole > 0:
		owner_node.health = mini(owner_node.health + whole, cap_hp)
	elif whole < 0 and not (owner_node.has_method("invulnerable") and owner_node.invulnerable()):
		if owner_node.health + whole <= 0:  # degeneration kills: through take_damage, crediting the source
			Fx.damage(owner_node, owner_node.health, _from if _from != null and is_instance_valid(_from) else owner_node)
		else:
			owner_node.health += whole


func energy_max_bonus() -> float:
	## EM-1e: "+N maximum Energy" boosts on this bearer (Empowerment), flat, on top of the pool.
	var n := 0.0
	for id in boosts.get("energy_max", {}):
		n += float(boosts.energy_max[id][0])
	return n


func _apply_size() -> void:
	## stat verb (fx.gd stat: body_scale, hitbox_scale): the strongest size boost scales the owner's body and its collision
	## capsule from the base size saved on first use. Each tick, so the size comes back when a boost ends or is toggled off.
	if owner_node.get("body_radius") == null:  # not a body (a bare node under test)
		return
	var want := [1.0 + _boost("body_scale"), 1.0 + _boost("hitbox_scale")]
	if not owner_node.has_meta("size_applied") and want == [1.0, 1.0]:
		return
	if owner_node.get_meta("size_applied", [1.0, 1.0]) == want:
		return
	var cs: CollisionShape3D = null
	for c in owner_node.get_children():
		if c is CollisionShape3D and c.shape is CapsuleShape3D:
			cs = c
	if not owner_node.has_meta("base_size"):
		owner_node.set_meta("base_size", {radius = cs.shape.radius if cs else 0.0,
			body_radius = owner_node.body_radius})
	var base: Dictionary = owner_node.get_meta("base_size")
	if cs:
		cs.shape.radius = base.radius * want[1]
	owner_node.body_radius = base.body_radius * want[1]
	owner_node.set_meta("size_applied", want)
	print("opengw skills: %s size: body x%.2f, hitbox x%.2f" % [_who(), want[0], want[1]])


func _sync_health() -> void:
	## DS-8: max health follows the strongest "health" boost; when it ends, health is clamped to the restored max.
	var want := int(_boost("health")) + preload("res://mods.gd").max_health(owner_node)  # WP-4: the weapon's health
	var sy = preload("res://spirit.gd").covering(owner_node, preload("res://spirit.gd").SYMBIOSIS)
	if sy:  # NR-2 Symbiosis: +N per enchantment on it
		want += preload("res://spirit.gd").pair(sy, preload("res://spirit.gd").SYMBIOSIS, 2) * preload("res://generic_skill.gd").enchantments_on(owner_node).size()
	if want == _hp_bonus:
		return
	owner_node.max_health += want - _hp_bonus
	_hp_bonus = want
	if owner_node.health > owner_node.max_health:
		owner_node.health = owner_node.max_health
	print("opengw combat: %s max health %d (+%d from skills), health %d" % [_who(), owner_node.max_health, want, owner_node.health])


func health_bonus() -> int:
	## DS-8: what the "health" boost adds to the owner's max health right now.
	return _hp_bonus


func level_health(hp: int, grow := true) -> void:
	## DS-8: the owner's max health is set from its level (hp); a skill's "health" bonus stays on top of it. grow: a
	## level-up, health rises by the level's own step (not the bonus); else it is only clamped (a level set down).
	## A dead owner keeps health 0 (Q15: only a resurrection raises it); its max still rises.
	if grow and owner_node.health > 0:
		owner_node.health += hp - (owner_node.max_health - _hp_bonus)
	owner_node.max_health = hp + _hp_bonus
	owner_node.health = mini(owner_node.health, owner_node.max_health)


func _who() -> String:
	return Content.txt(owner_node.get("display_name")) if owner_node.get("display_name") else "player"
