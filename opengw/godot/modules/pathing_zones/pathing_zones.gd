## Outpost closures for the pathing (modules/pathing_zones/module.json, feature pathing_zones). Core asks `nav_built(zones,
## outpost, zone)` once the zone's nav exists, then `nav_walkable(x, y, plane)` for every trapezoid's centre (nav.gd finish).

const Game := preload("res://game.gd")

var _polys: Array = []  # [polygon (game x/y), inside] per closure: ground inside (explorable) or outside (the outpost) is closed


func nav_built(zones: Array, outpost: bool, zone) -> void:
	## Explorable: close each same-file outpost's ground, and a goal it cuts off is walked to through it (nav.soft).
	## In an outpost: close all but that outpost's own ground, and never walk out across its edge.
	_polys = []
	for z in zones:
		if not outpost:
			_polys.append([z.poly, true])
		elif z.outpost == zone:
			_polys.append([z.poly, false])
	var nav = Game.nav
	if nav == null or nav.mesh == null:
		return
	nav.soft = not outpost
	var mesh = nav.mesh
	for a in _polys:  # town ground cut off from the town proper: the town is entered only through its gate
		var inside := PackedInt32Array()
		for t in mesh.planes.size():
			if Geometry2D.is_point_in_polygon(mesh.centre(t), a[0]):
				inside.append(t)
		var best := PackedInt32Array()
		var best_area := -1.0
		var groups: Array = mesh.groups(inside)
		for g in groups:
			var ar := 0.0
			for t in g:
				ar += mesh.area(t)
			if ar > best_area:
				best_area = ar
				best = g
		for g in groups:
			if g != best:
				mesh.mark(g, mesh.SHUT)


func nav_walkable(x: float, y: float, _plane: int) -> bool:
	for a in _polys:
		if Geometry2D.is_point_in_polygon(Vector2(x, y), a[0]) == a[1]:
			return false
	return true
