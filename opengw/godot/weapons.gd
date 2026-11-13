## WP-1 (docs/RULES.md "Weapon items"): real weapon items for every weapon type, built from these tables and added to
## Content.data("items") (content.gd): one item per type (bow type; caster attribute) and requirement 0-9, at the
## wiki's maximum damage range for that requirement. Ids and numbers only; names are generic ("Axe (req 9)").
##   wiki "Requirement" (requirements table), "Attack speed", "Range", "Bow" (bow types), "Axe", "Sword", "Hammer",
##   "Daggers", "Scythe", "Spear", "Wand", "Staff" (damage types of randomly generated wands and staves).

# [min, max] at requirement 0..9 (wiki "Requirement"; every bow type shares the bow row)
const DAMAGE := {
	"wand": [[7, 11], [7, 11], [8, 13], [9, 14], [10, 16], [10, 18], [11, 19], [11, 20], [11, 21], [11, 22]],
	"staff": [[7, 11], [7, 11], [8, 13], [9, 14], [9, 16], [10, 18], [10, 19], [11, 20], [11, 21], [11, 22]],
	"spear": [[8, 12], [8, 13], [10, 15], [11, 17], [11, 19], [12, 21], [13, 23], [13, 25], [14, 26], [14, 27]],
	"sword": [[8, 10], [8, 11], [9, 12], [11, 14], [12, 16], [13, 18], [14, 19], [14, 20], [15, 22], [15, 22]],
	"axe": [[6, 12], [6, 12], [6, 14], [6, 17], [6, 19], [6, 22], [6, 24], [6, 25], [6, 27], [6, 28]],
	"hammer": [[11, 15], [11, 16], [12, 19], [14, 22], [15, 24], [16, 28], [17, 30], [18, 32], [18, 34], [19, 35]],
	"bow": [[9, 13], [9, 14], [10, 16], [11, 18], [12, 20], [13, 22], [14, 24], [14, 25], [14, 27], [15, 28]],
	"daggers": [[4, 8], [4, 8], [5, 9], [5, 11], [6, 12], [6, 13], [7, 14], [7, 15], [7, 16], [7, 17]],
	"scythe": [[8, 17], [8, 17], [9, 21], [10, 24], [10, 27], [10, 32], [10, 35], [9, 37], [9, 40], [9, 41]],
}

const MELEE := 144  # wiki "Range": touch/melee
const CASTER := {two_handed = false, attack_interval_s = 1.75, range_inches = 1248, arrow_flight_time_s = 0.56, arc = "medium"}
# per type: the item fields every item of it shares (wiki pages above; attack interval from "Attack speed"): opengw-core/weapons.json
static var TYPES: Dictionary:
	get: return Content.data("weapons").types
const BOW := {attribute = "Marksmanship", damage_type = "piercing", two_handed = true}

const Content := preload("res://content.gd")
# wand/staff damage type by linked attribute, randomly generated items (wiki "Wand", "Staff": damage types of other
# wands/staves); four types: the item is one of them (one item each)
const ELEMENTS := ["cold", "earth", "fire", "lightning"]
static var CASTER_DTYPE: Dictionary:
	get: return Content.data("weapons").caster_dtype
static var NAMES: Dictionary:
	get: return Content.data("weapons").names


static func item(kind: String, req: int, attribute := "", dtype := "") -> Dictionary:
	## One weapon item: kind is a TYPES key, or "wand"/"staff" with a CASTER_DTYPE attribute and one of its types.
	var caster := kind in ["wand", "staff"]
	var it := {slot = "weapon", requirement = req, random_drop = true}
	if caster:
		it.merge(CASTER, true)
		it.merge({weapon_type = "caster", caster_type = kind, attribute = attribute, damage_type = dtype, two_handed = kind == "staff"}, true)
	else:
		it.merge(TYPES[kind], true)
		if it.weapon_type == "bow":
			it.merge(BOW)
	var d: Array = DAMAGE["bow" if it.weapon_type == "bow" else kind][req]
	it.damage_min = d[0]
	it.damage_max = d[1]
	var key := attribute.to_lower().replace(" ", "_")
	var suffix := "_" + dtype if caster and CASTER_DTYPE[attribute].size() > 1 else ""
	it.id = "wp_%s_%sr%d%s" % [kind, key + "_" if caster else "", req, suffix]
	it.name = "%s (req %d)" % [NAMES[kind], req] if not caster else "%s %s%s (req %d)" % [attribute, NAMES[kind].to_lower(),
		", " + dtype if suffix else "", req]  # unique: loot and bags name items
	return it


static func all() -> Array:
	## Every WP-1 item: 11 martial kinds x 10 requirements, and wand + staff x each caster attribute's types x 10.
	var out := []
	for req in 10:
		for kind in TYPES:
			out.append(item(kind, req))
		for kind in ["wand", "staff"]:
			for attr in CASTER_DTYPE:
				for t in CASTER_DTYPE[attr]:
					out.append(item(kind, req, attr, t))
	return out
