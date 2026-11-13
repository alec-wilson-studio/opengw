extends RefCounted
## RN-5: a rune and an insignia live on the armor piece (as weapon upgrades do, WP-4b), not on the slot. A piece with
## upgrades is a variant record: id <base id>~a.<rune key>~g.<insignia key> (either part optional; mods.gd uses p s i n m r u), name
## "<base name> {rune: <label>; insignia: <label>}". Bags keep names and the save's equipped keeps ids, so resolve()
## rebuilds it from either. A starter stand-in piece (player.gd worn: not an item) becomes a real item at its starter
## rating once it carries an upgrade. Game.me.runes / insignias are still written, derived from the worn pieces, so
## an older build keeps reading them (SV-1).

const Content := preload("res://content.gd")
const Runes := preload("res://runes.gd")
const Insignias := preload("res://insignias.gd")
const RUNE_TAG := "~a."
const INS_TAG := "~g."


static func rune_of(it: Dictionary) -> String:
	return String(it.get("armor_rune", ""))


static func insignia_of(it: Dictionary) -> String:
	return String(it.get("armor_insignia", ""))


static func is_armor(it: Dictionary) -> bool:
	return String(it.get("slot", "")) in preload("res://player.gd").ARMOR_SLOTS


static func plain(it: Dictionary) -> Dictionary:
	## The piece without upgrades (its base record; a starter piece at its starter rating).
	if not it.has("base_id"):
		return it
	return _base(String(it.base_id), String(it.slot))


static func _base(base_id: String, slot: String) -> Dictionary:
	var P := preload("res://player.gd")
	if String(P.STARTER_ARMOR.get(slot, "")) == base_id:
		return P.starter_piece(slot)
	return Content.resolve_item(base_id, false)


static func variant(base: Dictionary, rune: String, ins: String) -> Dictionary:
	## base (a plain piece) with this rune and insignia ("" none), registered; base itself when both are "".
	if rune == "" and ins == "":
		return base
	var it: Dictionary = base.duplicate(true)
	it.base_id = String(base.id)
	it.id = String(base.id) + (RUNE_TAG + rune if rune != "" else "") + (INS_TAG + ins if ins != "" else "")
	var parts := []
	if rune != "":
		parts.append("rune: " + Runes.label(rune))
	if ins != "":
		parts.append("insignia: " + Insignias.label(ins))
	it.name = String(base.name) + " {%s}" % "; ".join(parts)
	it.armor_rune = rune
	it.armor_insignia = ins
	it.erase("stand_in")  # an upgraded starter piece is an item now
	var items: Array = Content.data("items")
	for x in items:
		if x.get("id") == it.id:
			return x
	items.append(it)
	return it


static func resolve(key: String, by_name: bool) -> Dictionary:
	## An upgraded armor piece by id or name; {} if key isn't one.
	if not by_name:
		var a := key.find(RUNE_TAG)
		var n := key.find(INS_TAG)
		if a < 0 and n < 0:
			return {}
		var cut: int = a if a >= 0 and (n < 0 or a < n) else n
		var base_id := key.substr(0, cut)
		var rune := key.substr(a + RUNE_TAG.length(), (n if n > a else key.length()) - a - RUNE_TAG.length()) if a >= 0 else ""
		var ins := key.substr(n + INS_TAG.length()) if n >= 0 else ""
		rune = rune if Runes.known(rune) else ""  # an older save's rune key: dropped
		var base := _base_any(base_id)
		return variant(base, rune, ins) if not base.is_empty() and is_armor(base) else {}  # only an armor base (not a weapon id)
	if not (key.ends_with("}") and " {" in key):
		return {}
	var at := key.rfind(" {")
	var base_name := key.substr(0, at)
	var rune := ""
	var ins := ""
	for part in key.substr(at + 2, key.length() - at - 3).split("; "):
		if part.begins_with("rune: "):
			rune = String(Runes.item_named(Runes.ITEM_PREFIX + part.substr(6)).get("key", ""))
		elif part.begins_with("insignia: "):
			ins = String(Insignias.item_named(Insignias.ITEM_PREFIX + part.substr(10)).get("key", ""))
	var base := _base_by_name(base_name)
	if base.is_empty() or not is_armor(base) or (rune == "" and ins == ""):
		return {}
	return variant(base, rune, ins)


static func _base_any(base_id: String) -> Dictionary:
	var P := preload("res://player.gd")
	for slot in P.STARTER_ARMOR:
		if String(P.STARTER_ARMOR[slot]) == base_id:
			return P.starter_piece(slot)
	return Content.resolve_item(base_id, false)


static func _base_by_name(n: String) -> Dictionary:
	var P := preload("res://player.gd")
	for slot in P.STARTER_ARMOR:
		var sp: Dictionary = P.starter_piece(slot)
		if sp.get("name") == n:
			return sp
	return Content.resolve_item(n, true)


static func salvage(w: Dictionary, part: String, roll: float) -> Dictionary:
	## RN-5 (wiki "Salvage": runes and insignias come off armor with a 50% base chance of destroying it; KT-1's roll):
	## {component (the bag item), item (the piece without it, or {} destroyed)}; {} when that part is empty.
	var key := rune_of(w) if part == "rune" else insignia_of(w)
	if key == "":
		return {}
	var comp: Dictionary = Runes.item_for(key) if part == "rune" else Insignias.item_for(key)
	if roll < preload("res://mods.gd").SALVAGE_BREAK:
		return {component = comp, item = {}}
	var left := variant(plain(w), "" if part == "rune" else rune_of(w), "" if part == "insignia" else insignia_of(w))
	return {component = comp, item = left}
