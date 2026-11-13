extends "res://skill_script.gd"
## Skill 200: a glyph; its cast ends in charges for the caster's next spells (glyph.gd holds the numbers); the same start the generic _finish gave it before this script.


const Skills := preload("res://skills.gd")


func cast(caster, _target, _rank: int) -> void:
	preload("res://glyph.gd").start(caster, Skills.skill(id))
