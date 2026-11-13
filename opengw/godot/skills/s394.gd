extends "res://skill_script.gd"
## Skill 394: a bow attack whose arrow adds the skill's scaled number to its damage (added after armor, as before).

const Skills := preload("res://skills.gd")


func bow_ride() -> bool:
	## A bow attack: the skill rides the next arrow.
	return true


func cast(caster, target, _rank: int) -> void:
	## Used as a skill (no shot): the shared tag path (an attack: a typed hit through armor), as it was before this script.
	Skills._tagged(caster, id, Skills.skill(id), target)


func attack_start(caster, atk: Dictionary) -> void:
	## The shot starts: this arrow's flat bonus is the skill's scaled number at the caster's attribute rank.
	var sk: Dictionary = Skills.skill(id)
	atk.bonus = Skills.scaled_at(sk, caster.combat_rank(sk.get("attribute")))
