extends Node3D
const Game := preload("res://game.gd")  # by path, as actor.gd
## AO-1: an area damage-over-time ground effect (desc_rules.gd area_dot): at the spot a skill was cast, once a game
## second for its duration, every living foe of the caster within radius takes the skill's damage by its damage type (actor.gd typed_hit).
## Group "area_dot": centre (world), radius (game units, the skill table's +108), ends_at (game seconds,
## Actor.game_s()), source. Before each tick's damage a foe inside gets in_area_dot(centre, radius, source) when it
## has that method (AI-6 scatter, dev-impl@ogw-world).

var centre: Vector3
var radius: float
var ends_at: float
var source: Node3D
var skill_name := ""
var skill_id := 0  # CL-1: the damage monitor lists it
var damage := 0
var dtype := ""  # RV-3: the skill's damage type and armor penetration (desc_rules.gd), as every other skill hit (DT-1)
var pen := 0.0
var energy_loss := 0  # SC-2 phase 3: energy each foe inside loses per tick (its description's "lose N Energy" each second)
var _next := 0.0


static func cast(src: Node3D, at: Vector3, r: float, secs: float, dmg: int, name: String, type := "", penetration := 0.0, id := 0) -> Node3D:
	var e = load("res://area_dot.gd").new()
	e.centre = at
	e.radius = r
	e.source = src
	e.damage = dmg
	e.skill_name = name
	e.skill_id = id
	e.dtype = type
	e.pen = penetration
	var now: float = preload("res://actor.gd").game_s()
	e.ends_at = now + secs
	e._next = now  # the first tick lands at once
	e.add_to_group("area_dot")
	src.get_tree().current_scene.add_child(e)
	e.global_position = at
	print("opengw skills: %s: area damage %d %s each second for %.0f s within %.0f (AO-1)" % [name, dmg, type if type else "untyped", secs, r])
	return e


func _physics_process(_dt: float) -> void:
	var now: float = preload("res://actor.gd").game_s()
	if now >= ends_at or not is_instance_valid(source):
		queue_free()
		return
	if now < _next:
		return
	_next += 1.0
	var side: bool = source.get("hostile") == true
	var hit := 0
	for o in get_tree().get_nodes_in_group("actors") + get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(o) or o == source or not o.alive() or (o.get("hostile") == true) == side:
			continue
		if Vector2(o.global_position.x - centre.x, o.global_position.z - centre.z).length() / Game.SCALE > radius:
			continue
		if o.has_method("in_area_dot"):
			o.in_area_dot(centre, radius, source)
		preload("res://dmgmon.gd").by(skill_id)  # CL-1
		o.take_damage(preload("res://actor.gd").typed_hit(damage, damage, 3 * int(source.level), o, dtype, pen), source)
		if skill_id and is_instance_valid(o):
			preload("res://generic_skill.gd").area_tick(skill_id, o, source)  # EL-2: Lightning Storm, Maelstrom
		var pool = preload("res://generic_skill.gd").energy_pool(o) if energy_loss > 0 else null
		if pool != null:
			pool.energy = maxf(pool.energy - energy_loss, 0.0)  # SC-2 phase 3
		hit += 1
	if hit:
		print("opengw skills: %s ticks on %d foe(s)" % [skill_name, hit])
