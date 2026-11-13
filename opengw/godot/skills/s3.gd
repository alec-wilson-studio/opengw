extends "res://skill_script.gd"
## Skill 3, Signet of Capture (CAP-1): its pick window opens for the caster (yours only: heroes can't use it).


func cast(caster, _target, _rank: int) -> void:
	if caster != null and caster.has_method("gain_xp"):
		preload("res://capture.gd").use(caster)
