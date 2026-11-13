extends "res://skill_script.gd"
## skill 436: heals your pet by the skill's scaled number, or raises a dead pet to its second number's percent of
## its health. It needs a pet.

const Content := preload("res://content.gd")
const Run := preload("res://skill_run.gd")
const E := preload("res://skill_eval.gd")
const Fx := preload("res://fx.gd")
const Generic := preload("res://generic_skill.gd")


func refusal(p) -> Array:
	## [log line, notice] when p cannot start it now, else [].
	return ["%s needs a pet" % Content.skill_name(id), "Needs a pet"] if p.pet == null else []


func cast(caster, target, rank: int) -> void:
	var prev: int = Generic.begin_application()  # EF-2
	var ctx := Run._ctx({"id": id}, caster, target, rank)
	ctx.to = E.actor("pet_or_target", ctx)
	if E.gate(["alive", "to"], ctx):
		var n := int(E.value({"pair": 1}, ctx))
		Fx.heal(ctx.to, n)
	else:
		Fx.revive(ctx.to, E.value({"pair": 2}, ctx))
	Generic.end_application(prev)
