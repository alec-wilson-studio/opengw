## WP-7 (docs/RULES.md "Off-hand items"): real shields and focus items for every linked attribute and requirement 0-9,
## built from these tables and added to Content.data("items") (content.gd), as WP-1's weapons.gd does for weapons.
## Ids and numbers only; names are generic ("Tactics shield (req 9)").
##   wiki "Requirement" (requirements table: shield armor, focus energy), "Shield" and "Focus" (linked attributes).

const Content := preload("res://content.gd")
# armor / energy at requirement 0..9 (wiki "Requirement")
const SHIELD_ARMOR := [8, 9, 10, 11, 12, 13, 14, 15, 16, 16]
const FOCUS_ENERGY := [6, 6, 7, 8, 9, 10, 11, 11, 12, 12]
# wiki "Shield": linked attributes (Fast Casting is one unique shield only: left out)
const SHIELD_ATTRIBUTES := ["Strength", "Tactics", "Leadership", "Command", "Motivation"]
# wiki "Focus": any Monk, Necromancer, Mesmer, Elementalist or Ritualist attribute
# the focus attributes (opengw-core/offhands.json)
static var FOCUS_ATTRIBUTES: Array:
	get: return Content.data("offhands").focus_attributes


static func item(kind: String, attribute: String, req: int) -> Dictionary:
	## One shield or focus: kind "shield" / "focus", one of its linked attributes, requirement req.
	var it := {slot = "offhand", offhand_type = kind, attribute = attribute, requirement = req, random_drop = true}
	if kind == "shield":
		it.armor = SHIELD_ARMOR[req]
	else:
		it.energy = FOCUS_ENERGY[req]
	it.id = "oh_%s_%s_r%d" % [kind, attribute.to_lower().replace(" ", "_"), req]
	it.name = "%s %s (req %d)" % [attribute, "shield" if kind == "shield" else "focus", req]  # unique: bags name items
	return it


static func all() -> Array:
	## Every WP-7 item: 5 shield attributes x 10 requirements, 21 focus attributes x 10.
	var out := []
	for req in 10:
		for a in SHIELD_ATTRIBUTES:
			out.append(item("shield", a, req))
		for a in FOCUS_ATTRIBUTES:
			out.append(item("focus", a, req))
	return out
