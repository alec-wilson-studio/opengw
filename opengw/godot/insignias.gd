extends RefCounted
## RN-2 armor insignias (wiki "Insignia", its tables): one per armor piece, Game.me.insignias, saved; slot i is the piece
## player.gd ARMOR_SLOTS[i] (head, chest, hands, legs, feet). An insignia's armor counts only on its own piece (a basic
## attack's hit location, AR-1; the panel / skill rating averages the five pieces as player.gd armor does). Keys are
## ours: "<profession>:<what>" (0 = any profession). The upgrade stays on the slot when the piece is swapped (GUESSES).

const Game := preload("res://game.gd")
const Content := preload("res://content.gd")
const SLOTS := 5
const CHEST := 1
const LEGS := 3
const PHYS := ["blunt", "piercing", "slashing"]  # actor.gd PHYSICAL / ELEMENTAL
const ELEM := ["cold", "earth", "fire", "lightning"]

# id -> effect record (opengw-core/item_effects.json "insignias", merged with modules'; read at each use, Content.reset() on a
# module toggle clears it). armor: flat; vs: damage types it counts against; when: the wearer's state; steps: +armor per threshold met
static var TABLE: Dictionary:
	get: return Content.data("item_effects").insignias


const Runes := preload("res://runes.gd")


static func slot_list(who = null) -> Array:
	## Your insignias (Game.me.insignias) or a hero's (RN-4: meta "insignias"; none: all empty).
	if Runes.is_you(who):
		while Game.me.insignias.size() < SLOTS:
			Game.me.insignias.append("")
		return Game.me.insignias
	return who.get_meta("insignias") if who.has_meta("insignias") else ["", "", "", "", ""]


static func fits(key: String, who = null) -> bool:
	## A profession's insignia fits only its wearer's primary profession's armor; "0:" ones any.
	if not TABLE.has(key):
		return false
	var prof := int(key.split(":")[0])
	return prof == 0 or prof == Runes.profession_of(who)


static func set_slot(i: int, key: String, who = null) -> bool:
	if i < 0 or i >= SLOTS or (key != "" and not fits(key, who)):
		return false
	var sl: Array = slot_list(who) if Runes.is_you(who) else slot_list(who).duplicate()
	sl[i] = key
	if not Runes.is_you(who):
		who.set_meta("insignias", sl)
	print("opengw items: insignia on piece %d%s: %s" % [i + 1, "" if Runes.is_you(who) else " (%s)" % who.display_name, label(key) if key != "" else "none"])
	return true


static func _spec(i: int, who = null) -> Dictionary:
	var k := String(slot_list(who)[i])
	return TABLE.get(k, {}) if k != "" else {}


static func _state(me, when: String) -> bool:
	var fx = me.get("effects")
	var GS := preload("res://generic_skill.gd")
	match when:
		"attacking":
			return bool(me.get("attacking"))
		"activating":
			return float(me.get("_casting") if me.get("_casting") != null else 0.0) > 0.0
		"enchanted":
			return not GS.enchantments_on(me).is_empty()
		"not_enchanted":
			return GS.enchantments_on(me).is_empty()
		"holding":
			return preload("res://bundle.gd").holding(me)
		"stance", "preparation", "weapon_spell", "shout":
			var types: Array = {"stance": [3], "preparation": [19], "weapon_spell": [25], "shout": [15, 27]}[when]
			var ids: Array = fx.sources.keys() + fx.boosts.values().reduce(func(acc, d): return acc + d.keys(), [])
			return ids.any(func(id): return id is int and fx.skill_type(id) in types)
		"pet":
			var pet = me.get("pet")
			return pet != null and is_instance_valid(pet) and pet.alive()
		"condition":
			return not fx.conditions.is_empty()
		"hexed":
			return fx.sources.keys().any(func(id): return id is int and int(fx.sources[id]) < 0)
		"strength13":
			return preload("res://skills.gd").rank(me, Content.attributes(1)[0]) >= 13  # the warrior's primary attribute
	return false


static func _count(me, what: String) -> int:
	match what:
		"recharging":
			var rc: Dictionary = me.get("_recharge") if me.get("_recharge") is Dictionary else {}
			return me.bar.filter(func(id): return int(id) > 0 and float(rc.get(int(id), 0.0)) > 0.0).size()
		"minions":
			return preload("res://minion.gd").owned(me)
		"spirits":
			return me.get_tree().get_nodes_in_group("spirits").filter(func(s): return s.get("caster") == me and s.alive()).size()
		"enchantments":
			return preload("res://generic_skill.gd").enchantments_on(me).size()
		"low_health":
			return roundi(100.0 * me.health / maxf(1.0, me.max_health))
	return 0


static func piece_armor(me, i: int) -> int:
	## The armor piece i's insignia gives against any hit now: its flat and state parts, steps, signets, elements.
	var s := _spec(i, me)
	if s.is_empty() or me == null:
		return 0
	var a := 0
	if s.has("armor") and not s.has("vs") and (not s.has("when") or _state(me, s.when)):
		a += int(s.armor)
	if s.has("steps"):
		var n := _count(me, s.steps)
		for t in s.at:
			if (n < int(t)) if s.steps == "low_health" else (n >= int(t)):
				a += int(s.per)
	if s.has("per_signet"):
		a += int(s.per_signet) * me.bar.filter(func(id): return int(id) > 0 and me.effects.skill_type(int(id)) == 7).size()
	if s.has("prismatic"):
		var els: Array = Content.attributes(6).slice(1)
		a += int(s.prismatic) * els.filter(func(at): return preload("res://skills.gd").rank(me, at) >= 9).size()
	return a


static func typed_armor(me, i: int, dtype: String) -> int:
	## The part of piece i's insignia that counts only against damage of type dtype (added on top of piece_armor).
	var s := _spec(i, me)
	var a := 0
	if s.is_empty() or dtype == "":
		return 0
	if s.has("vs") and dtype in s.vs and (not s.has("when") or _state(me, s.when)):
		a += int(s.armor)
	if s.has("plus") and s.plus.has(dtype):
		a += int(s.plus[dtype])
	if s.has("element"):
		a += (10 if dtype in ELEM else 0) + (10 if dtype == String(s.element) else 0)
	return a


static func health(who = null) -> int:
	var out := 0
	for i in SLOTS:
		var s := _spec(i, who)
		if s.has("health"):
			out += int(s.health[0 if i == CHEST else (1 if i == LEGS else 2)])
	return out


static func energy(who = null) -> int:
	var out := 0
	for i in SLOTS:
		var s := _spec(i, who)
		if s.has("energy"):
			out += int(s.energy[0 if i == CHEST else (1 if i == LEGS else 2)])
	return out


static func physical_less(who = null) -> int:
	## Physical damage you take -3 (one counts: GUESSES).
	for i in SLOTS:
		if _spec(i, who).has("physical_less"):
			return int(_spec(i, who).physical_less)
	return 0


static func knockdown_more(who = null) -> float:
	## KD-5 (wiki "Knockdown", "Stonefist Insignia"): seconds added to the knockdowns this wearer inflicts (one counts).
	for i in SLOTS:
		if _spec(i, who).has("knockdown_more"):
			return float(_spec(i, who).knockdown_more)
	return 0.0


static func holy_more(who = null) -> int:
	## Holy damage you take +6 / +4 / +2 by piece (each counts).
	var out := 0
	for i in SLOTS:
		var s := _spec(i, who)
		if s.has("holy_more"):
			out += int(s.holy_more[0 if i == CHEST else (1 if i == LEGS else 2)])
	return out


static func _first(key: String, who = null) -> float:
	for i in SLOTS:
		if _spec(i, who).has(key):
			return float(_spec(i, who)[key])
	return 0.0


static func hex_mult(who = null) -> float:
	## Hexes on you last 20% less (non-stacking).
	return 1.0 - _first("hex_less", who)


static func corpse_cast_mult(who = null) -> float:
	## RN-7: the cast time of a spell that exploits corpses (x0.75 with that insignia; non-stacking).
	return 1.0 - _first("corpse_cast", who)


static func deal_mult(who = null) -> float:
	## Your damage -5% (non-stacking).
	return 1.0 - _first("deal_less", who)


static func label(key: String) -> String:
	## Our own short wording.
	var s: Dictionary = TABLE.get(key, {})
	var prof := int(key.split(":")[0]) if key != "" else 0
	var what := key.split(":")[1] if ":" in key else key
	var who: String = "any" if prof == 0 else Content.profession_abbr(prof)
	if s.is_empty():
		return "%s %s (not built)" % [who, what.replace("_", " ")]
	if s.has("health"):
		return "%s: +15/+10/+5 health (chest/legs/other)" % who
	if s.has("energy"):
		return "%s: +3/+2/+1 energy (chest/legs/other)" % who
	return "%s: %s" % [who, what.replace("_", " ")]


const ITEM_PREFIX := "Insignia: "
const ITEM_VALUE := 25  # RN-3 (wiki "Insignia" notes: merchant value 25)


static func item_for(key: String) -> Dictionary:
	## RN-3: an insignia as a bag item (its name is our label, so a bag entry resolves back to the key).
	return {id = "insignia:" + key, name = ITEM_PREFIX + label(key), slot = "armor_upgrade", upgrade = "insignia", key = key, value = ITEM_VALUE}


static func item_named(n: String) -> Dictionary:
	for k in TABLE.keys():
		if ITEM_PREFIX + label(k) == n:
			return item_for(k)
	return {}


static func all_for_you() -> Array:
	return TABLE.keys().filter(func(k): return fits(k))
