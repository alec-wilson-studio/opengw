extends RefCounted
## SIM-1: who is near a point, without asking everyone. A group's members are binned by ground cell once a physics frame (on the
## first query of it); near() returns the members in the cells a circle touches, and callers keep their own exact test. A group
## of up to grid_above members is read fresh and returned whole, in tree order, so a small fight runs as it always did.

const Game := preload("res://game.gd")
const Content := preload("res://content.gd")

static var _frame := -1
static var _bins := {}  # group name -> {cell key -> Array of members}, only for groups over grid_above


static func clear() -> void:
	_bins.clear()  # a zone change


static func near(tree: SceneTree, group: String, at: Vector3, radius: float) -> Array:
	## Members of the group that may be within radius (game units) of at (a Godot position): every one when the group is small.
	var f := Engine.get_physics_frames()
	if f != _frame:
		_frame = f
		_bins.clear()
	if not _bins.has(group):
		var all := tree.get_nodes_in_group(group)
		if all.size() <= int(Content.knob("grid_above")):
			return all  # small: fresh every call, as before
		_bins[group] = _bin(all)
	var bins: Dictionary = _bins[group]
	var cell := _cell()
	var r := (radius + Content.knob("grid_pad")) * Game.SCALE  # members move a little after the bins are built
	var out := []
	for x in range(floori((at.x - r) / cell), floori((at.x + r) / cell) + 1):
		for z in range(floori((at.z - r) / cell), floori((at.z + r) / cell) + 1):
			out.append_array(bins.get(Vector2i(x, z), []))
	return out.filter(is_instance_valid)  # a member freed since the bins were built


static func _cell() -> float:
	return Content.knob("grid_cell") * Game.SCALE


static func _bin(members: Array) -> Dictionary:
	var cell := _cell()
	var bins := {}
	for a in members:
		if not is_instance_valid(a):
			continue
		var p: Vector3 = a.global_position
		var key := Vector2i(floori(p.x / cell), floori(p.z / cell))
		if bins.has(key):
			bins[key].append(a)
		else:
			bins[key] = [a]
	return bins
