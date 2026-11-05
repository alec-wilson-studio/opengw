## WP-4 weapon upgrades and inscriptions (docs/RULES.md "Weapon upgrades"): an item's "mods" list names entries of MODS
## below, each an id string or {id, value} (an item that carries its own value). The default value is the wiki's
## "Perfect" maximum (a GUESSES row: a real item has its own). Ids are ours (descriptive); each comment names the wiki
## page the numbers come from ("List of weapon upgrades", "Perfect", and the mod's own page where cited). Only effects
## the engine can apply are here; the rest are listed as gaps in RULES.md. Whoever wields the item gets them: you
## (player.gd weapon()) or an AI character (actor.gd weapon).

const HEX_TYPES := [4, 8]  # the skill table's hex types (well.gd)
const ENCHANTMENT := 6
const STANCE := 3

# id -> effect fields; "value" is the default (Perfect). Pages: "List of weapon upgrades" (effects and ranges),
# "Perfect" (maxima), and the mod's own page where named.
static func _t(key: String) -> Dictionary:
	## S7: opengw-core/upgrades.json (+ enabled modules), read at each use: Content.data caches it and Content.reset()
	## (a module toggle) clears it, so nothing here goes stale or is read before the module list is set.
	return preload("res://content.gd").data("upgrades")[key]

static var BASE_MODS: Dictionary:
	get: return _t("BASE_MODS")
const ENERGY_WHEN := ["energy_health_above_half", "energy_enchanted", "energy_health_below_half", "energy_hexed"]
const PHYSICAL := ["blunt", "piercing", "slashing"]
const GROUPS := {"physical": PHYSICAL, "elemental": ["cold", "earth", "fire", "lightning"]}
const DAMAGE := ["dmg_health_above_half", "dmg_enchanted", "dmg_stance", "dmg_vs_hexed", "dmg_health_below_half", "dmg_hexed",
	"dmg_less_armor", "dmg_less_energy", "dmg_less_energy_regen", "dmg_less_health_regen"]


static var _mine_key := ""
static var _mine := {}


static func weapon_of(who) -> Dictionary:
	## The weapon who wields: yours (player.gd weapon()), an AI character's (actor.gd weapon), else {}.
	if who == null or not is_instance_valid(who):
		return {}
	if who.has_method("gain_xp"):  # yours: weapon() scans the item list, and the pip / health hooks ask every frame
		var G := preload("res://game.gd")
		var key := "%s/%s" % [G.me.equipped.get("weapon", ""), G.me.look.get("profession", 0)]
		if key != _mine_key:
			_mine_key = key
			_mine = who.weapon()
		return _mine
	var w = who.get("weapon")
	return w if w is Dictionary else {}


static func held(who) -> Dictionary:
	## id -> value for every known mod on who's weapon and (yours) its active off-hand (WP-4c); the same mod on both adds.
	var out := {}
	for it in items_of(who):
		for m in it.get("mods", []):
			var id := String(m.id) if m is Dictionary else String(m)
			if MODS.has(id):
				out[id] = float(out.get(id, 0.0)) + (float(m.value) if m is Dictionary and m.has("value") else float(MODS[id].get("value", 0)))
	return out


static var _off_key := ""
static var _off := {}


static func items_of(who) -> Array:
	## The items whose mods count: the weapon, and the active off-hand (not with a two-handed weapon): yours, or a
	## hero's own (WP-5). RV-7: through active_offhand(), on both bearers.
	if preload("res://bundle.gd").holding(who):
		return []  # BU-2 (QA note on BU-1; wiki "Bundle": no weapon benefits while holding a bundle)
	var out := [weapon_of(who)]
	if who == null or not is_instance_valid(who) or not who.has_method("active_offhand"):
		return out
	if not who.has_method("gain_xp"):  # an actor: its own field, no cache
		var oh: Dictionary = who.active_offhand()
		if oh:
			out.append(oh)
		return out
	var G := preload("res://game.gd")  # yours: cached (offhand() scans the item list)
	var key := "%s/%s" % [G.me.equipped.get("offhand", ""), out[0].get("two_handed", false)]
	if key != _off_key:
		_off_key = key
		_off = who.active_offhand()
	if _off:
		out.append(_off)
	return out


static func value(who, id: String) -> float:
	return float(held(who).get(id, 0.0))


static func damage_type(w: Dictionary) -> String:
	## An elemental prefix's damage type, else the weapon's own.
	for m in w.get("mods", []):
		var id := String(m.id) if m is Dictionary else String(m)
		if MODS.get(id, {}).has("damage_type"):
			return String(MODS[id].damage_type)
	return preload("res://content.gd").txt(w.get("damage_type", ""))


static func _holds(who, when: String, target = null) -> bool:
	match when:
		"enchanted":
			return who.effects.has_type(ENCHANTMENT)
		"stance":
			return who.effects.has_type(STANCE)
		"hexed":
			return _hexed(who)
		"target_hexed":
			return target != null and is_instance_valid(target) and target.get("effects") != null and _hexed(target)
		"health_above_half":
			return who.health * 2 > who.max_health
		"health_below_half":
			return who.health * 2 < who.max_health
		"attacking":
			return bool(who.get("attacking"))
		"casting":
			return float(who.get("_casting") if who.get("_casting") != null else 0.0) > 0.0
	return true


static func _hexed(o) -> bool:
	return HEX_TYPES.any(func(t): return o.effects.has_type(t))


static func damage_mult(who, target) -> float:
	## Inscriptions: the weapon's damage x (1 + N) while each one's condition holds (they add).
	var h := held(who)
	var m := 1.0
	for id in DAMAGE:
		if h.has(id) and _holds(who, preload("res://content.gd").txt(MODS[id].get("when", "")), target):
			m += h[id]
	m += _vs_species(who, "slaying", target)  # WP-4d
	return m


static func _vs_species(who, id: String, other) -> float:
	## WP-4d: the value of who's mod id whose species matches other's (actor.gd species), summed; 0 if none.
	var sp = other.get("species") if other != null and is_instance_valid(other) else null
	if sp == null or String(sp) == "":
		return 0.0
	var n := 0.0
	for it in items_of(who):
		for m in it.get("mods", []):
			if m is Dictionary and preload("res://content.gd").txt(m.get("id", "")) == id and preload("res://content.gd").txt(m.get("species", "")) == String(sp):
				n += float(m.get("value", MODS[id].value))
	return n


static func armor_vs_attacker(who, attacker) -> int:
	## WP-4d: who's off-hand armor against attacks from that species.
	return int(_vs_species(who, "armor_vs_species", attacker))


static func energy_now(who) -> int:
	## WP-4d: the caster inscriptions' energy while their condition holds (on top of max energy).
	var h := held(who)
	var n := 0
	for id in ENERGY_WHEN:
		if h.has(id) and _holds(who, String(MODS[id].when), null):
			n += int(h[id])
	return n


static func attr_roll(who, sk: Dictionary) -> void:
	## WP-4d: when who starts a skill, the item-attribute +1 by chance for that skill (who's meta attr_plus).
	var bonus := ""
	for it in items_of(who):
		for m in it.get("mods", []):
			var mid := String(m.id) if m is Dictionary else String(m)
			var attr = it.get("attribute") if mid == "attr_plus_item" else MODS.get(mid, {}).get("attribute")  # WP-4e: a named one
			if attr and preload("res://content.gd").txt(sk.get("attribute", "")) == String(attr):
				var c := float(m.value) if m is Dictionary and m.has("value") else float(MODS[mid].value)
				if preload("res://game.gd").roll() < c:
					bonus = String(attr)
	if who != null and is_instance_valid(who):
		who.set_meta("attr_plus", bonus)
		if bonus:
			print("opengw skills: %s: %s +1 (item)" % [sk.get("name", "?"), bonus])


static func attr_plus(who, attr) -> int:
	return 1 if who != null and is_instance_valid(who) and attr != null and String(who.get_meta("attr_plus", "")) == String(attr) else 0


static func on_hit(who, target) -> void:
	## A weapon hit landed on target: life drain (not damage: health moves from it to you) and energy on hit.
	var h := held(who)
	if h.is_empty() or target == null or not is_instance_valid(target) or not target.alive():
		return
	if h.has("life_drain"):  # as a skill's life steal (generic_skill.gd steal): off the target, onto you
		var w := weapon_of(who)
		var n := int(h.life_drain) if held_value_given(w, "life_drain") else (int(MODS.life_drain.short) if \
			preload("res://content.gd").txt(w.get("weapon_type", "")) in MODS.life_drain.short_types else int(MODS.life_drain.value))
		n = preload("res://generic_skill.gd").steal_health(target, who, n)  # RV-12b: life stealing (wiki "Life Draining": not reduced)
		print("opengw combat: %s drains %d health from %s (weapon)" % [_name(who), n, _name(target)])
	if h.has("energy_on_hit"):
		var pool = who.get_node("Skills") if who.has_node("Skills") else who
		if pool.get("energy") != null:
			pool.energy = minf(float(pool.energy) + h.energy_on_hit, pool.energy_cap())
			print("opengw combat: %s gains %d energy on hit (weapon)" % [_name(who), int(h.energy_on_hit)])


static func held_value_given(w: Dictionary, id: String) -> bool:
	## The item names its own value for this mod.
	return w.get("mods", []).any(func(m): return m is Dictionary and preload("res://content.gd").txt(m.get("id", "")) == id and m.has("value"))


static func adrenaline_mult(who) -> int:
	## Double adrenaline on a hit, by chance.
	var c := value(who, "double_adrenaline")
	if c > 0.0 and preload("res://game.gd").roll() < c:
		print("opengw combat: %s gains double adrenaline (weapon)" % _name(who))
		return 2
	return 1


static func pen(who) -> float:
	## Extra armor penetration on this hit, by chance (0 when it doesn't come up).
	var c := value(who, "armor_pen")
	return float(MODS.armor_pen.pen) if c > 0.0 and preload("res://game.gd").roll() < c else 0.0


static func health_pips(who) -> int:
	var n := 0
	for id in held(who):
		n += int(MODS[id].get("health_pips", 0))
	return n


static func energy_pips(who) -> int:
	var n := 0
	for id in held(who):
		n += int(MODS[id].get("energy_pips", 0))
	return n


static func max_health(who) -> int:
	## Health from the weapon now (flat, and while enchanted / in a stance / hexed).
	var h := held(who)
	var n := 0
	for id in ["health", "health_enchanted", "health_stance", "health_hexed"]:
		if h.has(id) and _holds(who, preload("res://content.gd").txt(MODS[id].get("when", "")), null):
			n += int(h[id])
	if h.has("armor_less_health"):
		n += int(MODS.armor_less_health.health)  # WP-4c
	return n


static func max_energy(who) -> int:
	var h := held(who)
	var n := int(h.get("energy", 0)) + int(h.get("energy_less_regen", 0))
	if h.has("dmg_less_energy"):
		n += int(MODS.dmg_less_energy.energy)
	if h.has("armor_less_energy"):
		n += int(MODS.armor_less_energy.energy)  # WP-4c
	return n


static func inherent_held(who) -> Dictionary:
	## WX-3: id -> value of the inherent modifiers on who's weapon and off-hand.
	var out := {}
	for it in items_of(who):
		var vals := values_of(it)
		for part in INHERENT_PARTS:
			var id = slots_of(it).get(part)
			if id != null and MODS.has(String(id)):
				out[id] = float(out.get(id, 0.0)) + float(vals[part] if vals.has(part) else MODS[id].get("value", 0))
	return out


static func armor(who, dtype: String, inherent := false) -> int:
	## Armor from the weapon against damage of dtype: flat, vs its group, and -10 while attacking. WX-3: inherent false
	## leaves out the inherent modifiers' (core armor); true counts only theirs (bonus armor, capped by the caller).
	var h := inherent_held(who) if inherent else held(who)
	if not inherent:
		for id in inherent_held(who):
			h[id] = float(h.get(id, 0.0)) - float(inherent_held(who)[id])
	var n := int(h.get("armor", 0))
	for id in h:
		var m: Dictionary = MODS[id]
		if id in ["armor", "armor_vs_species"] or not id.begins_with("armor"):  # (vs a species: armor_vs_attacker)
			continue
		if m.has("group") and not dtype in GROUPS[m.group]:
			continue
		if m.has("dtype") and dtype != m.dtype:
			continue
		if m.has("when") and not _holds(who, String(m.when), null):
			continue
		n += int(h[id])
	if h.has("dmg_less_armor") and h.dmg_less_armor > 0.0 and who.get("attacking"):
		n += int(MODS.dmg_less_armor.armor_attacking)
	return n


static func received(who, dtype: String, dmg: int) -> int:
	## WP-4c: physical damage who takes, less its off-hand's "received physical damage -N" (by chance, or while
	## enchanted / hexed / in a stance); never below 0.
	if dmg <= 0 or not dtype in PHYSICAL:
		return dmg
	var h := held(who)
	var less := 0
	if h.has("received_chance") and preload("res://game.gd").roll() < float(h.received_chance):
		less += int(MODS.received_chance.less)
	for id in ["received_enchanted", "received_hexed", "received_stance"]:
		if h.has(id) and _holds(who, String(MODS[id].when), null):
			less += int(h[id])
	if less:
		print("opengw combat: %s takes %d less physical damage (off-hand)" % [_name(who), mini(less, dmg)])
	return maxi(dmg - less, 0)


static func condition_on_you(who, id: String, seconds: float) -> float:
	## WP-4c: a condition on who lasts 20% less per off-hand inscription for it (they stack: each multiplies).
	for it in items_of(who):
		for m in it.get("mods", []):
			var mid := String(m.id) if m is Dictionary else String(m)
			if MODS.get(mid, {}).get("on_you") == id:
				seconds *= 1.0 - (float(m.value) if m is Dictionary and m.has("value") else float(MODS[mid].value))
	return seconds


static func condition_seconds(from, id: String, seconds: float, on) -> float:
	## A condition from (the one inflicting it) lasts value longer when from's weapon lengthens it: on foes, and for
	## bleeding also on itself ("Barbed").
	if from == null or not is_instance_valid(from):
		return seconds
	for mid in held(from):
		var m: Dictionary = MODS[mid]
		if m.get("condition") == id and (on != from or m.get("self_too", false)):
			return seconds * (1.0 + value(from, mid))
	return seconds


static func enchant_seconds(caster, seconds: float) -> float:
	## Your enchantments last value longer, at least 1 s longer ("Of Enchanting").
	var v := value(caster, "enchant_duration")
	return maxf(seconds * (1.0 + v), seconds + 1.0) if v > 0.0 and seconds > 0.0 else seconds


static func halves_cast(who, sk: Dictionary) -> bool:
	return _halves(who, sk, "fast_cast")


static func halves_recharge(who, sk: Dictionary) -> bool:
	return _halves(who, sk, "fast_recharge")


static func _halves(who, sk: Dictionary, base: String) -> bool:
	## A spell, by chance: the general mod, or the item-attribute one for the item's attribute's spells.
	if not preload("res://generic_skill.gd").is_spell(sk):
		return false
	var h := held(who)
	var c := float(h.get(base, 0.0))
	for it in items_of(who):  # the item-attribute one: that item's own attribute
		for m in it.get("mods", []):
			if (String(m.id) if m is Dictionary else String(m)) == base + "_attr" and preload("res://content.gd").txt(sk.get("attribute", "")) == preload("res://content.gd").txt(it.get("attribute", "")):
				c = 1.0 - (1.0 - c) * (1.0 - (float(m.value) if m is Dictionary and m.has("value") else float(MODS[base + "_attr"].value)))
	if c > 0.0 and preload("res://game.gd").roll() < c:
		print("opengw skills: %s: %s halved (weapon)" % [sk.get("name", "?"), "casting time" if base == "fast_cast" else "recharge"])
		return true
	return false


static func _name(n) -> String:
	return preload("res://content.gd").txt(n.get("display_name")) if n != null and n.get("display_name") else "you"


## WP-4b upgrade components (wiki "Weapon upgrade", "List of weapon upgrades", "Inscription"): an item you apply to a
## weapon (bag: click the component, then the weapon). A weapon has a prefix, a suffix and an inscription slot (a wand
## no prefix: "Weapon upgrade" table); applying one fills that slot, replacing (and destroying) what was there. Which
## weapon kinds take which: the availability tables of "List of weapon upgrades" (Yes columns); inscriptions by their
## "Attaches to" (all weapons / martial / spellcasting). Kinds: martial weapon_type, or a caster's caster_type.
const MARTIAL := ["axe", "hammer", "sword", "daggers", "scythe", "bow", "spear"]
static var PREFIX: Dictionary:
	get: return _t("PREFIX")
static var SUFFIX: Dictionary:
	get: return _t("SUFFIX")
const OFFHAND_SUFFIX := {  # WP-4c: "List of weapon upgrades" suffix table, Shields / Focus items columns
	"health": ["shield", "focus"], "health_enchanted": ["shield", "focus"], "health_stance": ["shield", "focus"],
	"health_hexed": ["shield", "focus"], "fast_cast": ["focus"], "fast_cast_attr": ["focus"],
}
const ALL_WEAPONS := MARTIAL + ["wand", "staff"]
static var INSCRIPTION: Dictionary:
	get: return _t("INSCRIPTION")
static var PARTS: Dictionary:
	get: return {"prefix": PREFIX, "suffix": SUFFIX, "inscription": INSCRIPTION}
const OFFHAND := ["shield", "focus"]
# short labels for names and tooltips (ours, descriptive)
static var BASE_LABELS: Dictionary:
	get: return _t("BASE_LABELS")
# WP-4e (wiki "List of weapon upgrades": a staff's "of <Attribute>", every spellcasting attribute but Fast Casting,
# Energy Storage and Spawning Power): attribute +1 at a 10-20% chance while using that attribute's skills; one mod id per
# attribute, generated from WP-1's caster attribute list (weapons.gd CASTER_DTYPE keys)
const ATTR_PLUS_EXCLUDED := ["Fast Casting", "Energy Storage", "Spawning Power"]


static func attr_plus_attributes() -> Array:
	return preload("res://weapons.gd").CASTER_DTYPE.keys().filter(func(a): return not a in ATTR_PLUS_EXCLUDED)


static func attr_plus_id(attr: String) -> String:
	return "attr_plus_" + attr.to_lower().replace(" ", "_")


static func _all_mods() -> Dictionary:
	var out: Dictionary = BASE_MODS.duplicate(true)
	for a in attr_plus_attributes():
		out[attr_plus_id(a)] = {value = 0.20, attribute = a}
	return out


static func _all_labels() -> Dictionary:
	var out: Dictionary = BASE_LABELS.duplicate()
	for a in attr_plus_attributes():
		out[attr_plus_id(a)] = "%s +1 (chance)" % a
	return out


static var _src = null  # the upgrades table MODS and LABELS were built from
static var _mods := {}
static var _labels := {}
static var MODS: Dictionary:
	get: return _built()[0]
static var LABELS: Dictionary:
	get: return _built()[1]


static func _built() -> Array:
	var d = preload("res://content.gd").data("upgrades")
	if not is_same(d, _src):
		_src = d
		_mods = _all_mods()
		_labels = _all_labels()
	return [_mods, _labels]

const KIND_NAMES := {"axe": "Axe", "hammer": "Hammer", "sword": "Sword", "daggers": "Daggers", "scythe": "Scythe",
	"bow": "Bow", "spear": "Spear", "staff": "Staff", "wand": "Wand", "shield": "Shield", "focus": "Focus"}


static func kind_of(w: Dictionary) -> String:
	## Which upgrade kind a weapon takes: its weapon_type, or a caster's caster_type (wand, staff); "" if none.
	if w.get("slot") == "offhand":
		return preload("res://content.gd").txt(w.get("offhand_type", "")) if w.get("offhand_type") in OFFHAND else ""  # WP-4c
	var k := preload("res://content.gd").txt(w.get("caster_type", "")) if w.get("weapon_type") == "caster" else preload("res://content.gd").txt(w.get("weapon_type", ""))
	return k if k in ALL_WEAPONS else ""


static func upgradable(w: Dictionary) -> bool:
	## WP-1's real weapons (random_drop) take upgrades; the starters and core stand-ins don't (wiki "Weapon upgrade":
	## green and non-inscribable starter-style items take none; a GUESSES row).
	return w.get("random_drop", false) and kind_of(w) != ""  # WP-4c: an off-hand too (WP-7's real shields and foci)


static func components() -> Array:
	## Every component item: per part, mod and weapon kind it fits (inscriptions: one item for all the kinds).
	var out := []
	for part in ["prefix", "suffix"]:
		for mod in PARTS[part]:
			for kind in PARTS[part][mod]:
				out.append({id = "upg_%s_%s_%s" % [part, kind, mod], name = "%s %s upgrade (%s)" % [KIND_NAMES[kind], part, LABELS[mod]],
					slot = "upgrade", part = part, kinds = [kind], mod = mod})
	for mod in OFFHAND_SUFFIX:  # WP-4c
		for kind in OFFHAND_SUFFIX[mod]:
			out.append({id = "upg_suffix_%s_%s" % [kind, mod], name = "%s suffix upgrade (%s)" % [KIND_NAMES[kind], LABELS[mod]],
				slot = "upgrade", part = "suffix", kinds = [kind], mod = mod})
	for a in attr_plus_attributes():  # WP-4e: a staff's "of <Attribute>"
		var mod := attr_plus_id(a)
		out.append({id = "upg_suffix_staff_%s" % mod, name = "Staff suffix upgrade (%s)" % LABELS[mod], slot = "upgrade",
			part = "suffix", kinds = ["staff"], mod = mod})
	for mod in INSCRIPTION:
		out.append({id = "upg_inscription_%s" % mod, name = "Inscription (%s)" % LABELS[mod], slot = "upgrade",
			part = "inscription", kinds = INSCRIPTION[mod], mod = mod})
	return out


## KT-1 (wiki "Expert Salvage Kit", "Salvage"): a kit takes one upgrade component of your choice off a weapon or
## off-hand: the component always comes out, the item is destroyed with a 50% base chance (the titles that lower it
## aren't modelled), and an item that survives can be salvaged again. 25 uses; starter and core stand-in items have
## no components (upgradable()). Common/rare crafting materials aren't in the data (a GUESSES row).
const SALVAGE_KIT := {id = "kit_expert_salvage", name = "Expert Salvage Kit", slot = "kit", kit = "salvage_upgrade", uses = 25, value = 200}
const SALVAGE_BREAK := 0.5


## IK-1 (wiki "Identification", "Identification Kit"): a dropped item can be unidentified: its upgrades are hidden
## (they still work: "the weapon deals ... its elemental damage upgrade component['s type]"), components can't be applied
## to it and can't be salvaged from it until a kit identifies it. Kit: 25 uses, not stackable, gone at 0. The
## unidentified copy's id is the item's + "~u"; its name is the base name + " (unidentified <code>)", code = its slots
## (base64), so bags and saves (names) rebuild it without showing them.
const ID_KIT := {id = "kit_identification", name = "Identification Kit", slot = "kit", kit = "identify", uses = 25, value = 50}
const KIT_USES := {"Identification Kit": 25, "Expert Salvage Kit": 25}  # IK-1: a kit enters the bag with its uses (bag count)
const UNID := " (unidentified "


static func unidentified(w: Dictionary) -> Dictionary:
	## IK-1: the unidentified copy of w (with upgrades), registered; w itself when it has none or already is one.
	if w.get("unidentified", false) or slots_of(w).is_empty():
		return w
	var C := preload("res://content.gd")
	var base_id := preload("res://content.gd").txt(w.get("base_id", w.id))
	var code := Marshalls.utf8_to_base64(String(w.id).substr(base_id.length()))
	var it: Dictionary = w.duplicate(true)
	it.id = String(w.id) + "~u"
	it.name = String(C.resolve_item(base_id, false).get("name", w.name)) + UNID + code + ")"
	it.unidentified = true
	var items: Array = C.data("items")
	if _find(items, "id", it.id).is_empty():
		items.append(it)
	return _find(items, "id", it.id)


## VL-1 (wiki "Value": "Upgrades salvaged from weapons or armor will be considered unidentified and always sell for 25
## gold"; "Identification Kit": resale "decreases by 2 each time it is used" (25 uses: 50); "Expert Salvage Kit": "by 8"
## (25 uses: 200)). Weapons and off-hands: no value rule on the wiki, not sold (GUESSES).
const UPGRADE_SELL := 25
const KIT_VALUE_PER_USE := {"Identification Kit": 2, "Expert Salvage Kit": 8}


static func sell_value(item_name: String, count := 1) -> int:
	## VL-1: what a merchant pays for this bag entry (a kit: its uses left, as a whole); -1 when this rule has none.
	if KIT_VALUE_PER_USE.has(item_name):
		return int(KIT_VALUE_PER_USE[item_name]) * maxi(count, 0)
	if preload("res://content.gd").resolve_item(item_name, true).get("slot") == "upgrade":
		return UPGRADE_SELL
	return -1


static func shown(item_name: String) -> String:
	## IK-1b: an item's name as shown: an unidentified one's slot code (kept in the name for saves) is left out.
	var at := item_name.rfind(UNID)
	if at >= 0 and item_name.ends_with(")"):
		return item_name.substr(0, at) + " (unidentified)"
	for r in RARITIES:  # RY-1: the rarity tail
		if item_name.ends_with(" #" + r):
			return item_name.trim_suffix(" #" + r)
	if item_name.ends_with("}") and " {" in item_name:  # RN-8: an armor piece's upgrades tail (armor_upg.gd; the tooltip lists them)
		return item_name.substr(0, item_name.rfind(" {"))
	return item_name


static func identify(w: Dictionary) -> Dictionary:
	## IK-1: the identified item (its upgrades shown again); w when it isn't unidentified.
	if not w.get("unidentified", false):
		return w
	return preload("res://content.gd").resolve_item(String(w.id).trim_suffix("~u"), false)


static func component_for(w: Dictionary, part: String) -> Dictionary:
	## KT-1: the component item the mod in this part of w would come out as ({} when the slot is empty).
	var mod = slots_of(w).get(part)
	if mod == null or String(mod) == "":
		return {}
	for c in components():
		if c.part == part and String(c.mod) == String(mod) and kind_of(w) in c.kinds:
			return c
	return {}


static func salvage(w: Dictionary, part: String, roll: float) -> Dictionary:
	## KT-1: {component, item}: the part's component, and w without it as a registered item ({} when roll < 50%:
	## destroyed). {} when the part holds nothing salvageable.
	var comp := component_for(w, part)
	if comp.is_empty() or w.get("unidentified", false):  # IK-1: components become salvageable once identified
		return {}
	if roll < SALVAGE_BREAK:
		return {component = comp, item = {}}
	var slots := slots_of(w).duplicate()
	slots.erase(part)
	var vals := values_of(w).duplicate()
	vals.erase(part)  # WX-2: the salvaged component is a plain one (its default value: GUESS)
	var C := preload("res://content.gd")
	var base: Dictionary = C.resolve_item(preload("res://content.gd").txt(w.get("base_id", w.id)), false)
	if w.get("customized_for") and not base.get("customized_for"):  # WP-6: keep the customization
		base = C.customized(base, String(w.customized_for))
	var it := variant(base, slots, vals, rarity_of(w)) if slots or rarity_of(w) != "white" else base  # RY-1: keeps its colour
	var items: Array = C.data("items")
	if _find(items, "id", it.id).is_empty():
		items.append(it)
	return {component = comp, item = _find(items, "id", it.id)}


## WX-2 (wiki "List of weapon upgrades": each upgrade's range; "Rarity": loot values by tier): mod -> [min, max]
## (a part-keyed dict where the prefix and the suffix differ). Mods not listed have one value (the defaults above).
static var RANGES: Dictionary:
	get: return _t("RANGES")
## WX-3 (wiki "Inherent modifier"): a campaign 1 / campaign 2 item has inherent modifiers instead of an inscription slot:
## a weapon 1 inherent + its suffix (and prefix), an off-hand 2 inherent and no suffix; they can't be changed or
## salvaged; their armor counts as bonus armor (capped with the skills' at 25), an inscription's as core armor. All
## of today's maps are campaign 1 (pre-war), so every upgraded drop is one of these ("old school").
const INHERENT_PARTS := ["inherent", "inherent2"]
## RY-1 (wiki "Rarity"): a dropped item keeps its rarity (white when none: base items); the id gets "~r.<rarity>" and
## the name a " #<rarity>" tail (hidden by shown()). An upgrade applied to a white item makes it blue; a coloured item
## with all its bonuses salvaged keeps its colour. Name colours: the Rarity page's own colours for the levels (GUESS
## that they match the game's).
const RARITIES := ["white", "blue", "purple", "gold"]


static func rarity_of(w: Dictionary) -> String:
	var r := preload("res://content.gd").txt(w.get("rarity", "white"))
	return "blue" if r == "white" and not slots_of(w).is_empty() else r  # RY-1b: an upgraded item is at least blue (a save from before RY-1)


static func with_rarity(w: Dictionary, rarity: String) -> Dictionary:
	## RY-1: w as an item of this rarity, registered (a white one: as it is).
	if rarity == rarity_of(w) or rarity == "white":
		return w
	var C := preload("res://content.gd")
	var base: Dictionary = C.resolve_item(preload("res://content.gd").txt(w.get("base_id", w.id)), false)
	var it := variant(base, slots_of(w), values_of(w), rarity)
	var items: Array = C.data("items")
	if _find(items, "id", it.id).is_empty():
		items.append(it)
	return _find(items, "id", it.id)
const PART_LETTER := {"prefix": "p", "suffix": "s", "inscription": "i", "inherent": "n", "inherent2": "m"}
const GOLD_ONLY := ["life_drain", "energy_on_hit"]  # WX-2 ("Rarity": Vampiric and Zealous prefixes typically only on gold items)


static func range_of(mod: String, part: String, kind := "") -> Array:
	## WX-2: [min, max] of this mod in this part ([] when it has one value); Vampiric's on a short weapon is 1-3.
	var r = RANGES.get(mod)
	if r is Dictionary:
		r = r.get(part, r.values()[0])
	if r == null:
		return []
	if mod == "life_drain" and kind in MODS.life_drain.short_types:
		return [1, 3]
	return r


static func tier_value(mod: String, part: String, kind: String, rarity: String, roll: float):
	## WX-2 ("Rarity"): a looted value in its tier's band: blue the lower half, purple the second-highest quarter, gold
	## the top quarter, rounded up (whole numbers; percentages on whole percent points); where in the band: uniform
	## (GUESS). null when the mod has one value or the rarity has no band.
	var r := range_of(mod, part, kind)
	var band = {"blue": [0.0, 0.5], "purple": [0.5, 0.75], "gold": [0.75, 1.0]}.get(rarity)
	if r.is_empty() or band == null:
		return null
	var pct: bool = float(r[1]) < 1.0
	var lo := float(r[0]) * (100.0 if pct else 1.0)
	var hi := float(r[1]) * (100.0 if pct else 1.0)
	var v := lo + (hi - lo) * lerpf(float(band[0]), float(band[1]), clampf(roll, 0.0, 1.0))
	var n := float(floori(v)) if rarity == "blue" else float(ceili(v - 0.0001))  # blue stays in its lower half; the others round up
	n = clampf(n, lo, hi)
	return n / 100.0 if pct else int(n)


static func values_of(w: Dictionary) -> Dictionary:
	## WX-2: part -> this item's own value for the mod in that part (looted items); none = the defaults.
	return w.get("upgrade_values", {})


static func with_value(w: Dictionary, part: String, value) -> Dictionary:
	## WX-2: w with its part's mod at this value, registered.
	var C := preload("res://content.gd")
	var base: Dictionary = C.resolve_item(preload("res://content.gd").txt(w.get("base_id", w.id)), false)
	var vals := values_of(w).duplicate()
	vals[part] = value
	var it := variant(base, slots_of(w), vals, rarity_of(w))
	var items: Array = C.data("items")
	if _find(items, "id", it.id).is_empty():
		items.append(it)
	return _find(items, "id", it.id)


static func two_inherent(w: Dictionary) -> bool:
	## WX-3 / RY-1 (wiki "Inscription": "one of the two inherent mods on wands, shields, and focus items"): an old-school
	## off-hand or wand has two inherent modifiers and no suffix; martial weapons and staves one and their suffix.
	return w.get("slot") == "offhand" or preload("res://content.gd").txt(w.get("caster_type", "")) == "wand"


static func with_slot(w: Dictionary, part: String, mod: String) -> Dictionary:
	## WX-3: w with this mod in this part (an inherent one on a drop), registered.
	var C := preload("res://content.gd")
	var base: Dictionary = C.resolve_item(preload("res://content.gd").txt(w.get("base_id", w.id)), false)
	var slots := slots_of(w).duplicate()
	slots[part] = mod
	var it := variant(base, slots, values_of(w), rarity_of(w))
	var items: Array = C.data("items")
	if _find(items, "id", it.id).is_empty():
		items.append(it)
	return _find(items, "id", it.id)


static func slots_of(w: Dictionary) -> Dictionary:
	## part -> mod id on this weapon (its record's upgrade_slots, set by variant()).
	return w.get("upgrade_slots", {})


static func variant(base: Dictionary, slots: Dictionary, values := {}, rarity := "white") -> Dictionary:
	## The weapon base with these slots filled (part -> mod id), as an item record: id base~p.mod~s.mod~i.mod, name
	## "base [prefix: label; ...]". Bags and saves keep names, so resolve() can rebuild it from either.
	var it: Dictionary = base.duplicate(true)
	var ids := []
	var labels := []
	var mods := []
	for part in PART_LETTER:  # WX-3: and the inherent ones
		if slots.get(part):
			var has_v: bool = values.has(part) and values[part] != null
			ids.append("%s.%s%s" % [PART_LETTER[part], slots[part], "*%s" % str(values[part]) if has_v else ""])  # WX-2: its own value
			labels.append("%s: %s%s" % [part, LABELS[slots[part]], " {%s}" % str(values[part]) if has_v else ""])
			mods.append({id = slots[part], value = values[part]} if has_v else slots[part])
	if rarity != "white":
		ids.append("r." + rarity)  # RY-1
	it.id = String(base.id) + ("~" + "~".join(ids) if ids else "")
	it.name = String(base.name) + (" [%s]" % "; ".join(labels) if labels else "") + (" #" + rarity if rarity != "white" else "")
	it.rarity = rarity
	it.mods = mods
	it.upgrade_slots = slots.duplicate()
	it.upgrade_values = values.duplicate()  # WX-2
	it.old_school = slots.keys().any(func(k): return k in INHERENT_PARTS)  # WX-3
	it.base_id = String(base.id)
	return it


static func resolve(key: String) -> Dictionary:
	## An upgraded weapon by id or name that isn't in the item list yet (a loaded save): built and added; {} if not one.
	var items: Array = preload("res://content.gd").data("items")
	var base := {}
	var slots := {}
	var vals := {}
	var rar := "white"
	var C := preload("res://content.gd")
	for r in RARITIES:  # RY-1: by name, the rarity tail
		if key.ends_with(" #" + r):
			rar = r
			key = key.trim_suffix(" #" + r)
	if key.ends_with("~u"):  # IK-1: an unidentified copy by id
		var known := C.resolve_item(key.trim_suffix("~u"), false)
		return unidentified(known) if not known.is_empty() else {}
	if UNID in key and key.ends_with(")"):  # IK-1: by name: base name + the slots' code
		var at := key.rfind(UNID)
		var b := C.resolve_item(key.substr(0, at), true)
		var code := key.substr(at + UNID.length(), key.length() - at - UNID.length() - 1)
		var known2 := C.resolve_item(preload("res://content.gd").txt(b.get("id", "")) + Marshalls.base64_to_utf8(code), false) if not b.is_empty() else {}
		return unidentified(known2) if not known2.is_empty() else {}
	if "~" in key:
		var parts := key.split("~")
		base = C.resolve_item(parts[0], false)  # a WP-6 customized copy too
		for p in parts.slice(1):
			if p == "u":
				continue  # IK-1 handled above
			if p.begins_with("r."):
				rar = p.substr(2)  # RY-1
				continue
			var part: String = PART_LETTER.find_key(p.get_slice(".", 0)) if PART_LETTER.find_key(p.get_slice(".", 0)) != null else ""  # WX-3: n, m
			var rest := p.substr(2)
			slots[part] = rest.get_slice("*", 0)
			if "*" in rest:  # WX-2: its own value
				var vs := rest.get_slice("*", 1)
				vals[part] = float(vs) if "." in vs else int(vs)
	elif key.ends_with("]") and " [" in key:
		var at := key.rfind(" [")
		base = C.resolve_item(key.substr(0, at), true)
		for p in key.substr(at + 2, key.length() - at - 3).split("; "):
			var part := p.get_slice(": ", 0)
			var lab := p.get_slice(": ", 1)
			if lab.ends_with("}") and " {" in lab:  # WX-2: its own value
				var vs := lab.substr(lab.rfind(" {") + 2, lab.length() - lab.rfind(" {") - 3)
				vals[part] = float(vs) if "." in vs else int(vs)
				lab = lab.substr(0, lab.rfind(" {"))
			var mod = LABELS.find_key(lab)
			if mod != null:
				slots[part] = mod
	elif rar != "white":  # RY-1: a coloured item with no bonuses left (its name: the base name + the tail)
		base = C.resolve_item(key, true)
	if base.is_empty() or (slots.is_empty() and rar == "white") or slots.keys().any(func(p): return p == "" or not MODS.has(String(slots[p]))):
		return {}
	var it := variant(base, slots, vals, rar)
	if _find(items, "id", it.id).is_empty():
		items.append(it)
	return _find(items, "id", it.id)


static func _find(items: Array, key: String, v: String) -> Dictionary:
	for it in items:
		if String(it.get(key, "")) == v:
			return it
	return {}


static func fits(comp: Dictionary, w: Dictionary) -> String:
	## "" when the component can go on this weapon, else why not.
	if comp.get("slot") != "upgrade":
		return "not an upgrade"
	if not upgradable(w):
		return "this weapon can't be upgraded"
	if w.get("unidentified", false):
		return "identify it first"
	if w.get("old_school", false) and (comp.part == "inscription" or (comp.part == "suffix" and two_inherent(w))):
		return "it has an inherent modifier instead"  # WX-3 ("Inherent modifier": no inscription slot; an off-hand no suffix)  # IK-1: "Weapon upgrade components cannot be applied to unidentified weapons"
	if not kind_of(w) in comp.get("kinds", []):
		return "it doesn't fit a %s" % kind_of(w)
	return ""


static func apply(comp: Dictionary, w: Dictionary) -> Dictionary:
	## The weapon w with comp in its slot (the old one there is replaced: it is gone), registered as an item.
	var slots := slots_of(w).duplicate()
	var C := preload("res://content.gd")
	var base: Dictionary = C.resolve_item(preload("res://content.gd").txt(w.get("base_id", w.id)), false)
	if w.get("customized_for") and not base.get("customized_for"):  # WP-6: upgraded after it was customized: keep that
		base = C.customized(base, String(w.customized_for))
	slots[comp.part] = comp.mod
	var vals := values_of(w).duplicate()
	vals.erase(comp.part)  # WX-2: the new component has its default value
	var it := variant(base, slots, vals, "blue" if rarity_of(w) == "white" else rarity_of(w))  # RY-1: a white item turns blue
	var items: Array = preload("res://content.gd").data("items")
	if _find(items, "id", it.id).is_empty():
		items.append(it)
	return _find(items, "id", it.id)


static func describe(w: Dictionary) -> Array:
	## Tooltip lines: each mod and its number (the item's own value, else the default).
	var out := []
	if w.get("unidentified", false):
		return ["Unidentified"]  # IK-1: its upgrades are hidden until identified
	var slots := slots_of(w)
	for m in w.get("mods", []):
		var id := String(m.id) if m is Dictionary else String(m)
		if not MODS.has(id):
			continue
		var v := float(m.value) if m is Dictionary and m.has("value") else float(MODS[id].get("value", 0))
		if id == "life_drain" and not (m is Dictionary and m.has("value")) and preload("res://content.gd").txt(w.get("weapon_type", "")) in MODS.life_drain.short_types:
			v = float(MODS.life_drain.short)
		var part = slots.find_key(id)
		out.append("%s%s%s" % ["%s: " % part.capitalize() if part else "", LABELS.get(id, id), _amount(id, v)])
	return out


static func _amount(id: String, v: float) -> String:
	var m: Dictionary = MODS[id]
	if m.has("damage_type"):
		return ""
	var tail := ""
	if m.has("health_pips"):
		tail += ", health regeneration %d" % int(m.health_pips)
	if m.has("energy_pips"):
		tail += ", energy regeneration %d" % int(m.energy_pips)
	if m.has("armor_attacking"):
		tail += ", armor %d while attacking" % int(m.armor_attacking)
	if m.has("energy"):
		tail += ", energy %d" % int(m.energy)
	if m.has("health"):
		tail += ", health %d" % int(m.health)
	if m.has("less"):
		tail += ": -%d physical damage" % int(m.less)
	if v > 0.0 and v < 1.0:
		return " %d%%%s" % [roundi(v * 100.0), tail]
	return " +%d%s" % [int(v), tail]
