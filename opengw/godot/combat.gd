extends RefCounted
## FX-3: the one hit roll every attack goes through, yours and every AI's, basic or skill (the rule: the same for
## every side): a blind (or "this skill misses") miss first, then the target's blocks (wiki "Block": a miss is
## resolved before a block). -> "miss", "blocked" or "hit".

const Game := preload("res://game.gd")


## Test seam (test.gd --bowshottest): "miss" or "blocked" forces the next roll; "" = the real roll.
static var force_roll := ""


## The one hit roll every attack goes through: a miss first, then the target's block. -> "miss", "blocked" or "hit".
static func roll_hit(attacker, target, skill_id: int, weapon_kind: String) -> String:
	if force_roll != "":
		return force_roll
	if attacker != null and is_instance_valid(attacker) and attacker.get("effects") != null:
		if Game.roll() < attacker.effects.miss_chance() or preload("res://generic_skill.gd").skill_misses(attacker, skill_id):
			return "miss"
	if target != null and is_instance_valid(target) and target.get("effects") != null and target.effects.blocks(attacker, skill_id, weapon_kind):
		return "blocked"
	return "hit"
