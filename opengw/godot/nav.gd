extends RefCounted
## Pathfinding over the decoded pathing (MAP.md, "Pathing"): paths.mesh, the walkable trapezoids with their planes,
## neighbours and portals (nav_mesh.gd). Foes chase and walk home on it; the player's click-to-move and walk-to-talk
## use it too. Positions are Godot world space; the mesh is game x/y. Without a paths.mesh there is no pathing.

const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import
const Content := preload("res://content.gd")
const Hooks := preload("res://hooks.gd")

static func cell() -> float:  # game units; the mission map's cell, and the unit the mover's stop distances are in
	return Content.knob("nav_cell")


const STEP := 1.0  # metres a character steps up onto (stairs, bridge ends)
var origin := Vector2.ZERO  # game x/y of the map's south-west corner
var cells := Vector2i.ZERO  # the map's size in CELLs
var traps: PackedFloat32Array  # the trapezoids as paths.f32 holds them (6 floats each)
static var regions := true  # NV-1 on (tests switch it off to compare)
var mesh = null  # nav_mesh.gd when paths.mesh loaded
var soft := false  # a module's closures give way: a goal they shut off is then walked to through them
var _closed := false  # some trapezoid is CLOSED by a zone


func _init(trap_floats: PackedFloat32Array, b: Dictionary, mesh_bytes := PackedByteArray()) -> void:
	## trap_floats: 6 floats each (yt, yb, xtl, xtr, xbl, xbr); b: the map bounds from terrain.json; mesh_bytes: paths.mesh.
	if mesh_bytes.size() > 4:
		mesh = load("res://nav_mesh.gd").new(mesh_bytes)
	origin = Vector2(b.min_x, b.min_y)
	cells = Vector2i(ceili((b.max_x - b.min_x) / cell()), ceili((b.max_y - b.min_y) / cell()))
	traps = trap_floats


func finish() -> void:
	## After the zone's modules built their closures: close every trapezoid whose centre a module's nav_walkable refuses.
	if mesh == null:
		return
	var all := PackedInt32Array(range(mesh.planes.size()))
	mesh.mark(all, mesh.CLOSED, false)
	_closed = false
	if Hooks.has("nav_walkable"):
		var shut := PackedInt32Array()
		for t in all:
			var c: Vector2 = mesh.centre(t)
			if not Hooks.ask("nav_walkable", [c.x, c.y, mesh.planes[t]], true):
				shut.append(t)
		mesh.mark(shut, mesh.CLOSED)
		_closed = not shut.is_empty()


func open(p: Vector3) -> bool:
	## p lies on a trapezoid a zone has not closed (true without a mesh).
	if mesh == null:
		return true
	mesh.mask = 3
	var r := Game.to_ref(p)
	return mesh.locate(r.x, r.y, -1) >= 0


func _count_regions() -> int:
	if mesh == null:
		return 0
	mesh.mask = 3
	return mesh.pieces()


func region_of(pos: Vector3) -> int:
	## NV-1: the connected-region id (>= 1) of the trapezoid at pos, snapped as path() snaps (the nearest one within
	## nav_open_near_cells cells); -1 off the pathing. Same id = one can walk to the other. Stable until block() or finish().
	if mesh == null:
		return -1
	mesh.mask = 3
	var r := Game.to_ref(pos)
	var n: Array = mesh.nearest(r.x, r.y, -1, cell() * Content.knob("nav_open_near_cells"))
	return mesh.label(n[0]) if not n.is_empty() else -1


func block(r: Rect2, solid := true) -> void:
	## Test helper: shut (or open again) the trapezoids a game x/y box mostly covers (an obstacle the pathing doesn't
	## know, e.g. a test's blocked gap): half of the box or half of the trapezoid.
	var rp := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var ids := PackedInt32Array()
	for t in mesh.planes.size() if mesh != null else 0:
		if not r.intersects(mesh._box(t)):
			continue
		var hit := 0.0
		for poly in Geometry2D.intersect_polygons(mesh._corners(t), rp):
			for k in poly.size():
				hit += poly[k].cross(poly[(k + 1) % poly.size()]) / 2.0
		if absf(hit) >= 0.5 * minf(r.get_area(), mesh.area(t)):
			ids.append(t)
	if mesh != null:
		mesh.mark(ids, mesh.SHUT, solid)


static var bodies := true  # BB-1: characters don't walk through each other (tests switch it off)


static func _push_out(body: CharacterBody3D, p: Vector3) -> Vector3:
	## BB-1 body blocking: a step that ends overlapping a character of the other side (foe vs you or your party;
	## collision_layer set, alive) and brings the mover closer to it is pushed back out to touching; a push never
	## lands off the pathing or on a closed trapezoid (then the mover stays put). Steps that push nothing are left exactly as they
	## were. Moving away or along another body is never held back.
	var gap_k := Content.knob("nav_body_gap")  # read once, not per body
	var tree := body.get_tree()
	var pushed := false
	for o in tree.get_nodes_in_group("actors") + tree.get_nodes_in_group("players"):
		if o == body or o.collision_layer == 0 or not o.alive() or absf(p.y - o.global_position.y) > 1.5 \
				or (o.get("hostile") == true) == (body.get("hostile") == true):
			continue  # only the other side blocks: foes block you and your party and the reverse; allies pass allies
		var d := Vector2(p.x - o.global_position.x, p.z - o.global_position.z)
		var l := d.length()
		if l >= gap_k:
			continue
		var was := Vector2(body.global_position.x - o.global_position.x, body.global_position.z - o.global_position.z)
		if l >= was.length():
			continue
		var dir := d / l if l > 0.001 else (was.normalized() if was.length() > 0.001 else Vector2(1, 0))
		p.x = o.global_position.x + dir.x * gap_k
		p.z = o.global_position.z + dir.y * gap_k
		pushed = true
	var n = Game.nav
	if pushed and n != null and n.mesh != null:  # only a push is checked: plain steps move exactly as before (QA: froze wall slides)
		n.mesh.mask = 3
		var c := Game.to_ref(p)
		if n.mesh.locate(c.x, c.y, -1) < 0:
			return body.global_position  # pushed off the pathing: stay
	return p


static func glide(body: CharacterBody3D, dt: float) -> void:
	## Original-style movement: props never push characters (the pathing already routes round them). Move by the
	## horizontal velocity, then stand on the highest ground (terrain or a prop floor) up to STEP above the feet.
	var p := body.global_position + Vector3(body.velocity.x, 0, body.velocity.z) * dt
	if bodies and (body.velocity.x != 0.0 or body.velocity.z != 0.0):
		p = _push_out(body, p)
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * STEP, p + Vector3.DOWN * 50.0, 1, [body.get_rid()])
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		p.y = hit.position.y
	body.global_position = p


func snap(p: Vector3, plane := -1) -> Vector3:
	## p moved onto the nearest trapezoid within nav_clamp_units (unchanged beyond or without a mesh); a zone's closures are ignored.
	if mesh == null:
		return p
	mesh.mask = mesh.SHUT
	var r := Game.to_ref(p)
	var n: Array = mesh.nearest(r.x, r.y, plane, Content.knob("nav_clamp_units"))
	if n.is_empty() or (n[1] == r.x and n[2] == r.y):
		return p
	var w := Game.to_world(n[1], n[2], 0)
	return Vector3(w.x, p.y, w.z)


func plane_at(p: Vector3) -> int:
	## The plane of the trapezoid under p (first hit over all planes), 0 off the mesh or without one.
	if mesh == null:
		return 0
	mesh.mask = mesh.SHUT
	var r := Game.to_ref(p)
	var t: int = mesh.locate(r.x, r.y, -1)
	return mesh.planes[t] if t >= 0 else 0


static var path_calls := 0  # tests: how many path() searches and how long they took
static var path_usec := 0
static var path_max_usec := 0  # the slowest single search (tests: NV-1)


var last_planes := PackedInt32Array()  # the plane of each point of the last mesh path()
var reachable := true  # the last mesh path() reached its goal (else it ends at the nearest reachable spot)


func path(from: Vector3, to: Vector3, plane := -1, to_plane := -1, keep := false) -> PackedVector3Array:
	## Waypoints (Godot positions, y = from.y) from `from` towards `to`; ends as close as the pathing allows.
	## Empty if `from` has no pathing nearby. With the mesh, plane / to_plane (-1: found from the point) say where each
	## stands, last_planes has each point's plane, and keep gives only the first nav_keep_points (a keyboard mover's).
	var t0 := Time.get_ticks_usec()
	var out := _path_mesh(from, to, plane, to_plane, keep) if mesh != null else PackedVector3Array()
	path_calls += 1
	path_usec += Time.get_ticks_usec() - t0
	path_max_usec = maxi(path_max_usec, Time.get_ticks_usec() - t0)
	return out


func _path_mesh(from: Vector3, to: Vector3, plane: int, to_plane: int, keep: bool) -> PackedVector3Array:
	## A goal on ground a zone closed is walked to through its closures (they are ignored for that path); a goal the closures
	## cut off, when they are soft, is tried again through them.
	var m: int = mesh.CLOSED | mesh.SHUT
	if _closed:
		var b := Game.to_ref(to)
		mesh.mask = mesh.SHUT
		var c: int = mesh.locate(b.x, b.y, to_plane)
		if c >= 0 and mesh.flags[c] & mesh.CLOSED:
			m = mesh.SHUT
	var out := _plan(from, to, plane, to_plane, keep, m)
	if soft and not reachable and m != mesh.SHUT:
		out = _plan(from, to, plane, to_plane, keep, mesh.SHUT)
	return out


func _plan(from: Vector3, to: Vector3, plane: int, to_plane: int, keep: bool, m: int) -> PackedVector3Array:
	## The client's order: snap both ends, start ~ end, the straight walk, then A* over the trapezoids and the funnel.
	## A goal in another connected piece than the start is not searched for: the walk aims at the nearest spot of the
	## start's own piece (within nav_clamp_units), or stays put.
	last_planes = PackedInt32Array()
	reachable = true
	mesh.mask = m
	var a := Game.to_ref(from)
	var b := Game.to_ref(to)
	var reach := Content.knob("nav_clamp_units")
	var s: Array = mesh.nearest(a.x, a.y, plane, reach)
	if s.is_empty():
		return PackedVector3Array()
	if to_plane < 0 and mesh.locate(b.x, b.y, mesh.planes[s[0]]) >= 0:
		to_plane = mesh.planes[s[0]]  # a goal not said to be elsewhere, on the mover's own plane
	var e: Array = mesh.nearest(b.x, b.y, to_plane, reach)
	var cut := false
	if regions and not e.is_empty() and mesh.label(e[0]) != mesh.label(s[0]):
		e = mesh.nearest(b.x, b.y, -1, reach, mesh.label(s[0]))
		if e.is_empty():
			reachable = false
			return PackedVector3Array()
		cut = true
	var pa := Vector2(s[1], s[2])
	var pb := b if e.is_empty() else Vector2(e[1], e[2])
	if pa.distance_squared_to(pb) <= Content.knob("nav_same_point_sq"):
		reachable = not cut
		return PackedVector3Array()  # start ~ end: nothing to walk
	var pts := PackedVector2Array()
	var pl := PackedInt32Array()
	if not e.is_empty() and mesh.planes[s[0]] == mesh.planes[e[0]] and mesh.walk(pa, s[0], pb, int(Content.knob("nav_walk_cap")),
			Content.knob("nav_walk_slack")):
		pts.append(pb)
		pl.append(mesh.planes[e[0]])
		reachable = not cut
	else:
		var r: Dictionary = mesh.route(pa, s[0], pb, e[0] if not e.is_empty() else -1)
		pts = r.pts
		pl = r.planes
		reachable = r.ok and not cut
	if keep and pts.size() > int(Content.knob("nav_keep_points")):
		pts.resize(int(Content.knob("nav_keep_points")))
		pl.resize(pts.size())
	var at: int = mesh.planes[s[0]]
	var out := PackedVector3Array()
	for k in pts.size():
		if pl[k] != at and Hooks.has("nav_portal"):
			Hooks.each("nav_portal", [at, pl[k]])
		at = pl[k]
		var w := Game.to_world(pts[k].x, pts[k].y, 0)
		out.append(Vector3(w.x, from.y, w.z))
	last_planes = pl
	return out


static func length(from: Vector3, pts: PackedVector3Array, limit := -1.0) -> float:
	## Ground length in game units; with a limit, no more than limit + nav_len_extra (the client's length query cap).
	var total := 0.0
	var p := from
	for q in pts:
		total += Vector2(q.x - p.x, q.z - p.z).length()
		p = q
	total /= Game.SCALE
	return total if limit < 0.0 else minf(total, limit + Content.knob("nav_len_extra"))


class Route:
	## Follows a path towards a goal that may move: replans when the goal moves or every REPLAN seconds.
	const REPLAN := 1.0
	var pts := PackedVector3Array()
	var goal := Vector3.INF
	var gap := 0.0  # game units between the path's end and the goal (> 0: the goal is out of reach)
	var fresh := false  # replanned this call
	var plane := -1  # the plane the mover is on: set by the caller, moved on as portal points are passed
	var planes := PackedInt32Array()  # the plane of each of pts
	var _age := 0.0
	var _fails := 0  # NV-1: replans in a row that couldn't reach the goal

	func steer(from: Vector3, to: Vector3, dt: float, at_plane := -1, to_plane := -1) -> Vector3:
		## The point to walk towards now; at_plane / to_plane: the planes of the mover and the goal (-1: not known).
		plane = at_plane if at_plane >= 0 else plane
		var nav = Game.nav
		_age -= dt
		fresh = false
		if nav == null:
			return to
		if _age <= 0.0 or Vector2(goal.x - to.x, goal.z - to.z).length() / Game.SCALE > Content.knob("nav_route_moved"):
			pts = nav.path(from, to, plane, to_plane)
			planes = nav.last_planes
			goal = to
			fresh = true
			var end: Vector3 = pts[-1] if pts else from
			gap = maxf(Vector2(end.x - to.x, end.z - to.z).length() / Game.SCALE - Content.knob("nav_cell"), 0.0)
			_fails = _fails + 1 if gap > Content.knob("nav_cell") * 2.0 else 0
			_age = REPLAN * minf(pow(2.0, _fails - 1), Content.knob("nav_route_backoff")) if _fails and Game.nav.regions else REPLAN  # NV-1: unreachable: ask less often
		while pts and Vector2(pts[0].x - from.x, pts[0].z - from.z).length() / Game.SCALE < Content.knob("nav_cell") * 0.6:
			pts.remove_at(0)
			if not planes.is_empty():
				plane = planes[0]
				planes.remove_at(0)
		if pts.is_empty() and gap > Content.knob("nav_cell") * 2.0:
			return from  # NV-1: nothing reachable near the goal: stand rather than walk straight off the pathing
		return pts[0] if pts else to

	func clear() -> void:
		pts = PackedVector3Array()
		planes = PackedInt32Array()
		goal = Vector3.INF
		_age = 0.0
