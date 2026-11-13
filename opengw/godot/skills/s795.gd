extends "res://skill_script.gd"
## Skill 795 (EM-1): on an ally, its next pair-3 attacks each do pair 2 less damage and steal up to pair 1 Health from the foe
## (the steal is on top of the reduced hit; a miss uses none). It ends with the last one.

const Events := preload("res://events.gd")
const Fx := preload("res://fx.gd")
const Desc := preload("res://desc_rules.gd")
const Generic := preload("res://generic_skill.gd")
const Skills := preload("res://skills.gd")


func cast(caster, target, rank: int) -> void:
	var ally = Generic.ally_for(caster, target)
	var sk: Dictionary = Skills.skill(id)
	Fx.timed(ally, id, Generic.duration(sk, rank), caster, 0)
	var left := {n = Desc.value(id, 3, rank)}
	Events.subscribe(ally, id, ["attack_start", "attack_hit", "effect_end"], INF,
		heard.bind(left, Desc.value(id, 2, rank), Desc.value(id, 1, rank)))


func heard(name: String, bearer, data: Dictionary, left: Dictionary, less: int, steal: int) -> void:
	if name == "effect_end":
		if int(data.get("skill_id", 0)) == id:
			Events.unsubscribe(bearer, id)
		return
	if data.get("attacker") != bearer:
		return  # the bearer's own attacks only
	if name == "attack_start":
		data["bonus"] = int(data.get("bonus", 0)) - less
		return
	Fx.steal_health(data.target, bearer, steal)
	left.n -= 1
	if left.n <= 0:
		Fx.end_effect(bearer, id)
