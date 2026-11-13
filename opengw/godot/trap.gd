extends Node3D
## TR-5 (docs/RULES.md "Traps", wiki "Trap"): a trap (the skill table's type 21) is set on the ground where the caster
## stands. It lasts 90 seconds and goes off when a foe walks into adjacent range of it (the page's intro; its notes:
## "slightly smaller than nearby range"); at 90 seconds it goes off by itself. Going off, it does the skill's described
## effect (generic_skill.gd _apply: damage, conditions) to each foe within the skill's table area (most: nearby).
## Healing Spring, the one trap that affects allies, is not set here: it goes off at once (generic_skill.gd).

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")  # by path, as actor.gd
const LIFE_S := 90.0  # the page: "a trap always lasts for 90 seconds" (Healing Spring excepted)
const REFRESH := 0.1  # game seconds between checks for a foe at the trap

var caster = null
var sk: Dictionary = {}
var value := 0
var rank := 0
var radius := 240.0  # game units: the skill's table area
var trigger := 156.0  # game units: adjacent range
var left := LIFE_S
var _t := 0.0


static func set_trap(by, skill: Dictionary, v: int, r: int) -> Node3D:
	var e = load("res://trap.gd").new()
	e.caster = by
	e.sk = skill
	e.value = v
	e.rank = r
	var area := float(Content.file_skill(int(skill.id)).get("area", 0.0))
	e.radius = area if area > 0.0 else Content.range_in("nearby", 240.0)
	e.trigger = Content.range_in("adjacent", 156.0)
	by.get_tree().current_scene.add_child(e)
	e.global_position = by.global_position
	e.add_to_group("traps")
	print("opengw skills: %s set (trap: %.0f s, goes off at %.0f, hits within %.0f)" % [skill.get("name", "?"), LIFE_S, e.trigger, e.radius])
	return e


func foes_within(r: float) -> Array:
	var all: Array = get_tree().get_nodes_in_group("actors") + get_tree().get_nodes_in_group("players")  # RV-8: you too (as well.gd)
	return all.filter(func(a): return is_instance_valid(a) and a.alive() and a.visible \
		and (a.get("hostile") == true) != (caster.get("hostile") == true) and _dist(a) <= r)


func _dist(a: Node3D) -> float:
	var d := a.global_position - global_position
	return Vector2(d.x, d.z).length() / Game.SCALE


func _physics_process(dt: float) -> void:
	if caster == null or not is_instance_valid(caster):
		queue_free()  # the one who set it is gone
		return
	left -= dt
	_t -= dt
	if _t > 0.0 and left > 0.0:
		return
	_t = REFRESH
	if left <= 0.0 or not foes_within(trigger).is_empty():
		go_off()


func go_off() -> void:
	var hit := foes_within(radius)
	print("opengw skills: %s goes off (%s): %d foe(s)" % [sk.get("name", "?"), "its 90 s are up" if left <= 0.0 else "a foe walked in", hit.size()])
	for f in hit:
		preload("res://generic_skill.gd")._apply(caster, sk, f, value, rank)
	queue_free()
