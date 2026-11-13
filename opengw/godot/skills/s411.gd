extends "res://skill_script.gd"
## skill 411: the targeted charmable animal becomes the caster's pet. It needs a charmable foe within the level window
## above you and no pet; the animal turns hostile while it is charmed.

const Content := preload("res://content.gd")
const Run := preload("res://skill_run.gd")
const E := preload("res://skill_eval.gd")
const Fx := preload("res://fx.gd")
const Generic := preload("res://generic_skill.gd")


func refusal(p) -> Array:
	## [log line, notice] when p cannot start it now, else [].
	var window := int(Content.knob("skill_pet_level_window"))
	var foe = p.foe
	if p.pet != null or foe == null or not foe.alive() or not foe.charmable or foe.level > p.level + window:
		return ["%s needs a charmable animal targeted, at most %d levels above you, and no pet" % [Content.skill_name(id), window], "Needs a valid target"]
	return []


func started(p, foe) -> void:
	foe.aggro(p)


func cast(caster, target, rank: int) -> void:
	var prev: int = Generic.begin_application()  # EF-2
	var ctx := Run._ctx({"id": id}, caster, target, rank)
	if ["alive", "hostile", "animal"].all(func(g): return E.gate([g, "to"], ctx)):
		Fx.summon(target, caster, "tame", 0, ctx.sk)
	Generic.end_application(prev)
