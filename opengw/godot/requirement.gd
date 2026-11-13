## WP-2 (docs/RULES.md "Requirement"; wiki "Requirement", "Damage calculation"): an item's attribute requirement. Met
## when the bearer's rank in the item's attribute (skills.gd rank: weakness's -1 and glyph bonuses count, so the rule
## follows them while they last) is at least the item's requirement; an item with no requirement or no attribute is
## always met. Unmet, only the base stats drop; upgrade and inherent bonuses stay (callers add those outside):
##   weapon - 1/3 of its stated damage
##   shield - base armor 8 if it is a random drop or a 16-armor fixed one, else 5
##   focus  - base energy +6 if it is a random drop (+7..+12), else +3
## Item fields: attribute, requirement (null = none), random_drop (bool, default false). WP-3 calls shield_armor and
## focus_energy for offhands.

const Skills := preload("res://skills.gd")


static func met(who, item: Dictionary) -> bool:
	var req = item.get("requirement")
	if req == null or item.get("attribute") == null or who == null:
		return true
	return Skills.rank(who, item.attribute) >= int(req)


static func weapon_mult(who, item: Dictionary) -> float:
	return 1.0 if met(who, item) else 1.0 / 3.0


static func shield_armor(who, item: Dictionary, base: int) -> int:
	if met(who, item):
		return base
	return mini(base, 8 if item.get("random_drop", false) or base >= 16 else 5)


static func focus_energy(who, item: Dictionary, base: int) -> int:
	if met(who, item):
		return base
	return mini(base, 6 if item.get("random_drop", false) else 3)
