extends Node
## RT-1: the stand-in spirit a ritual (the client exe skill table's type 22) leaves behind. From the table: its level
## (the skill's scaled number: 1 at rank 0, 6-14 at rank 15) and its lifetime (the skill's scaled duration). What a
## real spirit does differs per skill and isn't in the table, so this one is APPROXIMATE: it stands where it was cast,
## draws foes like a party member, and hits the nearest foe of the other side in reach with a creature basic attack
## at its level. Its numbers are constants.json "ritual_spirit" (a GUESS; any module may set them), defaults below.

const Fx := preload("res://fx.gd")  # FX-1
const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const DEFAULTS := {health_base = 0, health_per_level = 20, armor_base = 2.0, armor_per_level = 6.0, damage_mult = 1.0,
	attack_interval_s = 2.0, reach = 1498.0}  # RD-3: longbow range (wiki "Spirit", "Range"); was 1012 (earshot)
# MN-4 (docs/RULES.md, wiki "Spirit"): health about 20 x level, armor about 6 x level + 2, a 2 s attack at longbow
# reach; its attacks ignore armor and a critical hit deals no extra (actor.gd _strike, RD-3).

var who  # the spirit (actor.gd)
var caster
var left := 0.0  # seconds of life left
var _look := 0.0


static func cfg() -> Dictionary:
	var d: Dictionary = DEFAULTS.duplicate()
	d.merge(Content.value("ritual_spirit", {}), true)
	return d


## SP-1 (each spirit's own text; range: the skill table's area, as AR-2): spirits that act when a creature in their range
## is knocked down (effects.knock_down asks on_knockdown): Earthbind 1252: a non-spirit foe of the spirit stays down for at
## least 3 s, and the spirit loses pair 2 health each time; Brambles 947: any non-spirit creature takes 5 damage and
## bleeds for pair 2 s (DR-4: its own text names the condition).
const EARTHBIND := 1252
const BRAMBLES := 947


static func on_knockdown(victim, seconds: float) -> float:
	## The knockdown's seconds after the spirits in range have their say (Earthbind may lengthen it).
	if victim == null or not is_instance_valid(victim) or victim.is_in_group("spirits"):
		return seconds
	var Desc := preload("res://desc_rules.gd")
	for s in victim.get_tree().get_nodes_in_group("spirits"):
		if not (is_instance_valid(s) and s.alive()):
			continue
		var id := int(s.get_meta("ritual", 0))
		if not id in [EARTHBIND, BRAMBLES]:
			continue
		var reach := float(Content._ref("skills").get(str(id), {}).get("area", 0.0))
		if reach <= 0.0 or s.dist(victim) > reach:
			continue
		var rank := int(s.get_meta("ritual_rank", 0))
		if id == EARTHBIND and (victim.get("hostile") == true) != (s.get("hostile") == true):
			seconds = maxf(seconds, 3.0)
			var lose := Desc.value(id, 2, rank)
			Fx.damage(s, lose, null)
			print("opengw skills: Earthbind: %s stays down for %.1f s; the spirit loses %d" % [victim.get("display_name"), seconds, lose])
		elif id == BRAMBLES:
			Fx.damage(victim, 5, s)
			Fx.condition(victim, "bleeding", float(Desc.value(id, 2, rank)), s)
			print("opengw skills: Brambles: %s takes 5 and bleeds" % victim.get("display_name"))
	return seconds


## NR-1 (each Ranger nature ritual's own text; range: the skill table's area, as SP-1): "for non-spirit creatures
## within its range" effects, asked by the systems they change (costs, recharge, adrenaline, energy, overcast).
const PRIMAL_ECHOES := 469  # signets cost 10 Energy to use
const ENERGIZING_WIND := 474  # all skills cost 15 less Energy (minimum cost 10), recharge 25% slower
const QUICKENING_ZEPHYR := 475  # all skills recharge twice as fast, cost 30% more of the base Energy
const QUICKSAND := 1473  # lose 1 Energy each time they attack or use a skill
const ROARING_WINDS := 1725  # chants and shouts cost N (pair 2) more Energy
const INFURIATING_HEAT := 1730  # gain adrenaline twice as fast
const EQUINOX := 1212  # spells cast within its range that cause Overcast cause 10 more
# NR-2 (each one's own text, the same range):
const TRANQUILITY := 1213  # enchantments cast by non-spirit creatures within its range expire N% (pair 2) faster
const SYMBIOSIS := 468  # +N (pair 2) maximum Health for each enchantment on the creature
const PREDATORY_SEASON := 470  # all healing reduced by 20%; "if any of your attacks hit, you gain 5 Health"
const FROZEN_SOIL := 471  # cannot activate resurrection skills
const NATURES_RENEWAL := 476  # enchantments and hexes take twice as long to cast; maintaining enchantments costs twice as much
const MUDDY_TERRAIN := 477  # move 10% slower, speed boosts have no effect
const PESTILENCE := 870  # when one dies, its conditions spread to any creature in the area already suffering from a condition


static func pair(s, id: int, k: int) -> int:
	return preload("res://desc_rules.gd").value(id, k, int(s.get_meta("ritual_rank", 0))) if s != null else 0


# EM-1 (each Ritualist spirit's own text; range: the table's area, via covering):
const SPIRIT_RANGE := 2500.0  # the table's area on the passive spirits that carry one (Life, Empowerment, Earthbind)
const SOOTHING := 1266  # all foes within its range take twice as long to build adrenaline
const RECOVERY := 1748  # conditions on allies within its range expire pair-2 % faster
const SHELTER := 982  # non-spirit allies within its range can't lose more than 10% max health from one attack; it loses pair 2 then
const LIFE := 1251  # when it dies, non-spirit allies within its range are healed pair 2 for each second it was alive
const EMPOWERMENT := 1747  # allies within its range holding an item gain pair 2 maximum Health (and 10 maximum Energy: GUESSES)
const PRESERVATION := 1250  # every 4 s it heals the most hurt non-spirit ally in its range for pair 2 (GUESSES)
var _emp := 0.0
var _heal_t := 4.0


static func _foe_of(s, who) -> bool:
	return (s.get("hostile") == true) != (who.get("hostile") == true)


static func covering(who, id: int):
	## The living spirit of ritual id whose range (the table's area) holds who, a non-spirit creature; else null.
	if who == null or not is_instance_valid(who) or who.is_in_group("spirits") or not who.is_inside_tree():
		return null
	var reach := float(Content._ref("skills").get(str(id), {}).get("area", 0.0))
	if reach <= 100.0:  # EM-1 (wiki "Spirit": "unless specified in its description, the effective radius of passive
		reach = SPIRIT_RANGE  # spirits is roughly 2.7 Danger Zone radii"): records with no range (0, Shelter's 10) get the 2500 the others carry
	for s in who.get_tree().get_nodes_in_group("spirits"):
		if is_instance_valid(s) and s.has_method("alive") and s.alive() and int(s.get_meta("ritual", 0)) == id and s.dist(who) <= reach:  # DM-3: a non-actor in the group (a test's stub) crashed it
			return s
	return null


static func cost(who, sk: Dictionary, c: int) -> int:
	## NR-1: a skill's energy cost after the nature spirits covering who (Skills.effective_energy).
	if covering(who, PRIMAL_ECHOES) and int(sk.get("type", -1)) == 7:
		c = 10
	var rw = covering(who, ROARING_WINDS)
	if rw and int(sk.get("type", -1)) in preload("res://skills.gd").SHOUT_TYPES:
		c += preload("res://desc_rules.gd").value(ROARING_WINDS, 2, int(rw.get_meta("ritual_rank", 0)))
	if covering(who, ENERGIZING_WIND) and c > 10:
		c = maxi(c - 15, 10)  # (a cost of 10 or less: unchanged, GUESSES)
	if covering(who, QUICKENING_ZEPHYR):
		c += roundi(0.3 * float(sk.get("energy_cost", 0) if sk.get("energy_cost") != null else 0))
	return c


static func recharge_mult(who) -> float:
	## NR-1: Quickening Zephyr x0.5, Energizing Wind x1.25 (glyph.gd recharge, with RC-1's floor).
	return (0.5 if covering(who, QUICKENING_ZEPHYR) else 1.0) * (1.25 if covering(who, ENERGIZING_WIND) else 1.0)


## NR-3 (each ritual's own text and its wiki page): the damage and arrow spirits. Greater Conflagration (attacker in
## range, wiki "Anomaly ... requires the attacker to be inside"): physical damage becomes fire; Conflagration (attacker:
## "changes the damage type output"): arrows that hit strike for fire; Winter (the target: "changes the elemental damage
## received to cold"; its Anomaly: "requires either the attacker or the damage receiver to be inside"): elemental damage
## becomes cold; Conflagration's Anomaly: "also causes Bone Fiend attacks and spear attacks to strike with fire damage"; Winnowing (+4 on physical: its page's Bug note: creatures in range
## DEAL it, not take it; the game's behaviour is ours); Favorable Winds (attacker): arrows twice as fast, +6 damage.
## High Winds: no number anywhere (its page is historical content): a GAP.
const WINTER := 462
const WINNOWING := 463
const GREATER_CONFLAGRATION := 465
const CONFLAGRATION := 466
const FAVORABLE_WINDS := 472
const PHYSICAL := ["blunt", "piercing", "slashing"]
const ELEMENTAL := ["cold", "earth", "fire", "lightning"]


const CONFLAGRATION_KINDS := ["bow", "spear", "ranged"]  # arrows, spears, a creature's ranged attack (Bone Fiends)


static func hit_dtype(by, t, dtype: String, kind := "") -> String:
	## NR-3: a hit's damage type after the spirits: the attacker's output first, then Winter (either side in range).
	## kind: the attack's weapon kind (actor attack_kind / weapon_type), "" for skill damage.
	var d := dtype
	if d in PHYSICAL and covering(by, GREATER_CONFLAGRATION):
		d = "fire"
	if kind in CONFLAGRATION_KINDS and covering(by, CONFLAGRATION):
		d = "fire"
	if d in ELEMENTAL and (covering(t, WINTER) or covering(by, WINTER)):
		d = "cold"
	return d


static func hit_bonus(by, dtype: String, kind := "") -> int:
	## NR-3: flat damage the spirits add to a hit (after armor): Winnowing +4 on physical, Favorable Winds +6 on arrows.
	var n := 0
	if dtype in PHYSICAL and covering(by, WINNOWING):
		n += int(preload("res://desc_rules.gd").value(WINNOWING, 2, 0))  # the table's fixed 4
	if kind == "bow" and covering(by, FAVORABLE_WINDS):  # arrows only
		n += int(preload("res://desc_rules.gd").value(FAVORABLE_WINDS, 2, 0))  # the table's fixed 6
	return n


static func arrow_fly_mult(by) -> float:
	return 0.5 if covering(by, FAVORABLE_WINDS) else 1.0  # NR-3 Favorable Winds: "arrows move twice as fast"


static func adrenaline(who, points: int) -> int:
	points = points * 2 if covering(who, INFURIATING_HEAT) else points  # NR-1 Infuriating Heat
	var so = covering(who, SOOTHING)
	if so != null and _foe_of(so, who):
		points = roundi(points * 0.5)  # EM-1 Soothing: twice as long to build (half per gain; rounding: GUESSES)
	return points


static func condition_rate(who) -> float:
	## EM-1 Recovery: how fast conditions on who run out (1 = normal).
	var rc = covering(who, RECOVERY)
	if rc == null or _foe_of(rc, who):
		return 1.0
	return 1.0 + float(preload("res://desc_rules.gd").value(RECOVERY, 2, int(rc.get_meta("ritual_rank", 0)))) / 100.0


static func shelter(t, dmg: int) -> int:
	## EM-1 Shelter: an attack on a non-spirit ally of the spirit takes at most 10% of its max health; the spirit loses
	## pair 2 Health whenever it prevents damage.
	var sh = covering(t, SHELTER)
	if sh == null or _foe_of(sh, t):
		return dmg
	var cap := int(floor(t.max_health * 0.1))
	if dmg <= cap:
		return dmg
	var lose: int = preload("res://desc_rules.gd").value(SHELTER, 2, int(sh.get_meta("ritual_rank", 0)))
	Fx.damage(sh, lose, null)
	print("opengw skills: Shelter: %s takes %d, not %d; the spirit loses %d" % [t.get("display_name"), cap, dmg, lose])
	return cap


static func extra_overcast(who, oc: int) -> int:
	return oc + 10 if oc > 0 and covering(who, EQUINOX) else oc  # NR-1 Equinox


static func summon(caster, sk: Dictionary, level: int, secs: float, rank := 0):
	## The spirit for this ritual, next to the caster; a recast of the same ritual by the same caster replaces it.
	var c := cfg()
	for n in caster.get_tree().get_nodes_in_group("spirits"):
		if n.get_meta("ritual", 0) == int(sk.id) and n.get_meta("caster") == caster:
			print("opengw skills: %s replaces the last %s" % [sk.name, n.display_name])
			n.queue_free()
	var a = load("res://actor.gd").new()
	var armor := roundi(float(c.armor_base) + float(c.armor_per_level) * level)
	a.setup({id = "spirit", name = "Spirit L%d" % level, level = level, health = maxi(1, roundi((int(c.health_base) + int(c.health_per_level) * level) * preload("res://skills.gd").spawning_mult(caster))),  # PA-1 Spawning Power
		armor = {piercing = armor, blunt = armor, slashing = armor}, attack_interval = float(c.attack_interval_s), reach = float(c.reach),
		behavior = "cannot move"}, caster.get("hostile") == true)
	a.damage = a.damage.map(func(x): return x * float(c.damage_mult))
	var sdp := int(preload("res://skill_defs.gd").rules(int(sk.id)).get("spirit_damage", 0))
	if sdp:  # GQ-1: the ritual's own "this spirit deals N damage" at the caster's rank, not the creature stand-in's
		var v: int = preload("res://desc_rules.gd").value(int(sk.id), sdp, rank)
		a.damage = [v, v]
	a.set_meta("ritual", int(sk.id))
	a.set_meta("ritual_rank", rank)  # SP-1: its pairs at the caster's rank
	a.set_meta("caster", caster)
	a.add_to_group("spirits")  # actor.gd: foes draw on these like on the party
	if caster.get("effects") != null:
		caster.effects.on_action(["create"], a)  # TG-5 B: "whenever you create a creature"
	var s = load("res://spirit.gd").new()
	s.name = "Spirit"
	s.who = a
	s.caster = caster
	s.left = secs
	a.add_child(s)
	caster.get_parent().add_child(a)
	a.global_position = caster.global_position + caster.global_basis.x * 1.5
	a._home = a.global_position
	a._aggro_at = a.global_position
	print("opengw skills: %s (approximate: ritual) leaves %s (%d hp) for %.0f s" % [sk.name, a.display_name, a.max_health, secs])
	return a


var lived := 0.0  # EM-1 Life: seconds this spirit has been alive


func _on_death() -> void:
	## EM-1 Life: "when this spirit dies" (destroyed or its time up, GUESSES), its non-spirit allies in range are healed.
	if int(who.get_meta("ritual", 0)) != LIFE:
		return
	var reach := float(Content._ref("skills").get(str(LIFE), {}).get("area", 0.0))
	var per: int = preload("res://desc_rules.gd").value(LIFE, 2, int(who.get_meta("ritual_rank", 0)))
	var n := roundi(per * floorf(lived))
	for a in who.get_tree().get_nodes_in_group("actors") + who.get_tree().get_nodes_in_group("players"):
		if a != who and is_instance_valid(a) and a.alive() and not a.is_in_group("spirits") and not _foe_of(who, a) and who.dist(a) <= reach:
			var was: int = a.health
			a.health = mini(a.health + roundi(n * a.effects.heal_mult()), a.max_health)
			print("opengw skills: Life: %s healed for %d (%.0f s alive)" % [a.get("display_name") if a.get("display_name") else "you", a.health - was, floorf(lived)])


func _physics_process(dt: float) -> void:
	lived += dt
	_emp -= dt
	if _emp <= 0.0 and int(who.get_meta("ritual", 0)) == EMPOWERMENT and who.alive():
		_emp = 0.5  # EM-1 Empowerment: a short max-health boost on its allies in range that hold an item, renewed while they stay
		var v: int = preload("res://desc_rules.gd").value(EMPOWERMENT, 2, int(who.get_meta("ritual_rank", 0)))
		for a in who.get_tree().get_nodes_in_group("actors") + who.get_tree().get_nodes_in_group("players"):
			if a != who and is_instance_valid(a) and a.alive() and not a.is_in_group("spirits") and not _foe_of(who, a) \
					and covering(a, EMPOWERMENT) == who and preload("res://bundle.gd").holding(a):
				Fx.buff(a, "health", EMPOWERMENT, float(v), 1.0)
				var had: bool = a.effects.boosts.get("energy_max", {}).has(EMPOWERMENT)
				Fx.buff(a, "energy_max", EMPOWERMENT, 10.0, 1.0)  # EM-1e: "and 10 maximum Energy" (its own number)
				if not had and a.has_method("refresh_energy_max"):
					a.refresh_energy_max()
	if int(who.get_meta("ritual", 0)) == PRESERVATION:
		_heal_t -= dt
	if _heal_t <= 0.0 and int(who.get_meta("ritual", 0)) == PRESERVATION:  # EM-1 Preservation
		_heal_t = Content.knob("preservation_heal_secs")
		var low = null
		for a in preload("res://generic_skill.gd").allies_of(who):
			if a != who and not a.is_in_group("spirits") and who.dist(a) <= Content.range_in("in_the_area", 312.0) and a.health < a.max_health \
					and (low == null or float(a.health) / a.max_health < float(low.health) / low.max_health):
				low = a
		if low != null:
			var h := pair(who, PRESERVATION, 2)
			low.health = mini(low.health + roundi(h * low.effects.heal_mult()), low.max_health)
			print("opengw skills: Preservation heals %s for %d" % [low.display_name, h])
	left -= dt
	if left <= 0.0 or not who.alive():
		print("opengw skills: %s %s" % [who.display_name, "expires" if who.alive() else "is destroyed"])
		_on_death()
		who.queue_free()
		return
	if who.hostile:
		return  # a foe's spirit: actor.gd's own aggro finds you
	_look -= dt
	if _look > 0.0 and who.target != null and who.target.alive():
		return
	_look = 0.25
	var best = null
	for a in preload("res://generic_skill.gd").foes_of(who):  # GR-1: a foe's spirit attacks you and your party
		if who.dist(a) <= who.melee and (best == null or who.dist(a) < who.dist(best)):
			best = a
	who.target = best
