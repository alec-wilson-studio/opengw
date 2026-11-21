extends SceneTree
## Giants batch 5, step 1: for every portal direction of placements.json, how far each point (ours and GWToolbox's) is from walkable pathing.
## Usage: --script res://tests/portal_probe.gd -- --cache=<dir with maps/<file>/paths.mesh> --tb=<portal_connections.json>
const NavMesh := preload("res://nav_mesh.gd")
const Content := preload("res://content.gd")
const LIMIT := 5000.0


func _mesh(cache: String, maps: Dictionary, id: String) -> Object:
	var fid: int = maps[id].ref_file_id
	var p := "%s/maps/%d/paths.mesh" % [cache, fid]
	return NavMesh.new(FileAccess.get_file_as_bytes(p)) if FileAccess.file_exists(p) else null


func _d(m, x: float, y: float) -> String:
	if m == null:
		return "no mesh"
	var r: Array = m.nearest(x, y, -1, LIMIT)
	return "on" if not r.is_empty() and r[1] == x and r[2] == y else ("%.0f" % Vector2(x, y).distance_to(Vector2(r[1], r[2])) if not r.is_empty() else ">%d" % int(LIMIT))


func _init() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var maps := {}
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/maps.json")):
		maps[r.id] = r
	var tb: Array = JSON.parse_string(FileAccess.get_file_as_string(a.tb)).connections
	var rows: Array = Content.placements().filter(func(r): return r.kind == "portal")
	for r in rows:
		var f := int(String(r.map).substr(3))
		var t := int(String(r.to).substr(3))
		var mf = _mesh(a.cache, maps, r.map)
		var mt = _mesh(a.cache, maps, r.to)
		var line := "%s: ours ref %s arrive %s" % [r.id, _d(mf, r.ref_xy[0], r.ref_xy[1]), _d(mt, r.arrive_xy[0], r.arrive_xy[1])]
		for x in tb.filter(func(x): return x.from_map == f and x.to_map == t):
			line += " | TB from %s to %s" % [_d(mf, x.from_x, x.from_y), _d(mt, x.to_x, x.to_y)]
		for x in tb.filter(func(x): return x.from_map == t and x.to_map == f):
			line += " | TB back: its to (in %s) %s" % [r.map, _d(mf, x.to_x, x.to_y)]
		print(line)
	quit(0)
