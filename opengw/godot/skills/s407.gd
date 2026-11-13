extends "res://skill_script.gd"
## Skill 407: a bow attack at close range. Its arrow adds the skill's scaled number to its damage (as before), and the
## attacker walks in to half the bow's range before the shot.

const Skills := preload("res://skills.gd")


func bow_ride() -> bool:
	## A bow attack: the skill rides the next arrow.
	return true


func cast(caster, target, _rank: int) -> void:
	## Used as a skill (no shot): the shared tag path (an attack: a typed hit through armor), as it was before this script.
	Skills._tagged(caster, id, Skills.skill(id), target)


func attack_start(caster, atk: Dictionary) -> void:
	## The shot starts: the flat bonus is the skill's scaled number at the caster's attribute rank.
	var sk: Dictionary = Skills.skill(id)
	atk.bonus = Skills.scaled_at(sk, caster.combat_rank(sk.get("attribute")))


func reach_mult() -> float:
	## The walk-in range the bow's reach is multiplied by: half.
	return 0.5
