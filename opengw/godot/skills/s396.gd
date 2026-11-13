extends "res://skill_script.gd"
## Skill 396: a bow attack of two arrows, each a quarter weaker: the base damage is rounded to three quarters before the
## damage multipliers (as before).


const Skills := preload("res://skills.gd")


func bow_ride() -> bool:
	## A bow attack: the skill rides the next arrow.
	return true


func cast(caster, target, _rank: int) -> void:
	## Used as a skill (no shot): the shared tag path (an attack: a typed hit through armor), as it was before this script.
	Skills._tagged(caster, id, Skills.skill(id), target)


func attack_start(_caster, atk: Dictionary) -> void:
	## The shot starts: two arrows, each at three quarters of the base damage.
	atk.arrows = 2
	atk.hit_mult = 0.75
