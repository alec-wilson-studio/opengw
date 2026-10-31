extends RefCounted
## The skill script template (FX-2 + fx.gd): one skill's own rules as a small script, res://skills/s<id>.gd, extending
## this. A skill with a script runs only its script (generic_skill.gd's clause paths skip it). Rules: effects only through
## fx.gd, later effects only through events.gd subscriptions, every side bound alike (a side-specific rule names its
## source). No skill text or name in the file: Content.skill_desc(id) reads it at run time if wanted.

var id := 0  # the skill table id (skill_defs.gd sets it from the file name)
var ai_tag := ""  # party_ai.gd's use rule for it ("" = the generic kind's)


## The skill resolving: the caster used it on the target at the given attribute rank.
func cast(_caster, _target, _rank: int) -> void:
	## The skill resolving: caster used it on target at attribute rank rank.
	pass


## A subscribed events.gd event reached the bearer (data as events.gd lists it; caster = who cast the skill).
func on_event(_name: String, _bearer, _data: Dictionary, _caster) -> void:
	## A subscribed events.gd event on bearer (data as events.gd lists); caster = who cast the skill.
	pass
