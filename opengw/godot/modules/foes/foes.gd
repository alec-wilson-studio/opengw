## Foes module (modules/foes/module.json, feature generated_foes): the generated stand-in foes and resurrection shrines
## for explorable zones, built after the placements (core calls the fan-out hook zone_built with the zone's terrain ctx).

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Players := preload("res://players.gd")


func foe_source(what: String, arg):
	## The hook core asks for everything a foe is made from (default null with the module off): "creatures" the creature
	## table, "foe" [level, look] a generated foe, "arm" [actor, skill ids] gives a placed foe its skills.
	match what:
		"creatures":
			return preload("res://modules/foes/gen_foes.gd").creatures()
		"foe":
			return preload("res://modules/foes/gen_foes.gd").foe(arg[0], arg[1])
		"arm":
			preload("res://modules/foes/foe_ai.gd").arm(arg[0], arg[1])


func zone_built(main, c: Dictionary) -> void:
	var zone: Dictionary = c.zone
	var meta: Dictionary = c.meta
	var paths: PackedFloat32Array = c.paths
	var h: PackedFloat32Array = c.h
	var w: int = c.w
	var rows: int = c.rows
	var b: Dictionary = c.b
	var sx: float = c.sx
	var sy: float = c.sy
	var all_placed: Array = c.all_placed
	var ground: Callable = c.ground
	var actors: Array = c.actors
	var shrines: Array[Vector3] = c.shrines
	var map_id: int = int(zone.ref_map_id) if zone.get("ref_map_id") != null else 0  # a zone with no known map id: 0, as before
	var fill: int = int(Content.value("generated_foes", {}).get("fill_groups", {}).get(str(map_id), 0))  # DM-1
	if Content.feature("waves"):  # WV-1: a map's wave spots, more than its fixed groups (module waves)
		fill = int(Content.value("demo_foes", {}).get("waves", {}).get("spots", {}).get(str(map_id), fill))
	var placed_off: bool = str(map_id) in preload("res://modules/foes/gen_foes.gd").demo().get("placed_off", [])  # DEMO: the wiki-placed foes go; the generated ones are the fight
	if placed_off:
		for a in actors.filter(func(a): return a.hostile):
			actors.erase(a)
			a.queue_free()
	if Content.feature("generated_foes") and zone.type == "explorable" and (fill > 0 or not actors.any(func(a): return a.hostile)):
		var wl: float = meta.water if meta.get("water") != null else INF
		var dry := func(x: float, y: float) -> bool:  # above the water (height +down: smaller = higher)
			return h[clampi(int((b.max_y - y) / sy), 0, rows - 1) * w + clampi(int((x - b.min_x) / sx), 0, w - 1)] < wl
		var portals: Array = all_placed.filter(func(p): return p.kind == "portal" and p.get("map") == Game.zone and p.has("ref_xy")) \
			.map(func(p): return Vector2(p.ref_xy[0], p.ref_xy[1]))
		var placed_foes: bool = actors.any(func(a): return a.hostile)
		if placed_foes:  # DM-1 fill: clear of the placed foes too (as of portals)
			portals += actors.filter(func(a): return a.hostile).map(func(a): return Game.to_ref(a.global_position))
		if shrines.is_empty():  # FO-5: resurrection shrines too (the first one where you arrive); placed first (FO-10)
			for q in preload("res://modules/foes/gen_foes.gd").shrine_points(paths, dry, Players.local().agent.global_position, map_id, main._zones.map(func(z): return z.poly)):
				var on := Game.to_ref(Game.nav.snap(ground.call(q.x, q.y)))
				main._add_shrine(ground.call(on.x, on.y), shrines)
			print("opengw foes: (foes module) %d generated shrines" % shrines.size())
		var again := func() -> Array:  # WV-2: the same spawn again for the next loop (a new seed draws other waves)
			var gen: Array = preload("res://modules/foes/gen_foes.gd").spawn(main, paths, ground, dry, Players.local().agent.global_position, Players.local().agent.level,
				portals, map_id, shrines.map(func(v): return Game.to_ref(v)), main._zones.map(func(z): return z.poly), fill if placed_foes or placed_off else -1)
			return gen
		main.set_meta("foes_again", again)
		actors.append_array(again.call())
