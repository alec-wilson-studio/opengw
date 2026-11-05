extends RefCounted
## Unified Inventory / ItemInstance service: canonical item records, normalization between legacy
## [name, count] pairs and ItemInstance dicts, shared bag/equip/kit operations, and 0x161 wire metadata.

const Content := preload("res://content.gd")
const Mods := preload("res://mods.gd")

static var _attr_ids := {}

const _WIRE_DTYPE := {"blunt": 0, "piercing": 1, "slashing": 2, "cold": 3, "lightning": 4, "fire": 5, "chaos": 6, "dark": 7, "holy": 8, "earth": 11}
const _WIRE_BOW := {"shortbow": 1, "flatbow": 2, "longbow": 3, "hornbow": 4, "recurved_bow": 5}


static func _is_num(v) -> bool:
	return v is int or v is float


static func _cfg(cfg: Dictionary) -> Dictionary:
	return cfg if not cfg.is_empty() else Content.value("chests", {})


static func make_instance(id: String, count := 1, bag := "backpack", wid := 0, flags := {}, slot := -1) -> Dictionary:
	## Build a canonical ItemInstance dict keyed by Content item_id.
	var rec: Dictionary = Content.resolve_item(id, false)
	var fl: Dictionary = {"identified": not bool(rec.get("unidentified", false))}
	if rec.has("customized") and String(rec.get("customized", "")) != "":
		fl["customized_for"] = String(rec.get("customized", ""))
	if not flags.is_empty():
		fl.merge(flags, true)
	return {
		"id": id,
		"wid": wid,
		"item": id.get_slice("~", 0),
		"count": maxi(1, count),
		"rarity": Mods.rarity_of(rec) if not rec.is_empty() else "white",
		"mods": rec.get("mods", []).duplicate() if rec.get("mods") is Array else [],
		"flags": fl,
		"slot": slot,
		"bag": bag,
	}


static func is_valid_entry(entry, exact_pair := false) -> bool:
	## True when entry is either a legacy [name, count] array or a valid ItemInstance / run_bag dict.
	if entry is Array:
		var ok_len: bool = entry.size() == 2 if exact_pair else entry.size() >= 2
		return ok_len and entry[0] is String and _is_num(entry[1]) and int(entry[1]) > 0
	if entry is Dictionary:
		var cid := ""
		if entry.get("id") is String and not String(entry.id).is_empty():
			cid = String(entry.id)
		elif entry.get("item") is String and not String(entry.item).is_empty():
			cid = String(entry.item)
		if cid.is_empty():
			return false
		if entry.has("count") and (not _is_num(entry.count) or int(entry.count) <= 0):
			return false
		return true
	return false


static func normalize(entry, default_bag := "backpack") -> Dictionary:
	## Normalize either a legacy [name, count] array or an ItemInstance / run_bag dict into a canonical ItemInstance.
	## Returns {} when entry is malformed.
	if entry is Array:
		if entry.size() < 2 or not (entry[0] is String) or not _is_num(entry[1]) or int(entry[1]) <= 0:
			return {}
		var raw := String(entry[0])
		var rec: Dictionary = Content.resolve_item(raw, true)
		if rec.is_empty():
			rec = Content.resolve_item(raw, false)
		var cid := String(rec.id) if not rec.is_empty() else raw
		return make_instance(cid, int(entry[1]), default_bag)
	if entry is Dictionary:
		var raw := ""
		if entry.get("id") is String and not String(entry.id).is_empty():
			raw = String(entry.id)
		elif entry.get("item") is String and not String(entry.item).is_empty():
			raw = String(entry.item)
		if raw.is_empty():
			return {}
		if entry.has("count") and (not _is_num(entry.count) or int(entry.count) <= 0):
			return {}
		var rec: Dictionary = Content.resolve_item(raw, false)
		if rec.is_empty():
			rec = Content.resolve_item(raw, true)
		var cid := String(rec.id) if not rec.is_empty() else raw
		var cnt := int(entry.get("count", 1))
		var wid := int(entry.get("wid", 0)) if _is_num(entry.get("wid", 0)) else 0
		var bag_name := String(entry.get("bag", default_bag)) if entry.get("bag", default_bag) is String else default_bag
		var slot := int(entry.get("slot", -1)) if _is_num(entry.get("slot", -1)) else -1
		var fl: Dictionary = entry.get("flags", {}).duplicate() if entry.get("flags") is Dictionary else {}
		if entry.has("uses") and _is_num(entry.uses) and not fl.has("uses"):
			fl["uses"] = int(entry.uses)
		var inst := make_instance(cid, cnt, bag_name, wid, fl, slot)
		if entry.get("rarity") is String and not String(entry.rarity).is_empty():
			inst.rarity = String(entry.rarity)
		if entry.get("mods") is Array and not entry.mods.is_empty():
			inst.mods = entry.mods.duplicate()
		return inst
	return {}


static func to_legacy_pair(entry) -> Array:
	## Convert a legacy [name, count] pair or ItemInstance dict into [display_name_or_id, count] for existing callers.
	if entry is Array and entry.size() >= 2 and entry[0] is String and _is_num(entry[1]):
		return [String(entry[0]), int(entry[1])]
	var inst := normalize(entry)
	if inst.is_empty():
		return []
	var rec: Dictionary = Content.resolve_item(String(inst.id), false)
	var nm := String(rec.get("name", "")) if not rec.is_empty() else ""
	return [nm if not nm.is_empty() else String(inst.id), int(inst.count)]


static func strip_transient(inst: Dictionary) -> Dictionary:
	## Return a persistence-safe copy of an ItemInstance with transient wire id stripped.
	var out: Dictionary = inst.duplicate(true)
	out.erase("wid")
	return out


static func _attr_id(attr_name: String) -> int:
	if attr_name == "":
		return -1
	if _attr_ids.is_empty():
		var ref: Dictionary = Content._ref("attributes")
		for k in ref:
			var nm := Content.attr_name(int(k))
			if nm != "":
				_attr_ids[nm] = int(k)
	return int(_attr_ids.get(attr_name, -1))


static func item_rarity(item: String) -> String:
	## Canonical rarity string ("white" | "blue" | "purple" | "gold") for an item id or name.
	var rec: Dictionary = Content.resolve_item(item, false)
	if rec.is_empty():
		rec = Content.resolve_item(item, true)
	return Mods.rarity_of(rec) if not rec.is_empty() else "white"


static func shown(item: String, cfg: Dictionary = {}) -> String:
	## Clean client title for a bag or floor entry: weapons/offhands strip (req N), damage type, and mod brackets
	## because those go into native 0x161 mods & flags; key gets "Chest Key".
	var c := _cfg(cfg)
	if item == String(c.get("locked", {}).get("key", "")):
		return "Chest Key"
	var rec: Dictionary = Content.resolve_item(item, false)
	if rec.is_empty():
		return ""
	var bid := String(rec.get("base_id", rec.get("id", "")))
	if bid.begins_with("wp_") or bid.begins_with("oh_"):
		var base_rec: Dictionary = Content.resolve_item(bid, false)
		var nm := String(base_rec.get("name", rec.get("name", "")))
		var req_at := nm.find(" (req ")
		if req_at >= 0:
			nm = nm.substr(0, req_at)
		var comma := nm.find(", ")
		if comma >= 0:
			nm = nm.substr(0, comma)
		for tail in [" staff", " wand", " shield", " focus"]:
			if nm.ends_with(tail):
				nm = nm.substr(0, nm.length() - tail.length()) + " " + tail.strip_edges().capitalize()
				break
		return nm
	return Mods.shown(String(rec.get("name", "")))


static func display_label(item: String, cfg: Dictionary = {}) -> String:
	## Client label for a drop or bag item, trimmed to the 60-char literal cap.
	var label := shown(item, cfg)
	return label.substr(0, 60) if label.length() > 60 else label


static func item_flags(item: String, cfg: Dictionary = {}) -> int:
	## Native 0x161 interaction flags for weapons/offhands: salvageable + sellable + identified + two-handed + rarity color bit.
	var rec: Dictionary = Content.resolve_item(item, false)
	if rec.is_empty():
		return -1
	var bid := String(rec.get("base_id", rec.get("id", "")))
	if not (bid.begins_with("wp_") or bid.begins_with("oh_")):
		return -1
	var c := _cfg(cfg)
	var fl := int(c.get("loot_wire", {}).get("flags", 0)) | 0x1
	if rec.get("two_handed", false):
		fl |= 0x00200000
	match Mods.rarity_of(rec):
		"purple":
			fl |= 0x00400000
		"gold":
			fl |= 0x00020000
	return fl


static func item_mods(item: String) -> Array:
	## Native 0x161 ModStruct u32 list for weapons/offhands: requirement, damage type/range, bow subtype, shield armor,
	## focus/staff energy, and live-verified upgrade modifiers.
	var rec: Dictionary = Content.resolve_item(item, false)
	if rec.is_empty():
		return []
	var bid := String(rec.get("base_id", rec.get("id", "")))
	if not (bid.begins_with("wp_") or bid.begins_with("oh_")):
		return []
	var src: Dictionary = Mods.identify(rec) if rec.get("unidentified", false) else rec
	var out: Array = []
	var rq := int(src.get("requirement", 0))
	var aid := _attr_id(Content.txt(src.get("attribute", "")))
	if rq > 0 and aid >= 0:
		out.append((0x2798 << 16) | ((aid & 0xFF) << 8) | (rq & 0xFF))
	var is_oh := String(src.get("slot", "")) == "offhand"
	if is_oh:
		if String(src.get("offhand_type", "")) == "shield":
			var ar := clampi(int(src.get("armor", 0)), 0, 255)
			out.append(((0xA7B8 << 16) | (ar << 8) | int(ar / 2)) if rq > 0 else ((0xA3C8 << 16) | (ar << 8)))
		else:
			var en := clampi(int(src.get("energy", 0)), 0, 255)
			out.append(((0x67C8 << 16) | (en << 8) | int(en / 2)) if rq > 0 else ((0x62C8 << 16) | (en << 8)))
	else:
		var dt := int(_WIRE_DTYPE.get(Mods.damage_type(src), 2))
		out.append((0x24B8 << 16) | (dt << 8))
		if String(src.get("weapon_type", "")) == "bow":
			var bk := String(src.get("bow_type", "longbow"))
			out.append((0x2618 << 16) | (int(_WIRE_BOW.get(bk, 3)) << 8))
		var dmin := clampi(int(src.get("damage_min", 0)), 0, 255)
		var dmax := clampi(int(src.get("damage_max", 0)), 0, 255)
		if dmax > 0:
			out.append(((0xA7A8 << 16) | (dmax << 8) | dmin) if rq > 0 else ((0xA488 << 16) | (dmax << 8) | dmin))
		if String(src.get("caster_type", "")) == "staff":
			out.append((0x62C8 << 16) | (10 << 8))
	for m in src.get("mods", []):
		var mid := String(m.id) if m is Dictionary else String(m)
		var v: float = float(m.value) if m is Dictionary and m.has("value") else float(Mods.MODS.get(mid, {}).get("value", 0))
		var vi := clampi(roundi(v), 0, 255)
		var vp := clampi(roundi(v * 100.0), 0, 255)
		match mid:
			"health":
				out.append(((0x2348 << 16) | (vi << 8)) if is_oh else ((0x6898 << 16) | vi))
			"energy":
				out.append((0x62C8 << 16) | (vi << 8))
			"armor":
				out.append((0x2108 << 16) | vi)
			"armor_physical", "armor_elemental":
				out.append((0x2128 << 16) | vi)
			"dmg_health_above_half":
				out.append((0x2278 << 16) | (50 << 8) | vp)
			"dmg_health_below_half":
				out.append((0x2288 << 16) | (50 << 8) | vp)
			"dmg_stance":
				out.append((0x2268 << 16) | vp)
			"dmg_hexed":
				out.append((0x2298 << 16) | vp)
			"dmg_vs_hexed":
				out.append((0x22A8 << 16) | vp)
			"dmg_enchanted":
				out.append((0x2258 << 16) | vp)
			"dmg_less_energy":
				out.append((0x2238 << 16) | vp)
				out.append((0x20B8 << 16) | 5)
			"enchant_duration":
				out.append((0x22B8 << 16) | vp)
			"armor_pen":
				out.append((0x23F8 << 16) | (vp << 8) | 20)
			"double_adrenaline":
				out.append((0x23B8 << 16) | vp)
			"energy_on_hit":
				out.append((0x2518 << 16) | vi)
				out.append((0x20C8 << 16) | 1)
			"fast_cast":
				out.append((0x2208 << 16) | (vp << 8))
			"fast_cast_attr":
				out.append((0x2808 << 16) | (vp << 8))
			"fast_recharge":
				out.append((0x23A8 << 16) | (vp << 8))
			"fast_recharge_attr":
				out.append((0x23A8 << 16) | (vp << 8) | 1)
			"energy_health_above_half":
				out.append((0x2308 << 16) | (50 << 8) | vi)
			"energy_enchanted":
				out.append((0x22F8 << 16) | vi)
			"attr_plus_item":
				if aid >= 0:
					out.append((0x2418 << 16) | ((aid & 0xFF) << 8) | vp)
	return out


static func item_value(item: String) -> int:
	## Rarity- and requirement-scaled sell value for weapons/offhands; -1 falls back to the wire row's default.
	var rec: Dictionary = Content.resolve_item(item, false)
	if rec.is_empty():
		return -1
	var bid := String(rec.get("base_id", rec.get("id", "")))
	if not (bid.begins_with("wp_") or bid.begins_with("oh_")):
		return -1
	var rq := int(rec.get("requirement", 0))
	match Mods.rarity_of(rec):
		"gold":
			return 300 + rq * 30
		"purple":
			return 120 + rq * 15
		"blue":
			return 45 + rq * 8
		_:
			return 15 + rq * 3


static func wire_id(item_name: String, wire_rows: Dictionary, cfg: Dictionary = {}, by_name := true) -> String:
	## Wire row an item is shown by, "" if none.
	var c := _cfg(cfg)
	if (item_name.begins_with("mat:") or item_name == String(c.get("locked", {}).get("key", ""))) and wire_rows.has(item_name):
		return item_name
	var rec: Dictionary = Content.resolve_item(item_name, by_name)
	if rec.is_empty():
		return ""
	var base := String(rec.id).get_slice("~", 0)
	if "~" in item_name + String(rec.id) and wire_rows.has("loot:" + base):
		return "loot:" + base
	if wire_rows.has(String(rec.id)):
		return String(rec.id)
	if wire_rows.has(base):
		return base
	var kind: String = Mods.kind_of(rec)
	if kind == "" and not rec.get("weapon_type") and rec.get("slot") != "offhand":
		return ""
	var kr := String(c.get("kind_rows", {}).get(kind, ""))
	if wire_rows.has("loot:" + kr):
		return "loot:" + kr
	var stand_ins: Array = Content.data("items").filter(func(it): return wire_rows.has(String(it.id)) and it.get("weapon_type"))
	for it in stand_ins:
		if Mods.kind_of(it) == kind:
			return "loot:" + String(it.id) if wire_rows.has("loot:" + String(it.id)) else String(it.id)
	return ("loot:" + String(stand_ins[0].id) if wire_rows.has("loot:" + String(stand_ins[0].id)) else String(stand_ins[0].id)) if stand_ins else ""


static func build_wire_rows(cfg: Dictionary) -> Dictionary:
	## Build the 0x161 wire row table from chests constants (weapons, consumables, runes, upgrades, kits, materials, loot, key).
	var rows: Dictionary = cfg.weapons.duplicate()
	for it in preload("res://drops.gd").consumables():
		rows[it.id] = cfg.consumable.merged({"model": int(it.model_id)})
	for k in preload("res://runes.gd").all_keys():
		rows["rune:" + k] = cfg.rune
	for it in Content.data("items").filter(func(it): return it.get("slot") == "upgrade"):
		rows[it.id] = cfg.upgrade.merged({"model": int(cfg.upgrade.models.get(String(it.kinds[0]), cfg.upgrade.model))})
	for it in [Mods.ID_KIT, Mods.SALVAGE_KIT]:
		rows[it.id] = cfg.kit.merged({"model": int(cfg.kit.models[it.kit]), "mods": cfg.kit.tool_mods[it.kit].map(func(m): return int(m)), "value": int(it.value)})
	for mk in cfg.materials:
		if mk != "source":
			rows["mat:" + mk] = cfg.material.merged({"model": int(cfg.materials[mk].model), "mods": [0x25080000 | int(cfg.materials[mk].slot) << 8]})
	for k in cfg.weapons:
		rows["loot:" + k] = rows[k].merged({"named": cfg.loot_wire.named, "flags": cfg.loot_wire.flags, "unk1": cfg.loot_wire.unk1, "value": cfg.loot_wire.value, "materials": cfg.loot_wire.materials.get(str(int(rows[k].type)), cfg.loot_wire.materials.default)}, true)
	rows[String(cfg.locked.key)] = cfg.key_wire
	return rows


static func materials_of(item: String, wire_rows: Dictionary, cfg: Dictionary = {}) -> Array:
	## Salvage material list for an item by its wire row's materials id; [] if none.
	var c := _cfg(cfg)
	var m := int(wire_rows.get(wire_id(item, wire_rows, c, false), {}).get("materials", 0))
	return c.get("salvage_materials", {}).get(str(m), []) if m > 0 else []


static func consumable_row(item: String) -> Dictionary:
	var rows: Array = Content.data("items").filter(func(it): return it.id == item and it.get("slot") == "consumable")
	return rows[0] if not rows.is_empty() else {}


static func find_wid(bag: Array, wid: int) -> int:
	for i in bag.size():
		if int(bag[i].get("wid", 0)) == wid:
			return i
	return -1


static func _entry_id(b: Dictionary) -> String:
	var cid := String(b.get("id", ""))
	return cid if not cid.is_empty() else String(b.get("item", ""))


static func find_item(bag: Array, item_id: String) -> int:
	for i in bag.size():
		if _entry_id(bag[i]) == item_id:
			return i
	return -1


static func equip_from_bag(bag: Array, run_state, k: int, held_wid: int, cfg: Dictionary = {}) -> Dictionary:
	## Swap bag slot k into run_state.equipped["weapon"|"offhand"]. Returns {ok, slot_key, item, old, held_wid}.
	if k < 0 or k >= bag.size() or run_state == null:
		return {"ok": false}
	var b: Dictionary = bag[k]
	var c := _cfg(cfg)
	var item_id := _entry_id(b)
	if not consumable_row(item_id).is_empty() or item_id == String(c.get("locked", {}).get("key", "")):
		return {"ok": false}
	var rec: Dictionary = Content.resolve_item(item_id, false)
	var sl := String(rec.get("slot", ""))
	if sl != "weapon" and sl != "offhand":
		return {"ok": false}
	var slot_key := sl
	var old := String(run_state.equipped.get(slot_key, ""))
	run_state.equipped[slot_key] = item_id
	if old != "":
		bag[k] = {"item": old, "wid": held_wid if slot_key == "weapon" else int(b.wid)}
	else:
		bag.remove_at(k)
	var next_held := int(b.wid) if slot_key == "weapon" else held_wid
	return {"ok": true, "slot_key": slot_key, "item": item_id, "old": old, "held_wid": next_held}


static func take_from_bag(bag: Array, k: int, e, wire) -> Dictionary:
	## Remove bag slot k and notify the wire (0x14D). Returns the removed entry or {}.
	if k < 0 or k >= bag.size():
		return {}
	var b: Dictionary = bag.pop_at(k)
	if wire != null:
		wire.used(int(b.wid), e)
	return b


static func use_consumable(bag: Array, k: int, e, wire) -> bool:
	## Cast the consumable's skill effect on e and consume bag slot k.
	if k < 0 or k >= bag.size():
		return false
	var item_id := _entry_id(bag[k])
	var row := consumable_row(item_id)
	if row.is_empty() or not preload("res://skill_defs.gd").cast(int(row.effect), e.agent, e.agent, 0):
		return false
	take_from_bag(bag, k, e, wire)
	print("opengw chests: %s used: effect %d on" % [item_id, int(row.effect)])
	return true


static func identify_in_bag(bag: Array, kit_wid: int, wid: int, e, wire) -> bool:
	## Reveal an unidentified item in bag using an identification kit; remove the kit at 0 uses.
	var k := find_wid(bag, kit_wid)
	var i := find_wid(bag, wid)
	if k < 0 or i < 0:
		return false
	var target_id := _entry_id(bag[i])
	if _entry_id(bag[k]) != Mods.ID_KIT.id or not target_id.ends_with("~u"):
		return false
	var known := Mods.identify(Content.resolve_item(target_id, false))
	var known_id := String(known.id)
	if bag[i].has("id"):
		bag[i].id = known_id
	bag[i].item = known_id
	bag[k].uses = int(bag[k].get("uses", 1)) - 1
	print("opengw chests: identified %s, the kit has %d use(s) left" % [known_id, bag[k].uses])
	if int(bag[k].uses) <= 0:
		take_from_bag(bag, k, e, wire)
	return true
