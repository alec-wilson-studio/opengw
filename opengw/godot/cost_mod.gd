## SC-1 #24: skills that change other skills' cost (desc_rules cost_mod), on the pattern of glyph.gd. A spec lives on
## the bearer (meta "cost_mods": {skill id: spec}) until its time or uses run out:
##   kind "ench_on"  - enchantment spells cast ON the bearer cost less, not below min (Air of Enchantment)
##   kind "binding"  - the bearer's Binding Rituals (ritual type 22, Ritualist) cost less (min), recharge instantly,
##                     for uses rituals (Soul Twisting)
##   kind "ench_next" - the bearer's next enchantment spell costs less and casts faster, once (Jaundiced Gaze)
##   kind "prof_spell" - the bearer's spells of profession prof cost less (min) (Divine Spirit: Monk, 5 less, min 1)
##   kind "next_shout" - the bearer's next shout or chant costs less, once (Energizing Chorus, on each ally in earshot)
##   BU-2 (held items): "pct_spell_binding" - spells and Binding Rituals cost pct% less (Attuned Was Songkai, while held);
##   "rit_hex" - Ritualist hexes cost less (Anguished Was Lingwah, while held); "holding_weapon_item" - weapon and item
##   spells cost pct% less while the bearer holds a bundle (Renewing Memories). pct: a percentage off the base.
##   AS-1: "offhand_dual" - the bearer's off-hand and dual attacks cost no energy (Way of the Empty Palm, pct 100)
## {kind, less, min, uses (0: any number), faster (s), instant (bool), until (ms)}

const ENCHANTMENT_TYPE := 6
const RITUAL_TYPE := 22
const RITUALIST := 8
const WEAPON_SPELL_TYPE := 25
const ITEM_SPELL_TYPE := 24


static func add(who, id: int, spec: Dictionary, secs: float) -> void:
	if who == null or not is_instance_valid(who):
		return
	var mods: Dictionary = who.get_meta("cost_mods", {})
	spec.until = preload("res://actor.gd").game_s() + secs  # RV-9b: game seconds (it stops with the game; --fixed-fps keeps it exact)
	mods[id] = spec
	who.set_meta("cost_mods", mods)


static func _live(who) -> Dictionary:
	if who == null or not is_instance_valid(who) or not who.has_meta("cost_mods"):
		return {}
	var now: float = preload("res://actor.gd").game_s()  # RV-9b
	var mods: Dictionary = who.get_meta("cost_mods")
	for id in mods.keys():
		if float(mods[id].until) <= now:
			mods.erase(id)
	return mods


static func _fits(spec: Dictionary, sk: Dictionary) -> bool:
	match String(spec.kind):
		"ench_on", "ench_next":
			return int(sk.get("type", -1)) == ENCHANTMENT_TYPE
		"binding":
			return int(sk.get("type", -1)) == RITUAL_TYPE and int(sk.get("profession", 0)) == RITUALIST
		"prof_spell":
			return preload("res://generic_skill.gd").is_spell(sk) and int(sk.get("profession", 0)) == int(spec.get("prof", -1))
		"next_shout":
			return int(sk.get("type", -1)) in preload("res://skills.gd").SHOUT_TYPES
		"pct_spell_binding":
			return preload("res://generic_skill.gd").is_spell(sk) or (int(sk.get("type", -1)) == RITUAL_TYPE and int(sk.get("profession", 0)) == RITUALIST)
		"rit_hex":
			return int(sk.get("type", -1)) in [4, 8] and int(sk.get("profession", 0)) == RITUALIST
		"holding_weapon_item":
			return int(sk.get("type", -1)) in [WEAPON_SPELL_TYPE, ITEM_SPELL_TYPE]
		"offhand_dual":  # AS-1 Way of the Empty Palm: off-hand and dual attacks (combo 2 / 3)
			return int(sk.get("combo", 0)) in [2, 3]
	return false


static func _target_of(caster):
	var t = caster.get("foe") if caster.get("foe") != null else caster.get("target")
	return t if t != null and is_instance_valid(t) else null


static func cost(caster, sk: Dictionary, base: int) -> int:
	## The cost after every mod that applies: the caster's own, and an "ench_on" on its current (ally) target.
	var c := base
	for pair in [[caster, ["binding", "ench_next", "prof_spell", "next_shout", "pct_spell_binding", "rit_hex", "holding_weapon_item", "offhand_dual"]], [_target_of(caster), ["ench_on"]]]:
		var mods := _live(pair[0])
		for id in mods:
			var sp: Dictionary = mods[id]
			if not (String(sp.kind) in pair[1] and _fits(sp, sk)):
				continue
			if String(sp.kind) == "holding_weapon_item" and not preload("res://bundle.gd").holding(caster):
				continue  # Renewing Memories: only while holding an item
			if int(sp.get("pct", 0)) > 0:
				c = mini(c, roundi(base * (1.0 - int(sp.pct) / 100.0)))
			else:
				c = mini(c, maxi(base - int(sp.get("less", 0)), int(sp.get("min", 0))))
	return c


static func cast_time(caster, sk: Dictionary, t: float) -> float:
	for sp in _live(caster).values():
		if String(sp.kind) == "ench_next" and _fits(sp, sk):
			return maxf(0.0, t - float(sp.get("faster", 0.0)))
	return t


static func recharge(caster, sk: Dictionary, base: float) -> float:
	for sp in _live(caster).values():
		if sp.get("instant", false) and _fits(sp, sk):
			return 0.0
	return base


static func remove(who, id: int) -> void:
	## BU-2: a held item's cost change ends with the drop.
	if who != null and is_instance_valid(who) and who.has_meta("cost_mods"):
		who.get_meta("cost_mods").erase(id)


static func cast_start(caster, sk: Dictionary) -> void:
	## A skill starts (cost, activation and recharge already read): count down the uses it spent.
	var mods := _live(caster)
	for id in mods.keys():
		var sp: Dictionary = mods[id]
		if String(sp.kind) != "ench_on" and _fits(sp, sk) and int(sp.get("uses", 0)) > 0:
			sp.uses = int(sp.uses) - 1
			if int(sp.uses) <= 0:
				mods.erase(id)
				print("opengw skills: %s's cost change ends (uses spent)" % Content.skill_name(id))


const Content := preload("res://content.gd")
