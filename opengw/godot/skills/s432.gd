extends "res://skill_script.gd"
## Skill 432: a preparation on its caster for a while: the arrows it shoots fly twice as fast and hit for the
## skill's scale more damage (a bow only). One preparation at a time (the effects system's own rule).

const Content := preload("res://content.gd")
const Events := preload("res://events.gd")
const Fx := preload("res://fx.gd")
const Mods := preload("res://mods.gd")
const Skills := preload("res://skills.gd")


func cast(caster, _target, _rank: int) -> void:
	## The preparation begins: the effects system holds it (and counts it down), the shots hear it.
	if caster == null or not is_instance_valid(caster) or caster.get("effects") == null:
		return
	var secs := float(Content.knob("read_the_wind_duration"))
	Fx.timed(caster, id, secs, caster, 0)  # ON-1: one preparation at a time (the effects system's own claim)
	Events.subscribe(caster, id, ["attack_start", "effect_end"], INF, on_event.bind(caster))
	print("opengw skills: %s for %.0f s" % [Content.skill_name(id), secs])


func on_event(name: String, bearer, data: Dictionary, caster) -> void:
	## The attack starts (or the preparation ends): the arrows it shoots get the preparation's numbers.
	if name == "effect_end":
		if int(data.get("skill_id", 0)) == id:
			Events.unsubscribe(bearer, id)  # it ended (its time is up, or another preparation took its place)
		return
	if not bearer.effects.has_skill(id):
		Events.unsubscribe(bearer, id)  # it ended by a way that sent no effect_end (a death, a strip)
		return
	if data.get("attacker") != bearer:
		return  # your own attack only
	if String(Mods.weapon_of(bearer).get("weapon_type", "")) != "bow":
		return  # a bow only: the preparation rides the arrows
	var sk: Dictionary = Skills.skill(id)
	data["bonus"] = int(data.get("bonus", 0)) + Skills.scaled_at(sk, _rank_of(caster, sk))  # FX-2: this attack's flat damage
	data["flight_mult"] = float(data.get("flight_mult", 1.0)) * 0.5  # FX-2: the arrow flies twice as fast


func _rank_of(caster, sk: Dictionary) -> int:
	## The rank this skill's numbers scale at: the caster's own combat rank (as its own attacks use), else the
	## rank the skill table gives this caster.
	if caster.has_method("combat_rank"):
		return int(caster.combat_rank(sk.get("attribute")))
	return Skills.rank(caster, sk.get("attribute"))
