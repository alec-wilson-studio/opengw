extends "res://skill_script.gd"
## Skill 431: a preparation on its caster for a while: an arrow that lands (not dodged) burns the target it hits and the
## foes next to it (fire damage, through armor). It fires when the arrow lands, before the arrow's own damage. One
## preparation at a time (the effects system's own rule).

const Actor := preload("res://actor.gd")
const Content := preload("res://content.gd")
const Events := preload("res://events.gd")
const Fx := preload("res://fx.gd")
const Mods := preload("res://mods.gd")
const Skills := preload("res://skills.gd")


func cast(caster, _target, _rank: int) -> void:
	## The preparation begins: the effects system holds it (and counts it down), the arrows hear it land.
	if caster == null or not is_instance_valid(caster) or caster.get("effects") == null:
		return
	var secs := float(Content.knob("ignite_arrows_duration"))
	Fx.timed(caster, id, secs, caster, 0)  # ON-1: one preparation at a time (the effects system's own claim)
	Events.subscribe(caster, id, ["arrow_landing", "effect_end"], INF, on_event.bind(caster))
	print("opengw skills: %s for %.0f s" % [Content.skill_name(id), secs])


func on_event(name: String, bearer, data: Dictionary, caster) -> void:
	## An arrow lands (or the preparation ends): a bow arrow that was not dodged burns what it hit and the foes next to it.
	if name == "effect_end":
		if int(data.get("skill_id", 0)) == id:
			Events.unsubscribe(bearer, id)  # it ended (its time is up, or another preparation took its place)
		return
	if not bearer.effects.has_skill(id):
		Events.unsubscribe(bearer, id)  # it ended by a way that sent no effect_end (a death, a strip)
		return
	if data.get("attacker") != bearer or data.get("dodged") or not data.get("bow"):
		return  # your own bow shot that was not dodged
	var t = data.get("target")
	if t == null or not is_instance_valid(t):
		return
	var sk: Dictionary = Skills.skill(id)
	var n := Skills.scaled_at(sk, bearer.combat_rank(sk.get("attribute")))  # the fire's own number
	for a in bearer.get_tree().get_nodes_in_group("actors"):
		if a.hostile and a.alive() and a.dist(t) <= Content.knob("adjacent_to_target"):
			var fire: int = Actor.typed_hit(n, n, 3 * int(bearer.get("level")), a, "fire")  # DT-1: typed armor, cracked armor (CR-2)
			print("opengw skills: skill 431 burns %s for %d" % [a.display_name, fire])
			a.take_damage(fire, caster)
