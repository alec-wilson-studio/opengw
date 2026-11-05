extends RefCounted
## WX-1 (wiki "Loot", "Rarity"): foes also drop real weapons and off-hands (WP-1 weapons.gd, WP-7 offhands.gd). "Loot":
## a non-boss foe drops a single item or a pile of gold, a boss up to four items and gold: so a non-boss foe's weapon
## comes only when it dropped nothing else, a boss's while it has fewer than four items. "Rarity": a white (common)
## weapon has no bonuses; blue, purple and gold ones start with at least one (here: one WP-4 upgrade in a slot that
## fits). Every number the wiki doesn't give is a GUESSES row (docs/GUESSES.md, "Weapon drops (WX-1)" table) so it can
## be measured later: the chance, the rarity shares, which kind and requirement, how many upgrades, their values.

const Game := preload("res://game.gd")
const CHANCE := 0.10  # GUESS: a non-boss foe that dropped nothing drops a weapon or off-hand
const BOSS_CHANCE := 1.0  # GUESS: a boss with room (under four items) drops one
const CONSUMABLE_SHARE := 0.25  # GUESS: the share of a non-boss foe's item drops that is a consumable
const RUNE_SHARE := 0.10  # GUESS (B9): the share of a non-boss foe's item drops that is a loose rune (after the consumable band)
const UPGRADE_SHARE := 0.10  # GUESS (B9): the share that is a loose weapon upgrade (a hilt, a wrapping, an inscription; after the rune band)
const RARITY := [["white", 0.80], ["blue", 0.12], ["purple", 0.06], ["gold", 0.02]]  # GUESS: shares


static func rarity(r: float) -> String:
	## The rarity a roll in [0, 1) falls on (RARITY shares, in order).
	var acc := 0.0
	for e in RARITY:
		acc += float(e[1])
		if r < acc:
			return String(e[0])
	return String(RARITY[-1][0])


static func pool() -> Dictionary:
	## kind -> the drop items of that kind (weapons by weapon kind, off-hands by shield / focus): one kind is picked
	## first (each kind equally: GUESS), then one of its items (each requirement and attribute equally: GUESS).
	var out := {}
	for it in preload("res://content.gd").data("items"):
		if not it.get("random_drop", false) or "~" in String(it.id) or it.get("customized_for"):
			continue
		var k := preload("res://content.gd").txt(it.get("offhand_type", "")) if it.get("slot") == "offhand" else preload("res://mods.gd").kind_of(it)
		if k == "":
			continue
		if not out.has(k):
			out[k] = []
		out[k].append(it)
	return out


static func roll(foe, got: Array, rate := -1.0) -> Array:
	## [item name, 1] to add to this foe's drops, or [] (rate >= 0 overrides the chance: --droprate).
	var boss: bool = foe.has_meta("boss") or (foe.has_method("_placed_boss") and foe._placed_boss())
	var items := got.filter(func(x): return String(x[0]) != "").size()
	if boss and items >= 4:
		return []
	if not boss and not got.is_empty():
		return []  # "a single item or pile of gold"
	var chance := (BOSS_CHANCE if boss else CHANCE) if rate < 0.0 else rate
	var r := Game.roll()
	if r >= chance:
		return []
	var c := [] if boss else consumable(r, chance)
	if not c.is_empty():
		return c
	var u := [] if boss else upgrade(r, chance)
	if not u.is_empty():
		return u
	var it := make(Game.roll(), Game.roll(), Game.roll(), Game.roll())
	return [String(it.name), 1] if not it.is_empty() else []


static func consumables() -> Array:
	## The consumable item rows (items.json: model id -> effect, the Py4GW map) whose effect has a skill record; the rest are listed there.
	return preload("res://content.gd").data("items").filter(func(it): return it.get("slot") == "consumable" and preload("res://skill_defs.gd").has_record(int(it.get("effect", 0))))


static func consumable(r: float, chance: float) -> Array:
	## The drop roll's own number: its lowest CONSUMABLE_SHARE band is a consumable, each row equally (no roll of its own). [name, 1] or [].
	var list := consumables()
	var band := chance * CONSUMABLE_SHARE
	if list.is_empty() or r >= band:
		return []
	return [String(list[mini(int(r / band * list.size()), list.size() - 1)].name), 1]


static func upgrade(r: float, chance: float) -> Array:
	## B9: the drop roll's bands after the consumable's: a rune (each that fits her armor equally, runes.gd all_for_you), then a weapon upgrade (each upgrade item but the gold-only mods, equally; she attaches it from the bag, mods.apply). [name, 1] or [].
	var lo := chance * CONSUMABLE_SHARE
	var rune_band := chance * RUNE_SHARE
	var up_band := chance * UPGRADE_SHARE
	if r >= lo + rune_band + up_band:
		return []
	var list: Array = []
	if r < lo + rune_band:
		return rune((r - lo) / rune_band)
	list = preload("res://content.gd").data("items").filter(func(it): return it.get("slot") == "upgrade" and not String(it.get("mod", "")) in preload("res://mods.gd").GOLD_ONLY)
	r -= lo + rune_band
	return [String(list[mini(int(r / up_band * list.size()), list.size() - 1)].name), 1] if not list.is_empty() else []


static func rune(r: float) -> Array:
	## [a rune's name, 1] for a place r in [0, 1): each rune that fits her armor equally (runes.gd all_for_you); [] with none.
	var list: Array = preload("res://runes.gd").all_for_you().map(func(k): return preload("res://runes.gd").item_for(k))
	return [String(list[mini(int(r * list.size()), list.size() - 1)].name), 1] if not list.is_empty() else []


static func shrine(r: float, tome: float, rune_share: float) -> Array:
	## G5 (the shrine of chance): one roll's outcome by its bands, as a foe's drop: ["tome", 1], then a rune (its place in the band picks it, no roll of its own), else [] (nothing).
	if r < tome:
		return ["tome", 1]
	return rune((r - tome) / rune_share) if r < tome + rune_share else []


static func make(r_kind: float, r_item: float, r_rarity: float, r_mod: float) -> Dictionary:
	## The dropped item for these rolls: a kind, one of its items, its rarity, and (not white) one upgrade that fits.
	var p := pool()
	if p.is_empty():
		return {}
	var kinds := p.keys()
	kinds.sort()
	var list: Array = p[kinds[mini(int(r_kind * kinds.size()), kinds.size() - 1)]]
	return finish(list[mini(int(r_item * list.size()), list.size() - 1)], r_rarity, r_mod)


static func finish(it: Dictionary, r_rarity: float, r_mod: float) -> Dictionary:
	## make's last step on a chosen item: its rarity, and (not white) one upgrade that fits (gauntlet warp: a kit's weapon, picked by profession).
	var M := preload("res://mods.gd")
	var rar := rarity(r_rarity)
	if rar != "white":
		var kind := M.kind_of(it) if it.get("slot") != "offhand" else String(it.offhand_type)
		var fit := []
		if not M.two_inherent(it):  # WX-3: a weapon's prefix / suffix (no inscription slot: an inherent one instead); RY-1: a wand is like an off-hand
			fit = M.components().filter(func(c): return c.part != "inscription" and M.fits(c, it) == "" and (rar == "gold" or not String(c.mod) in M.GOLD_ONLY))
		for mod in M.INSCRIPTION:  # WX-3: the inherent choices: the inscription list's mods for this kind
			if kind in M.INSCRIPTION[mod]:
				fit.append({part = "inherent", mod = mod})
		if fit:
			var c: Dictionary = fit[mini(int(r_mod * fit.size()), fit.size() - 1)]
			it = M.apply(c, it) if c.part != "inherent" else M.with_slot(it, "inherent", String(c.mod))
			var v = M.tier_value(String(c.mod), "inscription" if c.part == "inherent" else String(c.part), M.kind_of(it), rar, fmod(r_mod * 7.0, 1.0))  # WX-2: its tier's band
			if v != null:
				it = M.with_value(it, String(c.part), v)
			it = M.unidentified(M.with_rarity(it, rar))  # RY-1 its rarity; IK-1: blue / purple / gold drop unidentified (GUESS)
	print("opengw loot: a %s %s" % [rar, it.name])
	return it


const GAUNTLET_RARITY := [["white", 0.30], ["blue", 0.40], ["purple", 0.22], ["gold", 0.08]]
const GAUNTLET_MIN_RARITY := {
	"blue": [["blue", 0.55], ["purple", 0.32], ["gold", 0.13]],
	"purple": [["purple", 0.70], ["gold", 0.30]],
	"gold": [["gold", 1.0]],
}


static func gauntlet_rarity(r: float, min_rarity := "") -> String:
	var table: Array = GAUNTLET_MIN_RARITY.get(min_rarity, GAUNTLET_RARITY)
	var acc := 0.0
	for e in table:
		acc += float(e[1])
		if r < acc:
			return String(e[0])
	return String(table[-1][0])


static func finish_multi(it: Dictionary, rar: String, rng: RandomNumberGenerator, identified := false) -> Dictionary:
	## Roll 1 mod for blue, up to 2 distinct-slot mods for purple/gold, with rarity-scaled values.
	var M := preload("res://mods.gd")
	if rar != "white":
		var kind := M.kind_of(it) if it.get("slot") != "offhand" else String(it.offhand_type)
		var want_mods := 2 if rar in ["purple", "gold"] else 1
		var used_parts := {}
		for _m in want_mods:
			var fit := []
			if not M.two_inherent(it):
				fit = M.components().filter(func(c): return c.part != "inscription" and not used_parts.has(String(c.part)) and M.fits(c, it) == "" and (rar == "gold" or not String(c.mod) in M.GOLD_ONLY))
			if not used_parts.has("inherent"):
				for mod in M.INSCRIPTION:
					if kind in M.INSCRIPTION[mod]:
						fit.append({part = "inherent", mod = mod})
			if fit.is_empty():
				break
			var c: Dictionary = fit[rng.randi_range(0, fit.size() - 1)]
			used_parts[String(c.part)] = true
			it = M.apply(c, it) if c.part != "inherent" else M.with_slot(it, "inherent", String(c.mod))
			var v = M.tier_value(String(c.mod), "inscription" if c.part == "inherent" else String(c.part), M.kind_of(it), rar, rng.randf())
			if v != null:
				it = M.with_value(it, String(c.part), v)
		it = M.with_rarity(it, rar)
		if not identified:
			it = M.unidentified(it)
	print("opengw loot: a %s %s" % [rar, it.name])
	return it


static func make_gauntlet(pr: int, sec: int, lvl: int, rng: RandomNumberGenerator, min_rarity := "", identified := false, weapons_only := false) -> Dictionary:
	## Smart + varied Gauntlet weapon/offhand roll: 60% biased to the player's primary/secondary attributes near level, 40% wild variety across all kinds.
	var p := pool()
	if p.is_empty():
		return {}
	var ok_slot := func(it: Dictionary) -> bool: return (not weapons_only) or String(it.get("slot", "")) == "weapon"
	var C := preload("res://content.gd")
	var attrs: Array = C.attributes(pr) + (C.attributes(sec) if sec > 0 and sec != pr else [])
	var max_req := clampi(lvl + 2, 1, 9)
	var min_req := maxi(0, lvl - 3)
	var pick := {}
	if not attrs.is_empty() and rng.randf() < 0.60:
		var smart: Array = []
		for k in p:
			for it in p[k]:
				var rq := int(it.get("requirement", 0))
				if ok_slot.call(it) and String(it.get("attribute", "")) in attrs and rq <= max_req and rq >= min_req:
					smart.append(it)
		if smart.is_empty():
			for k in p:
				for it in p[k]:
					if ok_slot.call(it) and String(it.get("attribute", "")) in attrs and int(it.get("requirement", 0)) <= max_req:
						smart.append(it)
		if not smart.is_empty():
			smart.sort_custom(func(a, b): return String(a.id) < String(b.id))
			pick = smart[rng.randi_range(0, smart.size() - 1)]
	if pick.is_empty():
		var kinds: Array = p.keys().filter(func(k): return p[k].any(ok_slot))
		kinds.sort()
		var list: Array = p[kinds[rng.randi_range(0, kinds.size() - 1)]].filter(ok_slot)
		var near: Array = list.filter(func(it): return int(it.get("requirement", 0)) <= clampi(lvl + 3, 2, 9))
		if not near.is_empty():
			list = near
		pick = list[rng.randi_range(0, list.size() - 1)]
	return finish_multi(pick, gauntlet_rarity(rng.randf(), min_rarity), rng, identified)
