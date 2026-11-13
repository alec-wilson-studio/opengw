extends RefCounted
## RN-1 armor runes (wiki "Rune"): one per armor piece (slot i = player.gd ARMOR_SLOTS[i]), Game.me.runes, saved; RN-4: a hero's
## in its meta "runes". A rune is a key: a row id of opengw-core/item_effects.json "runes", plus ":<attribute>" on an each_attr row
## (rune_attr<tier>: +tier to that attribute of your primary profession, the highest counts). Fields: each_attr, health (every one worn; best: only the highest counts), energy, absorb (physical damage taken -n,
## the highest counts), conds + less (those conditions last that much less, one counts), hero_head (a hero wearing it on its head piece:
## more of the same attribute), value (merchant value), prof (fits that profession only), label.
## They are bag items (RN-3); traders and drops: not here yet (GUESSES). "who": you (null or the player) or a hero.

const Game := preload("res://game.gd")  # by path, as the other modules
const Content := preload("res://content.gd")
const SLOTS := 5
const ITEM_PREFIX := "Rune: "

static var TABLE: Dictionary:
	get: return Content.data("item_effects").runes


static func _row(key: String) -> Dictionary:
	return TABLE.get(key.get_slice(":", 0), {})


static func known(key: String) -> bool:
	return not _row(key).is_empty()


static func is_you(who) -> bool:
	return who == null or not is_instance_valid(who) or who.is_in_group("player")


static func slots_of(who = null) -> Array:
	## RN-4: your slots (Game.me.runes) or a hero's (meta "runes"; none: all empty).
	if is_you(who):
		while Game.me.runes.size() < SLOTS:
			Game.me.runes.append("")
		return Game.me.runes
	return who.get_meta("runes") if who.has_meta("runes") else ["", "", "", "", ""]


static func profession_of(who = null) -> int:
	return Game.profession() if is_you(who) else int(who.get_meta("profession", 0))


static func worn(who = null) -> Array:
	## The worn runes' keys (an older save has none: all empty).
	return slots_of(who).filter(func(r): return String(r) != "")


static func fits(key: String, who = null) -> bool:
	## A rune with a prof only fits that primary profession's armor; an attribute rune, an attribute of it.
	var row := _row(key)
	return not row.is_empty() and int(row.get("prof", profession_of(who))) == profession_of(who) and (":" in key) == row.get("each_attr", false) \
		and (not ":" in key or key.get_slice(":", 1) in Content.attributes(profession_of(who)))


static func set_slot(i: int, key: String, who = null) -> bool:
	## Put a rune in slot i (0..4), replacing what was there ("runes can overwrite each other"); "" empties it.
	if i < 0 or i >= SLOTS or (key != "" and not fits(key, who)):
		return false
	var sl: Array = slots_of(who).duplicate() if not is_you(who) else slots_of(who)
	sl[i] = key
	if not is_you(who):
		who.set_meta("runes", sl)
	print("opengw items: rune slot %d%s: %s" % [i + 1, "" if is_you(who) else " (%s)" % who.display_name, label(key) if key != "" else "empty"])
	return true


static func _best(field: String, who) -> int:
	var best := 0
	for r in worn(who):
		best = maxi(best, int(_row(String(r)).get(field, 0)))
	return best


static func attr_bonus(attr, who = null) -> int:
	## The highest attribute rune for attr (the bonuses don't stack with each other).
	var best := 0
	for r in worn(who):
		if _row(String(r)).get("each_attr", false) and String(r).get_slice(":", 1) == Content.txt(attr):
			best = maxi(best, String(r).get_slice(":", 0).right(1).to_int())  # the id's tier
	var head := String(slots_of(who)[0])
	if best > 0 and not is_you(who) and _row(head).get("each_attr", false) and head.get_slice(":", 1) == Content.txt(attr):
		best += int(_row(head).get("hero_head", 0))  # RN-9 (wiki "Attribute", "Attribute bonus"): hero headgear adds the rune row's hero_head to its own rune's attribute
	return best


static func health(who = null) -> int:
	## Max health from runes: the best "best" row (the tiered health runes), plus every other row's health (the stacking one, attribute runes' cost).
	var out := 0
	var best := 0
	for r in worn(who):
		var row := _row(String(r))
		if row.get("best", false):
			best = maxi(best, int(row.health))
		else:
			out += int(row.get("health", 0))
	return out + best


static func energy(who = null) -> int:
	return worn(who).reduce(func(a, r): return a + int(_row(String(r)).get("energy", 0)), 0)


static func absorb(who = null) -> int:
	return _best("absorb", who)


static func condition_mult(id: String, who = null) -> float:
	## A condition on you lasts less with a rune that names it (one counts).
	for r in worn(who):
		if id in _row(String(r)).get("conds", []):
			return 1.0 - float(_row(String(r)).less)
	return 1.0


static func label(key: String) -> String:
	## Our own short wording: what it does (the row's label).
	return String(_row(key).get("label", key)).replace("{attr}", key.get_slice(":", 1))


static func all_keys() -> Array:
	## Every rune key of every profession (an item name resolves through these).
	var each := TABLE.keys().filter(func(k): return TABLE[k].get("each_attr", false))
	var out := []
	var pr := 1
	while Content.profession_name(pr) != "":  # every profession the text names (no literal count)
		for a in Content.attributes(pr):
			out += each.map(func(k): return "%s:%s" % [k, a])
		pr += 1
	return out + TABLE.keys().filter(func(k): return not TABLE[k].get("each_attr", false))


static func item_for(key: String) -> Dictionary:
	## RN-3: a rune as a bag item (its name is our label, so a bag entry resolves back to the key).
	return {id = "rune:" + key, name = ITEM_PREFIX + label(key), slot = "armor_upgrade", upgrade = "rune", key = key, value = int(_row(key).get("value", 0))}  # RN-3: merchant value (row; GUESSES)


static func item_named(n: String) -> Dictionary:
	for k in all_keys():
		if ITEM_PREFIX + label(k) == n:
			return item_for(k)
	return {}


static func all_for_you() -> Array:
	## Every rune key that fits your armor, for the dev menu.
	return all_keys().filter(func(k): return fits(k))
