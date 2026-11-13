extends RefCounted
## AR-4 (wiki "Basic armor", "Armor rating", "Attribute bonus"): armor pieces beyond the five base armor ones. Per profession,
## its five pieces at the profession's highest basic armor (the page's range: warrior 25...80, ranger 10...70, monk,
## necromancer, mesmer, elementalist and ritualist 5...60, assassin and dervish 10...70, paragon 20...80; the low end is
## the starter suit, SA-1), and headgear with an inherent "+1 <attribute>" for each of the profession's attributes
## ("most headgear also includes an inherent +1 attribute bonus"). The pieces between the two ends come from the
## crafters' lists (not read here: GUESSES). A piece fits its profession only (wiki "Rune": a character can only wear
## the armor of its primary profession). The profession's basic-armor energy and "vs" bonuses are already the
## profession's (player.gd armor_energy_max_p<N>/armor_energy_pips_p<N> knob rows, actor.gd ARMOR_VS), as before. Names are ours.

const Content := preload("res://content.gd")
const SLOTS := ["head", "chest", "hands", "legs", "feet"]
const SLOT_WORD := {head = "headgear", chest = "chest armor", hands = "gloves", legs = "leggings", feet = "boots"}
const MAX_ARMOR := {1: 80, 2: 70, 3: 60, 4: 60, 5: 60, 6: 60, 7: 70, 8: 60, 9: 80, 10: 70}


static func all() -> Array:
	var out := []
	for prof in MAX_ARMOR:
		var pn := Content.profession_name(prof)
		for slot in SLOTS:
			out.append({id = "ar4_%d_%s" % [prof, slot], name = "%s %s (%d)" % [pn, SLOT_WORD[slot], MAX_ARMOR[prof]], slot = slot,
				armor = MAX_ARMOR[prof], profession = prof})
		var attrs: Array = Content.attributes(prof)
		for k in attrs.size():
			out.append({id = "ar4_%d_head_%d" % [prof, k], name = "%s headgear (%d, +1 %s)" % [pn, MAX_ARMOR[prof], attrs[k]], slot = "head",
				armor = MAX_ARMOR[prof], profession = prof, attribute_plus = String(attrs[k])})
	return out


static func set_for(prof: int) -> Array:
	## The five pieces of a profession (headgear: the +1 primary attribute one), for the dev menu.
	var out := []
	for slot in SLOTS:
		out.append("ar4_%d_head_0" % prof if slot == "head" else "ar4_%d_%s" % [prof, slot])
	return out
