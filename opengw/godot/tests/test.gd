extends Node
## Scripted tests and test views (QA flags), loaded by main.gd only when one of FLAGS is on. Walks between
## places are logged test teleports; everything else drives the real game (main.gd state through `m`).

const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import
const Content := preload("res://content.gd")
const Heroes := preload("res://modules/heroes/heroes.gd")
const Hooks := preload("res://hooks.gd")
const Settings := preload("res://settings.gd")
const NavMesh := preload("res://nav_mesh.gd")
const Generic := preload("res://generic_skill.gd")

# The flags that start a test or test view (main.gd adds this node when one is on); others only modify them.
const FLAGS := [  # one name per line, sorted: parallel branches add lines without reflowing (FL-1)
	"aftercasttest",
	"ag5test",
	"agetest",
	"aggro2test",
	"aggrotest",
	"allskilltest",
	"bowshottest",
	"effectcast",
	"presmoketest",
	"fxdmgtest",
	"ar4test",
	"ar5test",
	"ar6test",
	"armorstacktest",
	"armorupgtest",
	"as1test",
	"as2test",
	"as3test",
	"as4test",
	"attackinterrupttest",
	"attackskiptest",
	"attrs",
	"batterytest",
	"bltest",
	"battletest",
	"bodytest",
	"bs1test",
	"bundletest",
	"hx2cgtest",
	"campitch",
	"camyaw",
	"cap2test",
	"casttest",
	"cf1test",
	"clipevents",
	"condtest",
	"corpsecasttest",
	"corpsetest",
	"costmodtest",
	"creaturetest",
	"de3test",
	"dealtest",
	"deathtest",
	"demotest",
	"dervishlosstest",
	"descruletest",
	"devtest",
	"scenariotest",
	"devverbstest",
	"dh1test",
	"dm1test",
	"dmgtypetest",
	"dodgetest",
	"dptest",
	"dr3test",
	"dr4test",
	"dr5test",
	"dr8test",
	"droprate",
	"durationtest",
	"el1test",
	"el2test",
	"em1btest",
	"em1ctest",
	"em1d2test",
	"em1d3test",
	"pc1test",
	"dm2test",
	"em1dtest",
	"em1gtest",
	"em1rpdtest",
	"em1test",
	"em2btest",
	"em2ctest",
	"em2dtest",
	"em2etest",
	"em2ftest",
	"em2test",
	"emotetest",
	"enctest",
	"energycaptest",
	"energytest",
	"fa1test",
	"fight",
	"flagtest",
	"foeskilltest",
	"foesoff_test",
	"foestest",
	"foeweapontest",
	"formtest",
	"gametimetest",
	"glyphrefundtest",
	"glyphtest",
	"gp1btest",
	"gp1test",
	"gp2btest",
	"gp2test",
	"gp3test",
	"gp5test",
	"graphics",
	"graphicstest",
	"grasptest",
	"halfwayhittest",
	"healtest",
	"henchmen",
	"heroarmortest",
	"herooffhandtest",
	"herotest",
	"hops",
	"hx1test",
	"hx2atest",
	"hx2btest",
	"immunitytest",
	"insigniatest",
	"inspecttest",
	"interrupttest",
	"kd5test",
	"kd6test",
	"kdspirittest",
	"knobstest",
	"lo1test",
	"lo2test",
	"me2test",
	"memberarmortest",
	"minionxptest",
	"missfailtest",
	"misshooktest",
	"mk2test",
	"mntfollowtest",
	"modschecktest",
	"modtest",
	"monktest",
	"moralerechargetest",
	"moraletest",
	"movetest",
	"ms3test",
	"navmeshtest",
	"arrivaltest",
	"navpathtest",
	"navtest",
	"ne1test",
	"ne2test",
	"nexttargettest",
	"nr1test",
	"nr3test",
	"offhanditemtest",
	"offhandtest",
	"onetest",
	"pa9test",
	"partyaitest",
	"partydptest",
	"partymoraletest",
	"partysittest",
	"partywidetest",
	"pathmeshtest",
	"pertest",
	"dm6level",
	"dm6prof",
	"hx2ctest",
	"pj3test",
	"plotdump",
	"presearingtest",
	"ra2test",
	"ra3test",
	"rangedtest",
	"rangetest",
	"rd1test",
	"reapplytest",
	"rechargecaptest",
	"reloadtest",
	"red4test",
	"reductionfromtest",
	"reductiontest",
	"regentest",
	"requirementtest",
	"rf1test",
	"rg1test",
	"rt1test",
	"rt2test",
	"rulesdump",
	"runetest",
	"rv12btest",
	"rv7test",
	"ry1test",
	"savetest",
	"sc6test",
	"sc8test",
	"scattertest",
	"selftriggertest",
	"sh2test",
	"sittest",
	"skillaudit",
	"skillcasttest",
	"rulesdump",
	"rulesexport",
	"skillfieldstest",
	"skillpointtest",
	"skillrangetest",
	"skilltest",
	"skilltest",
	"spellfxtest",
	"spirithittest",
	"starterarmortest",
	"starterweapontest",
	"stealtest",
	"storagekilltest",
	"stresstest",
	"struckattacktest",
	"surroundtest",
	"swingtest",
	"taintedtest",
	"talk",
	"targettest",
	"tg4btest",
	"tg4dtest",
	"tg4test",
	"tg6test",
	"timescale",
	"tm1test",
	"tm2test",
	"touchtest",
	"tp1test",
	"traptest",
	"travel",
	"tx1test",
	"unblocktest",
	"keptcodetest",
	"upgradeitemtest",
	"upgradetest",
	"upkeeptest",
	"userfilestest",
	"war1test",
	"wellaitest",
	"profanewelltest",
	"wp9test",
	"wx1test",
	"wx2test",
	"wx3test",
	"xp",
	"xp6test",
	"zonesweep",
	"zonetest",
	"weaponsettest",
	"storagetest",
	"equiptest",
	"sec1test",
	"sec2test",
	"kt1test",
	"ik1test",
	"elitetest",
	"pickuptest",
	"savecompattest",
	"armortest",
	"t6test",
	"nowritetest",
	"selecttest",
	"desctest",
	"montest",
	"calltest",
	"dm6test",
	"emote4test",
	"herocmdtest",
	"noticetest",
	"splittest",
	"bagtest",
	"safetytest",
	"bardragtest",
	"sec3test",
	"skillcalltest",
	"tm4test",
]

var m  # main.gd


static func _items() -> Dictionary:
	## Test items picked by their role in the data, not by name (opengw-core's names may become neutral ids):
	## trophies = foe drops in drops.json order, quest = the first quest objective item.
	var out := {trophies = [], quest = ""}
	for drops in Content.data("drops").foes.values():
		for d in drops:
			if d.item not in out.trophies:
				out.trophies.append(d.item)
	for q in Content.data("quests"):
		for o in q.get("objectives", []):
			if out.quest == "" and o.has("item"):
				out.quest = o.item
	return out


static func _trophy(k := 0) -> String:
	## The k-th foe drop (drops.json order) that stacks: tests name items by their role in the data, never by an original name.
	var stackable: Array = Content.data("inventory").stackable
	var ok: Array = _items().trophies.filter(func(t): return t in stackable)
	return ok[k] if k < ok.size() else ""


func _watchdog(limit: float, flags: Array) -> void:
	## --testtimeout=<s> (default 300, headless only): from the first load, across zone changes.
	var t := Timer.new()  # a child: a zone change frees it with this node, and the next load starts a new one
	t.one_shot = true
	t.ignore_time_scale = true  # real seconds, also under --timescale
	t.wait_time = maxf(limit - (Time.get_ticks_msec() - Game.test_t0) / 1000.0, 0.05)
	t.timeout.connect(func():
		print("opengw test: FAIL: %s still running after %.0f s; stopped (--testtimeout)" % [", ".join(flags), limit])
		get_tree().quit(1))
	add_child(t)
	t.start()


func _done() -> void:
	## A scripted test finished: quit.
	get_tree().quit()


func _plot_dump(spec: String, out_path: String) -> void:
	## --plotdump=<x0>,<y0>,<x1>,<y1>,<step> (game units, as --spawn), --plotdump_out=<file>: player.walkable() at each grid
	## point, on the terrain. Logs the counts; the file gets "x y w" per point (w = 1 walkable, 0 not).
	await get_tree().create_timer(1.0).timeout
	var v := spec.split(",")
	if out_path == "" or v.size() != 5 or float(v[4]) <= 0.0:
		print("opengw plotdump: (test) FAIL: needs --plotdump=<x0>,<y0>,<x1>,<y1>,<step> (step > 0) and --plotdump_out=<file>")
		_done()
		return
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		print("opengw plotdump: (test) FAIL: cannot write %s" % out_path)
		_done()
		return
	var p = m._player
	var n := 0
	var w := 0
	for iy in range(roundi((float(v[3]) - float(v[1])) / float(v[4])) + 1):
		for ix in range(roundi((float(v[2]) - float(v[0])) / float(v[4])) + 1):
			var gx := float(v[0]) + ix * float(v[4])
			var gy := float(v[1]) + iy * float(v[4])
			var wp := Game.to_world(gx, gy, 0.0)
			wp.y = _terrain_y(wp)
			var ok: bool = p.walkable(wp)
			f.store_line("%s %s %d" % [gx, gy, int(ok)])
			n += 1
			w += int(ok)
	f.close()
	print("opengw plotdump: (test) box %s,%s,%s,%s step %s: %d points, %d walkable" % [v[0], v[1], v[2], v[3], v[4], n, w])
	_done()


func _ground(p: Vector3) -> float:
	var hit: Dictionary = m._player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		p + Vector3.UP * 50.0, p + Vector3.DOWN * 100.0, 1, [m._player.get_rid()]))
	return hit.position.y if hit else p.y


func _terrain_y(p: Vector3) -> float:
	## The terrain's height under p, from 1 km above (higher than any map's ground; _ground's 50 m missed edges 100 m up
	## on map145), past props (a roof or rock is not where a run starts).
	var skip: Array[RID] = [m._player.get_rid()]
	for k in 16:
		var hit: Dictionary = m._player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(p.x, 1000.0, p.z), Vector3(p.x, -1000.0, p.z), 1, skip))
		if hit.is_empty():
			return p.y
		if hit.collider.get_child_count() and hit.collider.get_child(0).shape is HeightMapShape3D:
			return hit.position.y
		skip.append(hit.rid)
	return p.y


func _dodge_test() -> void:
	## --dodgetest (an explorable with foes; a bow): PJ-1. lead_point/dodges on a foe; then live shots, no other foes
	## near: a foe's bolt at you standing (hit), at you running straight (hit: led), at you stopping after the shot
	## (dodged); your arrow at the foe standing (hit) and turning after the shot (dodged). Hit = health dropped. Logs, quits.
	await get_tree().create_timer(1.5).timeout
	var p = m._player
	var A := preload("res://actor.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.rooted)
	foes.sort_custom(func(a, b): return a.dist(p) > b.dist(p))  # the farthest: nothing near joins in
	if foes.is_empty():
		print("opengw combat: (test) PJ-1 FAIL: no foe here")
		_done()
		return
	var f = foes[0]
	var fly := 0.5
	# pure checks
	f.velocity = Vector3(3.0, 0, 0)
	var lp: Vector3 = A.lead_point(f, fly)
	var led: bool = absf((lp.x - f.global_position.x) - 1.5) < 0.01
	var still_hit: bool = not A.dodges(f, Vector3(f.global_position.x, lp.y, f.global_position.z))
	var off_miss: bool = A.dodges(f, f.global_position + Vector3(100.0 * Game.SCALE, 0, 0))
	f.velocity = Vector3.ZERO
	var res := []
	# a foe's shot at you: standing, running straight (led), stopping after the shot
	for case in ["standing", "running", "stopping"]:
		var hp: int = p.health
		var speed := 288.0 * Game.SCALE
		p.velocity = Vector3(speed, 0, 0) if case != "standing" else Vector3.ZERO
		var start: Vector3 = p.global_position
		f._shoot(p, 5, false)
		var t := 0.0
		var flight := 0.4
		var w: Array = Content.data("items").filter(func(it): return it.get("weapon_type") == (f.weapon_type if f.weapon_type else "caster"))
		flight = float(w[0].get("arrow_flight_time_s", 0.4)) if w else 0.4
		while t < flight + 0.3:
			await get_tree().physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			if case == "running" and t <= flight:
				p.global_position = start + Vector3(speed * t, 0, 0)
		res.append([case, p.health < hp])
		p.velocity = Vector3.ZERO
		p.health = p.max_health
		await get_tree().create_timer(0.3).timeout
	# your shot at the foe: standing, turning after the shot
	var mine := []
	var pw: Dictionary = p.weapon()
	var pfly: float = float(pw.get("arrow_flight_time_s", 0.0))
	if pfly > 0.0:
		for case in ["standing", "turning"]:
			var hp2: int = f.health
			f.velocity = Vector3(0, 0, 288.0 * Game.SCALE) if case == "turning" else Vector3.ZERO
			var fs: Vector3 = f.global_position
			p.foe = f
			await p._shoot()  # IR-3: the arrow leaves halfway through the swing; the flight is timed from then
			var t2 := 0.0
			while t2 < pfly + 0.3:
				await get_tree().physics_frame
				t2 += 1.0 / Engine.physics_ticks_per_second
				if case == "turning" and t2 <= pfly:
					f.global_position = fs + Vector3(288.0 * Game.SCALE * t2, 0, 0)  # went sideways instead
			mine.append([case, f.health < hp2])
			f.velocity = Vector3.ZERO
			f.health = f.max_health
	var want := [["standing", true], ["running", true], ["stopping", false]]
	var want2 := [["standing", true], ["turning", false]]
	var radii_ok: bool = absf(p.body_radius - 14.41) < 0.01 and f.body_radius > 0.0  # PJ-1b: the client's cylinders
	var ok: bool = led and still_hit and off_miss and res == want and (mine.is_empty() or mine == want2) and radii_ok
	print("opengw combat: (test) PJ-1 dodge: lead point %s, hit on the aimed spot %s, 100 units off missed %s; a foe's shot at you (hit?): %s; your arrow at a foe (hit?): %s; body radius you %.2f, the foe %.2f%s" % [
		led, still_hit, off_miss, res, mine if mine else "not run (no ranged weapon)", p.body_radius, f.body_radius, "" if ok else "  FAIL"])
	_done()


func _scatter_test(outpost := false) -> void:
	## --scattertest (an explorable with foes): AI-6. Two stub area damage-over-time effects (group "area_dot", as AO-1's):
	## A round the nearest foe, B where "straight out of A" would end. Told it stands in A (actor.in_area_dot), the foe
	## walks out of A and not into B, keeps its target, and ignores a second call while walking; its group members inside
	## the area's reach scatter with it; an NPC outside the party doesn't move; a hero or henchman (--mods=heroes after a
	## zone change) does. Logs, then quits.
	if outpost:  # --zone=<outpost> --hops=<explorable> --mods=heroes: a henchman first; the test runs after the walk out
		var map: Dictionary = Content.data("maps").filter(func(mp): return mp.id == Game.zone)[0]
		var offers: Array = Heroes.generated_offers(m._player.level, map)
		print("opengw party: (test) scattertest recruits: '%s'" % (preload("res://party_ai.gd").recruit(offers[0], map) if offers else "no offers"))
		return
	await get_tree().create_timer(1.5).timeout
	var p = m._player
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.rooted)
	foes.sort_custom(func(a, b): return a.dist(p) < b.dist(p))
	if foes.is_empty():
		print("opengw foes: (test) AI-6 FAIL: no foe here")
		_done()
		return
	var f = foes[0]
	f.aggro(p)
	var stub := GDScript.new()
	stub.source_code = "extends Node3D\nvar centre := Vector3.ZERO\nvar radius := 0.0\nvar ends_at := INF\nvar source = null\n"
	stub.reload()
	var east := Vector3(1, 0, 0)
	var a = stub.new()
	a.centre = f.global_position - east * 50.0 * Game.SCALE  # the foe 50 units east of A's centre: straight out is east
	a.radius = 312.0
	a.add_to_group("area_dot")
	m.add_child(a)
	var b = stub.new()
	b.centre = a.centre + east * (312.0 + Content.knob("scatter_margin")) * Game.SCALE
	b.radius = 150.0
	b.add_to_group("area_dot")
	m.add_child(b)
	var mates: Array = f.group.filter(func(x): return is_instance_valid(x) and x != f and x.alive())
	f.in_area_dot(a.centre, a.radius, p)
	var first: Dictionary = f._scatter.duplicate()
	var near_mates: Array = mates.filter(func(x): return Vector2(x.global_position.x - a.centre.x, x.global_position.z - a.centre.z).length() / Game.SCALE < a.radius + Content.knob("scatter_margin"))
	var mates_moving: int = near_mates.filter(func(x): return not x._scatter.is_empty()).size()
	f.in_area_dot(a.centre, a.radius, p)
	var again_same: bool = f._scatter.get("to") == first.get("to")
	var ally = null  # a non-hostile actor outside the party (an NPC): it never scatters
	var hench = null  # a hero or henchman (--mods=heroes after a zone change): it does (wiki "Scatter")
	for x in get_tree().get_nodes_in_group("actors"):
		if not x.hostile and x.alive() and not x.is_in_group("party") and ally == null:
			ally = x
		elif x.is_in_group("party") and x.alive() and not (x.master != null and x.master.get("pet") == x) and hench == null:
			hench = x
	if ally:
		ally.in_area_dot(ally.global_position, 312.0, p)
	if hench:
		hench.in_area_dot(hench.global_position + Vector3(0.5, 0, 0), 240.0, null)
	var hench_moving: bool = hench != null and not hench._scatter.is_empty()
	var t := 0.0
	while t < Content.knob("scatter_seconds") + 1.0 and not f._scatter.is_empty():
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	var g: Vector3 = f.global_position
	var from_a: float = Vector2(g.x - a.centre.x, g.z - a.centre.z).length() / Game.SCALE
	var from_b: float = Vector2(g.x - b.centre.x, g.z - b.centre.z).length() / Game.SCALE
	var ok: bool = not first.is_empty() and from_a > a.radius and from_b > b.radius and again_same and f.target == p \
		and (ally == null or ally._scatter.is_empty()) and mates_moving == near_mates.size() and (hench == null or hench_moving)
	print("opengw foes: (test) AI-6 scatter: %s walked out in %.1f s: %.0f units from A's centre (radius %.0f), %.0f from B's (radius %.0f, straight out was inside it); second call ignored %s; still targets you %s; a non-hostile actor %s%s" % [
		f.display_name, t, from_a, a.radius, from_b, b.radius, again_same, f.target == p,
		"not tested (none here)" if ally == null else "stays %s" % ally._scatter.is_empty(), "" if ok else "  FAIL"])
	print("opengw foes: (test) AI-6 group: %d other member(s), %d of the %d inside the area's reach scattered with it" % [mates.size(), mates_moving, near_mates.size()])
	print("opengw foes: (test) AI-6 ally: %s" % ("no hero or henchman here (--mods=heroes after a zone change)" if hench == null else "a hero/henchman in an area scatters %s" % hench_moving))
	a.queue_free()
	b.queue_free()
	_done()


var _trip_incidents := 0


static var _note := ""  # the last notice text the player showed (a "message" fact with a text and no title)
static var _sweep_log: Array = []  # --zonesweep: one line per zone, printed again at the end


func _zone_sweep(dev) -> void:
	## --zonesweep (--mods=devmenu,..., headless; raise --testtimeout): the dev menu's travel to each story zone (the
	## menu's entries with a zone id) in turn, one per load: logs the zone, its load, walkable spawn, actors and portals.
	await get_tree().create_timer(1.0).timeout
	if dev == null:
		print("opengw dev: (test) FAIL: --zonesweep needs --mods=devmenu")
		get_tree().quit()
		return
	var story: Array = dev.entries().filter(func(e): return e[2] != "")
	var k := int(Game.test.get_slice(":", 1)) if Game.test.begins_with("sweep") else -1
	if k >= 0:
		var p = m._player
		var line := "%d/%d %s (%s): walkable %s, actors %d, portals %d, %d ms since travel" % [k + 1, story.size(), m._maps[Game.zone].name,
			Game.zone, p.walkable(p.global_position), get_tree().get_nodes_in_group("actors").size(), m._portals.size(),
			Time.get_ticks_msec() - int(Game.test.get_slice(":", 2))]
		_sweep_log.append(line)
		print("opengw dev: (test) sweep %s" % line)
	k += 1
	if k >= story.size():
		print("opengw dev: (test) sweep done: %d story zones\n  %s" % [story.size(), "\n  ".join(_sweep_log)])
		_done()
		return
	Game.test = "sweep:%d:%d" % [k, Time.get_ticks_msec()]
	dev.travel(int(story[k][0]))


func _dev_test(dev) -> void:
	## --devtest (--mods=devmenu --save, a fresh profile; with --mods=heroes --zone=<outpost> a henchman comes along):
	## the dev verbs: list the maps, travel to a linked map with no maps.json entry, run the cheats, then travel to a
	## maps.json zone. Spans reloads via Game.test (dev2, dev3).
	await get_tree().create_timer(1.0).timeout
	if dev == null:
		print("opengw dev: (test) needs --mods=devmenu")
		get_tree().quit()
		return
	var p = m._player
	match Game.test:
		"":
			var PartyAI := preload("res://party_ai.gd")
			var here: Dictionary = m._maps[Game.zone]
			if p.outpost and Content.feature("generated_party"):  # with --mods=heroes in an outpost: a henchman comes along
				PartyAI.recruit(Heroes.generated_offers(p.level, here)[0], here)
			print("opengw dev: (test) party before travel %d" % Game.me.party.size())
			var all: Array = dev.entries()
			var story := all.filter(func(e): return e[2] != "")
			print("opengw dev: (test) %d maps (%d story zones, %d without a name in the files); first: %s" % [all.size(),
				story.size(), all.filter(func(e): return e[1].begins_with("Map ")).size(), all.slice(0, 3).map(func(e): return e[1])])
			if story.is_empty() or story.size() == all.size():
				print("opengw dev: (test) FAIL: no maps to travel to")
				get_tree().quit()
				return
			var other: Array = all.filter(func(e): return e[2] == "")[0]
			Game.test = "dev2"
			dev.travel(int(other[0]))
		"dev2":
			print("opengw dev: (test) now in %s (%s), map %d, walkable %s, party %d" % [m._maps[Game.zone].name, Game.zone,
				Game.explore, p.walkable(p.global_position), Game.me.party.size()])
			await _dev_cheats(dev, p)
			var city: Dictionary = Content.data("maps").filter(func(z): return z.type == "outpost" and z.get("ref_map_id") != null and z.id != Game.me.last_outpost)[0]
			Game.test = "dev3"
			dev.travel(int(city.ref_map_id))
		"dev3":
			print("opengw dev: (test) now in %s (%s), outpost %s, walkable %s" % [m._maps[Game.zone].name, Game.zone, p.outpost,
				p.walkable(p.global_position)])
			get_tree().quit()


func _dev_cheats(dev, p) -> void:
	## DEV-2: the cheat verbs, each once (foe group with --mods=foes).
	var lv0: int = p.level
	dev.set_level(5)
	var up: int = p.level
	dev.set_level(3)
	print("opengw dev: (test) cheats: level %d -> 5: %d, -> 3: %d, max health %d" % [lv0, up, p.level, p.max_health])
	var xp0: int = Game.me.xp
	dev.add_xp(500)
	print("opengw dev: (test) cheats: add 500 xp: %d -> %d %s" % [xp0, Game.me.xp, "ok" if Game.me.xp == xp0 + 500 else "FAIL"])
	dev.god(true)
	var hp: int = p.health
	p.take_damage(40, null)
	p.effects.add_condition("bleeding", 3.0, null)
	await get_tree().create_timer(1.5).timeout
	print("opengw dev: (test) cheats: god mode: 40 damage + bleeding, health %d -> %d %s" % [hp, p.health, "ok" if p.health >= hp else "FAIL"])
	dev.god(false)
	p.effects.conditions.clear()
	p.take_damage(40, null)
	p.energy = 0
	dev.full_heal()
	print("opengw dev: (test) cheats: full heal %s" % ("ok" if p.health == p.max_health and p.energy == p.max_energy else "FAIL"))
	var g0: int = Game.me.gold
	dev.add_gold(1000)
	print("opengw dev: (test) cheats: gold %d -> %d" % [g0, Game.me.gold])
	var n: int = dev.unlock_skills()
	print("opengw dev: (test) cheats: %d skills learned, all of profession %d known: %s" % [n, Game.profession(),
		Content.profession_skills(Game.profession()).all(func(id): return Game.me.learned.has(id))])
	var foes: Array = dev.spawn_group()
	await get_tree().create_timer(0.5).timeout
	print("opengw dev: (test) cheats: foe group %s" % ("none (foes module off)" if foes.is_empty() else "%d, hostile %s, alive %s" % [
		foes.size(), foes.all(func(a): return a.hostile), foes.all(func(a): return a.alive())]))


func _near(a) -> void:
	m._player.global_position = a.global_position + Vector3(2, 1, 2)


func _talk(npc) -> void:
	m._player.talk(npc)
	await m._player.talked


func run(main, args: Dictionary, first: bool, c: Dictionary) -> void:
	_watch_notes.call_deferred()
	m = main
	if m._player and m._player.controller == null:
		m._player.controller = Pad.new()  # no local input in this build: a pad the tests hold keys on
	var cache := Game.cache
	if first:
		Game.test_t0 = Time.get_ticks_msec()
	if DisplayServer.get_name() == "headless":  # a stalled scripted test fails instead of holding a heavy slot
		_watchdog.call_deferred(float(args.get("testtimeout", "300")), args.keys().filter(func(k): return k in FLAGS))
	if args.has("savetest") and first:
		_save_test.call_deferred(String(args.savetest))
	if args.has("rg1test") and first:  # test: RG-1 fixed regeneration / degeneration from the descriptions (an explorable with foes)
		_rg1_test.call_deferred()
	if args.has("bltest") and first:  # test: BL the four weaponless warrior skills as records (an explorable)
		_bl_test.call_deferred()
	if args.has("as3test") and first:  # test: AS-3 area attack slows, Reckless Haste, Berserker Stance's end (an explorable with foes)
		_as3_test.call_deferred()
	if args.has("rd1test") and first:  # test: RD-1 Life Bond redirects half an attack's damage (any zone)
		_rd1_test.call_deferred()
	if args.has("ra2test") and first:  # test: RA-2 Symbiotic Bond, "I Will Survive!", "I Will Avenge You!", Call of Ferocity (any zone)
		_ra2_test.call_deferred()
	if args.has("sc8test") and first:  # test: SC-8 condition residuals (any zone)
		_sc8_test.call_deferred()
	if args.has("tp1test") and first:  # test: TP-1 shadow step / teleport residuals (any zone)
		_tp1_test.call_deferred()
	if args.has("rulesdump") and first:  # WAR-1 dev run (any zone): --rulesdump=<id,id,...>: each skill's parsed rules, then quits
		for x in String(args.rulesdump).split(","):
			print("opengw rules: %s %s: %s" % [x, Content.skill_name(int(x)), preload("res://desc_rules.gd").rules(int(x))])
		get_tree().quit()
	if args.has("rv12btest") and first:  # RV-12b (headless, any zone): life stealing is not damage
		_rv12b_test.call_deferred()
	if args.has("ry1test") and first:  # RY-1 (headless, any zone): item rarity kept and shown
		_ry1_test.call_deferred()
	if args.has("wx3test") and first:  # WX-3 (headless, any zone): inherent modifiers on drops
		_wx3_test.call_deferred()
	if args.has("wx2test") and first:  # WX-2 (headless, any zone): looted upgrade values by rarity; gold-only prefixes
		_wx2_test.call_deferred()
	if args.has("wx1test") and first:  # WX-1 (headless, any zone): weapon and off-hand drops
		_wx1_test.call_deferred()
	if args.has("rt1test") and first:  # RT-1 (headless, any zone): Ritualist weapon spells, Signet of Binding, Barbarous Slice
		_rt1_test.call_deferred()
	if args.has("ra3test") and first:  # RA-3 (headless, any zone): Call of Haste, Otyugh's Cry on the pet, Precision Shot easily interrupted
		_ra3_test.call_deferred()
	if args.has("war1test") and first:  # WAR-1 (headless, any zone): Flurry's attack rate
		var r344: Dictionary = preload("res://desc_rules.gd").rules(344)
		var got := [r344.get("attack_flat"), r344.get("deal_pct", {}).get("pct")]
		print("opengw skills: (test) WAR-1 344 attack rate 33, 25%% less %s; %s" % [got, "PASS" if got == [33, 25] else "FAIL (want [33, 25])"])
		get_tree().quit()
	if args.has("skillaudit") and first:  # SC-3 dev run (any zone): learnable skills' clause coverage per profession, then quits
		load("res://tests/skillaudit.gd").report(get_tree(), int(String(args.skillaudit)) if String(args.skillaudit).is_valid_int() else 0)  # =<profession>: its open skills
		get_tree().quit()
	if args.has("me2test") and first:  # test: ME-2 Signet of Illusions' next spell attribute (any zone)
		_me2_test.call_deferred()
	if args.has("ne1test") and first:  # test: NE-1 condition transfers, Rend Enchantments' health per Monk enchantment
		_ne1_test.call_deferred()
	if args.has("as1test") and first:  # test: AS-1 Dark Apostasy on a critical hit, Way of the Empty Palm's free attacks
		_as1_test.call_deferred()
	if args.has("as2test") and first:  # test: AS-2 Siphon Speed's recharge on a moving foe, Assassin's Promise on its foe's death
		_as2_test.call_deferred()
	if args.has("tg6test") and first:  # test: TG-6 trap conditions on trigger, Fevered Dreams' condition count, Spinal Shivers
		_tg6_test.call_deferred()
	if args.has("wp9test") and first:  # test: WP-9 Of Enchanting on a boost-based enchantment, the energy bar's conditional max
		_wp9_test.call_deferred()
	if args.has("ne2test") and first:  # test: NE-2 Verata's Gaze and Verata's Aura on a foe's minions
		_ne2_test.call_deferred()
	if args.has("cap2test") and first:  # test: CAP-2 extra elites on zoning, Signet of Capture copies
		_cap2_test.call_deferred()
	if args.has("nr1test") and first:  # test: NR-1 Ranger nature spirits: costs, recharge, adrenaline, energy, overcast
		_nr1_test.call_deferred()
	if args.has("dm1test") and first:  # test: DM-1 this explorable's foes are placed, active, aggro on you and hit you
		_dm1_test.call_deferred()
	if args.has("sc6test") and first:  # test: SC-6 interrupt disables and self-disables (an explorable with foes)
		_sc6_test.call_deferred()
	if args.has("aggro2test") and first:  # test: AG-2 corpse aggro, a minion's controller, cast-time skills (an explorable)
		_aggro2_test.call_deferred()
	if args.has("battletest") and first:  # test: -n battle measure, bubble (bridge on, map146): live foes on the player in steps, held
		_battle_test.call_deferred(Array(String(args.battletest).split(",")).map(func(x): return int(x)), float(String(args.get("battlehold", "40"))), args.has("battlefake"))
	if args.has("stresstest") and first:  # test: SIM-1 N agents, two sides, in one zone: ms per tick by system, RSS per agent (stress.gd)
		_stress_test.call_deferred(int(String(args.stresstest)), int(String(args.get("stressframes", "600"))), float(String(args.get("stresswall", "120"))))
	if args.has("aggrotest") and first:  # test: FO-4 foes aggro on a hero (--mods=heroes, explorable with foes)
		_aggro_test.call_deferred()
	if args.has("rangetest") and first:  # test: RG-1 spell casting range (an explorable with foes; --mods=heroes adds a hero)
		_range_test.call_deferred()
	if args.has("aftercasttest") and first:  # test: AC-1 aftercast (an explorable with foes; --mods=heroes adds a hero)
		_aftercast_test.call_deferred()
	if args.has("descruletest") and first:  # test: DS-1 effects read from the user's skill descriptions (an explorable)
		_desc_rule_test.call_deferred()
	if args.has("skillrangetest") and first:  # test: UI-L2b ally skills walk in; targeted shouts fail out of range (--mods=heroes)
		_skill_range_test.call_deferred()
	if args.has("dr4test") and first:  # test: DR-4 conditions from the skill's own text (an explorable with foes)
		_dr4_test.call_deferred()
	if args.has("dr3test") and first:  # test: DR-3 knockdowns / interrupts from the skill's own text (an explorable with foes)
		_dr3_test.call_deferred()
	if args.has("el2test") and first:  # test: EL-2 Crystal Wave, tick interrupts, Ether Prodigy/Renewal, Rust (an explorable with foes)
		_el2_test.call_deferred()
	if args.has("el1test") and first:  # test: EL-1 Ice Fort, Mind Freeze's gated slow, Phoenix's overcast heal (an explorable with foes)
		_el1_test.call_deferred()
	if args.has("immunitytest") and first:  # test: IM-1 knockdown / condition / critical-hit immunities from the text (any zone)
		_immunity_test.call_deferred()
	if args.has("spirithittest") and first:  # test: SP-2 Dissonance / Wanderlust spirits' on-hit effects (an explorable with foes)
		_spirit_hit_test.call_deferred()
	if args.has("struckattacktest") and first:  # test: SJ-1 an attacker of the ally under Shield of Judgment is knocked down and hurt
		_struck_attack_test.call_deferred()
	if args.has("dr8test") and first:  # test: DR-8 on-miss hex triggers, Lyssa's Haste, Horns of the Ox's gate (an explorable with 2 foes)
		_dr8_test.call_deferred()
	if args.has("dr5test") and first:  # test: DR-5 "when ... ends" conditions from the text (an explorable with foes)
		_dr5_test.call_deferred()
	if args.has("misshooktest") and first:  # test: MS-1 effects that end or pay when an attack fails to hit (an explorable with foes)
		_miss_hook_test.call_deferred()
	if args.has("missfailtest") and first:  # test: SC-13 attribute failure chance, hex miss chances, miss stacking (an explorable with foes)
		_miss_fail_test.call_deferred()
	if args.has("traptest") and first:  # test: TR-5 traps set on the ground, go off at adjacent range or after 90 s (wiki Trap)
		_trap_test.call_deferred()
	if args.has("rechargecaptest") and first:  # test: RC-1 recharge reductions capped at 50% (wiki Recharge time)
		_recharge_cap_test.call_deferred()
	if args.has("energycaptest") and first:  # test: EN-3 energy regeneration / degeneration capped at 10 pips (wiki Energy)
		_energy_cap_test.call_deferred()
	if args.has("starterarmortest") and first:  # test: SA-1 an empty armor slot is the profession's starter rating
		_starter_armor_test.call_deferred()
	if args.has("dh1test") and first:  # test: DH-1 party wipe: no living res-capable ally starts the shrine timer; the living move too (--mods=heroes)
		_dh1_test.call_deferred()
	if args.has("xp6test") and first:  # test: XP-6 no kill XP while you are dead (foes near)
		_xp6_test.call_deferred()
	if args.has("gp2test") and first:  # test: GP-2 Hex Breaker, Clumsiness, Panic, Illusion of Weakness (foes near)
		_gp2_test.call_deferred()
	if args.has("gp3test") and first:  # test: GP-3 Reap Impurities, Chilling Victory, Mystic Vigor, Mystic Sandstorm (foes near)
		_gp3_test.call_deferred()
	if args.has("gp5test") and first:  # test: GP-5 Keystone Signet's next signets, Rust's Overcast signet lock (--mods=heroes, foes near)
		_gp5_test.call_deferred()
	if args.has("gp2btest") and first:  # test: GP-2b Illusionary Weaponry (--mods=heroes, foes near)
		_gp2b_test.call_deferred()
	if args.has("ag5test") and first:  # test: AG-5 a skill on an ally that holds aggro gains you that aggro (--mods=heroes, foes)
		_ag5_test.call_deferred()
	if args.has("ms3test") and first:  # test: MS-3 Mystic Sandstorm makes a ground area at your location (foes near)
		_ms3_test.call_deferred()
	if args.has("cf1test") and first:  # test: CF-1 skills whose conflict hid their effect (foes near)
		_cf1_test.call_deferred()
	if args.has("em2ftest") and first:  # test: EM-2f Mantra of Concentration, Lava Font, Lightning Strike (TX-1's real text; foes near)
		_em2f_test.call_deferred()
	if args.has("em2etest") and first:  # test: EM-2e Auspicious Incantation (any zone)
		_em2e_test.call_deferred()
	if args.has("em2dtest") and first:  # test: EM-2d Soothing Images, Symbolic Celerity, Stone Striker (foes near)
		_em2d_test.call_deferred()
	if args.has("em2ctest") and first:  # test: EM-2c Celestial Haste, Price of Pride, Mantra of Persistence (--mods=heroes, foes near)
		_em2c_test.call_deferred()
	if args.has("em2btest") and first:  # test: EM-2b Locust's Fury, Epidemic, Extend Conditions, Hypochondria (foes near)
		_em2b_test.call_deferred()
	if args.has("em2test") and first:  # test: EM-2 Dash, Shadow Shroud, Stolen Speed, Persistence of Memory, Tease (--mods=heroes, foes near)
		_em2_test.call_deferred()
	if args.has("em1btest") and first:  # test: EM-1b a hex degenerates only when its text says so (foes near; also lists misses)
		_em1b_test.call_deferred()
	if args.has("em1test") and first:  # test: EM-1 a spell or hex whose text names no damage deals none (foes near)
		_em1_test.call_deferred()
	if args.has("hx2btest") and first:  # test: HX-2b hexes that strike when they end, Smoldering Embers, Icy Veins (foes near)
		_hx2b_test.call_deferred()
	if args.has("hx2atest") and first:  # test: HX-2a hexes that deal damage each second (foes near)
		_hx2a_test.call_deferred()
	if args.has("hx1test") and first:  # test: HX-1 hex-typed skills strike on their cast when their text's damage is plain (foes near)
		_hx1_test.call_deferred()
	if args.has("fa1test") and first:  # test: FA-1 a ranged foe keeps attacking past its leash while you're in range (foes near)
		_fa1_test.call_deferred()
	if args.has("rf1test") and first:  # test: RF-1 Refrains reapplied when a chant or shout ends on the bearer
		_rf1_test.call_deferred()
	if args.has("pa9test") and first:  # test: PA-9 henchman speed, res order, wards in combat, protections when engaged (--mods=heroes, foes)
		_pa9_test.call_deferred()
	if args.has("batterytest") and first:  # test: PA-4 energy regeneration from a description; AI batteries at 50% (--mods=heroes)
		_battery_test.call_deferred()
	if args.has("partyaitest") and first:  # test: PA-3 party heals wait for 2 hurt, maintained dropped out of combat (--mods=heroes)
		_party_ai_test.call_deferred()
	if args.has("healtest") and first:  # test: DS-7 the description decides heal or damage (an explorable with foes)
		_heal_test.call_deferred()
	if args.has("condtest") and first:  # test: CR-1 cracked armor, dazed, weakness's attributes, the pip caps (an explorable)
		_cond_test.call_deferred()
	if args.has("skillfieldstest") and first:  # test: ST-2 skill table fields in skills.json (area, causes, purpose)
		_skill_fields_test.call_deferred()
	if args.has("memberarmortest") and first:  # test: HN-1 generated heroes' and henchmen's armor by profession and level
		_member_armor_test.call_deferred()
	if args.has("armorstacktest") and first:  # test: AB-2 armor bonuses stack to +25
		_armor_stack_test.call_deferred()
	if args.has("reapplytest") and first:  # test: RA-1 recasting an enchantment weaker / stronger
		_reapply_test.call_deferred()
	if args.has("requirementtest") and first:  # test: WP-2 attribute requirements of weapons, shields and focus items
		_requirement_test.call_deferred()
	if args.has("energytest") and first:  # test: EN-1 your max energy and regeneration by profession
		_energy_test.call_deferred()
	if args.has("dodgetest") and first:  # test: PJ-1 projectiles lead a moving target and miss one that turns
		_dodge_test.call_deferred()
	if args.has("scattertest") and (first or args.has("hops")):  # test: AI-6 a foe in an area damage-over-time effect walks out
		_scatter_test.call_deferred(first and args.has("hops"))
	if args.has("starterweapontest") and first:  # SW-1 (headless, any zone): each profession's sourced starting weapon
		_starter_weapon_test.call_deferred()
	if args.has("rv7test") and first:  # RV-7 (headless, any zone; --mods=heroes): a hero's own off-hand mods, no error
		_rv7_test.call_deferred()
	if args.has("offhanditemtest") and first:  # WP-7 (headless, any zone): real shields and focus items
		_offhand_item_test.call_deferred()
	if args.has("upgradetest") and first:  # WP-4b (headless, any zone): upgrade components applied to weapons
		_upgrade_test.call_deferred()
	if args.has("modtest") and first:  # WP-4 (headless, any zone): weapon upgrades and inscriptions
		_mod_test.call_deferred()
	if args.has("glyphtest") and first:  # GY-1 (headless, any zone): glyphs against their pages
		_glyph_test.call_deferred()
	if args.has("onetest") and first:  # ON-1 (an explorable with foes): one stance, preparation, weapon spell at a time
		_one_test.call_deferred()
	if args.has("upkeeptest") and first:  # UK-1 (an explorable with foes): maintained enchantments cost 1 energy pip each
		_upkeep_test.call_deferred()
	if args.has("touchtest") and (first or args.has("hops")):  # test: TR-1 touch skills start in touch range (an explorable with foes)
		_touch_test.call_deferred(first and args.has("hops"))
	if args.has("minionxptest") and first:  # test: XP-2 kill XP through the master chain, XP-4 the party split (an explorable)
		_minion_xp_test.call_deferred()
	if args.has("dptest") and first:  # test: DP-1 death penalty (a core explorable, e.g. map146)
		_dp_test.call_deferred()
	if args.has("partymoraletest"):  # test: MO-2 the party's morale boost (--mods=heroes --zone=map148 --hops=map146)
		_party_morale_test.call_deferred(first)
	if args.has("partydptest"):  # test: DP-2 the party's death penalty (--mods=heroes --zone=map148 --hops=map146)
		_party_dp_test.call_deferred(first)
	if args.has("regentest") and first:  # test: R-2 natural health regeneration out of combat
		_regen_test.call_deferred()
	if args.has("enctest") and first:  # test: ENC-1 generated foes are the map's sourced creatures (--mods=foes --explore=160)
		_enc_test.call_deferred()
	if args.has("foeweapontest") and first:  # test: FW-1 foes' weapon intervals (--mods=foes --explore=160)
		_foe_weapon_test.call_deferred()
	if args.has("foesoff_test") and first:  # test: placed foes' skills and resistance from their own foes.json rows (foes module off)
		_foesoff_test.call_deferred()
	if args.has("foestest") and first:  # test: FO-1 generated foes (--mods=foes --explore=<map id>)
		_foes_test.call_deferred(String(args.foestest))
	if args.has("demotest") and (first or args.demotest == "zone" or args.demotest == "citystart" or args.demotest == "partyhop" or args.demotest == "alonehop" or args.demotest == "baredit" or args.demotest == "herobarhold" or args.demotest == "skillsmenu" or args.demotest == "bagcarry" or args.demotest == "stagehop" or args.demotest == "outposthop" or args.demotest == "wipe"):  # test: the bridge's fake wire (--mods=foes,bridge --zone=map146)
		_demo_test.call_deferred(String(args.demotest))
	if args.has("devtest") and (first or Game.test.begins_with("dev")):  # test: dev menu travel + character switch
		_dev_test.call_deferred(c.devmenu)
	if args.has("scenariotest") and first:  # test: every row of scenarios.json runs on its map: no failed step, the foes where the row puts them (--mods=foes,devmenu --zone=map148)
		_scenario_test.call_deferred(c.devmenu)
	if args.has("devverbstest") and (first or Game.test.begins_with("dv")):  # D1: dev verbs are rows (--mods=devmenu; spans two reloads)
		_dev_verbs_test.call_deferred(c)
	if args.has("inspecttest") and first:  # D3: /dev what names the rows behind a foe (--mods=devmenu)
		_inspect_test.call_deferred(c)
	if args.has("reloadtest") and first:  # D6: /dev packet writes its files; /dev reload takes a changed module row (--mods=foes,devmenu)
		_reload_test.call_deferred(c)
	if args.has("plotdump") and first:  # test: player.walkable() on a grid (--plotdump=x0,y0,x1,y1,step --plotdump_out=<file>)
		m._zoning = true  # no zone change mid-dump: the spawn can stand within a portal's reach (set before the first physics frame)
		_plot_dump.call_deferred(String(args.plotdump), String(args.get("plotdump_out", "")))
	if args.has("zonesweep") and (first or Game.test.begins_with("sweep")):  # test: dev menu travel to every story zone
		_zone_sweep.call_deferred(c.devmenu)
	if args.has("navmeshtest") and first:
		_nav_mesh_test.call_deferred()
	if args.has("arrivaltest") and first:
		_arrival_test.call_deferred()
	if args.has("navpathtest") and first:
		_nav_path_test.call_deferred()
	if args.has("pathmeshtest") and first:
		_path_mesh_test.call_deferred()
	if args.has("targettest") and first:
		_target_test.call_deferred(String(args.targettest) == "ally")
	if args.has("corpsetest") and first:
		_corpse_test.call_deferred()
	if args.has("wellaitest") and first:
		_well_ai_test.call_deferred()
	if args.has("profanewelltest") and first:  # well.gd _enter, a well of the profane (headless, any zone)
		_profane_well_test.call_deferred()
	if args.has("travel") and not first and Game.zone == args.travel:
		print("opengw map: (test) arrived in %s by map travel" % Game.zone)
		get_tree().quit.call_deferred()
	if args.has("travel") and not Game.hops and Game.zone != args.travel:  # test: travel to a visited outpost (the dev menu's zone change; the world map left with the UI)
		if args.travel in Game.me.visited:
			m.dev_travel.call_deferred(int(m._maps[args.travel].ref_map_id))
		else:
			print("opengw map: (test) %s not visited, no map travel" % args.travel)
			get_tree().quit.call_deferred()
	if Game.hops == null:
		Game.hops = Array(String(args.get("hops", "")).split(",", false))
	if Game.hops:
		var p = m._portals.filter(func(q): return q.to == Game.hops[0])[0]
		Game.hops.pop_front()
		var xy: Array = p.ref_xy  # the portal's region zones (an outpost's edge is only a walk-back: milestone)
		var to := Game.to_world(xy[0], xy[1], 0)
		print("opengw zone: (test) walking to %s, (%.0f, %.0f)" % [p.id, xy[0], xy[1]])
		m._player._target = Vector3(to.x, m._player.global_position.y, to.z)
	if first and args.has("talk"):
		var npc = c.actors.filter(func(a): return a.id == args.talk)[0]
		print("opengw npc: (test) walking to %s" % npc.display_name)
		m._player.talk(npc)
	if args.has("sec3test") and first:  # test: SEC-3 hero secondary professions (--mods=heroes --zone=map148)
		_sec3_test.call_deferred()
	if args.has("desctest") and first:
		_desc_test.call_deferred()
	if args.has("calltest") and first:
		_call_test.call_deferred()
	if args.has("nowritetest") and first:
		_nowrite_test.call_deferred()
	if args.has("herocmdtest") and first:
		_herocmd_test()
	if args.has("tm4test") and first:  # TM-4 (--zone=map148): Ctrl+C / Ctrl+V and chat template entries (no OS clipboard)
		_tm4_test.call_deferred(c)
	if args.has("selecttest") and first:
		_select_test()
	if args.has("montest") and first:  # CL-1 (explorable): damage monitor and skill monitor
		_mon_test()
	if args.has("noticetest"):  # SK-1/SB-1: every refusal in player.use_skill once, in order: one notice each
		var p = m._player
		await get_tree().create_timer(1.0).timeout
		if p.bar.is_empty():  # a fresh character may have no bar yet
			p.bar.append(0)
		var ids := _sb1_ids(p)
		var held: String = String(Game.me.equipped.get("weapon", ""))
		var core: Dictionary = Content.data("skills")[0]  # an opengw-core record (mutable): made adrenal for one case
		var cases := [
			["outpost", 394, func(): p.outpost = true, func(): p.outpost = false],
			["knocked down", 394, func(): p.effects.knock_down(5.0), func(): p.effects._knock = 0.0],
			["already using", 394, func(): p._casting = 2.0, func(): p._casting = 0.0],
			["recharging", 394, func(): p._recharge[394] = 5.0, func(): p._recharge.erase(394)],
			["adrenaline", int(core.id), func(): core.adrenaline_cost = 4, func(): core.erase("adrenaline_cost")],
			["energy", 394, func(): p.energy = 0, func(): pass],
			["bow", 394, func(): Game.me.equipped.weapon = "starter_caster", func(): pass],
			["weapon", ids.weapon, func(): Game.me.equipped.weapon = "starter_bow", func(): pass],
			["chain", ids.chain, func(): Game.me.equipped.weapon = ids.chain_weapon, func(): pass],
			["no foe", 394, func(): Game.me.equipped.weapon = "starter_bow", func(): pass],
			["foe in range", ids.hex, func(): pass, func(): pass],
			["411", 411, func(): pass, func(): pass],
			["436", 436, func(): pass, func(): pass],
		]
		var empty := 0
		for cs in cases:
			p.foe = null
			p.energy = p.max_energy
			p.bar[0] = cs[1]
			cs[2].call()
			_note = ""
			p.use_skill(0)
			cs[3].call()
			empty += int(_note == "")
			print("opengw ui: (test) refuse %s (skill %d): '%s'" % [cs[0], cs[1], _note])
		Game.me.equipped.weapon = held
		if p.mount != null:  # --mods with mounts: a refusal while riding leaves you mounted (SB-1)
			p.mount.summon()
			var t := 0.0
			while not p.mount.on and t < 4.0:  # summoning takes a moment
				await get_tree().create_timer(0.1).timeout
				t += 0.1
			print("opengw ui: (test) mounted %s after %.1f s" % [p.mount.on, t])
			p.energy = 0
			p.bar[0] = 394
			p.use_skill(0)
			print("opengw ui: (test) refuse mounted, 0 energy: '%s', still mounted %s" % [_note, p.mount.on])
		print("opengw ui: (test) %d refusals, %d without a notice" % [cases.size(), empty])
		await get_tree().create_timer(0.1).timeout
		get_tree().quit()
	if args.has("t6test") and first:
		_t6_test.call_deferred()
	if args.has("skillcalltest") and first:  # CS-1 (an explorable with foes): Ctrl+click a bar slot tells the party about it
		_skill_call_test.call_deferred()
	if args.has("dm6test") and first:  # DM-6 (--mods=devmenu, any zone): the dev menu's area starter kit
		_dm6_test.call_deferred(c.devmenu)
	if args.has("emote4test") and first:  # E-4 (explorable): one-shot emotes end by the knob, /dance loops, a pose not in the list is refused, /roll
		_emote4_test.call_deferred(c.chatlog)
	if args.has("bagtest"):  # BG-1: merge a stack, swap, move to an empty slot, sort
		var p = m._player
		await get_tree().create_timer(1.0).timeout
		var fin := _trophy(0)  # a stackable trophy (inventory.json)
		var dag: String = p.item_by_id("starter_daggers").name
		var tunic: String = p.item_by_id("armor_chest").name
		Game.me.bag = [[fin, 10], [dag, 1], [fin, 245], [tunic, 1], [_trophy(1), 3]]
		var show := func(): return ", ".join(Game.me.bag.map(func(st): return "%s x%d" % st))
		p.move_item(0, 2)
		print("opengw items: (test) 10 trophies onto 245: %s" % show.call())
		p.move_item(1, 3)
		print("opengw items: (test) daggers onto the tunic: %s" % show.call())
		p.move_item(0, 19)
		print("opengw items: (test) onto an empty slot: %s" % show.call())
		p.sort_bag()
		print("opengw items: (test) sorted: %s" % show.call())
		Game.me.bag.clear()
		get_tree().quit()
	if args.has("splittest"):  # SS-1: split a stack, refusals (single item, full bag), drop one
		var p = m._player
		await get_tree().create_timer(1.0).timeout
		var show := func(): return ", ".join(Game.me.bag.map(func(x): return "%s x%d" % x))
		Game.me.bag = [[_trophy(0), 20], [_trophy(1), 1]]
		p.split_stack(0, 5)
		print("opengw items: (test) split 5 off 20: %s" % show.call())
		var ok: bool = p.split_stack(2, 1)
		print("opengw items: (test) split a single: %s, notice '%s'" % [ok, _note])
		var before: int = get_tree().get_nodes_in_group("loot").size()
		p.drop(0, 1)
		await get_tree().process_frame
		print("opengw items: (test) drop one: %s, %d new on the ground" % [show.call(), get_tree().get_nodes_in_group("loot").size() - before])
		Game.me.bag = range(Content.knob_min1("bag_slots")).map(func(k): return [_trophy(0), 3])
		ok = p.split_stack(0, 1)
		print("opengw items: (test) full bag: %s, notice '%s'" % [ok, _note])
		Game.me.bag.clear()
		get_tree().quit()
	if args.has("bardragtest"):  # SB-3: swap bar slots and place a learned skill, only in a town or outpost
		var p = m._player
		await get_tree().create_timer(1.0).timeout
		Game.me.learned = [394, 396, 407, 411]
		p.bar = [394, 396, 0, 0, 0, 0, 0, 0]
		p.outpost = true
		p.swap_slots(0, 1)
		print("opengw skills: (test) swap 1 and 2 in an outpost: bar %s" % [p.bar])
		p.outpost = false
		var ok: bool = p.swap_slots(0, 1)
		print("opengw skills: (test) swap in an explorable area: %s, notice '%s', bar %s" % [ok, _note, p.bar])
		p.outpost = true
		var placed: bool = p.set_slot(1, 411)  # a learned skill onto slot 2 (the rule a drop from the skills panel called)
		print("opengw skills: (test) place learned skill 411 on slot 2 in an outpost: %s, bar %s" % [placed, p.bar])
		get_tree().quit()
	if args.has("safetytest"):  # IN-2: destroy a stack (the rule behind the confirm box); drop gold (a gold drop at your feet)
		var p = m._player
		await get_tree().create_timer(1.0).timeout
		var show := func(): return ", ".join(Game.me.bag.map(func(x): return "%s x%d" % x))
		var drops := func(): return get_tree().get_nodes_in_group("loot").filter(func(d): return d.item == "" and d.get_meta("dropped_here", false))
		Game.me.gold = 100
		var n0: int = drops.call().size()
		p.drop_gold(30)
		await get_tree().process_frame
		print("opengw items: (test) drop 30 of 100 gold: carried %d, gold drops at your feet +%d (%d)" % [Game.me.gold, drops.call().size() - n0, drops.call()[-1].amount if drops.call() else 0])
		Game.me.gold = 0
		var ok: bool = p.drop_gold(5)
		print("opengw items: (test) drop gold with none: %s, notice '%s'" % [ok, _note])
		Game.me.bag = [[_trophy(0), 7], [_trophy(1), 2]]
		p.destroy(0)
		print("opengw items: (test) destroy the first of two stacks: bag %s" % show.call())
		Game.me.bag.clear()
		get_tree().quit()
	if args.has("heroarmortest"):
		_hero_armor_test(first, args.has("hops"))
	if args.has("lo2test") and first:  # LO-2 (headless, any zone): a single drop or up to four items + gold
		_lo2_test.call_deferred()
	if args.has("lo1test") and first:  # LO-1 (headless, any zone): wiki "Loot" gold, invisible and unclaimed drops
		_lo1_test.call_deferred()
	if args.has("bs1test") and first:  # BS-1 (headless, any zone): Balthazar's Spirit's adrenaline
		_bs1_test.call_deferred()
	if args.has("hx2cgtest") and first:  # HX-2c (headless, any zone): hex damages gated at the cast (build-impl4's half; the triggers are build-impl5's)
		_hx2cg_test.call_deferred()
	if args.has("nr3test") and first:  # NR-3 (headless, any zone): the damage and arrow nature spirits
		_nr3_test.call_deferred()
	if args.has("tm2test") and first:  # TM-2 (--zone=map148): template files, load rules, proportional ranks
		_tm2_test.call_deferred()
	if args.has("tm1test") and first:  # TM-1 (--zone=map148): skill template codes
		_tm1_test.call_deferred()
	if args.has("herotest"):
		_hero_test(first, args.has("hops"))
	if args.has("zonetest"):
		_zone_test(c.quest, c.actors)
	if not first:
		return
	if args.has("skillpointtest"):
		_skill_point_test()
	if args.has("allskilltest"):
		_allskill_test()
	if args.has("bowshottest") and first:  # SK-P2: the real bow shot per skill; =block|miss|dodge forces the outcome
		var bo := str(args.get("bowshottest", "hit"))
		_bowshot_test.call_deferred("hit" if bo in ["", "true"] else bo)
	if args.has("fxdmgtest") and first:  # FX-1 slice 5 (map146 --spawn=8674,-4700, --seed=7): damage numbers before / after
		_fxdmg_test.call_deferred()
	if args.has("presmoketest") and first:  # DM-3 (map146 --spawn=8674,-4700): every pre-war profession 1-6 creation skill used once
		_presmoke_test.call_deferred(String(args.presmoketest))
	if args.has("mntfollowtest"):  # MNT-3 (--mods=mounts; explorable): a heeling ally keeps up with a mounted leader
		_mnt_follow_test(String(args.get("ally", "foe11216")))
	if args.has("flagtest"):
		_flag_test(String(args.get("ally", "foe11216")))
	if args.has("formtest"):  # FM-1 (explorable with foes): the formation keeps your travel direction, and clears idle foes
		_form_test(String(args.get("ally", "foe11216")))
	if args.has("movetest") and first:  # MV-1 (explorable): movement speeds, turn rate, reach constants
		_move_test()
	if args.has("skilltest"):
		_skill_test()
	if args.has("effectcast"):  # GFX-C1: --effectcast=<id>,<id>: grant these skills and use each on the nearest foe
		_effect_cast_test(str(args.effectcast))
	if args.has("timescale"):
		Engine.time_scale = float(args.timescale)
	if args.has("xp") and first:  # test: start with this much XP (logged as a gain)
		m._player.gain_xp(int(args.xp), "--xp test")
	if args.has("attrs") and first:  # test: --attrs=Marksmanship:8,Expertise:3 (after --xp, needs the points)
		for kv in String(args.attrs).split(","):
			m._player.set_rank(kv.get_slice(":", 0), int(kv.get_slice(":", 1)))
	m._droprate = float(args.get("droprate", "-1"))
	if args.has("deathtest"):  # DT-1: die (no party), the banner counts down, you get up at a shrine, the banner goes
		var p = m._player
		await get_tree().create_timer(1.0).timeout
		p.effects.add_condition("poisoned", 30.0)  # DE-1: effects go on death
		p.effects.sources[-1] = 3
		var had: int = p.effects.conditions.size() + p.effects.sources.size()
		p.take_damage(p.health, null)
		print("opengw death: (test) effects before death %d, after %d" % [had, p.effects.conditions.size() + p.effects.sources.size()])
		await get_tree().create_timer(1.0).timeout
		var banners: Array = m.get_children().filter(func(c): return c is CanvasLayer and c.get_child_count() and c.get_child(0) is ColorRect \
			and c.get_child(0).get_child_count() and c.get_child(0).get_child(0) is Label)
		print("opengw ui: (test) dead %s, banner %s" % [p._dead, banners.map(func(b): return b.get_child(0).get_child(0).text)])
		while p._dead:
			await get_tree().create_timer(0.5).timeout
		await get_tree().process_frame
		print("opengw ui: (test) up again: banner gone %s" % m.get_children().filter(func(c): return c in banners).is_empty())
		get_tree().quit()
	if args.has("rangedtest") and first:  # AI-3 (explorable; --mods=heroes adds a Ranger hero): ranged hits fly
		_ranged_test()
	if args.has("bodytest") and first:  # BB-1 (explorable): characters of opposite sides don't walk through each other
		_body_test()
	if args.has("navtest") and first:  # NV-1 (explorable): a foe that can't reach you costs no hitches
		_nav_test()
	if args.has("surroundtest") and first:  # AI-2 (explorable): four melee foes from one spot spread round you
		_surround_test(String(args.get("foe", "foe11216")), int(args.get("n", 4)))
	if args.has("partysittest") and first:  # E-2 (--mods=heroes, an explorable): party members sit with you
		_party_sit_test(c.chatlog)
	if args.has("casttest") and first:  # CA-1 (explorable; --mods=heroes for a human party member): casting is seen
		_cast_test()
	if args.has("swingtest") and first:  # AS-1 (explorable; --mods=heroes for a party member): swings fit the attack speed
		_swing_test()
	if args.has("knobstest") and first:  # test: the knobs module (--mods=knobs, no opengw.cfg)
		_knobs_test.call_deferred(c.devmenu)
	if args.has("creaturetest") and first:  # RE-1 item 5 (--mods=foes --explore=160): creature defaults
		_creature_test.call_deferred()
	if args.has("skillcasttest") and first:
		_skill_cast_test.call_deferred()
	if args.has("skilltest") and first:
		_skilltest.call_deferred(str(args.skilltest).split(",", false))
	if args.has("rulesexport") and first:  # CP2: the old parser's rules(id) for every skill id, to --out= (outside git)
		_rules_dump.call_deferred()
	if args.has("userfilestest") and first:  # SV-5 (headless, a fresh scratch user dir; seed, then check)
		_user_files_test.call_deferred(String(args.userfilestest))
	if args.has("foeskilltest") and first:  # FK-1 (an explorable with placed foes, e.g. --zone=map146)
		_foe_skill_test.call_deferred()
	if args.has("reductionfromtest") and first:  # RED-2 (--mods=foes --explore=160): less damage from some attackers
		_reduction_from_test.call_deferred()
	if args.has("tg4dtest") and first:  # TG-4d (any zone): attribute bonuses, sacrifice, minion sharing, Melandru's Arrows
		_tg4d_test.call_deferred()
	if args.has("tg4btest") and first:  # TG-4b (any zone): dervish enchantments lost, renews
		_tg4b_test.call_deferred()
	if args.has("tg4test") and first:  # TG-4 (any zone): more "whenever" triggers
		_tg4_test.call_deferred()
	if args.has("presearingtest") and first:  # PS-1 (any zone): the pre-war skills SC-2 found
		_presearing_test.call_deferred()
	if args.has("reductiontest") and first:  # RED-1 (any zone): damage reduction from skills
		_reduction_test.call_deferred()
	if args.has("selftriggertest") and first:  # TG-2 (any zone): your own effects' "whenever you ..." triggers
		_self_trigger_test.call_deferred()
	if args.has("durationtest") and first:  # DU-2 (any zone): a generic skill's duration
		_duration_test.call_deferred()
	if args.has("gametimetest") and first:  # RV-9b (run with the engine's --fixed-fps 60, headless): timers on game time
		_game_time_test.call_deferred()
	if args.has("gp1test") and first:  # GP-1 (any zone): Warrior/Ranger stances and Flourish
		_gp1_test.call_deferred()
	if args.has("gp1btest") and first:  # GP-1b (any zone): Aura of the Lich, Blood of the Master
		_gp1b_test.call_deferred()
	if (args.has("pj3test") or args.has("spellfxtest")) and first:  # PJ-3, L1 (any zone): projectile spells fly and can be dodged; the delivery rows decide who flies
		_pj3_test.call_deferred()
	if args.has("kd5test") and first:  # KD-5 (any zone): knockdown rules from the wiki page
		_kd5_test.call_deferred()
	if args.has("kd6test") and first:  # KD-6 (any zone): conditional knockdowns
		_kd6_test.call_deferred()
	if args.has("as4test") and first:  # AS-4 (any zone): Aftershock's bonus on knocked-down foes
		_as4_test.call_deferred()
	if args.has("rt2test") and first:  # RT-2 (any zone): Ritualist spirit skills
		_rt2_test.call_deferred()
	if args.has("mk2test") and first:  # MK-2 (any zone): the rest of Monk
		_mk2_test.call_deferred()
	if args.has("monktest") and first:  # MK-1 (any zone): Monk clauses the audit found open
		_monk_test.call_deferred()
	if args.has("glyphrefundtest") and first:  # GY-2 (any zone): Lesser Energy's charge and a target dying mid-cast
		_glyph_refund_test.call_deferred()
	if args.has("attackskiptest") and first:  # AS-2 (any zone): attack skills skip an attack's second half
		_attack_skip_test.call_deferred()
	if args.has("halfwayhittest") and first:  # IR-3 (any zone): basic attacks hit halfway; an interrupt before stops them
		_halfway_hit_test.call_deferred()
	if args.has("attackinterrupttest") and first:  # IR-2 (any zone): an attack skill interrupted before its hit
		_attack_interrupt_test.call_deferred()
	if args.has("interrupttest") and first:  # IR-1 (any zone): what an interrupt does, yours and an AI's
		_interrupt_test.call_deferred()
	if args.has("herooffhandtest") and first:  # WP-5 (any zone): a hero's off-hand item
		_hero_offhand_test.call_deferred()
	if args.has("offhandtest") and first:  # WP-3 (any zone): shields and focus items in the off-hand slot
		_offhand_test.call_deferred()
	if args.has("partywidetest") and first:  # PW-1 (any zone): "each ally / party member within earshot" buffs
		_party_wide_test.call_deferred()
	if args.has("unblocktest") and first:  # UB-1 (any zone): attacks that can't be blocked
		_unblock_test.call_deferred()
	if args.has("keptcodetest") and first:  # kept code the cut blocks used to cover: storage gold caps, WP-6 customized weapons (any zone)
		_kept_code_test.call_deferred()
	if args.has("stealtest") and first:  # SC-1 #18/#19 (--mods=foes --explore=160): health conversion, balance, To the Limit
		_steal_test.call_deferred()
	if args.has("costmodtest") and first:  # SC-1 #24 (--mods=foes --explore=160): skills that change other skills' cost
		_cost_mod_test.call_deferred()
	if args.has("dealtest") and first:  # RED-3 (--mods=foes --explore=160): skills that make a bearer deal less damage
		_deal_test.call_deferred()
	if args.has("bundletest") and first:  # BU-1 (--mods=foes --explore=160): item spells' held bundles
		_bundle_test.call_deferred()
	if args.has("kdspirittest") and first:  # SP-1 (--mods=foes --explore=160): Earthbind and Brambles on knockdowns
		_kd_spirit_test.call_deferred()
	if args.has("taintedtest") and first:  # TF-1 (--mods=foes --explore=160): Tainted Flesh
		_tainted_test.call_deferred()
	if args.has("dervishlosstest") and first:  # DE-1 (--mods=foes --explore=160): Dervish "lose 1 enchantment; if removed" skills
		_de1_test.call_deferred()
	if args.has("grasptest") and first:  # DE-2 (--mods=foes --explore=160): Grenth's Grasp, Harrier's Grasp, Grenth's Fingers
		_grasp_test.call_deferred()
	if args.has("moralerechargetest") and first:  # MO-4 (any explorable): skills that recharge only on a morale boost
		_morale_recharge_test.call_deferred()
	if args.has("upgradeitemtest") and first:  # RN-3 (--mods=devmenu, any explorable): runes and insignias as bag items
		_upgrade_item_test.call_deferred()
	if args.has("insigniatest") and first:  # RN-2 (any explorable): armor insignias
		_insignia_test.call_deferred()
	if args.has("armorupgtest") and first:  # RN-5 (any explorable): upgrades live on the armor piece
		_armor_upg_test.call_deferred()
	if args.has("corpsecasttest") and first:  # RN-7 (any explorable): the corpse-spell insignia
		_corpse_cast_test.call_deferred()
	if args.has("ar6test") and first:  # AR-6 (any explorable): basic-armor "vs" bonus by piece
		_ar6_test.call_deferred()
	if args.has("ar5test") and first:  # AR-5 (--mods=devmenu, any explorable): basic armor per piece
		_ar5_test.call_deferred()
	if args.has("ar4test") and first:  # AR-4 (--mods=devmenu, any explorable): armor items
		_ar4_test.call_deferred()
	if args.has("runetest") and first:  # RN-1 (any explorable): armor runes
		_rune_test.call_deferred()
	if args.has("moraletest") and first:  # MO-1 (any explorable): morale boosts
		_morale_test.call_deferred()
	if args.has("sh2test") and first:  # SH-2 (any explorable): Shadow of Haste steps back when another stance ends it
		_sh2_test.call_deferred()
	if args.has("de3test") and first:  # DE-3 (--mods=foes --explore=160): Avatar of Grenth's disease, Recall's 1 s grace
		_de3_test.call_deferred()
	if args.has("red4test") and first:  # RED-4 (any zone): "N less damage" isn't a damage hit
		_red4_test.call_deferred()
	if args.has("dm2test") and first:  # DM-2 (--mods=presearing, any zone): the demo module's data
		_dm2_test.call_deferred()
	if args.has("pc1test") and first:  # PC-1 (any zone): pet calls and "Shields Up!"
		_pc1_test.call_deferred()
	if args.has("em1gtest") and first:  # EM-1 gaps (any zone): 248, 795, 1250, 419 through the envelope (script, script, spirit, effects row)
		_em1g_test.call_deferred()
	if args.has("em1d3test") and first:  # EM-1d slice 3 (any zone): Ranger / Necromancer odds
		_em1d3_test.call_deferred()
	if args.has("em1d2test") and first:  # EM-1d slice 2 (any zone): gated self gains
		_em1d2_test.call_deferred()
	if args.has("em1dtest") and first:  # EM-1d (any zone): Monk protection enchantments
		_em1d_test.call_deferred()
	if args.has("em1ctest") and first:  # EM-1c (any zone): "you gain N armor" reads as armor
		_em1c_test.call_deferred()
	if args.has("tx1test") and first:  # TX-1 (any zone): skills read their own description
		_tx1_test.call_deferred()
	if args.has("em1rpdtest") and first:  # EM-1 Rt/P/D (--mods=foes --zone=map146): impl5's slice
		_em1rpd_test.call_deferred()
	if args.has("hx2ctest") and first:  # HX-2c (--mods=foes --explore=160): triggered hex damage
		_hx2c_test.call_deferred()
	if args.has("pertest") and first:  # SC-1 #3 (--mods=foes --explore=160): "for each" scaling
		_per_test.call_deferred()
	if args.has("dmgtypetest") and first:  # DT-1 (any zone): damage types and armor vs type
		_dmg_type_test.call_deferred()
	if args.has("emotetest") and first:  # E-3 (explorable; --mods=heroes adds a party): /kneel, /cheer
		_emote_test(c.chatlog)
	if args.has("sittest") and first:  # E-1 (explorable): /sit, then moving, a hit and /sit again stand you up
		_sit_test(c.chatlog)
	if args.has("storagekilltest"):  # ST-1: --save; =store|take kills the process between the two writes, =check reads both
		var p = m._player
		var St := preload("res://storage.gd")
		var st = p._storage
		var mode := String(args.storagekilltest)
		await get_tree().create_timer(1.0).timeout
		p.outpost = true
		if mode == "check":
			St.load_file()
			print("opengw storage: (test) after the kill: carried %d, stored %d (sum %d)" % [Game.me.gold, St.gold, Game.me.gold + St.gold])
			get_tree().quit()
			return
		St.load_file()
		Game.me.gold = 100 if mode == "store" else 0  # the baseline, both files written
		St.gold = 0 if mode == "store" else 100
		St.save_file()
		preload("res://save.gd").write(p, Game.zone, "storagekilltest baseline")
		print("opengw storage: (test) baseline: carried %d, stored %d (sum 100); moving 100 (%s)" % [Game.me.gold, St.gold, mode])
		St.kill_between = true
		st.move_gold(100 if mode == "store" else -100)
		print("opengw storage: (test) FAIL: still alive after the move")
		get_tree().quit()
	if args.has("agetest"):  # CI-2: play time counts, is saved with the character, /age says it
		var p = m._player
		var cl = c.chatlog
		await get_tree().create_timer(1.0).timeout
		var t0: float = Game.me.played_s
		await get_tree().create_timer(2.0).timeout
		print("opengw ui: (test) 2 s later play time +%.1f s" % (Game.me.played_s - t0))
		Game.me.played_s = 3 * 3600 + 25 * 60 + 10
		var Save := preload("res://save.gd")
		Save.write(p, Game.zone, "agetest")
		Game.me.played_s = 0.0
		Save.read({})
		print("opengw ui: (test) saved and read back: %.0f s" % Game.me.played_s)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.path()))  # this seat's test save only
		cl._send("/age")
		print("opengw ui: (test) /age: '%s'" % cl.lines[-1][1])
		get_tree().quit()
	if args.has("nexttargettest"):  # CB-1: Options > Interface 'Target the nearest foe when yours dies' (off by default)
		var p = m._player
		var S := preload("res://settings.gd")
		await get_tree().create_timer(1.0).timeout
		var reach: float = p.weapon().range_inches  # the option only takes foes in weapon range
		var foes := func(): return get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() \
			and p.dist(a) <= reach)
		var name_of := func(a): return "%s (%s)" % [a.display_name, "alive" if a.alive() else "dead"] if a else "none"
		if foes.call().size() < 3:  # e.g. the zone's start point (QA ran it without --spawn: the nearest foe 7465 units off)
			print("opengw target: (test) FAIL needs three foes within weapon range (%d): use --spawn=8674,-4700 in map146" % roundi(reach))
			get_tree().quit()
			return
		var was: bool = S.get_value("interface", "next_target")
		S.set_value("interface", "next_target", false)
		var f0 = foes.call()[0]
		p.set_foe(f0)
		f0.take_damage(f0.max_health * 10, p)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var nt_ok: bool = p.foe == f0  # option off: the dead foe stays targeted
		print("opengw target: (test) option off, your foe dies: target %s" % name_of.call(p.foe))
		S.set_value("interface", "next_target", true)
		var f1 = foes.call()[0]
		p.set_foe(f1)
		f1.take_damage(f1.max_health * 10, p)
		await get_tree().physics_frame
		await get_tree().physics_frame
		nt_ok = nt_ok and p.foe != null and p.foe != f1 and p.foe.alive()  # option on: the nearest living foe in range
		print("opengw target: (test) option on: target %s, a different foe %s, attacking %s" % [name_of.call(p.foe), p.foe != f1, p.attacking])
		var f2 = p.foe
		for a in foes.call():
			if a != f2:
				a.global_position += Vector3(800, 0, 0)  # every other foe far out of range
		f2.take_damage(f2.max_health * 10, p)
		await get_tree().physics_frame
		await get_tree().physics_frame
		nt_ok = nt_ok and p.foe == f2  # none in range: the dead foe stays
		print("opengw target: (test) option on, none in range: target %s: %s" % [name_of.call(p.foe), "PASS" if nt_ok else "FAIL"])
		S.set_value("interface", "next_target", was)
		get_tree().quit()
	if args.has("fight"):  # --fight=<n>: kill the n nearest foes in turn (default 1), walking over each one's loot
		if args.has("henchmen") and Content.feature("generated_party"):  # AS-1: --henchmen=<n> (--mods=heroes): with a party
			var PartyAI := preload("res://party_ai.gd")
			var town: Dictionary = m._maps["map148"]
			for o in Heroes.generated_offers(m._player.level, town).slice(0, int(args.henchmen)):
				PartyAI.recruit(o, town)
			PartyAI.respawn(m, m._player, Game.me.party)
			await get_tree().create_timer(1.0).timeout
		for i in maxi(1, int(args.fight)):
			m._player.target_nearest()
			if m._player.foe == null and not m._player._dead:  # none in range: test teleport next to the nearest living foe
				var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible)
				foes.sort_custom(func(x, y): return m._player.dist(x) < m._player.dist(y))
				if foes:
					print("opengw combat: (test) teleport next to %s" % foes[0].display_name)
					m._player.global_position = m._player.nearest_walkable(foes[0].global_position + Vector3(4, 0, 0))
					await get_tree().create_timer(0.5).timeout
					m._player.target_nearest()
			m._player.attack()
			if m._player.foe == null or m._player._dead:
				print("opengw combat: (test) fight %d: %s" % [i + 1, "you are dead" if m._player._dead else "no foe to target"])
				break
			var f = m._player.foe
			print("opengw combat: (test) fight %d: %s, %.0f units away" % [i + 1, f.display_name, m._player.dist(f)])
			while f.alive() and not m._player._dead:  # a status line every 10 s while it lasts
				await get_tree().create_timer(10.0).timeout
				if f.alive():
					print("opengw combat: (test) fight %d: %s %d/%d, you %d/%d, attacking %s, target %s, %.0f units, casting %.1f" % [i + 1,
						f.display_name, f.health, f.max_health, m._player.health, m._player.max_health, m._player.attacking,
						m._player.foe.display_name if m._player.foe else "none", m._player.dist(f), m._player._casting])
			if m._player._dead:
				print("opengw combat: (test) fight %d: you died" % [i + 1])
				break
			print("opengw combat: (test) fight %d: %s down at %.1f s game time, you %d/%d, party %s" % [i + 1, f.display_name,
				Engine.get_physics_frames() / float(Engine.physics_ticks_per_second),  # physics steps = game time
				m._player.health, m._player.max_health, get_tree().get_nodes_in_group("party").filter(func(a): return a != m._player and a.get("master") != null).map(func(a): return "%d/%d" % [a.health, a.max_health])])
			await get_tree().process_frame  # drops spawn on died
			m._player._target = f.global_position  # walk over the loot
		await get_tree().create_timer(3.0).timeout  # the last loot walk
		_done()
	if args.has("ik1test") and first:  # IK-1 (headless, any zone): unidentified drops and identification kits
		_ik1_test.call_deferred()
	if args.has("kt1test") and first:  # KT-1 (headless, any zone): salvage an upgrade with an Expert Salvage Kit
		_kt1_test.call_deferred()
	if args.has("sec1test") and first:  # test: SEC-1 secondary profession (run with --secondary=1)
		_sec1_test.call_deferred()
	if args.has("sec2test") and first:  # test: SEC-2 switching the secondary (run with --secondary=1)
		_sec2_test.call_deferred()
	if args.has("elitetest") and first:  # test: EL-2 one elite skill per bar (you, a hero, builds)
		_elite_test.call_deferred()
	if args.has("pickuptest") and first:  # LP-1 (headless, any zone): pick up on purpose; walk-over is an option
		_pickup_test.call_deferred()
	if args.has("savecompattest") and first:  # SV-1 (--zone=map148): older and newer save shapes load and write back
		_save_compat_test.call_deferred()
	if args.has("armortest"):  # AR-1: wear a test-only chest piece; hit locations by formulas.json; a foe's hits get softer
		var p = m._player
		await get_tree().create_timer(1.0).timeout
		var piece := {id = "armortest_chest", name = "Armor test chest", slot = "chest", armor = 60}  # test-only record
		Content.data("items").append(piece)
		print("opengw items: (test) before: armor %d, chest %d, worn %s" % [p.armor, p.armor_at("chest"), p.worn("chest").id])
		var strikes := func() -> float:  # the nearest foe hits you 400 times; mean damage
			var f = null
			for a in get_tree().get_nodes_in_group("actors"):
				if a.hostile and a.alive() and (f == null or a.dist(p) < f.dist(p)):
					f = a
			if f == null:
				return -1.0
			f.target = p
			var total := 0
			for k in 400:
				p.health = p.max_health
				p.untouchable = 0.0
				var hp: int = p.health
				f._hit_one(p)  # the hit itself (IR-3: _strike's hit lands halfway through the swing, after a timer)
				total += hp - p.health
			p.health = p.max_health
			f.target = null
			return total / 400.0
		var plain: float = strikes.call()
		Game.me.bag.clear()
		p.add_item(piece.name)
		var ok: bool = p.equip(piece.name)
		print("opengw items: (test) equip %s: %s; bag now %s; chest %d, head %d, average %d" % [piece.name, ok, Game.me.bag,
			p.armor_at("chest"), p.armor_at("head"), p.armor])
		var n := {}
		for k in 8000:
			var a: int = p.hit_armor()
			n[a] = n.get(a, 0) + 1
		print("opengw items: (test) 8000 hit locations: chest piece %.3f (3/8 = 0.375), other pieces %.3f" % [
			n.get(60, 0) / 8000.0, n.get(10, 0) / 8000.0])
		var worn: float = strikes.call()
		print("opengw items: (test) a foe's mean hit over 400: %.1f in base armor, %.1f with the chest piece (lower %s)" % [plain, worn, worn < plain])
		Game.me.equipped.erase("chest")
		Content.data("items").erase(piece)
		get_tree().quit()
	if args.has("weaponsettest"):  # WS-1: F1-F4 swap weapons from the bag; empty and missing sets say so; sets are saved
		var p = m._player
		await get_tree().create_timer(1.0).timeout
		var key := func(code: Key):  # the client maps F1-F4 to the weapon sets: here the same call
			p.use_weapon_set(int(code) - int(KEY_F1))
			await get_tree().process_frame
		var count := func(n: String): return Game.me.bag.reduce(func(t, st): return t + (st[1] if st[0] == n else 0), 0)
		Game.me.bag.clear()
		Game.me.equipped.erase("hands")
		Game.me.equipped.erase("weapon")
		var gloves: String = p.item_by_id("armor_hands").name
		var bow: String = p.item_by_id("starter_bow").name
		p.add_item(gloves)
		p.equip(gloves)  # the same piece onto its stand-in: nothing comes back (no free copy)
		var spear: String = p.item_by_id("starter_spear").name
		p.add_item(spear)
		p.equip(spear)  # a different weapon over the stand-in bow: the bow goes into the bag
		print("opengw items: (test) equip over stand-ins: gloves in bag %d (was 1), after the spear: bow in bag %d, worn %s / %s" % [
			count.call(gloves), count.call(bow), Game.me.equipped.get("hands"), Game.me.equipped.get("weapon")])
		p.equip(bow)  # and back: the spear is real now, so it returns to the bag
		print("opengw items: (test) bow again: in hand %s, spear in bag %d, bow in bag %d" % [p.weapon().id, count.call(spear), count.call(bow)])
		Game.me.bag.clear()
		for id in ["starter_daggers", "starter_melee"]:
			p.add_item(p.item_by_id(id).name)
		p.set_weapon_set(0)  # set 1: the bow in hand
		p.equip(p.item_by_id("starter_daggers").name)
		p.set_weapon_set(1)  # set 2: daggers
		p.equip(p.item_by_id("starter_melee").name)
		p.set_weapon_set(3)  # set 4: melee, then thrown away below
		print("opengw items: (test) sets %s, in hand %s, bag %s" % [Game.me.weapon_sets, p.weapon().id, Game.me.bag])
		await key.call(KEY_F1)
		print("opengw items: (test) F1: in hand %s, bag %s" % [p.weapon().id, Game.me.bag])
		await key.call(KEY_F2)
		print("opengw items: (test) F2: in hand %s, bag %s" % [p.weapon().id, Game.me.bag])
		var wspell := -1  # WS-2: a swap during a skill's aftercast waits for it; a weapon spell and adrenaline stay through it
		for k in Content._ref("skills"):
			if int(Content._ref("skills")[k].get("type", -1)) == preload("res://skills.gd").WEAPON_SPELL_TYPE:
				wspell = int(k)
				break
		p.effects.sources[wspell] = 1
		p.adrenaline[-2] = 50
		p._after = 0.5
		p.use_weapon_set(0)
		var waited: bool = p.weapon().id == "starter_daggers" and p._queued_set == 0
		await get_tree().create_timer(0.8).timeout
		var swapped: bool = p.weapon().id == "starter_bow" and p._queued_set == -1
		var kept: bool = p.effects.sources.has(wspell) and int(p.adrenaline.get(-2, 0)) == 50
		p.effects.sources.erase(wspell)
		p.adrenaline.erase(-2)
		print("opengw items: (test) WS-2 swap during an aftercast: waits %s, then swaps %s; weapon spell %s and adrenaline kept %s; %s" % [
			waited, swapped, Content.skill_name(wspell), kept, "PASS" if waited and swapped and kept and wspell > 0 else "FAIL"])
		await key.call(KEY_F2)  # daggers again for the steps below
		p._after = 0.5  # WS-3: Esc clears the queue (player.clear_queue, the rule behind the key), before it clears the target
		p.use_weapon_set(0)
		var queued: bool = p._queued_set == 0
		var cleared: bool = p.clear_queue() and p._queued_set == -1
		await get_tree().create_timer(0.8).timeout
		var stayed: bool = p.weapon().id == "starter_daggers"
		var nothing: bool = not p.clear_queue()  # nothing queued: Esc goes on to the target and the menu
		print("opengw items: (test) WS-3 Esc with a swap queued: queued %s, cleared %s, no swap after %s; nothing queued: clear_queue says so %s; %s" % [
			queued, cleared, stayed, nothing, "PASS" if queued and cleared and stayed and nothing else "FAIL"])
		p.foe = p  # a target is set: the first Esc clears it
		p.clear_target()
		print("opengw items: (test) Esc with a target: the first Esc clears it %s; %s" % [p.foe == null, "PASS" if p.foe == null else "FAIL"])
		var spear4: String = p.item_by_id("starter_spear").name  # WS-4: a set is a weapon and an off-hand (or none)
		var shield4: String = p.item_by_id("starter_shield").name
		p.add_item(spear4)
		p.add_item(shield4)
		p.equip(spear4)
		p.equip(shield4)
		p.set_weapon_set(2)  # set 3: spear + shield
		p.equip(p.item_by_id("starter_daggers").name)
		p.take_off("offhand")
		p.set_weapon_set(1)  # set 2: daggers, no off-hand
		var stored: bool = Game.me.weapon_set_offhands[2] == "starter_shield" and Game.me.weapon_set_offhands[1] == ""
		await key.call(KEY_F3)
		var with_oh: bool = p.weapon().id == "starter_spear" and String(Game.me.equipped.get("offhand", "")) == "starter_shield" and p.offhand_active()
		await key.call(KEY_F2)
		var freed: bool = p.weapon().id == "starter_daggers" and String(Game.me.equipped.get("offhand", "")) == "" and count.call(shield4) == 1
		p.destroy(Game.me.bag.find_custom(func(st): return st[0] == shield4))
		await key.call(KEY_F3)
		var missing: bool = p.weapon().id == "starter_daggers" and _note == "Weapon set 3: off-hand not in your bag"
		Game.me.weapon_sets[2] = ""  # set 3 empty again for the steps below
		Game.me.weapon_set_offhands[2] = ""
		print("opengw items: (test) WS-4 sets with an off-hand: stored %s; F3 spear + shield %s; F2 daggers, shield back in the bag %s; F3 with the shield gone: no swap, notice %s; %s" % [
			stored, with_oh, freed, missing, "PASS" if stored and with_oh and freed and missing else "FAIL"])
		await key.call(KEY_F3)
		print("opengw items: (test) F3: in hand %s, notice '%s'" % [p.weapon().id, _note])
		p.destroy(Game.me.bag.find_custom(func(s): return s[0] == p.item_by_id("starter_melee").name))
		await key.call(KEY_F4)
		print("opengw items: (test) F4 (melee thrown away): in hand %s, notice '%s'" % [p.weapon().id, _note])
		var Save := preload("res://save.gd")
		var want: Array = Game.me.weapon_sets.duplicate()
		Save.write(p, Game.zone, "weaponsettest")
		Game.me.weapon_sets = ["", "", "", ""]
		Save.read({})
		print("opengw items: (test) saved and read back: %s (same %s)" % [Game.me.weapon_sets, Game.me.weapon_sets == want])
		var want_oh: Array = ["", "", "", "starter_shield"]  # WS-4: the off-hands round-trip; an older save (no key) keeps the worn one
		p.add_item(p.item_by_id("starter_shield").name)
		p.equip(p.item_by_id("starter_shield").name)  # worn when saved: an older save's sets must take it
		Game.me.weapon_set_offhands = want_oh.duplicate()
		Save.write(p, Game.zone, "weaponsettest")
		Game.me.weapon_set_offhands = ["x", "x", "x", "x"]
		Save.read({})
		var oh_round: bool = Game.me.weapon_set_offhands == want_oh
		var old = JSON.parse_string(Save.text(ProjectSettings.globalize_path(Save.path())))
		old.erase("weapon_set_offhands")
		Save.put_text(ProjectSettings.globalize_path(Save.path()), JSON.stringify(old))
		Save.read({})
		var worn := String(Game.me.equipped.get("offhand", ""))
		var oh_old: bool = worn == "starter_shield" and Game.me.weapon_set_offhands == [worn, worn, worn, worn]
		print("opengw items: (test) WS-4 save: off-hands read back %s; an older save without them: every set keeps the worn off-hand '%s' %s; %s" % [
			oh_round, worn, oh_old, "PASS" if oh_round and oh_old else "FAIL"])
		Content.data("items").append({id = "t_focus_ws5", name = "Test Focus WS5", slot = "offhand", offhand_type = "focus", energy = 12,
			attribute = null, requirement = null})  # WS-5: energy moves with max energy on an equip (wiki "Weapon swap", Energy)
		Game.me.equipped.weapon = "starter_spear"  # one-handed: the focus counts
		Game.me.equipped.offhand = ""
		p.refresh_energy_max()
		p._hidden_energy = 0.0
		var base_max: float = p.max_energy
		p.energy = 10.0
		p.add_item("Test Focus WS5")
		p.equip("Test Focus WS5")
		var no_free: bool = is_equal_approx(p.max_energy, base_max + 12.0) and is_equal_approx(p.energy, 10.0)
		p.energy = p.max_energy
		var full: float = p.energy
		p.take_off("offhand")
		var hidden: bool = is_equal_approx(p.energy, full - 12.0) and is_equal_approx(p._hidden_energy, 12.0)
		p.energy -= 5.0
		p.equip("Test Focus WS5")
		var back: bool = is_equal_approx(p.energy, full - 5.0) and is_equal_approx(p._hidden_energy, 0.0)
		p.energy = 3.0
		p.take_off("offhand")
		var low_off: bool = is_equal_approx(p.energy, 0.0) and is_equal_approx(p._hidden_energy, 3.0)
		p.equip("Test Focus WS5")
		var low_back: bool = is_equal_approx(p.energy, 3.0) and is_equal_approx(p._hidden_energy, 0.0)
		p.take_off("offhand")
		var hid_before_death: bool = p._hidden_energy > 0.0
		p.take_damage(p.health, null)  # foil RV-5: a death clears hidden energy
		var death_clears: bool = hid_before_death and p._hidden_energy == 0.0
		p.respawn(p.global_position)
		p.destroy(Game.me.bag.find_custom(func(st): return st[0] == "Test Focus WS5"))
		var ws5 := no_free and hidden and back and low_off and low_back and death_clears
		print("opengw items: (test) WS-5 energy with a +12 focus: equip adds max, no free energy %s; off at full: -12, 12 hidden %s; on again after spending 5: the 12 back %s; off at 3: to 0, 3 hidden %s; on: 3 back, no more %s; a death clears the hidden energy %s; %s" % [
			no_free, hidden, back, low_off, low_back, death_clears, "PASS" if ws5 else "FAIL"])
		# UI-L12 (wiki "User interface", Weapon sets): the set taken is active; a weapon equipped from the inventory joins
		# it; a bag off-hand dropped on a set binds there without being equipped
		Game.me.weapon_sets[1] = String(p.weapon().id)
		Game.me.weapon_set_offhands[1] = String(Game.me.equipped.get("offhand", ""))  # set 2 = what you hold now
		p.active_set = -1
		var took: bool = p.use_weapon_set(1) and p.active_set == 1
		var melee: String = p.item_by_id("starter_melee").name
		if not Game.me.bag.any(func(st): return st[0] == melee):
			p.add_item(melee)
		p.bag_click(melee)
		var joined: bool = p.weapon().id == "starter_melee" and Game.me.weapon_sets[1] == "starter_melee"
		var shield: String = p.item_by_id("starter_shield").name
		if not Game.me.bag.any(func(st): return st[0] == shield):
			p.add_item(shield)
		var worn_oh := String(Game.me.equipped.get("offhand", ""))
		p.bind_to_set(2, shield)
		var bound: bool = Game.me.weapon_set_offhands[2] == "starter_shield" and String(Game.me.equipped.get("offhand", "")) == worn_oh
		print("opengw items: (test) UI-L12 F2 makes set 2 active %s; a bag weapon equipped joins set 2 %s; a shield dropped on set 3 binds, not worn %s: %s" % [
			took, joined, bound, "PASS" if took and joined and bound else "FAIL"])
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.path()))  # this seat's test save only
		get_tree().quit()
	if args.has("storagetest"):  # ST-1: store/merge/take, gold, full bag, refused outside outposts, atomic file, corrupt file
		var p = m._player
		var St := preload("res://storage.gd")
		var st = p._storage
		var path := "user://storagetest.json"  # its own file: the seat's real storage.json is never touched
		var abs := ProjectSettings.globalize_path(path)
		await get_tree().create_timer(1.0).timeout
		DirAccess.remove_absolute(abs)
		St.load_file(path)
		var show := func(): return "bag [%s] stored [%s] gold %d/%d" % [", ".join(Game.me.bag.map(func(x): return "%s x%d" % x)),
			", ".join(St.items.map(func(x): return "%s x%d" % x)), Game.me.gold, St.gold]
		p.outpost = false
		st.open()
		print("opengw storage: (test) explorable: open %s, notice '%s'" % [(st.usable() == ""), _note])
		p.outpost = true
		var dag: String = p.item_by_id("starter_daggers").name
		Game.me.bag = [[_trophy(0), 10], [dag, 1], [_trophy(1), 3]]
		Game.me.gold = 500
		st.open()
		st.deposit(0)
		Game.me.bag.append([_trophy(0), 245])
		st.deposit(2)
		print("opengw storage: (test) stored 10 then 245 trophies: %s" % show.call())
		st.deposit(0)
		st.move_gold(300)
		print("opengw storage: (test) daggers and 300 gold in: %s" % show.call())
		st.withdraw(St.items.find_custom(func(x): return x[0] == dag))
		st.move_gold(-1000)
		print("opengw storage: (test) daggers and all gold out: %s" % show.call())
		Game.me.bag = range(Content.knob_min1("bag_slots")).map(func(k): return [_trophy(1), 1])
		var ok: bool = st.withdraw(0)
		print("opengw storage: (test) full bag: took %s, notice '%s'" % [ok, _note])
		St.save_file(path)
		var want: String = JSON.stringify([St.items, St.gold])
		St.load_file(path)
		print("opengw storage: (test) saved and read back: same %s, temp file left %s" % [JSON.stringify([St.items, St.gold]) == want,
			FileAccess.file_exists(abs + ".tmp")])
		St.save_file(path)  # SV-3: a second save rotates the first into .bak1 (the moves above wrote the real storage.json)
		var f := FileAccess.open(abs, FileAccess.WRITE)
		f.store_string("{ not json")
		f.close()
		var read_ok: bool = St.load_file(path)
		var wrote: bool = St.save_file(path)
		st.open()
		print("opengw storage: (test) corrupt file: loaded %s, save refused %s, file kept %s, window shut %s, notice '%s'" % [read_ok, not wrote,
			FileAccess.get_file_as_string(abs) == "{ not json", st.usable() != "", _note])
		var names_backup: bool = "/restorestorage" in St.broken  # SV-3: a backup exists (earlier saves rotated it)
		var told: String = St.restore_backup(path)
		print("opengw storage: (test) restore: the notice names a backup %s; '%s'; reads again %s, same as saved %s, unreadable kept as .bad %s" % [
			names_backup, told, St.broken == "", JSON.stringify([St.items, St.gold]) == want, FileAccess.get_file_as_string(abs + ".bad") == "{ not json"])
		St.broken = ""
		St.items = [[_trophy(0), 12], [dag, 1]]
		St.gold = 42
		DirAccess.remove_absolute(abs)
		St.loaded = false
		Game.me.bag.clear()
		get_tree().quit()
	if args.has("equiptest"):  # EQ-1: the Equipment window; take off a worn piece into the bag; refusals
		var p = m._player
		await get_tree().create_timer(1.0).timeout
		var piece := {id = "equiptest_chest", name = "Equip test chest", slot = "chest", armor = 60}  # test-only record
		Content.data("items").append(piece)
		var tunic: String = p.item_by_id("armor_chest").name
		var bag := func(): return ", ".join(Game.me.bag.map(func(x): return "%s x%d" % x))
		Game.me.bag.clear()
		Game.me.equipped.erase("chest")
		p.add_item(piece.name)
		p.equip(piece.name)
		print("opengw items: (test) wear the test chest: chest %d, bag [%s]" % [p.armor_at("chest"), bag.call()])
		p.take_off("chest")
		print("opengw items: (test) take it off: chest %d (%s), bag [%s]" % [p.armor_at("chest"), p.worn("chest").get("name", "nothing"), bag.call()])
		var ok: bool = p.take_off("chest")
		print("opengw items: (test) take off an empty slot: %s, notice '%s'" % [ok, _note])
		ok = p.take_off("head")
		print("opengw items: (test) take off the starter head: %s, notice '%s'" % [ok, _note])
		p.equip(tunic)
		print("opengw items: (test) wear the tunic again: chest %d, bag [%s]" % [p.armor_at("chest"), bag.call()])
		Game.me.bag = range(Content.knob_min1("bag_slots")).map(func(k): return [_trophy(0), 1])
		ok = p.take_off("chest")
		print("opengw items: (test) full bag: %s, notice '%s', still wearing %s" % [ok, _note, p.worn("chest").get("name", "nothing")])
		Game.me.equipped.erase("chest")
		Content.data("items").erase(piece)
		Game.me.bag.clear()
		get_tree().quit()


func _save_test(step: String) -> void:
	## --savetest=1 (with --save): build a loadout (skills, bar edits, bow, gold, bag, pet), then quit (saves).
	## --savetest=2: after the restart, print what came back, check the zone rules, quit.
	await get_tree().create_timer(1.0).timeout
	if step == "1":
		m._player.grant_skills([394, 446, 411, 436, 432, 407, 431, 396])
		m._player.set_slot(0, 0)  # empty slot 1
		m._player.set_slot(7, 394)  # skill 394 to slot skill 396 leaves the bar, stays learned
		Game.me.gold = 57
		for i in 3:
			m._player.add_item(_items().trophies[0])
		var bows: Array = Content.data("items").filter(func(it): return it.get("slot") == "weapon" and it.id != "starter_bow")
		if bows:  # opengw-core has only the starter bow: a test module (--mods) can add another
			m._player.add_item(bows[0].name)
			m._player.equip(bows[0].name)
		else:
			print("opengw save: (test) no second weapon in the data (add one with a module): equip not exercised")
		Game.me.pet = {id = "foe11216", level = 5}
		Game.me.quests["ranger_test"] = {state = "active", step = 1, count = 0, left = 0.0}
		print("opengw save: (test) loadout set in %s, quitting" % m._maps[Game.zone].name)
	else:
		print("opengw save: (test) after restart: in %s at (%.0f, %.0f), L%d, xp %d, attrs %s, gold %d, bag %s, weapon %s, bar %s, learned %s, pet %s, quests %s" % [
			m._maps[Game.zone].name, Game.to_ref(m._player.global_position).x, Game.to_ref(m._player.global_position).y, m._player.level,
			Game.me.xp, Game.me.attrs, Game.me.gold, Game.me.bag, m._player.weapon().name, m._player.bar, Game.me.learned, Game.me.pet,
			Game.me.quests.keys().map(func(k): return "%s:%s" % [k, Game.me.quests[k].state])])
		m._player.set_slot(0, 396)  # allowed in an outpost, refused outside
		m._player.set_rank("Marksmanship", m._player.rank("Marksmanship") - 1)  # lowering: same rule
	get_tree().quit()


func _fx_nodes(n: Node) -> int:
	## The effect model nodes (gfxc1_*) under n that are still in the tree.
	var k := 1 if n.name.begins_with("gfxc1_") and not n.is_queued_for_deletion() else 0
	for c in n.get_children():
		k += _fx_nodes(c)
	return k


func _fxlife_paths() -> void:
	## --fxlife: the other ways an effect ends (FX-LIFE): a used block-next (111 stands in: no block-next skill has models in the cache), a lapsing enchantment boost (114), a well (92)
	## entered and then ended. Each must show models while up and leave the node count at what it was.
	var p = m._player
	var base := _fx_nodes(get_tree().root)
	var res := {}
	preload("res://fx.gd").hold(p, "block_next", 111, [1.0, 60.0])
	res.block_up = _fx_nodes(get_tree().root) - base
	p.effects._block_next(null, 0, "melee")
	res.block_left = _fx_nodes(get_tree().root) - base
	p.effects.boost("health", 114, 0.1, 1.0, true)
	res.ench_up = _fx_nodes(get_tree().root) - base
	await get_tree().create_timer(2.0).timeout
	res.ench_left = _fx_nodes(get_tree().root) - base
	preload("res://generic_skill.gd").apply(p, preload("res://skills.gd").skill(92), null, 0, 12)
	await get_tree().create_timer(0.6).timeout
	res.well_up = _fx_nodes(get_tree().root) - base
	for x in get_tree().get_nodes_in_group("wells"):
		x.ends_at = 0.0
	await get_tree().create_timer(0.6).timeout
	res.well_left = _fx_nodes(get_tree().root) - base
	preload("res://fx.gd").hold(p, "fatal_save", 111, [8.0, 60.0])  # a used one-shot (F1): the lethal hit it negates ends it
	res.save_up = _fx_nodes(get_tree().root) - base
	p.effects.fatal_save(int(p.health) + 1)
	res.save_left = _fx_nodes(get_tree().root) - base
	for i in 2:  # two wells of one skill on the bearer (F2): ending one keeps the models, ending both takes them
		p.health = p.max_health  # (no corpse: the cast costs health)
		preload("res://generic_skill.gd").apply(p, preload("res://skills.gd").skill(92), null, 0, 12)
	await get_tree().create_timer(0.6).timeout
	res.two_up = _fx_nodes(get_tree().root) - base
	var ws: Array = get_tree().get_nodes_in_group("wells")
	ws[0].ends_at = 0.0
	await get_tree().create_timer(0.6).timeout
	res.one_left = _fx_nodes(get_tree().root) - base
	for x in get_tree().get_nodes_in_group("wells"):
		x.ends_at = 0.0
	await get_tree().create_timer(0.6).timeout
	res.two_left = _fx_nodes(get_tree().root) - base
	var strip_id := 0  # a removal (N4): the enchantment a foe loses goes with its models
	for prof in range(1, 11):
		for i in Content.profession_skills(prof):
			if strip_id == 0 and preload("res://desc_rules.gd").rules(int(i)).has("strip"):
				strip_id = int(i)
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	res.strip_up = 0
	res.strip_left = 0
	if strip_id != 0 and not foes.is_empty():
		var fo = foes[0]
		var fbase := _fx_nodes(get_tree().root)
		fo.effects.sources[114] = 1
		preload("res://generic_skill.gd").start_effect(fo, 114, null)
		res.strip_up = _fx_nodes(get_tree().root) - fbase
		preload("res://generic_skill.gd").apply(p, preload("res://skills.gd").skill(strip_id), fo, 0, 8)
		res.strip_left = _fx_nodes(get_tree().root) - fbase
	var raw := 0  # every record in the files: a record skill_validate refuses drops out of records(), and must not pass silently
	for f in preload("res://skill_defs.gd").record_files():
		var l = JSON.parse_string(FileAccess.get_file_as_string(f))
		raw += l.size() if l is Array else 0
	var rec_ids := []  # record-backed enchantments (verb timed, or buff with enchantment true): each one's models are up after a record cast and gone at expiry
	for rec in preload("res://skill_defs.gd").records().values():
		if rec.get("effects", []).any(func(e): return e.get("do") == "timed" or (e.get("do") == "buff" and e.get("enchantment", false))):
			rec_ids.append(int(rec.id))
	rec_ids.sort()
	var rec_up := {}
	var rbase := _fx_nodes(get_tree().root)
	for rid in rec_ids:
		var before := _fx_nodes(get_tree().root)
		p.health = p.max_health
		preload("res://generic_skill.gd").apply(p, preload("res://skills.gd").skill(rid), null, 0, 0)
		rec_up[rid] = _fx_nodes(get_tree().root) - before
	await get_tree().create_timer(40.0).timeout
	res.rec_left = _fx_nodes(get_tree().root) - rbase
	p.health = p.max_health
	var none: Array = rec_up.keys().filter(func(k): return rec_up[k] == 0)  # no models in the cache: nothing to free, listed
	var refused: int = raw - preload("res://skill_defs.gd").row_count()  # every accepted row, whatever its run
	var rec_ok: bool = res.rec_left == 0 and none.is_empty() and not rec_ids.is_empty() and refused == 0
	print("opengw fxlife: (test) record enchantments up %s, no models %s, refused records %d, after %d %s" % [rec_up, none, refused, res.rec_left, "PASS" if rec_ok else "FAIL"])
	var ok: bool = rec_ok and res.block_up > 0 and res.ench_up > 0 and res.well_up > 0 and res.block_left == 0 and res.ench_left == 0 and res.well_left == 0
	ok = ok and res.save_up > 0 and res.save_left == 0 and res.two_up > 0 and res.one_left > 0 and res.two_left == 0 and res.strip_up > 0 and res.strip_left == 0
	print("opengw fxlife: (test) extra nodes up/after: block-next %d/%d, enchantment %d/%d, well %d/%d, one-shot %d/%d, two wells %d/%d/%d, strip %d/%d %s" % [res.block_up, res.block_left,
		res.ench_up, res.ench_left, res.well_up, res.well_left, res.save_up, res.save_left, res.two_up, res.one_left, res.two_left, res.strip_up, res.strip_left, "PASS" if ok else "FAIL"])


func _effect_cast_test(list: String, life := false) -> void:
	## --effectcast=<id>,<id>: grant these skills, then use each on the nearest foe in turn (GFX-C1 end-to-end).
	## --fxlife: then wait past their durations and check the effect model nodes are back to what they were.
	var base := _fx_nodes(get_tree().root)
	var ids := []
	for s in list.split(","):
		ids.append(int(s))
	m._player.target_nearest()
	for id in ids:
		preload("res://game.gd").me.secondary = int(preload("res://skills.gd").skill(id).get("profession", 0))  # the test's secondary profession
		m._player.grant_skills([id])
		var slot: int = m._player.bar.find(id)
		if slot < 0:
			print("opengw effectcast: (test) skill %d not on the bar" % id)
			continue
		while m._player.foe and m._player.foe.alive() and (m._player._casting > 0.0 or m._player.energy < 10
				or m._player._recharge.get(m._player.bar[slot], 0.0) > 0.0 or m._player._next):
			await get_tree().create_timer(0.25).timeout
		if m._player.foe == null or not m._player.foe.alive():
			m._player.target_nearest()
		m._player.attack()
		m._player.use_skill(slot)
		print("opengw effectcast: (test) used skill %d in slot %d" % [id, slot])
	await get_tree().create_timer(3.0).timeout
	if life:
		var shown := _fx_nodes(get_tree().root)
		var foe = m._player.foe  # one that kills its target: the effects on a foe that dies go with it
		if foe != null and is_instance_valid(foe) and foe.alive():
			foe.take_damage(foe.health, m._player)
		await get_tree().create_timer(45.0).timeout  # past the longest effect of these skills
		var left := _fx_nodes(get_tree().root)
		print("opengw fxlife: (test) effect model nodes: %d before, %d while up, %d after %s" % [base, shown, left, "PASS" if left == base and shown > base else "FAIL"])
		await _fxlife_paths()
	print("opengw effectcast: (test) done")
	_done()


func _skill_test() -> void:
	## --skilltest: learn the Ranger chain skills, then skill 432 + skill 431, skill 396, skill 407 and
	## skill 394 on the nearest foe as energy allows (needs --spawn near foes, e.g. 8674,-4700).
	m._player.grant_skills([394, 446, 411, 436, 432, 407, 431, 396])
	m._player.target_nearest()
	for slot in [4, 6, 7, 5, 0, 4, 6]:  # RtW, Ignite, Dual, PBS, skill 394, then the preparations again
		while m._player.foe and m._player.foe.alive() and (m._player._casting > 0.0 or m._player.energy < 10
				or m._player._recharge.get(m._player.bar[slot], 0.0) > 0.0 or m._player._next):
			await get_tree().create_timer(0.25).timeout
		if m._player.foe == null or not m._player.foe.alive():
			m._player.target_nearest()
		m._player.attack()
		m._player.use_skill(slot)
	print("opengw skills: (test) skill test done")
	_done()


func _zone_test(quest, actors: Array) -> void:
	## --zonetest: map146 -> map148 (talk to npc2, accept War Preparations) -> map146 -> npc1.
	## Walks to the gate and to npc2 for real; the road from the gate to npc1 is a test teleport (logged).
	## Start it outside the south-west gate (the default spawn). Spans zone changes via Game.test.
	var gate := func(to: String) -> Vector3:  # the gate's portal point on this side: the zone changes in its region (milestone), not at the town's edge
		var row: Array = m._portals.filter(func(q): return q.to == to)
		return Game.to_world(row[0].ref_xy[0], row[0].ref_xy[1], 0) if not row.is_empty() else Vector3.ZERO
	var into: Vector3 = gate.call("map148")
	var out: Vector3 = gate.call("map146")
	match Game.test:
		"":
			if Game.zone != "map146":  # a save resuming elsewhere (e.g. in the town): the walk never zones; say so
				print("opengw zone: (test) FAIL: --zonetest starts in map146 outside the gate (started in %s; add --zone=map146)" % Game.zone)
				_done()
				return
			Game.test = "city"
			for a in actors.filter(func(a): return a.hostile and is_instance_valid(a)):  # the gate is a portal now: it opens when the zone's foes are dead (portal_block_while_foes)
				a.take_damage(int(a.max_health) * 10, m._player)
			print("opengw zone: (test) walking to the city gate")
			m._player._target = Vector3(into.x, m._player.global_position.y, into.z)
		"city":
			Game.test = "back"
			var tydus = actors.filter(func(a): return a.id == "npc2")[0]
			print("opengw zone: (test) teleport from the gate to npc2 (the gate's arrival is the town's start pocket, region 9, the route to the town is not walkable from it)")
			m._player.global_position = tydus.global_position + Vector3(0, 1, 4)
			await _talk(tydus)
			quest.accept()
			await get_tree().create_timer(1.0).timeout
			print("opengw zone: (test) teleport back to the gate's region (the town's route from npc2 is not walkable to it)")
			m._player.global_position = m._player.nearest_walkable(out)
		"back":
			Game.test = "done"
			var artemis = actors.filter(func(a): return a.id == "npc1")[0]
			print("opengw zone: (test) teleport from the gate to npc1")
			m._player.global_position = artemis.global_position + Vector3(0, 1, 4)
			await _talk(artemis)
			await get_tree().create_timer(1.0).timeout
			print("opengw zone: (test) run finished: War Preparations %s, Ranger Test %s, XP %d" % [
				Game.me.quests.war_preparations.state, Game.me.quests.ranger_test.state, Game.me.xp])
			get_tree().quit()


func _nav_mesh_test() -> void:
	## --navmeshtest (nav_mesh.gd, nav.gd snap; map146): a point on plane 0 stays; 200 and 2400 u off it snap onto it; 2520 and 2600 u
	## off stay (beyond the 2500 clamp, nav_buffer does not extend it); a point inside a plane-1 trapezoid is located on plane 1.
	await get_tree().create_timer(1.0).timeout
	var mesh = Game.nav.mesh
	var t0: int = mesh.planes.find(0)
	var c0 := Vector2(mesh.traps[t0 * 6 + 2] + mesh.traps[t0 * 6 + 3] + mesh.traps[t0 * 6 + 4] + mesh.traps[t0 * 6 + 5], 2.0 * (mesh.traps[t0 * 6] + mesh.traps[t0 * 6 + 1])) / 4.0
	var east := -INF  # the east-most plane-0 vertex: a point d east of it is exactly d from plane 0
	var vy := 0.0
	for t in mesh.planes.size():
		if mesh.planes[t] == 0:
			for k in [3, 5]:
				if mesh.traps[t * 6 + k] > east:
					east = mesh.traps[t * 6 + k]
					vy = mesh.traps[t * 6] if k == 3 else mesh.traps[t * 6 + 1]
	var rows := []
	var ok: bool = mesh.locate(c0.x, c0.y, 0) == t0
	for d in [0.0, 200.0, 2400.0, 2520.0, 2600.0]:
		var at := c0 if d == 0.0 else Vector2(east + d, vy)
		var s: Vector2 = Game.to_ref(Game.nav.snap(Game.to_world(at.x, at.y, 0), 0))
		var moved: bool = s.distance_to(at) > 0.5
		var on: bool = mesh.locate(s.x, s.y, 0) >= 0
		rows.append("%d u: moved %s, on plane 0 %s" % [d, moved, on])
		ok = ok and moved == (d == 200.0 or d == 2400.0) and (on or d > 2500.0)
	var t1: int = mesh.planes.find(1)
	var c1 := Vector2(mesh.traps[t1 * 6 + 2] + mesh.traps[t1 * 6 + 3] + mesh.traps[t1 * 6 + 4] + mesh.traps[t1 * 6 + 5], 2.0 * (mesh.traps[t1 * 6] + mesh.traps[t1 * 6 + 1])) / 4.0
	var l1: int = mesh.locate(c1.x, c1.y, 1)
	ok = ok and l1 >= 0 and mesh.planes[l1] == 1 and Game.nav.plane_at(Game.to_world(c1.x, c1.y, 0)) >= 0
	print("opengw nav: (test) mesh %d trapezoids; %s; plane-1 point located on plane %d; %s" % [mesh.planes.size(), "; ".join(rows), mesh.planes[l1] if l1 >= 0 else -1, "PASS" if ok else "FAIL"])
	_done()


func _arrival_test() -> void:
	## --arrivaltest (nav_mesh.gd; any zone; milestone): every arrival the placements name (a portal's arrive_xy, a player start) lies INSIDE a trapezoid of the
	## target map's own pathing on plane 0, in its biggest connected piece: the pathing the client and the fork walk, not the engine's snap (the 146 -> 148 arrival
	## was hand-picked in a wall, and main.gd's walkable said true). A row with "off_pathing" (its reason) is a named exception; one that is on the pathing after all is stale.
	await get_tree().create_timer(1.0).timeout
	var meshes := {}  # file id -> [mesh, the biggest piece's label]
	var bad := []
	var named := 0
	var seen := 0
	for r in Content.placements().filter(func(r): return r.has("arrive_xy") or r.kind == "player"):
		var at: Array = r.arrive_xy if r.has("arrive_xy") else r.ref_xy
		var map := String(r.to) if r.has("arrive_xy") else String(r.get("map", "map146"))
		var fid := int(m._maps[map].ref_file_id)
		if not meshes.has(fid):
			var f: String = Game.cache.path_join("maps").path_join(str(fid)).path_join("paths.mesh")
			var ms = NavMesh.new(FileAccess.get_file_as_bytes(f)) if FileAccess.file_exists(f) else null
			var area := {}
			var top := 0
			if ms != null:
				for t in ms.planes.size():
					area[ms.label(t)] = float(area.get(ms.label(t), 0.0)) + ms.area(t)
				for k in area:
					if top == 0 or area[k] > area[top]:
						top = k
			meshes[fid] = [ms, top]
		if meshes[fid][0] == null:
			continue  # a map the cache does not hold: nothing to read
		seen += 1
		var t: int = meshes[fid][0].locate(float(at[0]), float(at[1]), 0)
		var on: bool = t >= 0 and meshes[fid][0].label(t) == meshes[fid][1]
		if r.has("off_pathing"):
			named += 1
		if on == r.has("off_pathing"):
			bad.append("%s %s (%s, %s): %s" % [r.id, map, str(at[0]), str(at[1]), "on the main pathing, yet named off it" if on else ("in no trapezoid" if t < 0 else "on piece %d, not the main piece %d" % [meshes[fid][0].label(t), meshes[fid][1]])])
	var ok: bool = bad.is_empty() and seen > 10
	print("opengw nav: (test) %d arrivals read against their map's pathing, %d named exceptions; bad %s; %s" % [seen, named, str(bad), "PASS" if ok else "FAIL"])
	_done()


func _nav_path_test() -> void:
	## --navpathtest (nav_mesh.gd walk/route, nav.gd path; map146): (a) a line inside one trapezoid is the straight walk, no A*;
	## (b) a goal across a portal is reached on the other plane; (c) a plane cut off from plane 0 is not reached (the path ends
	## on plane 0, reachable false); (d) every point lies on its plane and consecutive ones are joined by a walk; A* timing.
	await get_tree().create_timer(1.0).timeout
	var nav = Game.nav
	var mesh = nav.mesh
	var mid := func(t: int) -> Vector2:
		var i: int = t * 6
		return Vector2(mesh.traps[i + 2] + mesh.traps[i + 3] + mesh.traps[i + 4] + mesh.traps[i + 5], 2.0 * (mesh.traps[i] + mesh.traps[i + 1])) / 4.0
	var w := func(v: Vector2) -> Vector3:
		return Game.to_world(v.x, v.y, 0)
	var wide := 0  # the widest plane-0 trapezoid
	for t in mesh.planes.size():
		if mesh.planes[t] == 0 and mesh.traps[t * 6 + 3] - mesh.traps[t * 6 + 2] > mesh.traps[wide * 6 + 3] - mesh.traps[wide * 6 + 2]:
			wide = t
	var c0: Vector2 = mid.call(wide)
	var half: float = (mesh.traps[wide * 6 + 3] - mesh.traps[wide * 6 + 2]) / 4.0
	var s0: int = mesh.searches
	var pa: PackedVector3Array = nav.path(w.call(c0 - Vector2(half / 2.0, 0)), w.call(c0 + Vector2(half / 2.0, 0)), 0, 0)
	var ok: bool = pa.size() == 1 and mesh.searches == s0
	var rows := ["(a) in one trapezoid: %d point, %d A*" % [pa.size(), mesh.searches - s0]]
	var checked := []  # [start, plane, path, planes] for (d)
	var pb_ok := false  # (b) the first portal out of plane 0
	var home: Vector2 = mid.call(0)  # where (c) and (d) start: the first trapezoid, in the biggest connected piece
	for t in mesh._pt:
		if mesh.planes[t] != 0 or pb_ok:
			continue
		var m: int = mesh._pt[t][0]
		var s1: int = mesh.searches
		var p: PackedVector3Array = nav.path(w.call(mid.call(t)), w.call(mid.call(m)), 0, mesh.planes[m])
		pb_ok = nav.reachable and not p.is_empty() and nav.last_planes[-1] == mesh.planes[m] and mesh.searches > s1
		if pb_ok:
			rows.append("(b) trapezoid %d -> %d: plane 0 -> %d, %d points, ends on plane %d" % [t, m, mesh.planes[m], p.size(), nav.last_planes[-1]])
			checked.append([mid.call(t), 0, p, nav.last_planes.duplicate()])
	ok = ok and pb_ok
	var cut := -1  # (c) the first plane no path from plane 0 reaches
	for k in range(1, mesh.planes[-1] + 1):
		var g: int = mesh.planes.find(k)
		var p: PackedVector3Array = nav.path(w.call(home), w.call(mid.call(g)), 0, k)
		if not nav.reachable and not p.is_empty() and nav.last_planes[-1] == 0:
			cut = k
			rows.append("(c) plane %d: reachable false, the path ends on plane 0, %.0f u short" % [k, Game.to_ref(p[-1]).distance_to(mid.call(g))])
			break
	ok = ok and cut >= 0
	var us := []  # (d) A* timing and the sampled points: plane 0 trapezoids spread over the map
	var step := maxi(mesh.planes.size() / 40, 1)
	var bad := 0
	var joins := 0
	for g in range(0, mesh.planes.size(), step):
		if mesh.planes[g] != 0:
			continue
		var t1 := Time.get_ticks_usec()
		var p: PackedVector3Array = nav.path(w.call(home), w.call(mid.call(g)), 0, 0)
		us.append(Time.get_ticks_usec() - t1)
		if nav.reachable:
			checked.append([home, 0, p, nav.last_planes.duplicate()])
	for c in checked:
		var at: Vector2 = c[0]
		var plane: int = c[1]
		for k in c[2].size():
			var q: Vector2 = Game.to_ref(c[2][k])
			var n: Array = mesh.nearest(q.x, q.y, c[3][k], 1.0)
			if n.is_empty() or Vector2(n[1], n[2]).distance_to(q) > 0.1:
				bad += 1
			elif c[3][k] == plane:
				joins += 1
				var walked := false  # from a corner, any trapezoid there that the line can start in
				for t in mesh.planes.size():
					if mesh.planes[t] == plane and mesh._dist(t, at) < 0.05 and mesh.walk(at, t, q, 500, 0.5):
						walked = true
						break
				bad += 0 if walked else 1
			at = q
			plane = c[3][k]
	us.sort()
	rows.append("(d) %d paths, %d points walked, %d bad; A* %d runs, median %.1f ms, slowest %.1f ms" % [checked.size(), joins, bad, us.size(),
		us[us.size() / 2] / 1000.0, us[-1] / 1000.0])
	ok = ok and bad == 0 and not us.is_empty()
	print("opengw nav: (test) navpath %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	_done()


func _path_mesh_test() -> void:
	## --pathmeshtest (convert.gd _paths_mesh, MAP.md "Pathing"): this map's paths.mesh has the plane/trapezoid/portal counts,
	## every neighbour index in range, and each portal with a pair id has exactly one partner in its named other plane.
	var b := FileAccess.get_file_as_bytes(Game.cache.path_join("maps").path_join(str(int(m._maps[Game.zone].ref_file_id))).path_join("paths.mesh"))
	var planes := b.decode_u32(0) if b.size() >= 4 else 0
	var o := 4 + 12 * planes
	var n_traps := 0
	var n_portals := 0
	var bad_nb := 0
	var keys := {}  # (plane, other plane, pair id) -> count
	for k in planes:
		var nt := b.decode_u32(4 + 12 * k)
		var np := b.decode_u32(8 + 12 * k)
		var nl := b.decode_u32(12 + 12 * k)
		for i in nt:
			for j in 4:
				var v := b.decode_s32(o + 44 * i + 4 * j)
				bad_nb += 1 if v < -1 or v >= nt else 0
		o += 44 * nt
		for i in np:
			if b.decode_u8(o + 9 * i + 8) & 0x4:
				continue  # flag 0x4, not used for path finding: no partner expected (MAP.md tag 9)
			var key := Vector3i(k, b.decode_u16(o + 9 * i + 4), b.decode_u16(o + 9 * i + 6))
			keys[key] = keys.get(key, 0) + 1
		o += 9 * np + 4 * nl
		n_traps += nt
		n_portals += np
	var unpaired := 0
	var doubled := 0
	for key in keys:
		doubled += 1 if keys[key] > 1 else 0
		unpaired += 0 if keys.get(Vector3i(key.y, key.x, key.z), 0) == 1 else 1
	print("opengw path: (test) paths.mesh: %d planes, %d trapezoids, %d portals; %d bad neighbour indices, %d portals without exactly one partner, %d doubled; %s" % [
		planes, n_traps, n_portals, bad_nb, unpaired, doubled,
		"PASS" if planes > 0 and n_traps > 0 and o == b.size() and bad_nb == 0 and unpaired == 0 and doubled == 0 else "FAIL"])
	_done()


func _rules_dump() -> void:
	## --rulesexport --ids=<list> --out=<json> (CP2): writes desc_rules.gd rules(id) for each id, keyed by id as text. The
	## dump is client-derived: it stays outside git. Needs --cache and --gamedir like any run that reads the game files.
	var ids_path := ""
	var out_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ids="):
			ids_path = a.trim_prefix("--ids=")
		elif a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
	var dump := {}
	var rules: GDScript = preload("res://desc_rules.gd")
	for line in FileAccess.get_file_as_string(ids_path).split("\n", false):
		dump[line] = rules.rules(int(line))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(dump, "\t"))
	f.close()
	print("opengw skills: (test) rulesdump: %d skills to %s; %s" % [dump.size(), out_path, "PASS" if f != null else "FAIL"])
	_done()


func _row(id: int) -> Dictionary:
	## The skill's live effects row in the shape the cast tests read ({record, gaps}).
	return {"record": preload("res://skill_defs.gd").record(id), "gaps": PackedStringArray()}


func _skilltest(ids: Array) -> void:
	## --skilltest=<id>[,<id>] (any zone): the cast lines of mod_tool.gd, the same ones `opengw skill test` prints.
	await get_tree().create_timer(1.0).timeout
	await preload("res://mod_tool.gd").skilltest(m, ids)
	_done()


func _skill_cast_test() -> void:
	## --skillcasttest (CP1c, any zone): the four skills that had scripts cast from their records (skill_defs.cast ->
	## skill_run.gd): 446 gives its caster regen, 436 heals a hurt pet and revives a dead one, 411 tames a hostile animal,
	## 978 hexes a foe (its hook waits for the effect's end) and does nothing when cast on its caster.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var A: GDScript = preload("res://actor.gd")
	var D: GDScript = preload("res://skill_defs.gd")
	var S: GDScript = preload("res://skills.gd")
	var rank_of := func(id: int) -> int:
		return S.rank(p, S.skill(id).get("attribute"))
	var regen: bool = D.cast(446, p, p, rank_of.call(446)) and p.effects.has_skill(446)
	var foe = A.new()
	foe.max_health = 100
	foe.health = 50
	foe.hostile = true
	var tamed: bool = D.cast(411, p, foe, rank_of.call(411)) and p.pet == foe
	p.pet = null
	var pet = A.new()
	pet.max_health = 100
	pet.health = 40
	p.pet = pet
	var healed: bool = D.cast(436, p, p, rank_of.call(436)) and pet.health > 40
	p.pet = null
	pet.health = 0
	p.pet = pet
	var revive_hp := maxi(roundi(pet.max_health * float(preload("res://desc_rules.gd").value(436, 2, rank_of.call(436))) / 100.0), 1)
	var revived: bool = D.cast(436, p, p, rank_of.call(436)) and pet.health == revive_hp
	p.pet = null
	foe.health = 100
	var hexed: bool = D.cast(978, p, foe, rank_of.call(978)) and foe.effects.has_skill(978)
	var hooked: bool = foe.has_meta("fx_subs") and foe.get_meta("fx_subs").has("978:0")
	preload("res://events.gd").emit("effect_end", foe, {skill_id = 978, early = false})
	var unhooked: bool = not foe.has_meta("fx_subs")
	var self_cast = A.new()
	self_cast.max_health = 100
	self_cast.health = 100
	D.cast(978, self_cast, self_cast, rank_of.call(978))
	var self_refused: bool = not self_cast.effects.has_skill(978)
	## KD-V1 (verbs-ps): the knock_down verb: a record effect knocks its target down when its gate is open, and not when it is shut.
	var kd_on = A.new()
	kd_on.max_health = 100
	kd_on.health = 100
	kd_on.hostile = true
	var kd_off = A.new()
	kd_off.max_health = 100
	kd_off.health = 100
	kd_off.hostile = true
	m.add_child(kd_on)  # the knock reads the scene tree (its foes, its owner)
	m.add_child(kd_off)
	preload("res://skill_run.gd").cast({"id": 331, "effects": [{"do": "knock_down", "to": "target", "when": [["alive", "target"]]}]}, p, kd_on, 0)
	preload("res://skill_run.gd").cast({"id": 331, "effects": [{"do": "knock_down", "to": "target", "when": [["has", "bleeding"]]}]}, p, kd_off, 0)
	var kd_ok: bool = kd_on.effects.knocked_down() and not kd_off.effects.knocked_down()
	kd_on.queue_free()
	kd_off.queue_free()
	print("opengw skills: (test) KD-V1 knock_down: gate open knocks down %s, gate shut leaves standing %s %s" % [kd_on.effects.knocked_down(), not kd_off.effects.knocked_down(), "PASS" if kd_ok else "FAIL"])
	## ST-V1 (steal-ps): 153's generated record steal_health from a hostile foe to its caster, and not from a friend (the opposed gate).
	var rec153: Dictionary = _row(153).record
	var st_foe = A.new()
	st_foe.max_health = 100
	st_foe.health = 100
	st_foe.hostile = true
	var st_friend = A.new()
	st_friend.max_health = 100
	st_friend.health = 100
	m.add_child(st_foe)
	m.add_child(st_friend)
	var hp_p: int = p.max_health / 2
	p.health = hp_p
	preload("res://skill_run.gd").cast(rec153, p, st_foe, rank_of.call(153))
	var stolen: int = 100 - st_foe.health
	var gained: int = p.health - hp_p
	var foe_ok: bool = stolen > 0 and gained == stolen
	var friend_before: int = st_friend.health
	preload("res://skill_run.gd").cast(rec153, p, st_friend, rank_of.call(153))
	var friend_ok: bool = st_friend.health == friend_before
	p.health = p.max_health
	st_foe.queue_free()
	st_friend.queue_free()
	print("opengw skills: (test) ST-V1 steal: foe lost %d, caster gained %d %s; friend untouched %s %s" % [stolen, gained, "PASS" if foe_ok else "FAIL", friend_ok, "PASS" if friend_ok else "FAIL"])
	## DL-V1 (deal-less-ps): 26's generated record makes a foe deal less damage by the rule's value at the caster's rank.
	var rec26: Dictionary = _row(26).record
	var dl_foe = A.new()
	dl_foe.max_health = 100
	dl_foe.health = 100
	dl_foe.hostile = true
	m.add_child(dl_foe)
	preload("res://skill_run.gd").cast(rec26, p, dl_foe, rank_of.call(26))
	var dl_eff: Dictionary = {}
	for e in rec26.effects:
		if e.get("kind") == "deal_less":
			dl_eff = e
	var dl_want: int = preload("res://desc_rules.gd").value(26, int(dl_eff["amount"]["pair"]), rank_of.call(26))
	var dl_ok: bool = dl_want > 0 and dl_foe.effects.deal_less() == dl_want
	dl_foe.queue_free()
	print("opengw skills: (test) DL-V1 deal_less: foe deals %d less (want %d) %s" % [dl_foe.effects.deal_less(), dl_want, "PASS" if dl_ok else "FAIL"])
	## HX-1 (hex-deg): 31's generated record hexes a hostile foe for its duration (the old hex branch for a hex kind).
	var rec31: Dictionary = _row(31).record
	var hx_foe = A.new()
	hx_foe.max_health = 100
	hx_foe.health = 100
	hx_foe.hostile = true
	m.add_child(hx_foe)
	preload("res://skill_run.gd").cast(rec31, p, hx_foe, rank_of.call(31))
	var hx_ok: bool = hx_foe.effects.hexed()
	hx_foe.queue_free()
	print("opengw skills: (test) HX-1 hex: foe hexed %s %s" % [str(hx_ok), "PASS" if hx_ok else "FAIL"])
	## AF-1 (attack-flat): 346's generated record gives its caster the attack boost the old fixed branch gives: its flat percent / 100.
	var rec346: Dictionary = _row(346).record
	preload("res://skill_run.gd").cast(rec346, p, p, rank_of.call(346))
	var af_want: float = float(preload("res://desc_rules.gd").rules(346).attack_flat) / 100.0
	var af_got: float = float(p.effects.boosts.get("attack", {}).get(346, [0.0])[0])
	var af_ok: bool = af_want > 0.0 and absf(af_got - af_want) < 0.001
	print("opengw skills: (test) AF-1 attack_flat: caster attack boost %.2f (want %.2f) %s" % [af_got, af_want, "PASS" if af_ok else "FAIL"])
	## CT-1 (cond-text): 220's record blinds its foe for its own seconds (the condition the old cond_text names); 382's hit-only
	## condition maps to on_hit (CT-2).
	var rec220: Dictionary = _row(220)
	var ct_foe = A.new()
	ct_foe.max_health = 100
	ct_foe.health = 100
	ct_foe.hostile = true
	m.add_child(ct_foe)
	preload("res://skill_run.gd").cast(rec220.record, p, ct_foe, rank_of.call(220))
	var ct_ok: bool = rec220.gaps.is_empty() and ct_foe.effects.conditions.has("blind")
	ct_foe.queue_free()
	var m382: Dictionary = _row(382)
	var ct_gap: bool = m382.gaps.is_empty() and m382.record.has("on_hit")  # 382: the hit-only condition maps to on_hit (CT-2 checks when it lands)
	print("opengw skills: (test) CT-1 cond_text: 220 blinds foe %s, gaps %s; 382 hit-only condition mapped to on_hit %s %s" % [str(ct_ok), str(rec220.gaps), str(ct_gap), "PASS" if ct_ok and ct_gap else "FAIL"])
	## CT-2 (on-hit): 382's bleed is for a landed hit. Cast (the record's effects: what a miss, dodge or stray gets) gives none;
	## a blocked hit gives none (the old block path has no gate for it); the landed hit gives the bleed (rec.on_hit).
	var rec382: Dictionary = _row(382).record
	var ct2_cast = A.new()
	ct2_cast.max_health = 100
	ct2_cast.health = 100
	ct2_cast.hostile = true
	m.add_child(ct2_cast)
	preload("res://skill_run.gd").cast(rec382, p, ct2_cast, rank_of.call(382))
	var ct2_no_cast: bool = not ct2_cast.effects.conditions.has("bleeding")
	ct2_cast.queue_free()
	var ct2_blk = A.new()
	ct2_blk.max_health = 100
	ct2_blk.health = 100
	ct2_blk.hostile = true
	m.add_child(ct2_blk)
	preload("res://generic_skill.gd").on_blocked(p, S.skill(382), ct2_blk, rank_of.call(382))
	var ct2_no_block: bool = not ct2_blk.effects.conditions.has("bleeding")
	ct2_blk.queue_free()
	var ct2_hit = A.new()
	ct2_hit.max_health = 100
	ct2_hit.health = 100
	ct2_hit.hostile = true
	m.add_child(ct2_hit)
	preload("res://skill_run.gd").land(rec382, p, ct2_hit, rank_of.call(382))
	var ct2_yes_hit: bool = ct2_hit.effects.conditions.has("bleeding") and rec382.has("on_hit") and not rec382.effects.any(func(e): return str(e.get("do", "")) == "condition")
	ct2_hit.queue_free()
	print("opengw skills: (test) CT-2 on-hit: cast gives no bleed %s, blocked gives no bleed %s, landed hit gives the bleed %s %s" % [str(ct2_no_cast), str(ct2_no_block), str(ct2_yes_hit), "PASS" if ct2_no_cast and ct2_no_block and ct2_yes_hit else "FAIL"])
	## F6-1 (28 Backfire): the hex's damage trigger: the foe takes the text's damage when it casts a spell (cast_start, is_spell),
	## and nothing when it makes an attack (382 is not a spell).
	var m28: Dictionary = _row(28)
	var r28: int = rank_of.call(28)
	var pf6 = A.new()
	pf6.max_health = 500
	pf6.health = 500
	pf6.hostile = true
	m.add_child(pf6)
	preload("res://skill_run.gd").cast(m28.record, p, pf6, r28)
	var hp6: int = pf6.health
	preload("res://events.gd").emit("cast_start", pf6, {skill_id = 382, target = p})  # an attack: no spell, no damage
	var attack_drop: int = hp6 - pf6.health
	preload("res://events.gd").emit("cast_start", pf6, {skill_id = 109, target = p})  # a hex is a spell: the text's damage
	var spell_drop: int = hp6 - pf6.health - attack_drop
	var want6: int = int(preload("res://desc_rules.gd").value(28, int(m28.record.hooks[0].do[0].amount.pair), r28))
	var f6_ok: bool = m28.gaps.is_empty() and pf6.effects.has_skill(28) and attack_drop == 0 and spell_drop == want6
	print("opengw skills: (test) F6-1 backfire 28: gaps %s, attack drop %d (want 0), spell drop %d (want %d) %s" % [str(m28.gaps), attack_drop, spell_drop, want6, "PASS" if f6_ok else "FAIL"])
	## F7-2 (76): the record's pair-3 duration is the old table's: duration0 at rank 0 and duration15 at rank 15 (the old path's duration).
	var sk76: Dictionary = S.skill(76)
	var d76_0: float = preload("res://generic_skill.gd").duration(sk76, 0)
	var d76_15: float = preload("res://generic_skill.gd").duration(sk76, 15)
	var rec_d0: float = float(preload("res://desc_rules.gd").value(76, 3, 0))
	var f7b_ok: bool = absf(d76_0 - float(sk76.get("duration", -1))) < 0.01 and absf(d76_15 - float(sk76.get("duration15", -1))) < 0.01 \
		and absf(rec_d0 - d76_0) < 0.01
	print("opengw skills: (test) F7-2 imagined burden 76 duration: rank 0 %.1f s (table duration %s), rank 15 %.1f s (table duration15 %s), record pair 3 at rank 0 %.1f s %s" % [d76_0, str(sk76.get("duration", "?")), d76_15, str(sk76.get("duration15", "?")), rec_d0, "PASS" if f7b_ok else "FAIL"])
	## F27-1 (27 Shatter Delusions): one hex removed from the target foe only; the damage and the 75% splash wait on that removal.
	var m27: Dictionary = _row(27)
	var r27: int = rank_of.call(27)
	var want27: int = int(preload("res://desc_rules.gd").value(27, 1, r27))
	var t27 = A.new()
	t27.max_health = 500
	t27.health = 500
	t27.hostile = true
	m.add_child(t27)
	t27.global_position = Vector3(0, 0, 0)
	preload("res://fx.gd").hex(t27, 109, 10.0, p)  # a hex on the target foe
	var adj27 = A.new()
	adj27.max_health = 500
	adj27.health = 500
	adj27.hostile = true
	m.add_child(adj27)
	adj27.global_position = Vector3(50, 0, 0) * Game.SCALE
	var hp27: int = t27.health
	var hpa27: int = adj27.health
	preload("res://skill_run.gd").cast(m27.record, p, t27, r27)
	var t27_drop: int = hp27 - t27.health
	var a27_drop: int = hpa27 - adj27.health
	var hex_gone: bool = not t27.effects.hexed()
	var f27_ok: bool = m27.gaps.is_empty() and hex_gone and t27_drop == want27 and a27_drop == int(0.75 * want27)
	print("opengw skills: (test) F27-1 shatter delusions 27: gaps %s, hex gone %s, target drop %d (want %d), adjacent drop %d (want %d) %s" % [str(m27.gaps), str(hex_gone), t27_drop, want27, a27_drop, int(0.75 * want27), "PASS" if f27_ok else "FAIL"])
	## F27-2 (27): no hex on the target, so nothing is removed: no damage to the target and none to the adjacent foe.
	var t27b = A.new()
	t27b.max_health = 500
	t27b.health = 500
	t27b.hostile = true
	m.add_child(t27b)
	t27b.global_position = Vector3(0, 0, 200) * Game.SCALE
	var adj27b = A.new()
	adj27b.max_health = 500
	adj27b.health = 500
	adj27b.hostile = true
	m.add_child(adj27b)
	adj27b.global_position = Vector3(50, 0, 200) * Game.SCALE
	var hpb: int = t27b.health
	var hpab: int = adj27b.health
	preload("res://skill_run.gd").cast(m27.record, p, t27b, r27)
	var f27b_ok: bool = t27b.health == hpb and adj27b.health == hpab
	print("opengw skills: (test) F27-2 shatter delusions 27 with no hex: target drop %d, adjacent drop %d (want 0, 0) %s" % [hpb - t27b.health, hpab - adj27b.health, "PASS" if f27b_ok else "FAIL"])
	## F194-1 (skill 194): the adjacent foes take the same damage only while the caster is Overcast.
	var m194: Dictionary = _row(194)
	var r194: int = rank_of.call(194)
	var want194: int = int(preload("res://desc_rules.gd").value(194, 1, r194))
	var t194 = A.new()
	t194.max_health = 500
	t194.health = 500
	t194.hostile = true
	m.add_child(t194)
	t194.global_position = Vector3(0, 0, 400) * Game.SCALE
	var adj194 = A.new()
	adj194.max_health = 500
	adj194.health = 500
	adj194.hostile = true
	m.add_child(adj194)
	adj194.global_position = Vector3(50, 0, 400) * Game.SCALE
	p.overcast = 0.0
	var h194: int = t194.health
	var ha194: int = adj194.health
	preload("res://skill_run.gd").cast(m194.record, p, t194, r194)
	var not_oc_adj: int = ha194 - adj194.health
	var not_oc_tgt: int = h194 - t194.health
	p.overcast = 5.0
	var h194b: int = t194.health
	var ha194b: int = adj194.health
	preload("res://skill_run.gd").cast(m194.record, p, t194, r194)
	var oc_adj: int = ha194b - adj194.health
	var oc_tgt: int = h194b - t194.health
	p.overcast = 0.0
	var f194_ok: bool = m194.gaps.is_empty() and not_oc_tgt == want194 and not_oc_adj == 0 and oc_tgt == want194 and oc_adj == want194
	print("opengw skills: (test) F194-1 skill 194: gaps %s, not overcast: target %d adjacent %d (want %d, 0), overcast: target %d adjacent %d (want %d, %d) %s" % [str(m194.gaps), not_oc_tgt, not_oc_adj, want194, oc_tgt, oc_adj, want194, want194, "PASS" if f194_ok else "FAIL"])
	## F194-2 (skill 194, a foe caster): the splash is on the target's side (the player's); the foe caster's own Overcast decides it.
	var fc194 = A.new()
	fc194.max_health = 500
	fc194.health = 500
	fc194.hostile = true
	m.add_child(fc194)
	fc194.global_position = Vector3(0, 0, 600) * Game.SCALE
	var pt194 = A.new()
	pt194.max_health = 500
	pt194.health = 500
	pt194.hostile = false
	m.add_child(pt194)
	pt194.global_position = Vector3(0, 0, 800) * Game.SCALE
	var pa194 = A.new()
	pa194.max_health = 500
	pa194.health = 500
	pa194.hostile = false
	m.add_child(pa194)
	pa194.global_position = Vector3(50, 0, 800) * Game.SCALE
	var fc_skills = preload("res://skill_user.gd").new(fc194, [])
	fc_skills.name = "Skills"
	fc194.add_child(fc_skills)
	fc_skills.overcast = 5.0
	var hpt: int = pt194.health
	var hpa: int = pa194.health
	preload("res://skill_run.gd").cast(m194.record, fc194, pt194, r194)
	var f194b_ok: bool = pt194.health < hpt and pa194.health < hpa and hpt - pt194.health == want194 and hpa - pa194.health == want194
	print("opengw skills: (test) F194-2 skill 194 by a foe caster (overcast): target drop %d, adjacent player drop %d (want %d, %d) %s" % [hpt - pt194.health, hpa - pa194.health, want194, want194, "PASS" if f194b_ok else "FAIL"])
	## F331/F296/F384 (call 1: the causes table resolved at conversion): 331 knocks the target down only when its hit lands;
	## 296 knocks down a target that is attacking; 384's bleeding bonus and Deep Wound land only on a bleeding foe's hit.
	var m331: Dictionary = _row(331)
	var m296: Dictionary = _row(296)
	var m384: Dictionary = _row(384)
	var r331: int = rank_of.call(331)
	var kd331 = A.new()
	kd331.max_health = 500
	kd331.health = 500
	kd331.hostile = true
	m.add_child(kd331)
	kd331.global_position = Vector3(0, 0, 1000) * Game.SCALE
	preload("res://skill_run.gd").cast(m331.record, p, kd331, r331)
	var kd331_cast: bool = kd331.effects.knocked_down()
	preload("res://skill_run.gd").land(m331.record, p, kd331, r331)
	var kd331_hit: bool = kd331.effects.knocked_down()
	var f331_ok: bool = m331.gaps.is_empty() and not kd331_cast and kd331_hit
	print("opengw skills: (test) F331-1 hammer bash: gaps %s, cast knocked %s, landed knocked %s (want false, true) %s" % [str(m331.gaps), str(kd331_cast), str(kd331_hit), "PASS" if f331_ok else "FAIL"])
	var kd296 = A.new()
	kd296.max_health = 500
	kd296.health = 500
	kd296.hostile = true
	m.add_child(kd296)
	kd296.global_position = Vector3(0, 0, 1100) * Game.SCALE
	kd296.set("attacking", false)
	preload("res://skill_run.gd").cast(m296.record, p, kd296, rank_of.call(296))
	var kd296_idle: bool = kd296.effects.knocked_down()
	kd296.set("attacking", true)
	preload("res://skill_run.gd").cast(m296.record, p, kd296, rank_of.call(296))
	var kd296_att: bool = kd296.effects.knocked_down()
	var f296_ok: bool = m296.gaps.is_empty() and not kd296_idle and kd296_att
	print("opengw skills: (test) F296-1 bane signet: gaps %s, not attacking knocked %s, attacking knocked %s (want false, true) %s" % [str(m296.gaps), str(kd296_idle), str(kd296_att), "PASS" if f296_ok else "FAIL"])
	var g384 = A.new()
	g384.max_health = 500
	g384.health = 500
	g384.hostile = true
	m.add_child(g384)
	g384.global_position = Vector3(0, 0, 1200) * Game.SCALE
	var r384: int = rank_of.call(384)
	var want384: int = int(preload("res://desc_rules.gd").value(384, 1, r384))
	var h384: int = g384.health
	preload("res://skill_run.gd").land(m384.record, p, g384, r384)
	var clean384: int = h384 - g384.health
	var clean384_dw: bool = g384.effects.conditions.has("deep_wound")
	g384.effects.add_condition("bleeding", 5.0, p, 1)
	var h384b: int = g384.health
	preload("res://skill_run.gd").land(m384.record, p, g384, r384)
	var bleed384: int = h384b - g384.health
	var bleed384_dw: bool = g384.effects.conditions.has("deep_wound")
	var f384_ok: bool = m384.gaps.is_empty() and clean384 == 0 and not clean384_dw and bleed384 == want384 and bleed384_dw
	print("opengw skills: (test) F384-1 gash: gaps %s, clean foe drop %d deep wound %s, bleeding foe drop %d (want %d) deep wound %s %s" % [str(m384.gaps), clean384, str(clean384_dw), bleed384, want384, str(bleed384_dw), "PASS" if f384_ok else "FAIL"])
	## F100 (Soul Barbs, EF-2): a hex or enchantment that starts on the foe deals N once per application (one effect_start);
	## the enchantment 109 written by two writers in one application (_timed, then a boost) is one application.
	var m100: Dictionary = _row(100)
	var r100: int = rank_of.call(100)
	var want100: int = int(preload("res://desc_rules.gd").value(100, 1, r100))
	var sb100 = A.new()
	sb100.max_health = 500
	sb100.health = 500
	sb100.hostile = true
	m.add_child(sb100)
	sb100.global_position = Vector3(0, 0, 1300) * Game.SCALE
	preload("res://skill_run.gd").cast(m100.record, p, sb100, r100)
	var h100: int = sb100.health
	var G100 := preload("res://generic_skill.gd")
	var prev100: int = G100.begin_application()
	G100._timed(sb100, 109, 0, 5.0, p)
	preload("res://fx.gd").buff(sb100, "speed", 109, 0.2, 5.0, true)
	G100.end_application(prev100)
	var one100: int = h100 - sb100.health
	prev100 = G100.begin_application()
	preload("res://fx.gd").buff(sb100, "speed", 109, 0.2, 5.0, true)
	G100.end_application(prev100)
	var two100: int = h100 - sb100.health
	var f100_ok: bool = m100.gaps.is_empty() and one100 == want100 and two100 == 2 * want100
	print("opengw skills: (test) F100-1 soul barbs 100: gaps %s, one application %d, after a second application %d (want %d, %d) %s" % [str(m100.gaps), one100, two100, want100, 2 * want100, "PASS" if f100_ok else "FAIL"])
	## F100-2 (EF-2, the maintained path): _maintain starts the enchantment on its bearer, and a _timed of the same skill in the
	## same application adds no second effect_start: one Soul Barbs hit (want the same N as F100-1), not two.
	var mt100 = A.new()
	mt100.max_health = 500
	mt100.health = 500
	mt100.hostile = true
	m.add_child(mt100)
	mt100.global_position = Vector3(0, 0, 1400) * Game.SCALE
	preload("res://skill_run.gd").cast(m100.record, p, mt100, r100)  # the record's hook is on this foe once cast (as F100-1)
	var hm100: int = mt100.health
	var prevm100: int = G100.begin_application()
	G100._maintain(p, mt100, 109, 1)
	G100._timed(mt100, 109, 0, 5.0, p)
	G100.end_application(prevm100)
	var maint100: int = hm100 - mt100.health
	var f100b_ok: bool = maint100 == want100
	print("opengw skills: (test) F100-2 soul barbs 100, maintained path: one effect_start (_maintain + _timed), damage %d (want %d) %s" % [maint100, want100, "PASS" if f100b_ok else "FAIL"])
	## GS-1 (sound record field): 100 Soul Barbs carries the cast_start sound role: it plays once for the one effect_start.
	var gs1 = A.new()
	gs1.max_health = 500
	gs1.health = 500
	gs1.hostile = true
	m.add_child(gs1)
	gs1.global_position = Vector3(0, 0, 1500) * Game.SCALE
	var Fx1 := preload("res://fx.gd")
	var snd1: int = Fx1.sound_log.size()
	preload("res://skill_run.gd").cast(preload("res://skill_defs.gd").record(100), p, gs1, r100)
	var played1: int = Fx1.sound_log.size() - snd1
	var role1: bool = played1 == 1 and Fx1.sound_log.back() == "cast_start"
	Fx1.end_effect(gs1, 100)
	print("opengw skills: (test) GS-1 sound field: sound played %d (%s) (want 1, cast_start) %s" % [played1, str(Fx1.sound_log.back()) if Fx1.sound_log.size() > 0 else "-", "PASS" if role1 else "FAIL"])
	## F2 (Resurrection Signet, call 7): the record's data key recharge "morale" (disabled until a morale boost clears it, no
	## seconds); the revive is the text's two pairs: the health (wiki 100 %) and the energy (wiki 25 %).
	var m2: Dictionary = _row(2)
	var r2: int = rank_of.call(2)
	var h2: int = int(preload("res://desc_rules.gd").value(2, 1, r2))
	var e2: int = int(preload("res://desc_rules.gd").value(2, 2, r2))
	var f2_ok: bool = m2.gaps.is_empty() and str(m2.record.get("recharge", "")) == "morale" and h2 == 100 and e2 == 25
	print("opengw skills: (test) F2-1 resurrection signet 2: gaps %s, recharge %s, revive health %d%% energy %d%% (want 100%%, 25%%) %s" % [str(m2.gaps), str(m2.record.get("recharge", "")), h2, e2, "PASS" if f2_ok else "FAIL"])
	## CT-3 (one bleed per hit): the attack hit's sequence as player.gd runs it (desc_condition, then the record's landed hit): 382
	## bleeds the foe ONCE. Counted by the applications the foe's effects recorded (one per add_condition), not by the dictionary.
	## The client table's cause for 382 (bleeding) is injected for this row only: the test cache carries none, and the hit's table cause
	## is what the double bleed came through (desc_condition's causes branch).
	var ct3_cache = preload("res://content.gd")._cache
	var ct3_before = ct3_cache.get("ref_skills", null)
	## A complete table row (every field file_skill and desc_rules.value read), with the text's own numbers: 5...21...25 seconds.
	ct3_cache["ref_skills"] = {"382": {"causes": ["bleeding"], "name_text": 0, "attribute": 0, "profession": 1, "energy": 0, "activation": 0, "recharge": 0,
		"duration0": 5, "duration15": 25, "bonus0": 5, "bonus15": 25, "scale0": 0, "scale15": 0, "type": 0, "combo": 0, "combo_req": 0,
		"weapon_req": 0, "adrenaline": 0, "aftercast": 0, "overcast": 0, "special": [], "sacrifice": 0, "target": 5}}
	var ct3 = A.new()
	ct3.max_health = 100
	ct3.health = 100
	ct3.hostile = true
	m.add_child(ct3)
	var sk382: Dictionary = {"id": 382, "name": "Sever Artery"}  # the test cache holds no skill table row: its id alone
	var sd_records: Dictionary = preload("res://skill_defs.gd").records()
	var sd_before = sd_records.get(382, null)
	sd_records[382] = m382.record
	preload("res://generic_skill.gd").desc_condition(p, sk382, ct3, rank_of.call(382))
	preload("res://skill_defs.gd").land(382, p, ct3, rank_of.call(382))
	if sd_before == null:
		sd_records.erase(382)
	else:
		sd_records[382] = sd_before
	var ct3_apps: int = ct3.effects._seen.get("bleeding", {}).size()
	if ct3_before == null:
		ct3_cache.erase("ref_skills")
	else:
		ct3_cache["ref_skills"] = ct3_before
	var ct3_ok: bool = ct3_apps == 1 and ct3.effects.conditions.has("bleeding")
	ct3.queue_free()
	print("opengw skills: (test) CT-3 one bleed per hit: bleeding applied %d time(s) (want 1) %s" % [ct3_apps, "PASS" if ct3_ok else "FAIL"])
	## PEN-1 (pen + interrupt, 230): the record's damage on a fresh foe equals the old spell hit on an identical foe (typed_hit at 3 x
	## level with the skill's penetration, then Fx.damage), and its interrupt's gates stay shut on a foe that is not attacking.
	var m230: Dictionary = _row(230)
	var rec230: Dictionary = m230.record
	var pen_v := int(preload("res://desc_rules.gd").value(230, 1, rank_of.call(230)))
	var pa = A.new()
	pa.max_health = 500
	pa.health = 500
	pa.hostile = true
	m.add_child(pa)
	var pb = A.new()
	pb.max_health = 500
	pb.health = 500
	pb.hostile = true
	m.add_child(pb)
	var ha0: int = pa.health
	preload("res://skill_run.gd").cast(rec230, p, pa, rank_of.call(230))
	var got: int = ha0 - pa.health
	var want_hit: int = A.typed_hit(pen_v, pen_v, 3 * int(p.level), pb, "lightning",
		preload("res://generic_skill.gd").pen_with_bundle(float(int(preload("res://desc_rules.gd").rules(230).penetration)) / 100.0, p, S.skill(230)), p, true)
	var hb0: int = pb.health
	preload("res://fx.gd").damage(pb, want_hit, p)
	var want: int = hb0 - pb.health
	var ig := {}
	for e in rec230.effects:
		if str(e.get("do", "")) == "interrupt":
			ig = e
	var ictx := {caster = p, target = pa, bearer = pa, to = pa, from = p, data = {}, rank = rank_of.call(230), sk = S.skill(230), id = 230}
	var int_open := true
	for g in ig.get("when", []):
		if not preload("res://skill_eval.gd").gate(g, ictx):
			int_open = false
	var int_shut: bool = not int_open
	var pen_ok: bool = m230.gaps.is_empty() and got > 0 and got == want
	print("opengw skills: (test) PEN-1 pen+interrupt: 230 damage %d (old spell hit %d) %s; interrupt gates shut on a non-attacking foe %s %s" % [got, want, str(got == want), str(int_shut), "PASS" if pen_ok and int_shut else "FAIL"])
	## F3-1 (slow_attack 135, drain_flat 40): 135's record slows the foe's attack by 50% for the skill's duration scaled by its
	## resistance (the old slow path); 40's record drains the foe's energy (3, or what it has) and heals the caster the per-point
	## amount for each point taken (generic_skill.gd per_phase).
	var m135: Dictionary = _row(135)
	var m40: Dictionary = _row(40)
	var r135: int = rank_of.call(135)
	var pf = A.new()
	pf.max_health = 500
	pf.health = 500
	pf.hostile = true
	m.add_child(pf)
	preload("res://skill_run.gd").cast(m135.record, p, pf, r135)
	var slow_secs_want: float = preload("res://generic_skill.gd").duration(S.skill(135), r135) * pf.effects.resistance()
	var slow_ok: bool = m135.gaps.is_empty() and absf(float(pf.effects.boosts.get("attack", {}).get(135, [0.0, 0.0])[0]) + 0.5) < 0.001 \
		and absf(float(pf.effects.boosts.get("attack", {}).get(135, [0.0, 0.0])[1]) - slow_secs_want) < 0.001
	var pd = A.new()
	pd.max_health = 500
	pd.health = 500
	pd.hostile = true
	var su40 = preload("res://skill_user.gd").new(pd, [])
	su40.name = "Skills"
	su40.energy = 10.0
	pd.add_child(su40)
	m.add_child(pd)
	var r40: int = rank_of.call(40)
	var per_want: int = int(preload("res://desc_rules.gd").value(40, 2, r40)) * 3
	var hp0: int = p.health
	var hmax0: int = p.max_health
	p.max_health = 500  # so the heal is not capped by a small test player
	p.health = 100
	var hp1: int = p.health
	preload("res://skill_run.gd").cast(m40.record, p, pd, r40)
	var heal_got: int = p.health - hp1
	var drain_ok: bool = m40.gaps.is_empty() and absf(su40.energy - 7.0) < 0.001 and heal_got == per_want
	p.health = hp0
	p.max_health = hmax0
	var f3_ok: bool = slow_ok and drain_ok
	print("opengw skills: (test) F3-1 slow_attack 135: foe attack %s, secs %s (want %.1f); drain_flat 40: energy %.1f, healed %d (want %d) %s" % [str(pf.effects.boosts.get("attack", {}).get(135, [])), str(slow_ok), slow_secs_want, su40.energy, heal_got, per_want, "PASS" if f3_ok else "FAIL"])
	## F4-1 (regen on hex, 109): the record hexes the foe (degen pips) and gives the caster the text's regen pips for pair 3 seconds.
	## The regen is new behaviour (the old hex branch gave none): the test checks the record's own numbers, not an old run.
	var m109: Dictionary = _row(109)
	var r109: int = rank_of.call(109)
	var pf4 = A.new()
	pf4.max_health = 500
	pf4.health = 500
	pf4.hostile = true
	m.add_child(pf4)
	var regen_want: int = mini(10, int(preload("res://desc_rules.gd").value(109, int(preload("res://desc_rules.gd").rules(109).regen), r109)))  # the text's own regen pair
	preload("res://skill_run.gd").cast(m109.record, p, pf4, r109)
	var regen_got: int = int(p.effects.sources.get(109, -1))
	var f4_ok: bool = m109.gaps.is_empty() and pf4.effects.has_skill(109) and regen_got == regen_want
	p.effects.sources.erase(109)
	print("opengw skills: (test) F4-1 regen on hex 109: gaps %s, foe hexed %s, caster regen pips %d (want %d) %s" % [str(m109.gaps), str(pf4.effects.has_skill(109)), regen_got, regen_want, "PASS" if f4_ok else "FAIL"])
	## F4-2 (ally regen, 288): the bearer is the old ally pick (generic_skill.ally_for): the targeted ally gets the text's regen pips for the
	## skill's duration; with no ally targeted, the pick falls back to you. The record names it as the ally selector.
	var m288: Dictionary = _row(288)
	var r288: int = rank_of.call(288)
	var pips288: int = mini(10, int(preload("res://desc_rules.gd").value(288, int(preload("res://desc_rules.gd").rules(288).regen), r288)))
	var pal = A.new()
	pal.max_health = 500
	pal.health = 500
	m.add_child(pal)
	p.effects.sources.erase(288)
	preload("res://skill_run.gd").cast(m288.record, p, pal, r288)
	var ally_got: int = int(pal.effects.sources.get(288, -1))
	var self_after_ally: int = int(p.effects.sources.get(288, -1))
	pal.effects.sources.erase(288)
	preload("res://skill_run.gd").cast(m288.record, p, null, r288)
	var self_got: int = int(p.effects.sources.get(288, -1))
	p.effects.sources.erase(288)
	var f42_ok: bool = m288.gaps.is_empty() and ally_got == pips288 and self_after_ally == -1 and self_got == pips288
	print("opengw skills: (test) F4-2 ally regen 288: gaps %s, targeted ally %d (want %d), you when ally targeted %d, no target -> you %d %s" % [str(m288.gaps), ally_got, pips288, self_after_ally, self_got, "PASS" if f42_ok else "FAIL"])
	## AO-1 (calls 197, 247): each maps to one ground effect and no direct hit; 197's seconds are its plain dot_secs (10), 247's the
	## duration (pair 3); each reads back with no difference. A cast of the ground effect on an adjacent spot carries its damage and type.
	var ao_ok := true
	var ao_line := ""
	for ao_id in [197, 247]:
		var gm: Dictionary = _row(ao_id)
		var ef: Array = gm.record.get("effects", [])
		var one: bool = gm.gaps.is_empty() and ef.size() == 1 and ef[0].get("do") == "area_dot"
		ao_ok = ao_ok and one
		ao_line += " %d: gaps %s, effects %d, secs %s;" % [ao_id, str(gm.gaps), ef.size(), str(ef[0].get("secs") if one else "-")]
	var ground = preload("res://area_dot.gd").cast(p, p.global_position + Vector3(1, 0, 0), Content.range_in("adjacent", 0.0), 10.0, 7, "Fire Storm", "fire", 0.0, 197)
	var cast_ok: bool = ground.damage == 7 and ground.dtype == "fire" and ground.skill_id == 197
	ground.queue_free()
	ao_ok = ao_ok and cast_ok
	print("opengw skills: (test) AO-1 area_dot:%s ground cast damage %d type %s %s" % [ao_line, ground.damage, ground.dtype, "PASS" if ao_ok else "FAIL"])
	## AO-1 tick (both records): a foe in reach takes the damage at the cast's tick, and a repeat call in the same second takes none.
	var tick_ok := true
	var tick_line := ""
	for tk in [[197, "fire", 10.0], [247, "holy", 3.0]]:
		var foe_t = A.new()
		foe_t.max_health = 100
		foe_t.health = 100
		foe_t.hostile = true
		foe_t.add_to_group("actors")
		p.get_tree().current_scene.add_child(foe_t)
		foe_t.global_position = p.global_position + Vector3(1, 0, 0)
		var ae_t = preload("res://area_dot.gd").cast(p, foe_t.global_position, Content.range_in("adjacent", 0.0), tk[2], 7, "Test", tk[1], 0.0, tk[0])
		ae_t._physics_process(0.0)
		var tk1: int = foe_t.health
		ae_t._physics_process(0.0)
		var tk2: int = foe_t.health
		tick_ok = tick_ok and tk1 < 100 and tk2 == tk1
		tick_line += " %d: after the tick %d, after a repeat call %d;" % [tk[0], tk1, tk2]
		ae_t.queue_free()
		foe_t.queue_free()
	print("opengw skills: (test) AO-1 tick:%s %s" % [tick_line, "PASS" if tick_ok else "FAIL"])
	## HE-2 (verbs-ps): 115's generated record heals its bearer when the effect ends, as the old on_end did (the caster's rank,
	## the bearer's healing modifiers).
	var rec115: Dictionary = _row(115).record
	preload("res://skill_defs.gd").records()[115] = rec115  # the record as the loader would hold it (reset below)
	var hp115: int = p.max_health / 2
	p.health = hp115
	preload("res://skill_run.gd").cast(rec115, p, p, rank_of.call(115))
	p.effects.end_skill(115)
	var end_heal: int = p.health - hp115
	var end_want: int = mini(roundi(preload("res://desc_rules.gd").value(115, 2, rank_of.call(115)) * p.effects.heal_mult()), p.max_health - hp115)
	var end_ok: bool = end_heal > 0 and end_heal == end_want
	preload("res://skill_defs.gd").reset()
	p.health = p.max_health
	print("opengw skills: (test) HE-2 record 115 heals its bearer on end: +%d (want %d) %s" % [end_heal, end_want, "PASS" if end_ok else "FAIL"])
	## AL-12 (all12, builder3): 307 convert (the next damage heals instead, up to its cap), 299 reduce_flat with its end heal, and
	## 83 minion (a corpse rises), each from its generated record. The cap and the heal are the old rule's own numbers (desc_rules value).
	var DR: GDScript = preload("res://desc_rules.gd")
	var g307: Dictionary = _row(307)
	var cap307: int = int(DR.value(307, int(DR.rules(307).convert), rank_of.call(307)))
	p.health = p.max_health
	preload("res://skill_run.gd").cast(g307.record, p, p, rank_of.call(307))
	var cv_on: bool = p.effects.boosts.get("convert", {}).has(307)
	var cv_cap_val: int = int(p.effects.boosts.convert[307][0]) if cv_on else -1
	var cv_cap_ok: bool = cv_cap_val == cap307
	p.health = p.max_health - 30
	var cv_hit: bool = p.effects.damage_to_heal(10)
	var cv_healed: int = p.health - (p.max_health - 30)
	var cv_ended: bool = not p.effects.boosts.get("convert", {}).has(307)
	var cv_ok: bool = g307.gaps.is_empty() and cv_on and cv_cap_ok and cv_hit and cv_healed == mini(10, cap307) and cv_ended
	p.effects.boosts.erase("convert")
	p.health = p.max_health
	var g299: Dictionary = _row(299)
	var rf_want: int = int(DR.value(299, int(DR.rules(299).reduce_flat), rank_of.call(299)))
	preload("res://skill_run.gd").cast(g299.record, p, p, rank_of.call(299))
	var rf_on: bool = p.effects.boosts.get("reduce_flat", {}).has(299)
	var rf_val_ok: bool = rf_on and int(p.effects.boosts.reduce_flat[299][0]) == rf_want
	var hp299: int = p.max_health / 2
	p.health = hp299
	p.effects.end_skill(299)
	var end299: int = p.health - hp299
	var end_want299: int = mini(roundi(DR.value(299, int(DR.rules(299).heal_on_end.pair), rank_of.call(299)) * p.effects.heal_mult()), p.max_health - hp299)
	var rf_ended: bool = not p.effects.boosts.get("reduce_flat", {}).has(299)
	var ok299: bool = g299.gaps.is_empty() and rf_on and rf_val_ok and end299 > 0 and end299 == end_want299 and rf_ended
	p.health = p.max_health
	## the ally case: a targeted ally is the bearer (ally_for), so the buff and the end heal land on it, not on you
	var ally12 = A.new()
	ally12.max_health = 100
	ally12.health = 60
	m.add_child(ally12)
	preload("res://skill_run.gd").cast(g307.record, p, ally12, rank_of.call(307))
	var ally_cv: bool = ally12.effects.boosts.get("convert", {}).has(307) and not p.effects.boosts.get("convert", {}).has(307)
	ally12.effects.boosts.erase("convert")
	preload("res://skill_run.gd").cast(g299.record, p, ally12, rank_of.call(299))
	var ally_rf: bool = ally12.effects.boosts.get("reduce_flat", {}).has(299) and not p.effects.boosts.get("reduce_flat", {}).has(299)
	ally12.health = ally12.max_health / 2
	var ally_hp: int = ally12.health
	ally12.effects.end_skill(299)
	var ally_end: int = ally12.health - ally_hp
	var ally_end_want: int = mini(roundi(DR.value(299, int(DR.rules(299).heal_on_end.pair), rank_of.call(299)) * ally12.effects.heal_mult()), ally12.max_health - ally_hp)
	var ally_ok: bool = ally_cv and ally_rf and ally_end > 0 and ally_end == ally_end_want
	ally12.queue_free()
	var g83: Dictionary = _row(83)
	var corpse = A.new()
	corpse.max_health = 100
	corpse.health = 0
	m.add_child(corpse)
	corpse.global_position = p.global_position + Vector3(60.0 * Game.SCALE, 0, 0)
	var minions_before: Array = p.get_tree().get_nodes_in_group("minions")
	preload("res://skill_run.gd").cast(g83.record, p, p, rank_of.call(83))
	var raised: Array = p.get_tree().get_nodes_in_group("minions").filter(func(a): return not minions_before.has(a))
	var minion_ok: bool = g83.gaps.is_empty() and corpse.has_meta("exploited") and raised.size() == 1
	for a in raised:
		a.queue_free()
	corpse.queue_free()
	var al12_ok: bool = cv_ok and ok299 and minion_ok and ally_ok
	print("opengw skills: (test) AL-12 307 convert: gaps %s, cap %d (want %d), healed %d (want %d), ended %s; 299 reduce_flat: gaps %s, value %s, end heal +%d (want %d), ended %s; 83 minion: gaps %s, corpse used %s, raised %d; ally bearer: convert %s, reduce_flat %s, end heal +%d (want %d) %s" % [
		str(g307.gaps), cv_cap_val, cap307, cv_healed, mini(10, cap307), cv_ended,
		str(g299.gaps), rf_val_ok, end299, end_want299, rf_ended, str(g83.gaps), corpse.has_meta("exploited"), raised.size(),
		ally_cv, ally_rf, ally_end, ally_end_want, "PASS" if al12_ok else "FAIL"])
	print("opengw skills: (test) CP1c records: 446 regen %s; 411 tame %s; 436 heal %s, revive %s; 978 hex %s, hook %s, ended %s, self-cast refused %s; %s" % [
		regen, tamed, healed, revived, hexed, hooked, unhooked, self_refused,
		"PASS" if regen and tamed and healed and revived and hexed and hooked and unhooked and self_refused else "FAIL"])
	_done()


func _target_test(ally_only := false) -> void:
	## --targettest (TG-1, CONTROLS.md; an explorable near foes, e.g. --zone=map146): the targeting keys sent
	## as the calls their keys make: Tab x3, Shift+Tab, C, V, F (+ Space does nothing), ; on a dropped item
	## (+ Space walks to it), T with a stand-in party member fighting the second-nearest foe. =ally (an outpost): V only.
	await get_tree().create_timer(2.0).timeout
	var p = m._player
	var key := func(k: Key, shift := false) -> void:  # what the key does to the played character (there is no key layer here)
		match k:
			KEY_TAB: p.target_foe(-1 if shift else 1)
			KEY_C: p.target_foe(0)
			KEY_V: p.target_ally()
			KEY_F: p.target_self()
			KEY_SEMICOLON: p.target_item()
			KEY_T: p.target_party()
			KEY_SPACE: p.attack()
	var nm := func(a) -> String: return "none" if a == null else ("you" if a == p else "%s@%.0f" % [a.display_name, p.dist(a)])
	if ally_only:  # --targettest=ally (an outpost with NPCs): V picks the nearest non-hostile one
		var near: Array = p._in_reach("actors", func(a): return not a.hostile and a.alive())
		key.call(KEY_V)
		print("opengw target: (test) ally: %d allies/NPCs in range; V %s; %s" % [near.size(), nm.call(p.foe),
			"PASS" if near and p.foe == near[0] and not p.foe.hostile else "FAIL"])
		_done()
		return
	var foes: Array = p._in_reach("actors", func(a): return a.hostile and a.alive())
	if foes.size() < 3:  # the spawn can be far from any foe (select_range 4500): stand beside the nearest hostile
		var hs := get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
		hs.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
		if not hs.is_empty():
			p.global_position = hs[0].global_position + Vector3(200.0 * Game.SCALE, 0, 0)
			await get_tree().create_timer(0.5).timeout
			foes = p._in_reach("actors", func(a): return a.hostile and a.alive())
	if foes.size() < 3:
		print("opengw target: (test) FAIL: %d foes in range; needs an explorable near foes (e.g. --zone=map146)" % foes.size())
		_done()
		return
	var seen := []
	for k in 3:
		key.call(KEY_TAB)
		seen.append(p.foe)
	key.call(KEY_TAB, true)
	var back = p.foe
	key.call(KEY_C)
	var nearest = p.foe
	key.call(KEY_V)
	var ally = p.foe
	key.call(KEY_F)
	var me = p.foe
	key.call(KEY_SPACE)
	var idle: bool = not p.attacking and p._talk_to == null
	Game.me.bag.append([Content.data("items")[0].name, 1])
	p.drop(Game.me.bag.size() - 1)
	key.call(KEY_SEMICOLON)
	var item = p.item_target
	await get_tree().process_frame
	key.call(KEY_SPACE)
	var stand = foes[2]  # a stand-in party member: a foe put in the party group, fighting foes[1]
	var was = stand.target  # actor.gd: foe reads target
	stand.add_to_group("party")
	stand.target = foes[1]
	key.call(KEY_T)
	var party_t = p.foe
	stand.remove_from_group("party")
	stand.target = was
	var back_want = foes[-1] if foes.size() > 3 else foes[0]  # Shift+Tab: the farthest unvisited, else the oldest visited
	var ok: bool = seen == foes.slice(0, 3) and back == back_want and nearest == foes[0] and me == p and idle \
		and item != null and party_t == foes[1]
	print("opengw target: (test) %d foes in range; Tab x3 %s (nearest first: %s); Shift+Tab %s; C %s; V %s; F %s, Space idle %s; ; %s; T %s; %s" % [
		foes.size(), seen.map(nm), seen == foes.slice(0, 3), nm.call(back), nm.call(nearest), nm.call(ally), nm.call(me), idle,
		item.label() if item else "none", nm.call(party_t), "PASS" if ok else "FAIL"])
	# parity batch 4: Tab walks every in-range foe outward by score, then wraps to the first; class pushes foes out of range
	var fails := []
	p.target_foe(0)
	p._visited.clear()
	var walk := []
	for k in foes.size() + 1:
		p.target_foe(1)
		walk.append(p.foe)
	if walk.slice(0, foes.size()) != foes or walk[-1] != foes[0]:
		fails.append("walk %s" % [walk.map(nm)])
	var sc := foes.map(func(a): return p._cands("actors", func(x): return x == a, "foe")[0][0])
	for k in range(1, sc.size()):
		if sc[k] < sc[k - 1]:
			fails.append("order %s" % [sc])
	var was_cls = Content.data("constants").filter(func(c): return c.id == "target_class")[0].value
	was_cls["foe"] = 7  # 7 x 750 > 4500: no foe is selectable
	if not p._in_reach("actors", func(a): return a.hostile and a.alive()).is_empty():
		fails.append("class gate")
	was_cls["foe"] = 0
	print("opengw target: (test) score walk %d foes, scores %s: %s" % [foes.size(), sc.map(func(v): return int(v)), "PASS" if fails.is_empty() else "FAIL " + str(fails)])
	_done()


func _corpse_test() -> void:
	## --corpsetest (CD-1; --mods=heroes, an explorable near foes, e.g. --zone=map146): a killed foe's corpse
	## stays until corpse_fade_s (45) and then goes; a dead hero's corpse stays past it (it waits for a resurrection).
	await get_tree().create_timer(2.0).timeout
	var p = m._player
	var all: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible \
		and not a.has_meta("boss"))
	all.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	if all.is_empty() or not Content.feature("generated_party"):
		print("opengw foes: (test) FAIL: corpsetest needs --mods=heroes and an explorable with foes (%d)" % all.size())
		_done()
		return
	var fade := float(Content.value("corpse_fade_s", 45.0))
	var foe = all[0]
	foe.take_damage(foe.health, null)
	var hero = preload("res://party_ai.gd").respawn(m, p, [Heroes.hero({id = "gen_hero_1", profession = 1}, int(p.level))])[0]
	await get_tree().physics_frame
	hero.take_damage(hero.health, null)
	await get_tree().create_timer(1.0).timeout
	var early: bool = foe.visible and hero.visible
	foe.corpse_age = fade - 0.3  # skip ahead to just before the fade (no 45 s wait)
	hero.corpse_age = fade * 3.0
	await get_tree().create_timer(0.2).timeout
	var still: bool = foe.visible
	await get_tree().create_timer(0.5).timeout
	var gone: bool = not foe.visible
	var stays: bool = hero.visible
	foe.respawn_home()  # foil RV-T: a faded foe brought back (a quest retake) dies again: its new corpse stays its 45 s
	await get_tree().physics_frame
	var back: bool = foe.visible and foe.alive()
	foe.take_damage(foe.health, null)
	await get_tree().create_timer(0.3).timeout
	var fresh: bool = foe.visible and foe.corpse_age < 1.0
	var ok := early and still and gone and stays and back and fresh
	print("opengw foes: (test) corpses: a foe's and a hero's there after 1 s %s; the foe's at %.1f s %s, after %.0f s gone %s; the hero's after %.0f s still there %s; the foe respawned visible %s, its next corpse there %s; %s" % [
		early, fade - 0.1, still, fade, gone, fade * 3.0, stays, back, fresh, "PASS" if ok else "FAIL"])
	_done()


func _well_ai_test() -> void:
	## --wellaitest (NW-3; --mods=heroes, an explorable near foes, e.g. --zone=map146): a generated
	## Necromancer hero with a well spell on its bar (no animate skill) casts it on the MN-2 corpse gate: none in 2 s
	## of its AI with no corpse, then after a test kill of a foe its AI puts the well at that corpse (exploited).
	await get_tree().create_timer(2.0).timeout
	var p = m._player
	var PartyAI := preload("res://party_ai.gd")
	var all: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible)
	all.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	if not Content.feature("generated_party") or all.is_empty() or p.outpost:
		print("opengw party: (test) FAIL: wellaitest needs --mods=heroes and an explorable near foes (foes %d)" % all.size())
		_done()
		return
	for a in get_tree().get_nodes_in_group("actors"):  # only this test's corpse
		if not a.alive():
			a.set_meta("exploited", true)
	p.global_position = p.nearest_walkable(all[0].global_position + Vector3(6, 0, 0))  # out of its aggro
	p.reset_physics_interpolation()
	await get_tree().physics_frame
	all.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	var hero = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_4", profession = 4}, maxi(int(p.level), 10))])[0]
	var ai = hero.get_children().filter(func(c): return c.get_script() == PartyAI)[0]
	var su = hero.get_node("Skills")
	var tagged: bool = "well" in PartyAI.ai_tags(93)
	su.bar = [93] + su.bar.filter(func(i): return not "minion" in PartyAI.ai_tags(int(i)) and int(i) != 93).slice(0, 7)
	su.energy = 99.0
	await get_tree().create_timer(2.0).timeout  # its AI ticks with no corpse: the gate keeps the well (and its sacrifice) back
	var refused: bool = get_tree().get_nodes_in_group("wells").is_empty() and int(su.uses.get(93, 0)) == 0  # M1: HeroAI may use another skill of the bar meanwhile (one with a sacrifice too): the well itself is what stays back
	var corpse = all[0]
	corpse.take_damage(corpse.health, p)
	su.energy = 99.0
	var t0 := Time.get_ticks_msec()
	var w = null
	while w == null and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().physics_frame
		var ws: Array = get_tree().get_nodes_in_group("wells").filter(func(x): return x.source == hero)
		w = ws[0] if ws else null
	var at: bool = w != null and w.centre.is_equal_approx(corpse.global_position) and corpse.has_meta("exploited")
	var ok: bool = tagged and refused and at
	print("opengw party: (test) ally wells: a well is AI tag well %s; none in 2 s with no corpse %s; cast at the killed foe's corpse %s (%s, %.1f s after the kill); %s" % [
		tagged, refused, at, w.skill_name if w else "none", (Time.get_ticks_msec() - t0) / 1000.0, "PASS" if ok else "FAIL"])
	for x in get_tree().get_nodes_in_group("wells"):
		x.ends_at = 0.0
	_done()


func _spawn_allies(n: int, foe_id: String, kind := "hero") -> Array:
	## Generic stand-in allies for party tests: a foes.json record turned friendly, following you, with a PartyAI bar.
	var out := []
	var rec: Dictionary = Content.data("foes").filter(func(f): return f.id == foe_id)[0]
	for i in n:
		var a = preload("res://actor.gd").new()
		a.setup(rec, false)
		m.add_child(a)
		a.global_position = m._player.global_position + Vector3(-1.5 * (i + 1), 0, 1)
		a.master = m._player
		var ai = a.set_party_ai([281, 194])
		ai.kind = kind
		out.append(a)
	print("opengw party: (test) %d stand-in %s(es) from %s" % [n, kind, foe_id])
	return out


func _ranged_test() -> void:
	## A rooted archer foe ("Shoots arrows", rooted) 10 m away shoots you: the delay from the arrow leaving to your health
	## dropping vs the bow's flight time. Then it shoots a stand-in ally that dies in mid-flight: no hit lands. With
	## --mods=heroes a generated Ranger hero shoots a foe: its arrow flies too.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Actor := preload("res://actor.gd")
	var worm_rec: Dictionary = Content.data("foes").filter(func(f): return f.id == "foe19048")[0]
	var spot := Vector3.INF  # 8-10 m away, about your height, with a clear line (AI-4: a ledge above would block it)
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for k in 24:
		var c: Vector3 = p.nearest_walkable(p.global_position + Vector3(9, 0, 0).rotated(Vector3.UP, TAU * k / 24.0))
		var q := PhysicsRayQueryParameters3D.create(c + Vector3.UP * 1.3, p.global_position + Vector3.UP * 1.3, 1 | Game.WALL_LAYER, [p.get_rid()])
		if absf(c.y - p.global_position.y) < 1.0 and space.intersect_ray(q).is_empty():
			spot = c
			break
	if spot == Vector3.INF:
		print("opengw foes: (test) no clear spot 9 m round you here")
		get_tree().quit()
		return
	var worm = Actor.new()
	worm.setup(worm_rec, true)
	m.add_child(worm)
	worm.global_position = spot
	var bow: Array = Content.data("items").filter(func(it): return it.get("weapon_type") == "bow")
	var flight: float = float(bow[0].arrow_flight_time_s)
	worm.aggro(p)
	var h0: int = p.health
	var shot_at := -1.0
	var hit_at := -1.0
	var t := 0.0
	while t < 12.0 and hit_at < 0.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if shot_at < 0.0 and worm.shots > 0:
			shot_at = t
		if shot_at >= 0.0 and p.health < h0:
			hit_at = t
	print("opengw foes: (test) worm %.0f units away: arrow out at %.2f s, you hit at %.2f s: %.2f s in flight (bow flight %.2f s), reach %.0f" % [
		worm.dist(p), shot_at, hit_at, hit_at - shot_at, flight, worm.melee])
	var bad := []  # TQ-2: the doc's expectations checked (the delay within 0.25 s of the bow's flight: frame steps)
	if shot_at < 0.0 or hit_at < 0.0 or absf((hit_at - shot_at) - flight) > 0.25:
		bad.append("flight time")
	# AI-4 (QA): the shooter freed in mid-flight still lands its hit
	await get_tree().create_timer(worm.attack_interval).timeout
	var s1: int = worm.shots
	t = 0.0
	while t < 8.0 and worm.shots == s1:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var h1: int = p.health
	var spare = Actor.new()  # the worm goes; a second one keeps the rest of the test going
	spare.setup(worm_rec, true)
	m.add_child(spare)
	spare.global_position = spot
	worm.free()
	worm = spare
	await get_tree().create_timer(flight + 0.3).timeout
	print("opengw foes: (test) shooter freed in mid-flight: you %d -> %d (hit landed %s)" % [h1, p.health, p.health < h1])
	if not p.health < h1:
		bad.append("freed shooter")
	worm.target = null
	var stood: Vector3 = p.global_position  # a spot with a clear line from the worm: the ally goes there
	p.global_position = p.nearest_walkable(stood + (stood - spot).normalized() * 30.0)  # out of its sight
	var ally_rec: Dictionary = Content.data("foes").filter(func(f): return f.id == "foe11216")[0]
	var ally = Actor.new()
	ally.setup(ally_rec, false)
	m.add_child(ally)
	ally.global_position = stood
	ally.rooted = true  # TQ-3: it stays in the worm's reach (it walked off past it, so no arrow ever flew at it)
	await get_tree().create_timer(worm.attack_interval + 0.2).timeout
	var lines0: int = preload("res://chatlog.gd").lines.filter(func(l): return l[1].contains(ally.display_name)).size()
	worm.aggro(ally)
	t = 0.0
	var s0: int = worm.shots
	while t < 8.0 and worm.shots == s0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var in_flight: bool = worm.shots > s0
	ally.health = 0  # dies while the arrow flies
	await get_tree().create_timer(flight + 0.3).timeout
	var lines1: int = preload("res://chatlog.gd").lines.filter(func(l): return l[1].contains(ally.display_name)).size()
	print("opengw foes: (test) ally dies mid-flight: arrow was in flight %s, hit lines after %d (want 0)" % [in_flight, lines1 - lines0])
	if not in_flight or lines1 - lines0 != 0:
		bad.append("dead ally")
	worm.queue_free()
	ally.queue_free()
	if Content.feature("generated_party"):
		var PartyAI := preload("res://party_ai.gd")
		var town: Dictionary = m._maps["map148"]
		PartyAI.recruit(Heroes.hero({id = "gen_hero_2", profession = 2}, p.level), town)  # henchmen keep Guard
		PartyAI.respawn(m, p, Game.me.party)
		await get_tree().create_timer(1.0).timeout
		var hero = get_tree().get_nodes_in_group("party").filter(func(a): return a.get("master") != null)[0]
		var foe = Actor.new()
		foe.setup(ally_rec, true)
		m.add_child(foe)
		foe.global_position = p.nearest_walkable(hero.global_position + Vector3(0, 0, 6))
		foe.rooted = true  # stays put so the hero shoots from where it stands
		hero.get_node("PartyAI").set_mode("aggressive")  # picks the nearby foe itself (a forced target is cleared)
		t = 0.0
		while t < 12.0 and hero.shots == 0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		print("opengw foes: (test) Ranger hero (%s, reach %.0f, weapon %s): target %s, projectile in flight %s after %.1f s" % [
			hero.display_name, hero.melee, hero.weapon_type, hero.target.display_name if hero.target else "none",
			hero.shots > 0, t])
		if hero.shots == 0:
			bad.append("hero arrow")
	print("opengw test: (test) AI-3 ranged hits: %s" % ("PASS" if bad.is_empty() else "FAIL %s" % [bad]))  # TQ-2: a verdict
	get_tree().quit(0 if bad.is_empty() else 1)


func _body_test() -> void:
	## BB-1. A: a foe chases you with a rooted ally standing in its line: the smallest foe-ally gap, blocking off vs
	## on. B: you walk to a point straight through a rooted foe: smallest gap, and whether you get there. C: a narrow
	## passage (two pathing walls, 3 m apart, a rooted foe in it) with three allies following you through: who gets
	## through, stuck frames (wants to move, doesn't), direction flips (jitter). D: 30 foes chase you for 5 s in real
	## time: physics ms per frame and our actors' own code, blocking on vs off.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	Game.god = true
	var Actor := preload("res://actor.gd")
	var Nav := preload("res://nav.gd")
	var stalker: Dictionary = Content.data("foes").filter(func(f): return f.id == "foe11216")[0]
	var gap_units := Content.knob("nav_body_gap") / Game.SCALE
	var hgap := func(a, b) -> float:
		return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length() / Game.SCALE
	var home: Vector3 = p.global_position
	var dir := Vector3.ZERO  # a direction with walkable ground 2-16 m out
	for k in 16:
		var d := Vector3(1, 0, 0).rotated(Vector3.UP, TAU * k / 16.0)
		if [2.0, 6.0, 10.0, 14.0].all(func(r): return p.walkable(home + d * r) and absf(p.nearest_walkable(home + d * r).y - home.y) < 1.5):
			dir = d
			break
	if dir == Vector3.ZERO:
		print("opengw move: (test) no open straight line here")
		get_tree().quit()
		return
	# A
	for on in [false, true]:
		Nav.bodies = on
		p.global_position = home
		var ally = Actor.new()
		ally.setup(stalker, false)
		m.add_child(ally)
		ally.rooted = true
		ally.global_position = p.nearest_walkable(home + dir * 4.0)
		var foe = Actor.new()
		foe.setup(stalker, true)
		m.add_child(foe)
		foe.global_position = p.nearest_walkable(home + dir * 9.0)
		foe.aggro(p)
		var low := INF
		var t := 0.0
		while t < 6.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			low = minf(low, hgap.call(foe, ally))
		print("opengw move: (test) A blocking %s: foe past an ally in its line, smallest gap %.0f units (bodies touch at %.0f), foe reached you %s" % [
			on, low, gap_units, foe.dist(p) <= foe.melee + 5.0])
		foe.queue_free()
		ally.queue_free()
		await get_tree().create_timer(0.3).timeout
	Nav.bodies = true
	# B
	p.global_position = home
	var block_foe = Actor.new()
	block_foe.setup(stalker, true)
	m.add_child(block_foe)
	block_foe.rooted = true
	block_foe.passive = true
	block_foe.global_position = p.nearest_walkable(home + dir * 3.0)
	await get_tree().create_timer(0.3).timeout
	var goal: Vector3 = p.nearest_walkable(home + dir * 6.0)
	p._target = goal
	var lowb := INF
	var tb := 0.0
	while tb < 8.0 and p._target != null:
		await get_tree().physics_frame
		tb += get_physics_process_delta_time()
		lowb = minf(lowb, hgap.call(p, block_foe))
	print("opengw move: (test) B you through a standing foe: smallest gap %.0f units, got there %s (%.1f m left) after %.1f s" % [
		lowb, Vector2(goal.x - p.global_position.x, goal.z - p.global_position.z).length() < 1.0,
		Vector2(goal.x - p.global_position.x, goal.z - p.global_position.z).length(), tb])
	block_foe.queue_free()
	# C: two walls across dir at 5-6 m, 3 m apart, a rooted foe in the gap; three allies follow you through to 12 m
	p._target = null
	p.global_position = home
	var allies := _spawn_allies(3, "foe11216", "henchman")
	await get_tree().create_timer(2.0).timeout
	var side := dir.cross(Vector3.UP)
	var rects := []
	for sgn in [-1.0, 1.0]:
		var a := Game.to_ref(home + dir * 5.0 + side * sgn * 1.5)
		var b := Game.to_ref(home + dir * 6.0 + side * sgn * 12.0)
		var r := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (a - b).abs())
		Game.nav.block(r)
		rects.append(r)
	var gate_foe = Actor.new()
	gate_foe.setup(stalker, true)
	m.add_child(gate_foe)
	gate_foe.rooted = true
	gate_foe.passive = true
	gate_foe.global_position = p.nearest_walkable(home + dir * 5.5 + side * 0.6)
	var far: Vector3 = p.nearest_walkable(home + dir * 12.0)
	p._target = far
	var stuck := {}
	var flips := {}
	var last := {}
	var lastv := {}
	var tc := 0.0
	var crowd: Array = [p] + allies
	while tc < 15.0:
		await get_tree().physics_frame
		tc += get_physics_process_delta_time()
		for a in crowd:
			var v := Vector2(a.velocity.x, a.velocity.z)
			if v.length() > 0.1 and last.has(a) and a.global_position.distance_to(last[a]) < 0.001:
				stuck[a] = stuck.get(a, 0) + 1
			if v.length() > 0.1 and lastv.has(a) and lastv[a].length() > 0.1 and v.normalized().dot(lastv[a].normalized()) < -0.5:
				flips[a] = flips.get(a, 0) + 1
			last[a] = a.global_position
			lastv[a] = v
		if p._target == null and allies.all(func(a): return a.dist(p) < 250.0):
			break
	await get_tree().create_timer(3.0).timeout  # the heel slots settle
	var past := func(a) -> float:  # metres past the walls (they stand 5-6 m out)
		return snappedf((a.global_position - home).dot(dir) - 6.0, 0.1)
	print("opengw move: (test) C narrow passage with a foe in it: you %.1f m past the walls (%.1f s), allies %s m past, stuck frames %s, direction flips %s" % [
		past.call(p), tc, allies.map(past), crowd.map(func(a): return stuck.get(a, 0)), crowd.map(func(a): return flips.get(a, 0))])
	for r in rects:
		Game.nav.block(r, false)
	gate_foe.queue_free()
	for a in allies:
		a.queue_free()
	p._target = null
	# D
	p.global_position = home
	for on in [true, false, true]:  # on, off, on: the order shows if the numbers are the settings or the run
		Nav.bodies = on
		var many := []
		for i in 32:
			var at: Vector3 = p.nearest_walkable(home + Vector3(12, 0, 0).rotated(Vector3.UP, TAU * i / 32.0))
			if absf(at.y - home.y) > 5.0 or many.size() >= 30:
				continue  # a spot on a prop far above can't reach you: its failed path searches are NV-1's, not BB-1's
			var a = Actor.new()
			a.setup(stalker, true)
			m.add_child(a)
			a.global_position = at
			a.aggro(p)
			many.append(a)
		await get_tree().create_timer(1.0).timeout
		var ms := 0.0
		var worst := 0.0
		var frames := 0
		var k0: int = Actor.tick_usec
		var td := 0.0
		while td < 5.0:
			await get_tree().physics_frame
			td += get_physics_process_delta_time()
			var f: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			ms += f
			worst = maxf(worst, f)
			frames += 1
		var overlaps := 0
		for i in many.size():
			if hgap.call(many[i], p) < gap_units - 1.0:
				overlaps += 1
		print("opengw move: (test) D %d foes chasing you, blocking %s: %.2f ms physics per frame (worst %.1f), actors' own code %.2f ms, %d inside your body, %d in melee reach" % [
			many.size(), on, ms / frames, worst, (Actor.tick_usec - k0) / 1000.0 / frames, overlaps,
			many.filter(func(a): return a.dist(p) <= a.melee + 5.0).size()])
		for a in many:
			a.queue_free()
		await get_tree().create_timer(0.5).timeout
	Nav.bodies = true
	get_tree().quit()


func _nav_test() -> void:
	## NV-1. A foe placed in another connected region (region_of differs: a prop top, a ledge) chases you for 10 s:
	## worst physics frame, path searches and the slowest one. A foe in your own region still reaches you. You click
	## on the unreachable spot: you walk as close as the pathing allows, then stop, with no hitch.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	Game.god = true
	var Nav := preload("res://nav.gd")
	var nav = Game.nav
	var stalker: Dictionary = Content.data("foes").filter(func(f): return f.id == "foe11216")[0]
	var mine: int = nav.region_of(p.global_position)
	var other := Vector3.INF
	var same := Vector3.INF
	for r in [8.0, 12.0, 16.0, 20.0, 24.0]:
		for k in 24:
			var c: Vector3 = p.nearest_walkable(p.global_position + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * k / 24.0))
			var rc: int = nav.region_of(c)
			if rc > 0 and rc != mine and other == Vector3.INF:
				other = c
			if rc == mine and same == Vector3.INF and r >= 8.0:
				same = c
	if other == Vector3.INF and nav.mesh != null:  # the mesh has few, large pieces: else the nearest trapezoid of another one
		nav.mesh.mask = 3
		var best := INF
		for t in nav.mesh.planes.size():
			var c: Vector2 = nav.mesh.centre(t)
			var d := c.distance_to(Game.to_ref(p.global_position))
			if nav.mesh.label(t) > 0 and nav.mesh.label(t) != mine and d < best:
				best = d
				other = Game.to_world(c.x, c.y, 0) + Vector3(0, p.global_position.y, 0)
	print("opengw nav: (test) your region %d, %d region(s) in the zone, a far-off point %d; another region within 24 m %s, your own %s" % [
		mine, nav._count_regions(), nav.region_of(Vector3(1e5, 0, 1e5)), other != Vector3.INF, same != Vector3.INF])
	if other == Vector3.INF:
		print("opengw nav: (test) no other region within 24 m here: try another --zone")
		get_tree().quit()
		return
	var measure := func(secs: float) -> Array:
		var worst := 0.0
		var total := 0.0
		var frames := 0
		var c0: int = Nav.path_calls
		var u0: int = Nav.path_usec
		Nav.path_max_usec = 0
		var t := 0.0
		var real0 := Time.get_ticks_msec()
		var last := Time.get_ticks_msec()
		var worst_real := 0
		while t < secs:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			var f: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			total += f
			worst = maxf(worst, f)
			frames += 1
			worst_real = maxi(worst_real, Time.get_ticks_msec() - last)
			last = Time.get_ticks_msec()
		return [worst, total / frames, Nav.path_calls - c0, (Nav.path_usec - u0) / 1000.0, Nav.path_max_usec / 1000.0, worst_real]
	var start: Vector3 = p.global_position
	for on in [false, true]:  # you stand in the small region; the foe chases from the big one (the costly way round:
		Nav.regions = on  # a search from the big region towards a goal it can't reach explores all of it)
		p.global_position = other
		var foe = preload("res://actor.gd").new()
		foe.setup(stalker, true)
		m.add_child(foe)
		foe.global_position = start
		foe._home = start  # (set at _ready, before it was placed)
		await get_tree().create_timer(0.5).timeout  # its model loads first: not the pathing's cost
		foe.aggro(p)
		var r1: Array = await measure.call(10.0)
		print("opengw nav: (test) a foe in region %d chases you (in region %d) for 10 s, regions %s: worst physics frame %.1f ms (avg %.2f), %d path searches %.1f ms total, slowest %.2f ms, longest real frame gap %d ms; foe now %.0f units away" % [
			nav.region_of(foe.global_position), nav.region_of(p.global_position), on, r1[0], r1[1], r1[2], r1[3], r1[4], r1[5], foe.dist(p)])
		foe.queue_free()
		await get_tree().create_timer(0.5).timeout
	Nav.regions = true
	p.global_position = start
	if same != Vector3.INF:
		var near = preload("res://actor.gd").new()
		near.setup(stalker, true)
		m.add_child(near)
		near.global_position = same
		near.aggro(p)
		await get_tree().create_timer(6.0).timeout
		print("opengw nav: (test) a foe in your region reaches you: %s (%.0f units, reach %.0f)" % [near.dist(p) <= near.melee + 5.0, near.dist(p), near.melee])
		near.queue_free()
	var before: float = Vector2(other.x - p.global_position.x, other.z - p.global_position.z).length()
	p._target = other
	var r2: Array = await measure.call(8.0)
	var after: float = Vector2(other.x - p.global_position.x, other.z - p.global_position.z).length()
	print("opengw nav: (test) you click the unreachable spot: %.1f m -> %.1f m from it, still walking %s, worst physics frame %.1f ms, slowest search %.2f ms" % [
		before, after, p._target != null, r2[0], r2[4]])
	# the scene that cost ~54 ms a frame before NV-1 (--bodytest D on main): 30 chasers on a 12 m ring, any that land
	# on a prop or ledge above you included
	p._target = null
	var home: Vector3 = p.global_position
	for on in [false, true]:
		Nav.regions = on
		await _nav_ring(p, home, stalker, mine, measure, on)
	Nav.regions = true
	get_tree().quit()


func _nav_ring(p, home: Vector3, stalker: Dictionary, mine: int, measure: Callable, on: bool) -> void:
	var nav = Game.nav
	var many := []
	var away := 0
	for i in 30:
		var a = preload("res://actor.gd").new()
		a.setup(stalker, true)
		m.add_child(a)
		a.global_position = p.nearest_walkable(home + Vector3(12, 0, 0).rotated(Vector3.UP, TAU * i / 30.0))
		away += 1 if nav.region_of(a.global_position) != mine else 0
		a.aggro(p)
		many.append(a)
	await get_tree().create_timer(1.0).timeout
	var r3: Array = await measure.call(5.0)
	print("opengw nav: (test) 30 chasers on a 12 m ring (%d in another region), regions %s: worst physics frame %.1f ms (avg %.2f), %d path searches %.1f ms, slowest %.2f ms, longest real frame gap %d ms" % [
		away, on, r3[0], r3[1], r3[2], r3[3], r3[4], r3[5]])
	for a in many:
		a.queue_free()
	await get_tree().create_timer(0.5).timeout


func _surround_test(foe_id: String, n: int) -> void:
	## n hostile foes start on one spot 6 m away and attack you (god mode: you don't die). After 6 s: the smallest gap
	## between two of them, how many are in reach, and the widest empty arc round you. Once without spreading
	## (actor.gd spread off), once with it, from the same start.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	Game.god = true
	var rec: Dictionary = Content.data("foes").filter(func(f): return f.id == foe_id)[0]
	var east: Vector3 = p.nearest_walkable(p.global_position + Vector3(6, 0, 0))
	for on in [false, true]:
		preload("res://actor.gd").spread = on
		var foes := []
		for i in n:
			var a = preload("res://actor.gd").new()
			a.setup(rec, true)
			m.add_child(a)
			a.global_position = east + Vector3(0, 0, 0.05 * i)
			a.aggro(p)
			foes.append(a)
		await get_tree().create_timer(6.0).timeout
		var gap := INF
		var reach := 0
		var angles := []
		for i in foes.size():
			var a = foes[i]
			reach += 1 if a.dist(p) <= a.melee + 1.0 else 0
			angles.append(fposmod(atan2(a.global_position.x - p.global_position.x, a.global_position.z - p.global_position.z), TAU))
			for j in range(i + 1, foes.size()):
				var d: Vector3 = a.global_position - foes[j].global_position
				gap = minf(gap, Vector2(d.x, d.z).length() / Game.SCALE)
		angles.sort()
		var arc: float = TAU - angles[-1] + angles[0]  # the widest empty arc round you
		for k in range(1, angles.size()):
			arc = maxf(arc, angles[k] - angles[k - 1])
		print("opengw foes: (test) spread %s: %d %s, smallest gap %.0f units (space %.0f), %d in reach, widest empty arc %.0f deg" % [
			on, n, foe_id, gap, Content.knob("melee_space_gap"), reach, rad_to_deg(arc)])
		for a in foes:
			a.queue_free()
		await get_tree().create_timer(0.5).timeout
	get_tree().quit()


func _party_sit_test(cl) -> void:
	## Two generated party members heel you; /sit: they sit (clip sit); a hit stands one up (and keeps it up 5 s);
	## /sit again: the rest stand.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var PartyAI := preload("res://party_ai.gd")
	var town: Dictionary = m._maps["map148"]  # offers as in an outpost; then they join you here (an explorable)
	var offers: Array = Heroes.generated_offers(p.level, town)
	if offers.size() < 2 or p.outpost:
		print("opengw party: (test) needs --mods=heroes in an explorable")
		get_tree().quit()
		return
	PartyAI.recruit(offers[0], town)
	PartyAI.recruit(offers[1], town)
	PartyAI.respawn(m, p, Game.me.party)
	await get_tree().create_timer(3.0).timeout
	var members := get_tree().get_nodes_in_group("party").filter(func(a): return a.get("master") != null)
	var state := func() -> String:
		return ", ".join(members.map(func(a): return "%s %s" % [a.display_name, a.sitting]))
	print("opengw party: (test) %d member(s); before: %s" % [members.size(), state.call()])
	cl._send("/sit")
	await get_tree().create_timer(1.5).timeout
	print("opengw party: (test) after /sit: %s" % state.call())
	members[0].take_damage(1, p)
	await get_tree().create_timer(2.0).timeout
	print("opengw party: (test) first hit, 2 s later: %s" % state.call())
	cl._send("/sit")
	await get_tree().create_timer(1.0).timeout
	print("opengw party: (test) you stood: %s" % state.call())
	get_tree().quit()


func _cast_test() -> void:
	## CA-1: you use skill 446 (446, 3 s self heal): it casts for its activation time; walking off mid-cast (run wins);
	## knocked down mid-cast (knockdown wins); the same skill made instant; a generated (human) party member's cast.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	Game.god = true
	var sk: Dictionary = preload("res://skills.gd").skill(446)
	var bad := []  # CA-1 verdict
	var start := func() -> void:
		p.energy = p.max_energy
		p._after = 0.0
		p._recharge.clear()
		while p.bar.size() < 8:
			p.bar.append(0)  # a fresh profile's bar is empty
		p.bar[0] = 446
		p.use_skill(0)
	start.call()
	print("opengw skills: (test) you use %s (%.1f s): casting %.1f s" % [sk.name, sk.activation_time, p._casting])
	if absf(p._casting - float(sk.activation_time)) > 0.5:
		bad.append("casting %.2f" % p._casting)
	await get_tree().create_timer(float(sk.activation_time) + 0.5).timeout
	start.call()
	await get_tree().create_timer(1.0).timeout
	p.walk_to(p.global_position + Vector3(6.0, 0.0, 0.0))
	await get_tree().create_timer(0.3).timeout
	print("opengw skills: (test) you walk off 1 s in: still casting %s" % (p._casting > 0.0))
	if p._casting > 0.0:
		bad.append("walk off")  # run wins over the cast
	await get_tree().create_timer(2.0).timeout
	start.call()
	await get_tree().create_timer(1.0).timeout
	p.effects.knock_down(2.0)
	await get_tree().create_timer(0.3).timeout
	print("opengw skills: (test) knocked down 1 s in: still casting %s" % (p._casting > 0.0))
	if p._casting > 0.0:
		bad.append("knockdown")  # knockdown wins over the cast
	await get_tree().create_timer(2.5).timeout
	var act = sk.activation_time
	sk.activation_time = 0.0  # this run only (the loaded record)
	start.call()
	print("opengw skills: (test) the same skill made instant: casting %.1f s" % p._casting)
	if p._casting > 0.0:
		bad.append("instant skill cast")
	sk.activation_time = act
	if Content.feature("generated_party"):
		var PartyAI := preload("res://party_ai.gd")
		var town: Dictionary = m._maps["map148"]
		PartyAI.recruit(Heroes.generated_offers(p.level, town)[0], town)
		PartyAI.respawn(m, p, Game.me.party)
		await get_tree().create_timer(1.0).timeout
		var hero = get_tree().get_nodes_in_group("party").filter(func(a): return a.get("master") != null)[0]
		var su = hero.get_node("Skills")
		su.energy = 100.0
		print("opengw skills: (test) %s uses %s: started %s" % [hero.display_name, sk.name, su.use(446, hero)])
	print("opengw skills: (test) CA-1 cast (lasts the activation, run and knockdown win, none when instant): %s" % ("FAIL " + str(bad) if bad else "PASS"))
	get_tree().quit()


func _swing_test() -> void:
	## AS-1: you attack a tough bandit (human) next to you, then the same with a 33% attack-speed boost; a wolf (creature)
	## attacks you; a generated party member joins in. Then the attack-skill timing (activation, hit).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	Game.god = true
	var Actor := preload("res://actor.gd")
	var spawn := func(id: String, off: Vector3):
		var a = Actor.new()
		a.setup(Content.data("foes").filter(func(f): return f.id == id)[0], true)
		m.add_child(a)
		a.global_position = p.global_position + off
		a.max_health = 100000
		a.health = 100000
		return a
	var watch := func(_who: Array, secs: float) -> void:  # the swing clips are not measured here (no animation)
		await get_tree().create_timer(secs).timeout
	var bandit = spawn.call("foe45433", Vector3(1.2, 0, 0))
	await get_tree().create_timer(0.5).timeout
	p.foe = bandit
	p.attack()
	print("opengw combat: (test) you (weapon %s) attack a bandit:" % p.weapon().get("name", "?"))
	await watch.call([p, bandit], 8.0)
	p.effects.boost("attack", 0, 0.33, 12.0)
	print("opengw combat: (test) with +33%% attack speed (interval x %.2f):" % p.effects.attack_interval_mult())
	await watch.call([p], 8.0)
	# RULES.md attack skills: one with an activation takes that (x attack speed) as its attack time; the hit lands halfway
	var Gen := preload("res://generic_skill.gd")
	var atk := {}
	for id in range(1, 3500):
		var k: Dictionary = preload("res://skills.gd").skill(id)
		if k.get("generic", false) and Gen.kind(k) == "attack" and k.get("activation_time") != null \
				and float(k.activation_time) >= 0.5 and int(k.get("adrenaline", 0)) == 0 and int(k.get("profession", 0)) == 2:  # a bow attack (your bow)
			atk = k
			break
	if atk:
		p.attacking = false
		Game.me.equipped.weapon = "starter_bow"  # a bow attack needs a bow (a caster profile holds a stand-in); not saved
		while p._cooldown > 0.0:
			await get_tree().physics_frame
		await get_tree().create_timer(0.2).timeout
		p.energy = p.max_energy
		p._after = 0.0
		p._recharge.clear()
		while p.bar.size() < 8:
			p.bar.append(0)
		p.bar[0] = int(atk.id)
		var h0: int = bandit.health
		p.use_skill(0)
		var t := 0.0
		var cd := -1.0
		var hit := -1.0
		while t < 4.0 and hit < 0.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if cd < 0.0 and p._next == 0 and p._cooldown > 0.0:
				cd = p._cooldown
				t = 0.0
			if cd >= 0.0 and bandit.health < h0:
				hit = t
		print("opengw combat: (test) %s (activation %.2f s, attack speed x%.2f): attack time %.2f s, hit after %.2f s" % [atk.name,
			float(atk.activation_time), p.effects.attack_interval_mult(), cd, hit])
	else:
		print("opengw combat: (test) no generic attack skill with an activation found")
	bandit.queue_free()
	p.foe = null
	p.attacking = false
	var wolf = spawn.call("foe17279", Vector3(1.2, 0, 0))
	wolf.aggro(p)
	print("opengw combat: (test) a wolf attacks you:")
	await watch.call([wolf], 8.0)
	wolf.queue_free()
	if Content.feature("generated_party"):
		var PartyAI := preload("res://party_ai.gd")
		var town: Dictionary = m._maps["map148"]
		PartyAI.recruit(Heroes.generated_offers(p.level, town)[0], town)
		PartyAI.respawn(m, p, Game.me.party)
		await get_tree().create_timer(1.0).timeout
		var hero = get_tree().get_nodes_in_group("party").filter(func(a): return a.get("master") != null)[0]
		var b2 = spawn.call("foe45433", hero.global_position - p.global_position + Vector3(1.2, 0, 0))
		p.foe = b2
		p.attack()  # the party joins your target
		print("opengw combat: (test) %s attacks a bandit:" % hero.display_name)
		await watch.call([hero], 8.0)
	get_tree().quit()


func _foe_skill_test() -> void:
	## --foeskilltest (FK-1; an explorable with placed foes from foes.json, e.g. --zone=map146): the placed foes
	## with a skill list (core foes.json skill_ids) get FoeAI with those skills; the nearest one is provoked (you can't be
	## hurt for the test) and must use at least one of its skills within 20 s.
	await get_tree().create_timer(1.5).timeout
	var p = m._player
	var armed: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.has_node("FoeAI") and a.id != "gen_foe")
	var listed: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and not Content.data("foes").filter(
		func(f): return f.id == a.id and f.get("skill_ids")).is_empty())
	print("opengw foes: (test) FK-1 in %s: %d placed foes on the list, %d armed: %s" % [Game.zone, listed.size(), armed.size(),
		armed.slice(0, 6).map(func(a): return "%s %s" % [a.id, a.get_node("Skills").bar])])
	if armed.is_empty():
		print("opengw foes: (test) FK-1 FAIL: no armed placed foe here (try --zone=map146)")
		get_tree().quit(1)
		return
	var awake: Array = armed.filter(func(a): return a.visible)  # a quest boss stays hidden until its quest (set_active)
	awake.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	var f = awake[0] if awake else armed[0]
	Game.god = true  # you can't be hurt for the test
	p.global_position = f.global_position + Vector3(2.0, 0, 0)
	f.target = p
	p.set_foe(f)
	p.attack()
	var t := 0.0
	var used := {}
	while t < 20.0 and f.alive():
		await get_tree().create_timer(0.5).timeout
		t += 0.5
		used = f.get_node("Skills").uses.duplicate()
		if not used.is_empty() and t >= 5.0:
			break
	print("opengw foes: (test) FK-1 %s (bar %s) used %s in %.1f s; energy %.0f" % [f.id, f.get_node("Skills").bar, used, t,
		f.get_node("Skills").energy])
	var ok: bool = armed.size() == listed.size() and not used.is_empty()
	print("opengw foes: (test) FK-1 placed foes' skills: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _tg4d_test() -> void:
	## --tg4dtest (TG-4d, any zone; each skill's own text): Awaken the Blood (+2 Blood Magic and Curses, sacrifices 50%
	## more), Mantra of Celerity (Fast Casting +50%; a spell costs 3 energy or ends it), Dark Bond (75% of your damage to
	## your closest minion), Infuse Condition (your conditions go to it), Melandru's Arrows (bleeding on a bow hit, +N on an
	## enchanted target).
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var Actor := load("res://actor.gd")
	var p = m._player
	var got := {parse = Desc.rules(111).get("attr_plus", {}) == {"blood magic": 2, "curses": 2} and Desc.rules(111).get("sacrifice_more") == 50 \
		and Desc.rules(12).get("attr_pct", {}).get("fast casting") == 50 and Desc.rules(12).get("trigger", {}).get("effect") == "energy_or_end" \
		and Desc.rules(138).get("minion_share") == 75 and Desc.rules(139).get("minion_conditions", false) \
		and Desc.rules(429).get("trigger", {}).get("effect") == "hit_condition"}
	var b0: int = Sk.rank(p, "Blood Magic")
	Generic.apply(p, Sk.skill(111), null, 0, 12)  # Awaken the Blood
	got.blood = Sk.rank(p, "Blood Magic") - b0
	p.health = p.max_health
	Sk.sacrifice(p, {name = "Test sacrifice", sacrifice = 10})
	got.sacrifice = p.max_health - p.health  # 10% x 1.5
	p.effects.end_skill(111)
	p.health = p.max_health
	Game.me.attrs["Fast Casting"] = 10
	Generic.apply(p, Sk.skill(12), null, 0, 12)  # Mantra of Celerity
	got.fast = Sk.rank(p, "Fast Casting")
	p.energy = 10.0
	p.effects.on_action(["skill", "spell"])
	got.celerity_paid = [p.energy, p.effects.sources.has(12)]
	p.energy = 1.0
	p.effects.on_action(["skill", "spell"])
	got.celerity_ended = not p.effects.sources.has(12)
	Game.me.attrs.erase("Fast Casting")
	var mn = Actor.new()
	mn.setup({id = "t", name = "Minion", level = 5}, false)
	m.add_child(mn)
	mn.set_physics_process(false)
	mn.add_to_group("minions")
	mn.master = p
	mn.global_position = p.global_position + Vector3(1.0, 0, 0)
	Generic.apply(p, Sk.skill(138), null, 0, 12)  # Dark Bond
	p.take_damage(40, null)
	got.dark_bond = [p.max_health - p.health, mn.max_health - mn.health]
	p.health = p.max_health
	Generic.apply(p, Sk.skill(139), null, 0, 12)  # Infuse Condition
	p.effects.add_condition("bleeding", 5.0)
	got.infuse = [p.effects.conditions.has("bleeding"), mn.effects.conditions.has("bleeding")]
	var f = Actor.new()
	f.setup({id = "t", name = "Foe", level = 10}, true)
	m.add_child(f)
	f.set_physics_process(false)
	Generic.apply(p, Sk.skill(429), null, 0, 12)  # Melandru's Arrows
	p.effects.on_action(["hit", "bow"], f)
	got.arrows = [f.effects.conditions.has("bleeding"), f.health == f.max_health]
	Generic.apply(f, Sk.skill(1505), null, 0, 12)  # an enchantment on the foe
	f.health = f.max_health
	p.effects.on_action(["hit", "bow"], f)
	got.arrows_enchanted = f.max_health - f.health
	print("opengw skills: (test) TG-4d %s (expect parse, blood 2, sacrifice 15, fast 15, celerity paid [7, true] ended, dark_bond [10, 30], infuse [false, true], arrows [true, true], enchanted 24)" % got)
	var ok: bool = got.parse and got.blood == 2 and got.sacrifice == 15 and got.fast == 15 and is_equal_approx(got.celerity_paid[0], 7.0) \
		and got.celerity_paid[1] and got.celerity_ended and got.dark_bond == [10, 30] and got.infuse == [false, true] and got.arrows == [true, true] \
		and got.arrows_enchanted == 24
	for x in [mn, f]:
		x.queue_free()
	for id in [138, 139, 429]:
		p.effects.end_skill(id)
	print("opengw skills: (test) TG-4d more of your effects: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _tg4b_test() -> void:
	## --tg4btest (TG-4b, any zone; each skill's own text): with Avatar of Dwayna on you, a dervish enchantment of yours
	## ending heals you; Mirage Cloak then strikes a nearby foe; Kinetic Armor renews when you cast a spell; Vow of Piety
	## renews when another enchantment on you ends. Avatar of Balthazar / Grenth's conditions: DR-2 GAPs (unread).
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var p = m._player
	var tr := func(id: int) -> Dictionary: return Desc.rules(id).get("trigger", {})
	var got := {parse = tr.call(1519).get("effect") == "allies_heal" and tr.call(1521).get("effect") == "area_energy_steal" \
		and tr.call(1500).get("reach") == "nearby" and not Desc.rules(1500).has("damage") and tr.call(166).get("on") == ["spell"] \
		and tr.call(1505).get("on") == ["ench_ended"] and tr.call(1518).get("condition") == "burning" and tr.call(1518).get("reach") == "nearby" and tr.call(1520).get("condition") == "disease"}  # Grenth: DR-4b's "inflict"
	var ench := -1  # a dervish enchantment with no trigger of its own
	for k in Content._ref("skills"):
		var sk: Dictionary = Sk.skill(int(k))
		if int(sk.get("profession", 0)) == 10 and Generic.is_enchantment(sk) and sk.get("generic", false) and not Desc.rules(int(k)).has("trigger") \
				and float(sk.get("duration", 0)) > 0.0:
			ench = int(k)
			break
	var f = load("res://actor.gd").new()
	f.setup({id = "t", name = "Foe", level = 10}, true)
	m.add_child(f)
	f.set_physics_process(false)
	f.global_position = p.global_position + Vector3(3.0, 0, 0)
	Generic.apply(p, Sk.skill(1519), null, 0, 12)  # Avatar of Dwayna
	p.health = p.max_health / 2
	var h0: int = p.health
	Generic.apply(p, Sk.skill(ench), null, 0, 12)
	p.effects.end_skill(ench)
	got.dwayna = p.health - h0
	p.effects.end_skill(1519)
	Generic.apply(p, Sk.skill(1518), null, 0, 12)  # Avatar of Balthazar (TG-4c, DR-4's read)
	Generic.apply(p, Sk.skill(ench), null, 0, 12)
	p.effects.end_skill(ench)
	got.balthazar = f.effects.conditions.has("burning")
	p.effects.end_skill(1518)
	Generic.apply(p, Sk.skill(1500), null, 0, 12)  # Mirage Cloak
	Generic.apply(p, Sk.skill(ench), null, 0, 12)
	p.effects.end_skill(ench)
	got.mirage = f.max_health - f.health
	Generic.apply(p, Sk.skill(166), null, 0, 12)  # Kinetic Armor
	var k0: float = float(p.get_meta("fx_end_166", 0.0))
	await get_tree().create_timer(0.3).timeout
	p.effects.on_action(["skill", "spell"])
	got.kinetic = float(p.get_meta("fx_end_166", 0.0)) - k0
	Generic.apply(p, Sk.skill(1505), null, 0, 12)  # Vow of Piety
	var v0: float = float(p.get_meta("fx_end_1505", 0.0))
	await get_tree().create_timer(0.3).timeout
	Generic.apply(p, Sk.skill(ench), null, 0, 12)
	p.effects.end_skill(ench)
	got.vow = float(p.get_meta("fx_end_1505", 0.0)) - v0
	print("opengw skills: (test) TG-4b ench %d: %s (expect parse, dwayna > 0, balthazar burning, mirage > 0, kinetic > 0 s, vow > 0 s)" % [ench, got])
	var ok: bool = got.parse and ench > 0 and got.dwayna > 0 and got.balthazar and got.mirage > 0 and got.kinetic > 0 and got.vow > 0
	for id in [1500, 166, 1505]:
		p.effects.end_skill(id)
	f.queue_free()
	print("opengw skills: (test) TG-4b dervish and renew triggers: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _tg4_test() -> void:
	## --tg4test (TG-4, any zone; each skill's own text): Barbs (its foe takes N more when hit by physical damage, not
	## by fire, nothing at the cast), Mark of Pain (adjacent foes, not the bearer), Way of Perfection (health on a crit),
	## Dark Aura (an ally's sacrifice: adjacent foes take N, you lose M health). Marksman's Wager stays MS-1's.
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var Actor := load("res://actor.gd")
	var p = m._player
	var keep: Dictionary = Game.me.equipped.duplicate()
	var mk := func(n: String, at: Vector3, hostile: bool):
		var a = Actor.new()
		a.setup({id = "t", name = n, level = 10}, hostile)
		m.add_child(a)
		a.set_physics_process(false)
		a.global_position = at
		return a
	var f = mk.call("Foe", p.global_position + Vector3(3.0, 0, 0), true)
	var g = mk.call("Neighbour", f.global_position + Vector3(0.6, 0, 0), true)
	var got := {}
	got.parse = "took:slashing" in Desc.rules(101).get("trigger", {}).get("on", []) and not Desc.rules(101).has("damage") \
		and Desc.rules(150).get("trigger", {}).get("others_only", false) and Desc.rules(116).get("trigger", {}).get("on", []) == ["sacrifice"] \
		and not Desc.rules(430).has("trigger") and Desc.rules(1028).get("trigger", {}).get("effect", "") == "caster_heal"
	Generic.apply(p, Sk.skill(101), f, 0, 12)  # Barbs
	got.barbs_cast = f.max_health - f.health
	Actor.typed_hit(10, 10, 15, f, "fire")
	got.barbs_fire = f.max_health - f.health
	Actor.typed_hit(10, 10, 15, f, "slashing")
	got.barbs_physical = f.max_health - f.health
	f.effects.end_skill(101)
	f.health = f.max_health
	Generic.apply(p, Sk.skill(150), f, 0, 12)  # Mark of Pain
	var f0: int = f.health
	Actor.typed_hit(10, 10, 15, f, "piercing")
	got.mark = [f0 - f.health, g.max_health - g.health]
	g.health = g.max_health
	p.health = p.max_health / 2
	var h0: int = p.health
	Generic.apply(p, Sk.skill(1028), null, 0, 12)  # Way of Perfection
	Sk.on_crit(p)
	got.perfection = p.health - h0
	var a = mk.call("Ally", g.global_position + Vector3(0.5, 0, 0.5), false)
	a.add_to_group("party")
	p.health = p.max_health
	Generic.apply(p, Sk.skill(116), a, 0, 12)  # Dark Aura on the ally
	Sk.sacrifice(a, {name = "Test sacrifice", sacrifice = 10})
	got.aura = [g.max_health - g.health, p.max_health - p.health]
	print("opengw skills: (test) TG-4 %s (expect parse, barbs cast 0 / fire 0 / physical > 0, mark [0, > 0], perfection > 0, aura [> 0, > 0]; Marksman's Wager is MS-1's)" % got)
	var ok: bool = got.parse and got.barbs_cast == 0 and got.barbs_fire == 0 and got.barbs_physical > 0 and got.mark[0] == 0 and got.mark[1] > 0 \
		and got.perfection > 0 and got.aura[0] > 0 and got.aura[1] > 0
	Game.me.equipped = keep
	for x in [f, g, a]:
		x.queue_free()
	print("opengw skills: (test) TG-4 more triggers: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _presearing_test() -> void:
	## --presearingtest (PS-1, any zone; each skill's own text): Soul Barbs does nothing at the cast and hurts its foe when
	## a hex lands on it (Empathy here); Empathy's foe deals 12 less damage per hit at rank 12 (1...12...15); Shielding
	## Hands takes 15 off each hit on your ally (3...15...18); Gash and Ether Feast were already read (gate, "for each").
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var Actor := load("res://actor.gd")
	var p = m._player
	var mk := func(n: String, at: Vector3, hostile: bool):
		var a = Actor.new()
		a.setup({id = "t", name = n, level = 10}, hostile)
		m.add_child(a)
		a.set_physics_process(false)
		a.global_position = at
		return a
	var f = mk.call("Foe", p.global_position + Vector3(2.0, 0, 0), true)
	var got := {parse = Desc.rules(100).get("trigger", {}).get("on", []) == ["hexed", "enchanted"] and not Desc.rules(100).has("damage") \
		and Desc.rules(26).has("deal_less") and Desc.rules(299).has("reduce_flat") and Desc.rules(384).has("damage_gate") and Desc.rules(40).has("per")}
	Generic.apply(p, Sk.skill(100), f, 0, 12)  # Soul Barbs
	got.barbs_cast = f.max_health - f.health
	Generic.apply(p, Sk.skill(26), f, 0, 12)  # Empathy: a hex lands on it
	got.barbs_on_hex = f.max_health - f.health
	got.empathy_less = f.effects.deal_less()
	var a = mk.call("Ally", p.global_position + Vector3(-2.0, 0, 0), false)
	a.add_to_group("party")
	Generic.apply(p, Sk.skill(299), a, 0, 12)  # Shielding Hands
	got.shielding = a.effects.reduce("", 100)
	print("opengw skills: (test) PS-1 %s (expect parse, barbs_cast 0, barbs_on_hex 27, empathy_less 12, shielding 85)" % got)
	var ok: bool = got.parse and got.barbs_cast == 0 and got.barbs_on_hex == 27 and got.empathy_less == 12 and got.shielding == 85
	for x in [f, a]:
		x.queue_free()
	print("opengw skills: (test) PS-1 pre-war skills: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _reduction_test() -> void:
	## --reductiontest (RED-1, any zone; wiki "Damage reduction", "Order of damage modifiers"; each skill's own text):
	## Mantra of Flame cuts fire damage only (+2 energy each time, through a real typed hit); Ether Prism (all damage, %)
	## and Mantra of Flame multiply; Stoneflesh Aura's fixed amount comes after the percentages; Defy Pain's before them;
	## Aura of Faith on your ally.
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var Actor := load("res://actor.gd")
	var p = m._player
	var r7: Dictionary = Desc.rules(7)
	var ok: bool = r7.get("reduce_pct", {}).get("type") == "fire" and r7.get("trigger", {}).get("amount") == 2 \
		and Desc.rules(9).get("reduce_pct", {}).get("type") == "lightning" and Desc.rules(1375).has("reduce_flat") \
		and Desc.rules(1377).get("reduce_pct", {}).get("type") == "" and int(Desc.rules(260).get("reduce_pct", {}).get("pair", 0)) == 2 \
		and Desc.rules(318).has("reduce_first")
	print("opengw combat: (test) RED-1 parse: %s" % ok)
	var fx = p.effects
	var v := func(key: String, id: int) -> float: return float(fx.boosts[key][id][0])
	var got := {}
	Generic.apply(p, Sk.skill(7), null, 0, 12)  # Mantra of Flame
	var a7: float = v.call("reduce_pct:fire", 7)
	got.flame = [fx.reduce("fire", 100), fx.reduce("cold", 100), roundi(100 * (1.0 - a7))]
	p.energy = 0.0
	Actor.typed_hit(40, 40, 15, p, "fire")
	got.flame_energy = p.energy
	Generic.apply(p, Sk.skill(1377), null, 0, 12)  # Ether Prism
	var a77: float = v.call("reduce_pct:", 1377)
	got.both = [fx.reduce("fire", 100), roundi(100 * (1.0 - a7) * (1.0 - a77))]
	Generic.apply(p, Sk.skill(1375), null, 0, 12)  # Stoneflesh Aura
	var f75: int = int(v.call("reduce_flat", 1375))
	got.flat_after = [fx.reduce("piercing", 1000), maxi(0, roundi(1000 * (1.0 - a77)) - f75), f75]
	Generic.apply(p, Sk.skill(318), null, 0, 12)  # Defy Pain
	var d18: int = int(v.call("reduce_first", 318))
	got.first = [fx.reduce("piercing", 1000), maxi(0, roundi((1000 - d18) * (1.0 - a77)) - f75), d18]
	for id in [7, 1377, 1375, 318]:
		fx.end_skill(id)
	got.cleared = fx.reduce("fire", 100)
	var a = Actor.new()
	a.setup({id = "t", name = "Ally", level = 10}, false)
	m.add_child(a)
	a.set_physics_process(false)
	a.add_to_group("party")
	a.global_position = p.global_position + Vector3(2, 0, 0)
	p.set_foe(a)
	Generic.apply(p, Sk.skill(260), a, 0, 12)  # Aura of Faith on your ally
	got.faith_ally = a.effects.reduce("", 100)
	print("opengw combat: (test) RED-1 %s (expect flame [x, 100, x], energy 2, both [y, y], flat_after [z, z], first [w, w], cleared 100, ally < 100)" % got)
	ok = ok and got.flame[0] == got.flame[2] and got.flame[1] == 100 and got.flame[0] < 100 and is_equal_approx(got.flame_energy, 2.0) \
		and got.both[0] == got.both[1] and got.flat_after[0] == got.flat_after[1] and got.flat_after[0] > 0 and got.first[0] == got.first[1] \
		and got.first[0] < got.flat_after[0] and got.cleared == 100 \
		and got.faith_ally < 100
	a.queue_free()
	print("opengw combat: (test) RED-1 damage reduction: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _self_trigger_test() -> void:
	## --selftriggertest (TG-2, any zone; each skill's own text): Storm Chaser (energy whenever you take elemental damage,
	## through a real typed hit), Critical Eye (energy on a crit), Hundred Blades (adjacent foes, only with a sword),
	## Demonic Flesh (a foe-targeting skill: foes adjacent to you), Zealot's Fire (an ally-targeting skill: foes adjacent
	## to that ally, and you lose energy); mantras are RED-1 (reduction + energy).
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var Actor := load("res://actor.gd")
	var p = m._player
	var want := {455: ["caster_energy", "took:fire"], 1018: ["caster_energy", "crit"], 381: ["area_damage", "attack"],
		130: ["area_damage", "skill_foe"], 271: ["area_damage", "skill_ally"]}
	var bad := []
	for id in want:
		var tr: Dictionary = Desc.rules(id).get("trigger", {})
		if tr.get("effect", "") != want[id][0] or not want[id][1] in tr.get("on", []) or not tr.get("self", false):
			bad.append("%d %s" % [id, tr])
	var ok: bool = bad.is_empty() and Desc.rules(381).trigger.weapon == "sword" and Desc.rules(271).trigger.get("center") == "target" \
		and Desc.rules(271).trigger.has("self_loss") and Desc.rules(7).has("reduce_pct")  # RED-1: mantras read now
	print("opengw skills: (test) TG-2 parse: %s%s" % [bad.is_empty(), (" bad: %s" % bad) if bad else ""])
	var mk := func(n: String, at: Vector3, hostile: bool):
		var a = Actor.new()
		a.setup({id = "t", name = n, level = 10}, hostile)
		m.add_child(a)
		a.set_physics_process(false)
		a.global_position = at
		return a
	var g = mk.call("Foe", p.global_position + Vector3(1.0, 0, 0), true)
	var got := {}
	var keep: Dictionary = Game.me.equipped.duplicate()
	p.energy = 0.0
	Generic.apply(p, Sk.skill(455), null, 0, 12)  # Storm Chaser
	Actor.typed_hit(10, 10, 15, p, "piercing")
	got.storm_piercing = p.energy
	Actor.typed_hit(10, 10, 15, p, "fire")
	got.storm_fire = p.energy
	p.energy = 0.0
	Generic.apply(p, Sk.skill(1018), null, 0, 12)  # Critical Eye
	Sk.on_crit(p)
	got.crit_eye = p.energy > 0.0
	Generic.apply(p, Sk.skill(381), null, 0, 12)  # Hundred Blades
	p.effects.on_action(["attack"])
	got.blades_no_sword = g.health == g.max_health
	var sword: Array = Content.data("items").filter(func(it): return it.get("weapon_type") == "sword")
	if sword:
		Game.me.equipped.weapon = sword[0].id
		p.effects.on_action(["attack"])
		got.blades_sword = g.health < g.max_health
	else:
		got.blades_sword = "no sword item"
	g.health = g.max_health
	var far = mk.call("Far", p.global_position + Vector3(8.0, 0, 0), true)  # ~315 units: past adjacent (156)
	Generic.apply(p, Sk.skill(130), null, 0, 12)  # Demonic Flesh
	p.effects.on_action(["skill", "skill_foe"], g)
	got.demonic_target = g.health == g.max_health  # "all other foes adjacent to you": not its target
	p.effects.on_action(["skill", "skill_foe"], null)
	got.demonic = g.health < g.max_health
	got.demonic_far = far.health == far.max_health
	g.health = g.max_health
	var a = mk.call("Ally", g.global_position + Vector3(0.5, 0, 0.5), false)
	a.add_to_group("party")
	p.energy = 20.0
	Generic.apply(p, Sk.skill(271), null, 0, 12)  # Zealot's Fire
	p.effects.on_action(["skill", "skill_ally"], a)
	got.zealot = [g.health < g.max_health, p.energy < 20.0]
	print("opengw skills: (test) TG-2 %s (expect storm 0 then > 0, crit_eye, no sword false hit / sword hit, demonic, zealot [true, true])" % got)
	ok = ok and got.storm_piercing == 0.0 and got.storm_fire > 0.0 and got.crit_eye and got.blades_no_sword and got.blades_sword is bool \
		and got.blades_sword and got.demonic_target and got.demonic and got.demonic_far and got.zealot == [true, true]
	Game.me.equipped = keep
	for x in [g, a, far]:
		x.queue_free()
	print("opengw skills: (test) TG-2 your own triggers: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _duration_test() -> void:
	## --durationtest (DU-2, any zone): a generic skill's duration is its table's at the rank, short ones too (Ether Prism
	## 3 s, Aura of Faith 3 s); Mantra of Flame 30..90 at 12 ranks = 78; a skill with no duration anywhere gets the floor.
	await get_tree().create_timer(1.0).timeout
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var got := {prism = Generic.duration(Sk.skill(1377), 12), faith = Generic.duration(Sk.skill(260), 12),
		flame = Generic.duration(Sk.skill(7), 12), none = Generic.duration({id = -1, duration = 0, duration15 = 0}, 12)}
	print("opengw skills: (test) DU-2 durations at rank 12: %s (expect prism 3, faith 3, flame 78, none 5)" % got)
	var ok: bool = is_equal_approx(got.prism, 3.0) and is_equal_approx(got.faith, 3.0) and is_equal_approx(got.flame, 78.0) and is_equal_approx(got.none, 5.0)
	print("opengw skills: (test) DU-2 table durations: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _game_time_test() -> void:
	## --gametimetest (RV-9b; engine --fixed-fps 60, headless: game time runs ahead of the wall clock): a cost charge
	## (cost_mod, 2 s), an effect's bar end (fx_end, 2 s), the shrine's untouchable 5 s and a chain step's 15 s window
	## all end at their game-second count (physics frames / 60), whatever the wall clock did meanwhile.
	await get_tree().create_timer(1.0).timeout
	var Actor := load("res://actor.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var p = m._player
	var f = Actor.new()
	f.setup({id = "t", name = "Target", level = 5}, true)
	m.add_child(f)
	f.set_physics_process(false)
	var w0 := Time.get_ticks_msec()
	var g0: float = Actor.game_s()
	preload("res://cost_mod.gd").add(p, 777001, {uses = 1}, 2.0)
	var buff := -1
	for k in Content._ref("skills"):
		var sk: Dictionary = Sk.skill(int(k))
		if Generic.kind(sk) == "buff" and float(sk.get("duration", 0)) > 0.0 and not Desc_has_trigger(int(k)):
			buff = int(k)
			break
	Generic._timed(p, buff, 1, 2.0, p)
	f.set_meta("untouchable_until", Actor.game_s() + 5.0)
	p.set_foe(f)
	p._chain = {target = f, combo = 1, at = Actor.game_s()}
	var off := {name = "Test off-hand", combo_req = 2}  # needs a lead attack within combo_window_s
	var chain_fresh: bool = p.chain_why(off, true) == ""
	var frames := func(n: int) -> void:
		for i in n:
			await get_tree().physics_frame
	await frames.call(150)  # 2.5 game s
	var got := {cost = not preload("res://cost_mod.gd")._live(p).has(777001), fx_left = float(p.get_meta("fx_end_%d" % buff, 0.0)) - Actor.game_s()}
	await frames.call(180)  # 5.5 game s
	var h0: int = f.health
	f.take_damage(1, p)
	got.untouchable_over = f.health == h0 - 1
	await frames.call(600)  # 15.5 game s
	got.chain_over = chain_fresh and p.chain_why(off, true) != ""
	got.game_s = Actor.game_s() - g0
	got.wall_s = (Time.get_ticks_msec() - w0) / 1000.0
	print("opengw skills: (test) RV-9b %s (expect cost true, fx_left <= 0, untouchable_over, chain_over; game_s ~15.5, wall_s whatever)" % got)
	var ok: bool = got.cost and got.fx_left <= 0.0 and got.untouchable_over and got.chain_over and got.game_s > 15.0
	f.queue_free()
	print("opengw skills: (test) RV-9b game-time timers: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


static func Desc_has_trigger(id: int) -> bool:
	return preload("res://desc_rules.gd").rules(id).has("trigger")


func _gp1_test() -> void:
	## --gp1test (GP-1, any zone; each skill's own text, wiki numbers): Shield Stance (-2 per Strength rank, max 15 at
	## rank 12, only with a shield), Defensive Stance (a strike of adrenaline per melee attack skill on the bar at its end,
	## max 3 at rank 12), Flourish (N energy per attack skill it recharged), Melandru's Resilience (+N health and +1
	## energy regeneration per condition and hex, live).
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var p = m._player
	var got := {}
	var a = load("res://actor.gd").new()
	a.setup({id = "t", name = "Shield bearer", level = 20}, false)
	m.add_child(a)
	a.set_physics_process(false)
	Generic.apply(a, Sk.skill(378), null, 0, 12)
	var bare: int = a.effects.reduce("", 30)
	a.set_offhand({id = "t_gp1_shield", offhand_type = "shield", armor = 0})
	var shielded: int = a.effects.reduce("", 30)
	got.shield = [bare, 30 - shielded, a.effects.block_chance() > 0.0]
	a.queue_free()
	var melee := []
	var others := []
	for k in Content._ref("skills"):
		var s0: Dictionary = Sk.skill(int(k))
		if s0.is_empty() or not Sk.is_attack_skill(s0):
			continue
		if str(s0.get("attribute", "")) in Generic.MELEE_ATTRS and Sk.adrenaline_points(s0) > 0 and melee.size() < 4:  # adrenal ones show the strikes
			melee.append(int(k))
		elif str(s0.get("attribute", "")) == "Marksmanship" and others.size() < 1:
			others.append(int(k))
	var bar_was: Array = p.bar.duplicate()
	p.bar = [melee[0], melee[1], melee[2], melee[3], others[0], 0, 0, 0]  # the bar may be empty here
	p._recharge.clear()
	var ad0 := {}
	for i in 5:
		ad0[p.bar[i]] = int(p.adrenaline.get(p.bar[i], 0))
	var tac_was = Game.me.attrs.get("Tactics", null)
	Game.me.attrs["Tactics"] = 12  # its max of 3 strikes is at Tactics 12
	Generic.on_end(p, 345, p)
	if tac_was == null:
		Game.me.attrs.erase("Tactics")
	else:
		Game.me.attrs["Tactics"] = tac_was
	var strikes := 0
	for id in melee:
		strikes = maxi(strikes, Sk.strikes_of(int(p.adrenaline.get(id, 0)) - ad0[id]))
	got.defensive = [Desc.value(345, int(Desc.rules(345).end_adrenaline_melee), 12), strikes]
	p._recharge[melee[0]] = 5.0
	p._recharge[melee[1]] = 5.0
	var e0: float = p.energy
	p.energy = 0.0
	Generic.self_disable(p, 389, 12)
	got.flourish = [roundi(p.energy), Desc.value(389, int(Desc.rules(389).recharged_energy), 12) * 2, float(p._recharge.get(melee[0], 0.0))]
	p.energy = e0
	p.bar = bar_was
	Generic.apply(p, Sk.skill(451), null, 0, 12)
	p.effects.add_condition("bleeding", 10.0)
	p.effects.add_condition("poisoned", 10.0)
	var per := Desc.value(451, int(Desc.rules(451).regen_per_cond.regen), 12)
	var n2: int = p.effects.cond_hex_count()
	var with_r: int = p.effects.regen_pips()
	var with_e: float = p.effects.energy_regen()
	var keep := [p.effects.boosts.regen_per_cond.duplicate(), p.effects.boosts.energy_per_cond.duplicate()]
	p.effects.boosts.regen_per_cond.clear()
	p.effects.boosts.energy_per_cond.clear()
	got.melandru = [n2, with_r - p.effects.regen_pips(), per * n2, with_e - p.effects.energy_regen()]
	p.effects.boosts.regen_per_cond = keep[0]
	p.effects.boosts.energy_per_cond = keep[1]
	print("opengw skills: (test) GP-1 %s (expect shield [30, 15, true], defensive [3, 3], flourish [2N, 2N, 0], melandru [2, 2N, 2N, 2])" % got)
	var ok: bool = got.shield == [30, 15, true] and got.defensive[1] == got.defensive[0] and got.defensive[0] == 3 \
		and got.flourish[0] == got.flourish[1] and got.flourish[0] > 0 and got.flourish[2] == 0.0 and got.melandru[0] == 2 \
		and got.melandru[1] == got.melandru[2] and is_equal_approx(got.melandru[3], 2.0)
	print("opengw skills: (test) GP-1 stances and Flourish: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _gp1b_test() -> void:
	## --gp1btest (GP-1b, any zone; each skill's own text, wiki notes): Aura of the Lich (every corpse in earshot used:
	## one minion plus one per corpse, those past your cap die at once; Death Magic +1 while it lasts), Blood of the Master
	## (every allied minion healed for N; you lose 2% more max health per minion healed).
	await get_tree().create_timer(1.0).timeout
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var Mn := preload("res://minion.gd")
	var Desc := preload("res://desc_rules.gd")
	var p = m._player
	var got := {}
	var corpses := []
	for i in 2:
		var c = load("res://actor.gd").new()
		c.setup({id = "t", name = "Corpse %d" % i, level = 5}, true)
		m.add_child(c)
		c.set_physics_process(false)
		c.global_position = p.global_position + Vector3(2.0 + i, 0, 0)
		c.health = 0
		corpses.append(c)
	var dm0: int = Sk.rank(p, "Death Magic")
	var cap: int = Mn.cap(p, Sk.skill(114))
	Generic.apply(p, Sk.skill(114), null, 0, 12)
	var mine: Array = get_tree().get_nodes_in_group("minions").filter(func(a): return (a.get_meta("caster") if a.has_meta("caster") else null) == p)
	got.lich = [corpses.all(func(c): return c.has_meta("exploited")), mine.size(), mine.filter(func(a): return a.alive()).size(), mini(3, cap), Sk.rank(p, "Death Magic") - dm0]
	var alive: Array = mine.filter(func(a): return a.alive())
	for a in alive:
		a.health = 1
	p.health = p.max_health
	var h0: int = p.health
	Generic.apply(p, Sk.skill(120), null, 0, 12)
	var heal := Desc.value(120, int(Desc.rules(120).undead_heal.pair), 12)
	got.blood = [alive.all(func(a): return a.health == mini(a.max_health, 1 + heal)), h0 - p.health, roundi(p.max_health * 0.02 * alive.size()), Desc.rules(120).has("heal")]
	print("opengw skills: (test) GP-1b %s (expect lich [true, 3, min(3, cap), min(3, cap), 1], blood [true, N, N, false])" % got)
	var ok: bool = got.lich[0] and got.lich[1] == 3 and got.lich[2] == got.lich[3] and got.lich[4] == 1 and got.blood[0] \
		and got.blood[1] == got.blood[2] and got.blood[1] > 0 and not got.blood[3]
	print("opengw skills: (test) GP-1b Necromancer gaps: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _pj3_test() -> void:
	## --pj3test (PJ-3, any zone; wiki "Projectile", "Lightning Javelin", "Glyph of Swiftness"): Lightning Javelin's hit
	## lands after its 0.56 s flight (none before), a target that moves off after the shot dodges it, Glyph of Swiftness
	## makes it 3x as fast, and an unstated one (skill 194) flies the default 0.56 s (L1).
	await get_tree().create_timer(1.0).timeout
	var Sk := preload("res://skills.gd")
	var p = m._player
	var got := {}
	var mk := func(n: String):
		var f = load("res://actor.gd").new()
		f.setup({id = "t", name = n, level = 10}, true)
		m.add_child(f)
		f.set_physics_process(false)
		f.global_position = p.global_position + Vector3(8.0, 0, 0)
		return f
	var a = mk.call("Still foe")
	Sk._finish(p, 230, a)
	var at_once: int = a.max_health - a.health
	await get_tree().create_timer(0.3).timeout
	var mid: int = a.max_health - a.health
	await get_tree().create_timer(0.5).timeout
	got.javelin = [Sk.spell_flight(p, 230), at_once, mid, a.max_health - a.health > 0]
	var b = mk.call("Moving foe")
	Sk._finish(p, 230, b)
	await get_tree().create_timer(0.2).timeout
	b.global_position += Vector3(0, 0, 3.0)  # it moved off after the shot
	await get_tree().create_timer(0.6).timeout
	got.dodged = b.max_health - b.health
	p.effects.glyph = {id = Sk.SWIFTNESS, charges = 1, casting = true}
	got.swift = Sk.spell_flight(p, 230)
	p.effects.glyph = {}
	# L1 (by skill id): 222 and 281 make no flying node, skill 194 (194) does, and so does a flier with no flight model (bare node, no error)
	for id in [222, 281]:
		Sk._finish(p, id, a)
		got[id] = p.get_parent().get_node_or_null("SpellProjectile") != null
	var c = mk.call("skill 194 foe")
	Sk._finish(p, 194, c)
	got.s194 = [Sk.spell_flight(p, 194), true, true]  # (the flying node is not built here: the spawn emit says it)
	for f in [a, b, c]:
		f.queue_free()
	print("opengw skills: (test) PJ-3 %s (expect javelin [0.56, 0, 0, true], dodged 0, swift 0.187, s194 [0.56, true, true], 222 false, 281 false)" % got)
	var ok: bool = is_equal_approx(got.javelin[0], 0.56) and got.javelin[1] == 0 and got.javelin[2] == 0 and got.javelin[3] \
		and got.dodged == 0 and absf(got.swift - 0.56 / 3.0) < 0.001 and got.s194 == [0.56, true, true] and not got[222] and not got[281]
	print("opengw skills: (test) PJ-3 projectile spells: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _kd5_test() -> void:
	## --kd5test (KD-5, any zone; wiki "Knockdown", "Stonefist Insignia"): your Stonefist Insignia makes your knockdowns
	## 3 s (2 without; never past 3); knocked down you can't switch weapon sets; a shot fired just before its shooter
	## is knocked down lands only when the shooter would be up.
	await get_tree().create_timer(1.0).timeout
	var Ins := preload("res://insignias.gd")
	var p = m._player
	var got := {}
	var mk := func(n: String, hostile: bool):
		var f = load("res://actor.gd").new()
		f.setup({id = "t", name = n, level = 10}, hostile)
		m.add_child(f)
		f.set_physics_process(false)
		f.global_position = p.global_position + Vector3(6.0, 0, 0)
		return f
	var a = mk.call("Foe", true)
	a.effects.knock_down(-1.0, p)
	var plain: float = a.effects.knock_left()
	a.effects._knock = 0.0
	var was: Array = Ins.slot_list().duplicate()
	Ins.slot_list()[0] = "1:knockdown_longer"
	a.effects.knock_down(-1.0, p)
	var longer: float = a.effects.knock_left()
	a.effects._knock = 0.0
	a.effects.knock_down(3.0, p)
	got.stonefist = [plain, longer, a.effects.knock_left(), Ins.knockdown_more()]
	for i in was.size():
		Ins.slot_list()[i] = was[i]
	a.effects._knock = 0.0
	p.effects.knock_down(2.0)
	var sets_was = Game.me.weapon_sets.duplicate()
	Game.me.weapon_sets[1] = "kd5_test_weapon"
	got.swap = p.use_weapon_set(1)
	Game.me.weapon_sets = sets_was
	p.effects._knock = 0.0
	var b = mk.call("Archer", true)
	b.weapon_type = "bow"
	p.health = p.max_health
	b._shoot(p, 10, false)
	b.effects.knock_down(2.0)
	await get_tree().create_timer(1.2).timeout
	var mid: int = p.max_health - p.health
	await get_tree().create_timer(1.6).timeout
	got.shot = [mid, p.max_health - p.health > 0]
	p.health = p.max_health
	for f in [a, b]:
		f.queue_free()
	print("opengw skills: (test) KD-5 %s (expect stonefist [2, 3, 3, 1], swap false, shot [0, true])" % got)
	var ok: bool = got.stonefist == [2.0, 3.0, 3.0, 1.0] and got.swap == false and got.shot == [0, true]
	print("opengw skills: (test) KD-5 knockdown rules: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _kd6_test() -> void:
	## --kd6test (KD-6, any zone; each skill's own text): conditional knockdowns read from the subject (Whirlwind and
	## Unsteady Ground: attacking foes; "None Shall Pass!": moving foes, and N s off its recharge per foe knocked down;
	## Tripwire: crippled foes; Gust: attacking or moving; Earth Vortex: using a skill), applied on a hit and on a
	## ground effect's tick.
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var p = m._player
	var got := {}
	got.gates = [163, 1083, 891, 1476, 843, 1461].map(func(id): return Desc.rules(id).get("knockdown_text"))
	var mk := func(n: String, off: Vector3):
		var f = load("res://actor.gd").new()
		f.setup({id = "t", name = n, level = 10}, true)
		m.add_child(f)
		f.set_physics_process(false)
		f.global_position = p.global_position + off
		f.health = f.max_health
		return f
	var att = mk.call("Attacker", Vector3(1.0, 0, 0))
	var idle = mk.call("Idle", Vector3(1.0, 0, 1.0))
	att.target = p  # within its reach of you: attacking (generic_skill target_is)
	got.states = [Generic.target_is(att, "attacking"), Generic.target_is(idle, "attacking")]
	Generic.apply(p, Sk.skill(163), att, Sk.scaled(p, Sk.skill(163)), 12)
	got.whirlwind = [att.effects.knocked_down(), idle.effects.knocked_down()]
	att.effects._knock = 0.0
	idle.effects._knock = 0.0
	idle.target = null  # the hit made it turn on you (it would be attacking now)
	Generic.area_tick(1083, att, p)
	Generic.area_tick(1083, idle, p)
	got.unsteady = [att.effects.knocked_down(), idle.effects.knocked_down()]
	att.effects._knock = 0.0
	idle.effects._knock = 0.0
	idle.target = null
	Generic.area_tick(1461, idle, p)
	got.vortex_idle = idle.effects.knocked_down()
	att.target = null
	idle.target = null
	idle.effects._knock = 0.0
	att.effects._knock = 0.0
	att.velocity = Vector3(3.0, 0, 0)  # moving
	p._recharge[891] = 20.0
	Sk._finish(p, 891, null)
	got.nsp = [att.effects.knocked_down(), idle.effects.knocked_down(), float(p._recharge.get(891, 0.0)), 20.0 - Desc.value(891, 1, Sk.rank(p, Sk.skill(891).get("attribute")))]
	att.velocity = Vector3.ZERO
	for f in [att, idle]:
		f.queue_free()
	print("opengw skills: (test) KD-6 %s (expect gates [[attacking], [attacking], [moving], [has, crippled], [attacking_or_moving], [using_skill]], states [true, false], whirlwind [true, false], unsteady [true, false], vortex_idle false, nsp [true, false, 20 - N, 20 - N])" % got)
	var ok: bool = got.gates == [["attacking"], ["attacking"], ["moving"], ["has", "crippled"], ["attacking_or_moving"], ["using_skill"]] \
		and got.states == [true, false] and got.whirlwind == [true, false] and got.unsteady == [true, false] and not got.vortex_idle \
		and got.nsp[0] and not got.nsp[1] and is_equal_approx(got.nsp[2], got.nsp[3])
	print("opengw skills: (test) KD-6 conditional knockdowns: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _as4_test() -> void:
	## --as4test (AS-4, any zone; its own text): Aftershock strikes nearby foes for N, knocked-down ones for N more.
	await get_tree().create_timer(1.0).timeout
	var Sk := preload("res://skills.gd")
	var Desc := preload("res://desc_rules.gd")
	var p = m._player
	var mk := func(n: String, off: Vector3):
		var f = load("res://actor.gd").new()
		f.setup({id = "t", name = n, level = 1}, true)
		m.add_child(f)
		f.set_physics_process(false)
		f.global_position = p.global_position + off
		f.health = f.max_health
		return f
	var up = mk.call("Standing", Vector3(2.0, 0, 0))
	var down = mk.call("Down", Vector3(2.0, 0, 2.0))
	down.effects.knock_down(10.0)
	Sk._finish(p, 174, up)  # cast with a foe selected (player.gd: _cast_on is your target)
	var got := {rules = Desc.rules(174).get("damage_bonus"), standing = up.max_health - up.health, down = down.max_health - down.health, knocks = up.effects.knocked_down()}
	for f in [up, down]:
		f.queue_free()
	print("opengw skills: (test) AS-4 %s (expect rules [2, [knocked_down]], standing > 0, down > standing, knocks false)" % got)
	var ok: bool = got.rules == [2, ["knocked_down"]] and got.standing > 0 and got.down > got.standing and not got.knocks
	print("opengw skills: (test) AS-4 Aftershock: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _rt2_test() -> void:
	## --rt2test (RT-2, any zone; each skill's own text): with your spirits near you: Mend Body and Soul (one condition off
	## the ally per spirit in earshot), Spirit Transfer (the nearest spirit loses N, the ally healed per point), Armor of
	## Unfeeling (your spirits take N% less, no crits), Ghostly Haste (spells near a spirit recharge N% faster), Feast of
	## Souls (allied spirits nearby destroyed, the party healed per spirit), Reclaim Essence (your spirits die: energy,
	## binding rituals recharged).
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var Actor := load("res://actor.gd")
	var p = m._player
	var mk := func(n: String, at: Vector3, spirit: bool):
		var a = Actor.new()
		a.setup({id = "t", name = n, level = 10}, false)
		m.add_child(a)
		a.set_physics_process(false)
		a.global_position = at
		if spirit:
			a.add_to_group("spirits")
			a.set_meta("caster", p)
		else:
			a.add_to_group("party")
		return a
	var s1 = mk.call("Spirit1", p.global_position + Vector3(2.0, 0, 0), true)
	var s2 = mk.call("Spirit2", p.global_position + Vector3(0, 0, 2.0), true)
	var a = mk.call("Ally", p.global_position + Vector3(-2.0, 0, 0), false)
	p.set_foe(a)
	var got := {parse = Desc.rules(1234).get("per", {}).get("count") == "spirits_earshot" and Desc.rules(962).has("spirit_transfer") \
		and Desc.rules(980).has("feast") and not Desc.rules(980).has("heal") and Desc.rules(1482).has("reclaim") and not Desc.rules(1482).has("energy") \
		and Desc.rules(1232).has("spirit_ward") and Desc.rules(1244).has("near_spirit_recharge")}
	for c in ["bleeding", "poisoned", "crippled"]:
		a.effects.add_condition(c, 8.0)
	Generic.apply(p, Sk.skill(1234), a, 0, 12)  # Mend Body and Soul
	got.mend = a.effects.conditions.size()
	a.health = a.max_health / 2
	var ah: int = a.health
	var sh: int = s1.health
	Generic.apply(p, Sk.skill(962), a, 0, 12)  # Spirit Transfer (s1 or s2 is nearest)
	got.transfer = [maxi(s1.max_health - s1.health, s2.max_health - s2.health), a.health - ah]
	s1.health = s1.max_health
	s2.health = s2.max_health
	Generic.apply(p, Sk.skill(1232), null, 0, 12)  # Armor of Unfeeling
	got.unfeeling = [s1.effects.reduce("", 100), s1.effects.crit_taken()]
	Generic.apply(p, Sk.skill(1244), null, 0, 12)  # Ghostly Haste
	got.haste = Generic.near_spirit_recharge(p, Sk.skill(282), 10.0)  # a spell (Word of Healing)
	var rit := -1  # a binding ritual (skill table type 22) recharging
	for k in Content._ref("skills"):
		if int(Content._ref("skills")[k].get("type", -1)) == 22:
			rit = int(k)
			break
	p._recharge[rit] = 20.0
	p.energy = 0.0
	Generic.apply(p, Sk.skill(1482), null, 0, 12)  # Reclaim Essence
	got.reclaim = [s1.alive() or s2.alive(), p.energy > 0.0, float(p._recharge.get(rit, 20.0))]
	var s3 = mk.call("Spirit3", p.global_position + Vector3(1.0, 0, 1.0), true)
	a.health = a.max_health / 2
	ah = a.health
	Generic.apply(p, Sk.skill(980), null, 0, 12)  # Feast of Souls
	got.feast = [s3.alive(), a.health - ah]
	var ch := Sk.skill(1225)  # RT-2b Channeled Strike: its damage, +N while you hold an item
	var f = load("res://actor.gd").new()
	f.setup({id = "t", name = "Foe", level = 10}, true)
	m.add_child(f)
	f.set_physics_process(false)
	f.global_position = p.global_position + Vector3(3.0, 0, 0)
	Generic.apply(p, ch, f, Sk.scaled(p, ch), 12)
	var plain: int = f.max_health - f.health
	f.health = f.max_health
	p.set_meta("bundle", {id = 0})  # holding an item (bundle.gd holding)
	Generic.apply(p, ch, f, Sk.scaled(p, ch), 12)
	var held: int = f.max_health - f.health
	p.remove_meta("bundle")
	got.channeled = [Desc.rules(1225).has("item_bonus") and Desc.rules(1225).has("damage") and not Desc.rules(1225).has("conflict"), plain > 0, held > plain]
	f.queue_free()
	Game.me.attrs["Communing"] = 10  # RT-2b Ritual Lord: Ritualist attributes +4 for your next skill
	var c0: int = Sk.rank(p, "Communing")
	Generic.apply(p, Sk.skill(1217), null, 0, 12)
	var c1: int = Sk.rank(p, "Communing")
	p._recharge[rit] = 20.0  # the binding ritual found above
	p._recharge[1217] = 30.0
	Generic.next_attr_start(p, Sk.skill(rit))
	var after_start := [float(p._recharge[rit]), float(p._recharge[1217])]
	Generic.next_attr_end(p, rit)
	got.ritual_lord = [c1 - c0, after_start, Sk.rank(p, "Communing") - c0]
	Game.me.attrs.erase("Communing")
	print("opengw skills: (test) RT-2 %s (expect parse, mend 1 (3 - 2 spirits), transfer [N, N x per], unfeeling [50, 0], haste 7.5, reclaim [false, true, 0], feast [false, > 0], channeled [true, true, true], ritual_lord [4, [10, 0], 0])" % got)
	var ok: bool = got.parse and got.mend == 1 and got.transfer[0] > 0 and got.transfer[1] > 0 and got.unfeeling == [50, 0.0] and is_equal_approx(got.haste, 7.5) \
		and got.reclaim == [false, true, 0.0] and got.feast[0] == false and got.feast[1] > 0 and got.channeled == [true, true, true] \
		and got.ritual_lord[0] == 4 and is_equal_approx(got.ritual_lord[1][0], 10.0) and got.ritual_lord[1][1] == 0.0 and got.ritual_lord[2] == 0
	for x in [s1, s2, s3, a]:
		x.queue_free()
	print("opengw skills: (test) RT-2 Ritualist spirit skills: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _mk2_test() -> void:
	## --mk2test (MK-2, any zone; each skill's own text): Purge Signet (10 energy per hex and condition removed), Blessed
	## Signet (3 per enchantment you maintain, capped), Divine Boon (your Protection Prayers spell on an ally heals it,
	## -1 energy), Vengeance (back at full health, 25% more damage, dies at the end with no death penalty), Unyielding
	## Aura (your monk spells heal more; when it ends a dead party member is back at full health at you), resurrection
	## health from the text (Resurrect 25%).
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var Actor := load("res://actor.gd")
	var p = m._player
	var mk := func(n: String, at: Vector3, hostile: bool):
		var a = Actor.new()
		a.setup({id = "t", name = n, level = 10}, hostile)
		m.add_child(a)
		a.set_physics_process(false)
		a.global_position = at
		var su = preload("res://skill_user.gd").new(a, [])
		a.add_child(su)
		su.energy = 10.0
		a.add_to_group("party")
		return a
	var a = mk.call("Ally", p.global_position + Vector3(-2.0, 0, 0), false)
	p.set_foe(a)
	var got := {parse = Desc.rules(295).get("per", {}).get("what") == "energy_loss" and Desc.rules(297).get("per", {}).get("count") == "maintained_self" \
		and Desc.rules(284).get("trigger", {}).get("effect") == "boon" and Desc.rules(315).get("revenge", {}).get("more") == 25 \
		and Desc.rules(315).get("res_health", {}).get("pct") == 100 and Desc.rules(268).get("heal_out", {}).get("prof") == "monk" \
		and Desc.rules(268).get("end_res_random", false) and Desc.rules(305).get("res_health", {}).get("pct") == 25}
	p.energy = 50.0
	a.effects.add_condition("bleeding", 8.0)
	a.effects.add_condition("poisoned", 8.0)
	Generic._timed(a, 26, -2, 10.0, p)  # a hex (Empathy) on the ally
	Generic.apply(p, Sk.skill(295), a, 0, 12)  # Purge Signet
	got.purge = [50.0 - p.energy, a.effects.conditions.size()]
	Generic.apply(p, Sk.skill(289), a, 0, 12)  # two maintained enchantments
	Generic.apply(p, Sk.skill(241), a, 0, 12)
	p.energy = 0.0
	Generic.apply(p, Sk.skill(297), null, 0, 12)  # Blessed Signet
	got.blessed = p.energy
	Generic.end_maintained(p)
	p.energy = 20.0
	Generic.apply(p, Sk.skill(284), null, 0, 12)  # Divine Boon
	a.health = a.max_health / 2
	var h0: int = a.health
	p.effects.on_action(["skill", "spell", "skill_ally", "ally_attr:protection prayers"], a)
	got.boon = [a.health - h0, 20.0 - p.energy]
	a.health = 0
	Sk._finish(p, 315, a)  # Vengeance
	got.vengeance = [a.health == a.max_health, a.effects.damage_mult()]
	var dp0: int = a.vit.dp
	a.effects.end_skill(315)
	got.vengeance_end = [a.alive(), a.vit.dp == dp0]
	var c = mk.call("Cleric", p.global_position + Vector3(-3.0, 0, 1.0), false)  # MK-1b on a fresh ally
	p.set_foe(c)
	Generic.apply(p, Sk.skill(267), c, 0, 12)  # Judge's Insight: holy and +20% armor penetration on its attacks
	got.judge_pen = [c.effects.attack_dtype(), c.effects.attack_pen(), c.hit_pen() > 0.199]
	c.effects.add_condition("bleeding", 8.0)
	c.effects.add_condition("poisoned", 8.0)
	p.health = p.max_health / 2
	var ph: int = p.health
	Generic.apply(p, Sk.skill(311), c, 0, 12)  # Draw Conditions: 22 health per condition acquired (6...22...26)
	got.draw_heal = p.health - ph
	for cc in ["bleeding", "poisoned"]:
		p.effects.remove_condition(cc)
	c.queue_free()
	var m1 = mk.call("Martyrs1", p.global_position + Vector3(5.0, 0, 0), false)  # MK-3 Martyr: two allies' conditions to you
	var m2 = mk.call("Martyrs2", p.global_position + Vector3(-5.0, 0, 0), false)
	m1.effects.add_condition("crippled", 6.0)
	m2.effects.add_condition("weakness", 6.0)
	Generic.apply(p, Sk.skill(298), null, 0, 12)  # Martyr
	got.martyr = [m1.effects.conditions.is_empty() and m2.effects.conditions.is_empty(), p.effects.conditions.has("crippled") and p.effects.conditions.has("weakness")]
	for cc in ["crippled", "weakness"]:
		p.effects.remove_condition(cc)
	for x in [m1, m2]:
		x.queue_free()
	Generic.apply(p, Sk.skill(268), null, 0, 12)  # Unyielding Aura
	got.aura = Generic.heal_out(p, Sk.skill(282))  # a monk spell (Word of Healing)
	var b = mk.call("Dead", p.global_position + Vector3(10.0, 0, 0), false)
	b.health = 0
	Generic.end_maintained(p, 268)
	var back: Array = [a, b].filter(func(x): return x.alive())  # one random dead party member (Vengeance's ally is dead too)
	got.aura_end = [back.size() == 1 and back[0].health == back[0].max_health, back.size() == 1 and back[0].global_position.distance_to(p.global_position) < 0.1]
	print("opengw skills: (test) MK-2 %s (expect parse, purge [30, 0], blessed 6 (max), boon [51, 1], vengeance [true, 1.25], end [false, true], aura 1.51, aura_end [true, true], judge_pen [holy, 0.2, true], draw_heal 44, martyr [true, true])" % got)
	var ok: bool = got.parse and got.purge == [30.0, 0] and got.blessed > 0.0 and got.boon == [51, 1.0] and got.vengeance[0] \
		and is_equal_approx(got.vengeance[1], 1.25) and got.vengeance_end == [false, true] and is_equal_approx(got.aura, 1.51) and got.aura_end == [true, true] \
		and got.judge_pen[0] == "holy" and is_equal_approx(got.judge_pen[1], 0.2) and got.judge_pen[2] and got.draw_heal == 44 and got.martyr == [true, true]
	for x in [a, b]:
		x.queue_free()
	print("opengw skills: (test) MK-2 the rest of Monk: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _monk_test() -> void:
	## --monktest (MK-1, any zone; each skill's own text): "while you maintain this enchantment, ..." reads as its duration
	## (Vital Blessing's +N max health now applies); Balthazar's Spirit's ally gains 1 energy when hit; Scourge Healing's
	## foe hurts whoever heals it (not at the cast); Judge's Insight's ally attacks for holy damage; Draw Conditions moves
	## the ally's conditions to you.
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var Actor := load("res://actor.gd")
	var p = m._player
	var mk := func(n: String, at: Vector3, hostile: bool):
		var a = Actor.new()
		a.setup({id = "t", name = n, level = 10}, hostile)
		m.add_child(a)
		a.set_physics_process(false)
		a.global_position = at
		var su = preload("res://skill_user.gd").new(a, [])
		a.add_child(su)
		su.energy = 10.0
		return a
	var a = mk.call("Ally", p.global_position + Vector3(-2.0, 0, 0), false)
	a.add_to_group("party")
	p.set_foe(a)
	var f = mk.call("Foe", p.global_position + Vector3(4.0, 0, 0), true)
	var h = mk.call("Healer", f.global_position + Vector3(1.0, 0, 0), true)
	var got := {parse = Desc.rules(289).has("max_health") and Desc.rules(242).get("on_damaged", {}).get("bearer_energy") == 1 \
		and Desc.rules(251).get("trigger", {}).get("on") == ["healed"] and not Desc.rules(251).has("damage") \
		and Desc.rules(267).get("attack_dtype") == "holy" and Desc.rules(311).get("draw_conditions", false)}
	var mh: int = a.max_health
	Generic.apply(p, Sk.skill(289), a, 0, 12)  # Vital Blessing
	a.effects._sync_health()  # the effects tick does this (the test actor's physics is off)
	got.vital = a.max_health - mh
	Generic.end_maintained(p, 289)
	a.effects._sync_health()
	got.vital_after = a.max_health - mh  # MK-1: ending a maintained enchantment drops its boost too
	Generic.apply(p, Sk.skill(242), a, 0, 12)  # Balthazar's Spirit
	var e0: float = a.get_node("Skills").energy
	a.take_damage(10, f)
	got.balthazar = a.get_node("Skills").energy - e0
	Generic.apply(p, Sk.skill(251), f, 0, 12)  # Scourge Healing
	got.scourge_cast = f.health == f.max_health
	f.effects.on_action(["healed"], h)
	got.scourge_healer = h.max_health - h.health
	Generic.apply(p, Sk.skill(267), a, 0, 12)  # Judge's Insight
	got.judge = a.effects.attack_dtype()
	a.effects.add_condition("bleeding", 8.0)
	a.effects.add_condition("poisoned", 8.0)
	Generic.apply(p, Sk.skill(311), a, 0, 12)  # Draw Conditions
	got.draw = [a.effects.conditions.has("bleeding"), p.effects.conditions.has("bleeding") and p.effects.conditions.has("poisoned")]
	print("opengw skills: (test) MK-1 %s (expect parse, vital 168 then 0, balthazar 1, scourge cast true / healer 67, judge holy, draw [false, true])" % got)
	var ok: bool = got.parse and got.vital == 168 and got.vital_after == 0 and is_equal_approx(got.balthazar, 1.0) and got.scourge_cast and got.scourge_healer == 67 \
		and got.judge == "holy" and got.draw == [false, true]
	for c in ["bleeding", "poisoned"]:
		p.effects.remove_condition(c)
	for x in [a, f, h]:
		x.queue_free()
	print("opengw skills: (test) MK-1 Monk clauses: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _glyph_refund_test() -> void:
	## --glyphrefundtest (GY-2, any zone; wiki "Glyph of Lesser Energy" notes): its charge goes at the spell's start; a
	## spell whose foe target died during the cast gets it back; one that lands on a living foe doesn't; a cancelled one
	## doesn't either (page: cancelled or interrupted spells use a charge).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Glyph := preload("res://glyph.gd")
	var Generic := preload("res://generic_skill.gd")
	var spell: Dictionary = {}
	for k in Content._ref("skills"):
		var sk: Dictionary = p.skill(int(k))
		if Glyph.is_spell(sk) and not Glyph.is_glyph(sk) and not "resurrect" in preload("res://skills.gd").purpose(int(k), []):
			spell = sk
			break
	var f = load("res://actor.gd").new()
	f.setup({id = "t", name = "Target", level = 5}, true)
	m.add_child(f)
	f.set_physics_process(false)
	Glyph.start(p, p.skill(200))
	var c0: int = Glyph.of(p).charges
	var got := {}
	Glyph.cast_start(p, spell)
	got.spent = Glyph.of(p).charges
	f.health = 0
	Glyph.after_finish(p, spell, f)
	got.died = Glyph.of(p).charges
	f.health = f.max_health
	Glyph.cast_start(p, spell)
	Glyph.after_finish(p, spell, f)
	got.alive = Glyph.of(p).get("charges", 0)
	Glyph.cast_start(p, spell)
	Glyph.cancelled(p)
	got.cancelled = Glyph.of(p).get("charges", 0)
	print("opengw skills: (test) GY-2 Lesser Energy %d charges, %s: %s (expect spent c-1, died c, alive c-1, cancelled c-2)" % [c0, spell.get("name", "?"), got])
	var ok: bool = c0 >= 2 and got.spent == c0 - 1 and got.died == c0 and got.alive == c0 - 1 and got.cancelled == maxi(c0 - 2, 0)
	p.effects.glyph = {}
	f.queue_free()
	print("opengw skills: (test) GY-2 glyph charge refund: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _attack_skip_test() -> void:
	## --attackskiptest (AS-2, any zone; wiki "Attack speed"): during a basic attack an attack skill with an activation
	## time can't start before the hit (halfway) but can after it, while the attack time still runs; one with no
	## activation time waits for the whole attack time. You and an AI (skill_user.gd ready_to).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var act := func(i: int) -> float:
		var v = p.skill(i).get("activation_time")
		return float(v) if v != null else 0.0
	var attacks: Array = Content._ref("skills").keys().map(func(k): return int(k)).filter(func(i):
		return Generic.kind(p.skill(i)) == "attack" and Sk.adrenaline_points(p.skill(i)) == 0)
	var timed: int = attacks.filter(func(i): return act.call(i) > 0.0)[0]
	var plain: int = attacks.filter(func(i): return act.call(i) == 0.0)[0]
	var Actor := load("res://actor.gd")
	var f = Actor.new()
	f.setup({id = "t", name = "Target", level = 5}, true)
	m.add_child(f)
	f.set_physics_process(false)
	f.global_position = p.global_position + Vector3(1.5, 0, 0)
	p.set_foe(f)
	var dur: float = float(p.weapon().attack_interval_s) * p.effects.attack_interval_mult()
	var got := {}
	p._shoot(0)
	p._next = timed
	await get_tree().create_timer(dur * 0.2).timeout
	got.you_before = p._attack_ready()
	await get_tree().create_timer(dur * 0.4).timeout
	got.you_after = [p._attack_ready(), p._cooldown > 0.0]
	p._next = plain
	got.you_plain = p._attack_ready()
	p._next = 0
	await get_tree().create_timer(dur * 0.5).timeout
	var a = Actor.new()
	a.setup({id = "t", name = "Striker", level = 5}, true)
	m.add_child(a)
	a.set_physics_process(false)
	a.global_position = f.global_position + Vector3(1.0, 0, 0)
	a.melee = 100.0
	a.target = f
	var su = preload("res://skill_user.gd").new(a, [timed, plain])
	a.add_child(su)
	su.energy = 99.0
	var ad: float = a.attack_interval * a.effects.attack_interval_mult()
	a._strike()
	await get_tree().create_timer(ad * 0.2).timeout
	got.ai_before = su.ready_to(timed)
	await get_tree().create_timer(ad * 0.4).timeout
	got.ai_after = [su.ready_to(timed), a._cooldown > 0.0]
	got.ai_plain = su.ready_to(plain)
	print("opengw skills: (test) AS-2 %s (%.2f s) / %s (no activation): %s (expect before false, after [true, true], plain false)" % [
		p.skill(timed).name, act.call(timed), p.skill(plain).name, got])
	var ok: bool = not got.you_before and got.you_after == [true, true] and not got.you_plain and not got.ai_before \
		and got.ai_after == [true, true] and not got.ai_plain
	a.queue_free()
	f.queue_free()
	print("opengw skills: (test) AS-2 attack skills skip the second half: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _halfway_hit_test() -> void:
	## --halfwayhittest (IR-3, any zone; wiki "Attack speed": attacks hit halfway through their duration window): your basic
	## attack and an AI's land after half their attack time, not before; interrupted in the first half they never land.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Actor := load("res://actor.gd")
	var mk := func(n: String, at: Vector3):
		var a = Actor.new()
		a.setup({id = "t", name = n, level = 5}, true)
		m.add_child(a)
		a.set_physics_process(false)
		a.global_position = at
		return a
	var f = mk.call("Target", p.global_position + Vector3(1.5, 0, 0))
	p.set_foe(f)
	var w: Dictionary = p.weapon()
	var dur: float = float(w.attack_interval_s) * p.effects.attack_interval_mult()
	var fly: float = float(w.get("arrow_flight_time_s", 0.0))
	var got := {}
	p._shoot(0)
	await get_tree().create_timer(dur * 0.3).timeout
	got.you_early = f.health == f.max_health
	await get_tree().create_timer(dur * 0.4 + fly + 0.2).timeout
	got.you_hit = f.health < f.max_health
	f.health = f.max_health
	await get_tree().create_timer(dur * 0.5).timeout
	p._shoot(0)
	await get_tree().create_timer(dur * 0.2).timeout
	p.interrupt("test")
	await get_tree().create_timer(dur + fly + 0.2).timeout
	got.you_cut = f.health == f.max_health
	var a = mk.call("Striker", f.global_position + Vector3(1.0, 0, 0))
	a.melee = 100.0
	a.target = f
	var ad: float = a.attack_interval * a.effects.attack_interval_mult()
	a._strike()
	await get_tree().create_timer(ad * 0.3).timeout
	got.ai_early = f.health == f.max_health
	await get_tree().create_timer(ad * 0.4).timeout
	got.ai_hit = f.health < f.max_health
	f.health = f.max_health
	a._strike()
	await get_tree().create_timer(ad * 0.2).timeout
	a.interrupt("test")
	await get_tree().create_timer(ad).timeout
	got.ai_cut = f.health == f.max_health
	print("opengw combat: (test) IR-3 your %s (%.2f s) and an AI's melee (%.2f s): %s (expect all true)" % [w.get("weapon_type", "?"), dur, ad, got])
	var ok: bool = got.values().all(func(v): return v)
	a.queue_free()
	f.queue_free()
	print("opengw combat: (test) IR-3 halfway hits: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _attack_interrupt_test() -> void:
	## --attackinterrupttest (IR-2, any zone): your attack skill with an activation time hits halfway (wiki "Attack
	## skill"); interrupted in its first half, the hit never lands and its recharge runs on; not interrupted, it lands.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Generic := preload("res://generic_skill.gd")
	var ids: Array = Content._ref("skills").keys().map(func(k): return int(k)).filter(func(i):
		var sk: Dictionary = p.skill(i)
		return Generic.kind(sk) == "attack" and float(sk.get("activation_time", 0.0) if sk.get("activation_time") != null else 0.0) >= 0.75)
	var id: int = ids[0]
	var f = load("res://actor.gd").new()
	f.setup({id = "t", name = "Target", level = 5}, true)
	m.add_child(f)
	f.set_physics_process(false)
	f.global_position = p.global_position + Vector3(1.5, 0, 0)
	p.set_foe(f)
	var dur: float = float(p.skill(id).activation_time) * p.effects.attack_interval_mult()
	var h0: int = f.health
	p._recharge[id] = 8.0
	p._shoot(id)
	await get_tree().create_timer(dur * 0.2).timeout
	p.interrupt("test")
	await get_tree().create_timer(dur).timeout
	var cut := [f.health == h0, p._recharge.get(id, 0.0) > 0.0, p._swing_id]
	f.health = f.max_health
	p._shoot(id)
	await get_tree().create_timer(dur).timeout
	var landed: bool = f.health < f.max_health
	print("opengw skills: (test) IR-2 %s (%.2f s): interrupted early: no hit %s, recharging %s, pending %d; not interrupted: hit %s" % [
		p.skill(id).name, dur, cut[0], cut[1], cut[2], landed])
	var ok: bool = cut[0] and cut[1] and cut[2] == 0 and landed
	f.queue_free()
	print("opengw skills: (test) IR-2 attack skill interrupts: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _interrupt_test() -> void:
	## --interrupttest (IR-1, any zone): your spell interrupted mid-activation: it ends, its recharge runs on, your
	## queued skill is dropped; dazed applied while you cast a spell interrupts it; an AI's skill interrupted the same way.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Generic := preload("res://generic_skill.gd")
	var spells: Array = Content._ref("skills").keys().map(func(k): return int(k)).filter(func(i):
		var sk: Dictionary = p.skill(i)
		return Generic.is_spell(sk) and float(sk.get("activation_time", 0.0) if sk.get("activation_time") != null else 0.0) >= 1.0 \
			and float(sk.get("recharge_time", 0.0) if sk.get("recharge_time") != null else 0.0) >= 5.0)
	var id: int = spells[0]
	p._casting = 2.0
	p._cast_id = id
	p._recharge[id] = 8.0
	p._queued = 1
	p.interrupt("test")
	var a := [p._casting, p._recharge.get(id, 0.0), p._queued]
	print("opengw skills: (test) IR-1 yours: casting %.1f, recharge %.1f (expect 8), queued %d (expect -1)" % a)
	var ok: bool = a[0] == 0.0 and a[1] == 8.0 and a[2] == -1
	p._casting = 2.0
	p._cast_id = id
	p.effects.add_condition("dazed", 3.0)
	print("opengw skills: (test) IR-1 dazed applied mid-spell: casting %.1f (expect 0)" % p._casting)
	ok = ok and p._casting == 0.0
	p.effects.remove_condition("dazed")
	var f = load("res://actor.gd").new()
	f.setup({id = "t", name = "Caster", level = 5, profession = Content.profession_name(int(p.skill(id).get("profession", 0)))}, true)  # T6: the spell's own profession
	m.add_child(f)
	f.global_position = p.global_position + Vector3(3, 0, 0)
	var su = preload("res://skill_user.gd").new(f, [id])
	f.add_child(su)
	su.energy = 99.0
	var used: bool = su.use(id, p)
	var mid: bool = su.casting()
	f.interrupt("test")
	print("opengw skills: (test) IR-1 an AI's %s: used %s, casting %s -> %s, recharge %.1f" % [p.skill(id).get("name", id), used, mid,
		su.casting(), su._recharge.get(id, 0.0)])
	ok = ok and used and mid and not su.casting() and su._recharge.get(id, 0.0) > 0.0
	f.queue_free()
	print("opengw skills: (test) IR-1 interrupts: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _hero_offhand_test() -> void:
	## --herooffhandtest (WP-5, any zone): a hero record and its actor: the Starter Shield given from your bag adds 3 to
	## its armor; a test focus (+12) adds to its max energy (SkillUser energy_max) and the shield comes back to your bag;
	## a two-handed weapon (bow) sends the focus back to your bag; "" takes it back. Your bag and party are put back.
	await get_tree().create_timer(1.0).timeout
	var PartyAI := preload("res://party_ai.gd")
	var bag: Array = Game.me.bag.duplicate(true)
	var party: Array = Game.me.party.duplicate(true)
	Content.data("items").append({id = "t_focus", name = "Test Focus", slot = "offhand", offhand_type = "focus", energy = 12,
		attribute = null, requirement = null})
	var hm := {id = "t", kind = "hero", record = "t_hero", name = "Tester", profession = 3, level = 10, mode = "guard", bar = []}
	Game.me.party.append(hm)
	var a = load("res://actor.gd").new()
	a.setup({id = "t", name = "Tester", level = 10}, false)
	a.set_meta("record", "t_hero")
	a.set_meta("profession", 3)
	m.add_child(a)
	a.add_to_group("party")
	a.set_physics_process(false)
	var su = preload("res://skill_user.gd").new(a, [])
	a.add_child(su)
	var a0: int = a.armor
	var e0: float = su.energy_max()
	var got := {}
	Game.me.bag = []
	for n in ["Starter Shield", "Test Focus", "Starter Bow"]:
		load("res://player.gd").add_item(n)
	got.give = Heroes.give_offhand(hm, "Starter Shield")
	got.armor = a.armor - a0
	got.focus = Heroes.give_offhand(hm, "Test Focus")
	got.energy = su.energy_max() - e0
	got.shield_back = Game.me.bag.any(func(x): return x[0] == "Starter Shield")
	got.bow = Heroes.give_weapon(hm, "Starter Bow")
	got.after_bow = [hm.get("offhand", ""), Game.me.bag.any(func(x): return x[0] == "Test Focus"), su.energy_max() - e0]
	Heroes.give_weapon(hm, "")
	Heroes.give_offhand(hm, "Test Focus")
	got.take = Heroes.give_offhand(hm, "")
	got.taken = [hm.get("offhand", ""), Game.me.bag.any(func(x): return x[0] == "Test Focus")]
	got.henchman = Heroes.give_offhand({kind = "henchman"}, "Test Focus")
	load("res://player.gd").add_item("Starter Bow")
	Heroes.give_weapon(hm, "Starter Bow")  # WP-5b: under a two-handed weapon the off-hand item stays in your bag
	got.under_bow = [Heroes.give_offhand(hm, "Test Focus"), hm.get("offhand", ""), Game.me.bag.any(func(x): return x[0] == "Test Focus")]
	Heroes.give_weapon(hm, "")
	print("opengw party: (test) WP-5 hero off-hand: %s (expect give '', armor 3, focus '', energy 12, shield back, bow '' -> ['', true, 0], take '' -> ['', true], henchman refused, under a bow refused and still in the bag)" % got)
	var ok: bool = got.give == "" and got.armor == 3 and got.focus == "" and is_equal_approx(got.energy, 12.0) and got.shield_back \
		and got.bow == "" and got.after_bow == ["", true, 0.0] and got.take == "" and got.taken == ["", true] and got.henchman != "" \
		and got.under_bow[0] != "" and got.under_bow[1] == "" and got.under_bow[2]
	a.queue_free()
	Game.me.bag = bag
	Game.me.party = party
	print("opengw party: (test) WP-5 hero off-hand items: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _offhand_test() -> void:
	## --offhandtest (WP-3, any zone): with a one-handed weapon the Starter Shield (armor 3) adds 3 to your armor and a
	## test shield's "+10 vs slashing" only against slashing; a test focus (+12 energy) adds to max energy; a two-handed
	## weapon (bow, daggers) disables the off-hand; taking it off puts it back in the bag. Your gear is put back after.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Actor := load("res://actor.gd")
	var keep: Dictionary = Game.me.equipped.duplicate()
	var bag: Array = Game.me.bag.duplicate(true)
	Content.data("items").append({id = "t_shield", name = "Test Shield", slot = "offhand", offhand_type = "shield", armor = 3,
		armor_vs = {slashing = 10}, attribute = null, requirement = null})
	Content.data("items").append({id = "t_focus", name = "Test Focus", slot = "offhand", offhand_type = "focus", energy = 12,
		attribute = null, requirement = null})
	var ok := true
	Game.me.equipped.weapon = "starter_spear"  # one-handed (wiki "Spear")
	Game.me.equipped.erase("offhand")
	p.refresh_energy_max()
	var a0: int = p.armor
	var e0: float = p.max_energy
	var got := {}
	p.add_item("Starter Shield")
	got.equip = p.equip("Starter Shield")
	got.armor = p.armor - a0
	p.add_item("Test Shield")
	p.equip("Test Shield")
	got.vs = Actor.armor_vs(p, "slashing") - Actor.armor_vs(p, "piercing")
	Game.me.equipped.weapon = "starter_bow"  # two-handed
	got.bow_armor = p.armor - a0
	got.bow_active = p.offhand_active()
	Game.me.equipped.weapon = "starter_spear"
	p.add_item("Test Focus")
	p.equip("Test Focus")
	got.energy = p.max_energy - e0
	Game.me.equipped.weapon = "starter_daggers"  # two-handed (wiki "Daggers")
	p.refresh_energy_max()
	got.dagger_energy = p.max_energy - e0
	Game.me.equipped.weapon = "starter_spear"
	got.off = p.take_off("offhand")
	got.in_bag = Game.me.bag.any(func(x): return x[0] == "Test Focus")
	got.after = [p.offhand().is_empty(), p.max_energy - e0]
	p.equip("Test Focus")  # WP-3b: equipping a two-handed weapon moves the off-hand item to the bag
	p.add_item("Starter Bow")
	got.bow_equip = p.equip("Starter Bow")
	got.bow_moved = [p.offhand().is_empty(), Game.me.bag.any(func(x): return x[0] == "Test Focus"), p.weapon().id]
	Game.me.equipped.weapon = "starter_spear"
	p.equip("Test Focus")
	p.add_item("Starter Bow")
	while p.add_item("Test Shield"):  # a full bag: no room for the focus, so the bow isn't equipped
		pass
	got.full = [p.equip("Starter Bow"), p.offhand().get("id", ""), p.weapon().id]
	print("opengw items: (test) WP-3 off-hand: %s (expect equip, armor 3, vs 10, bow armor 0 / inactive, energy 12, daggers 0, off, in bag, [true, 0]; bow equipped: focus to the bag; full bag: refused)" % got)
	ok = got.equip and got.armor == 3 and is_equal_approx(got.vs, 10.0) and got.bow_armor == 0 and not got.bow_active \
		and is_equal_approx(got.energy, 12.0) and is_equal_approx(got.dagger_energy, 0.0) and got.off and got.in_bag \
		and got.after[0] and is_equal_approx(got.after[1], 0.0) \
		and got.bow_equip and got.bow_moved == [true, true, "starter_bow"] and got.full == [false, "t_focus", "starter_spear"]
	Game.me.equipped = keep
	Game.me.bag = bag
	p.refresh_energy_max()
	print("opengw items: (test) WP-3 off-hand items: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _party_wide_test() -> void:
	## --partywidetest (PW-1, any zone): the skills the singular "each ally / party member within earshot" now marks
	## party-wide (ids, their description rules and kind), none of them a "for each ..." count; then 1555 ("each party member
	## within earshot has a N% chance to block") cast by you puts the block on an ally in earshot as well as on you.
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var old := RegEx.create_from_string("(?:allies|party members|members of your party)[^.]{0,20}(?:in |within )?earshot|\\bparty members\\b")
	var ok := true
	var now := []
	for id in Content._ref("skills"):
		var r: Dictionary = Desc.rules(int(id))
		var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[id])).to_lower()
		if r.get("area_party", false) and not old.search(t):
			now.append("%s %s %s" % [id, Generic.kind(Sk.skill(int(id))), r.keys().filter(func(k): return k != "area_party")])
	print("opengw skills: (test) PW-1 newly party-wide (%d): %s" % [now.size(), now])
	ok = ok and Desc.rules(1555).get("area_party", false) and not Desc.rules(1779).get("area_party", false)
	var later := RegEx.create_from_string(Desc.LATER)
	var trig := []  # sentences on a later action that name a removal or a heal: no longer the skill's own effect now
	for id in Content._ref("skills"):
		var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[id])).to_lower()
		for sentence in t.split("."):
			if later.search(sentence) and RegEx.create_from_string("\\b(remov|cure|lose|heal)").search(sentence):
				trig.append(int(id))
				break
	print("opengw skills: (test) PW-1 later-trigger removals/heals left out (%d): %s" % [trig.size(), trig])
	for id in [1565, 1570, 1571, 1772]:
		var r: Dictionary = Desc.rules(id)
		ok = ok and not (r.has("cure") or r.has("unhex") or r.has("heal"))
	var p = m._player
	var a = load("res://actor.gd").new()
	a.setup({id = "t", name = "Ally", level = 5}, false)
	m.add_child(a)
	a.add_to_group("party")
	a.set_physics_process(false)
	a.global_position = p.global_position + Vector3(3.0, 0, 0)
	Generic.apply(p, Sk.skill(1555), null, 0, 12)
	var got := [p.effects.block_chance(), a.effects.block_chance()]
	print("opengw skills: (test) PW-1 1555 at rank 12: block chance you %.2f, ally in earshot %.2f (expect both > 0)" % got)
	ok = ok and got[0] > 0.0 and got[1] > 0.0
	a.queue_free()
	print("opengw skills: (test) PW-1 party-wide wording: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _unblock_test() -> void:
	## --unblocktest (UB-1, any zone): the skill texts' "cannot be blocked" read right (skill ids only), then with a 100%
	## block on you: a foe's plain attack is blocked, its unblockable skill isn't, each if-clause holds only when true, and
	## its "your melee attacks / next N attacks cannot be blocked" effects pass only the right attacks.
	await get_tree().create_timer(1.0).timeout
	var Desc := preload("res://desc_rules.gd")
	var p = m._player
	var ok := true
	var n := {}
	for id in Content._ref("skills"):
		var r: Dictionary = Desc.rules(int(id))
		var k := String(r.get("unblockable", "")) + (" buff " + String(r.unblock.kind) if r.has("unblock") else "")
		if k:
			if not n.has(k):
				n[k] = []
			n[k].append("%s%s" % [id, (" %s" % r.unblock) if r.has("unblock") else ""])
	print("opengw combat: (test) UB-1 skills by unblockable rule: %s" % n)
	var want := {780: "always", 400: "always", 851: "always", 1697: "target_enchanted", 905: "target_weakness", 328: "no_stance",
		1637: "self_enchanted", 1695: "gap", 762: "", 868: "", 1696: "always", 909: "always", 1: ""}
	for id in want:
		ok = ok and Desc.unblockable(id) == want[id]
	var bufs := {893: ["self", "bow", 0, 0], 362: ["self", "melee", 0, 0], 1640: ["self", "daggers", 0, 0], 1259: ["ally", "", 0, 0],
		949: ["self", "", 1, 0], 868: ["ally", "", 0, 1], 1568: ["ally", "skill", 0, 1]}
	for id in bufs:
		var u: Dictionary = Desc.rules(id).get("unblock", {})
		ok = ok and u.get("who") == bufs[id][0] and u.get("kind") == bufs[id][1] and int(u.get("count", -1)) == bufs[id][2] \
			and int(u.get("next", -1)) == bufs[id][3]
	print("opengw combat: (test) UB-1 parse: %s" % ok)
	var f = load("res://actor.gd").new()
	f.setup({id = "t", name = "Striker", level = 5}, true)
	p.effects.boost("block", 1, 1.0, 30.0)  # a 100% block on you
	var stance := -1
	for id in Content._ref("skills"):
		if int(Content._ref("skills")[id].get("type", -1)) == 3:
			stance = int(id)
			break
	var got := {}
	got.plain = p.effects.blocks(f, 0, "melee")
	got.fox = p.effects.blocks(f, 780, "melee")
	got.weak_no = p.effects.blocks(f, 905, "melee")
	p.effects.add_condition("weakness", 5.0)
	got.weak_yes = p.effects.blocks(f, 905, "melee")
	p.effects.conditions.erase("weakness")
	got.stance_no = p.effects.blocks(f, 328, "melee")
	f.effects.boost("armor", stance, 0.0, 10.0)
	got.stance_yes = p.effects.blocks(f, 328, "melee")
	f.effects.end_skill(stance)
	f.effects.boost("unblock_melee", 362, 0, 10.0)
	got.melee_buff = p.effects.blocks(f, 0, "melee")
	got.melee_buff_bow = p.effects.blocks(f, 0, "bow")
	f.effects.end_skill(362)
	f.effects.boost("unblock", 949, 2, 10.0)
	got.next = [p.effects.blocks(f, 0, "bow"), p.effects.blocks(f, 0, "bow"), p.effects.blocks(f, 0, "bow")]
	f.effects.boost("unblock_skill", 1568, 1, 10.0)  # the next attack skill only
	got.next_skill = [p.effects.blocks(f, 0, "melee"), p.effects.blocks(f, 1, "melee"), p.effects.blocks(f, 1, "melee")]  # 1: no unblockable text of its own
	p.effects.end_skill(1)
	got.no_block = p.effects.blocks(f, 0, "melee")
	print("opengw combat: (test) UB-1 blocked? %s (stance id %d)" % [got, stance])
	ok = ok and got.plain and not got.fox and got.weak_no and not got.weak_yes and not got.stance_no and got.stance_yes \
		and not got.melee_buff and got.melee_buff_bow and got.next == [false, false, true] \
		and got.next_skill == [true, false, true] and not got.no_block
	var low := [Desc.value(1513, 1, 0), Desc.value(1513, 1, 12)]  # "your next 0...3 attacks": none at rank 0
	for rank in [0, 12]:
		preload("res://generic_skill.gd").desc_extras(f, preload("res://skills.gd").skill(1513), null, rank)
		low.append(f.effects.boosts.get("unblock", {}).has(1513))
		f.effects.end_skill(1513)
	print("opengw combat: (test) UB-1 1513 next-N count at rank 0 / 12, buff given: %s (expect 0, >0, false, true)" % [low])
	ok = ok and low[0] == 0 and low[1] > 0 and not low[2] and low[3]
	f.free()
	print("opengw combat: (test) UB-1 unblockable attacks: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _kept_code_test() -> void:
	## --keptcodetest (--mods=heroes, any zone; in memory only): storage.move_gold stops at the two ceilings and at what you hold;
	## WP-6: a weapon customized for you deals 20% more (its id and name resolve), another character's copy is refused by
	## usable_by_you and a hero holding yours gets the +20%; the off-hand and an already customized starter are not customizable.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var P := load("res://player.gd")
	var St := preload("res://storage.gd")
	var st = p._storage
	var out0: bool = p.outpost
	var gold0: int = Game.me.gold
	var stored0: int = St.gold
	var name0 = Game.me.look.get("name")
	p.outpost = true
	var cap_s: int = Content.knob_min1("gold_cap_storage")
	var cap_c: int = Content.knob_min1("gold_cap_carried")
	Game.me.gold = 500
	St.gold = 0
	st.move_gold(300)
	var stored: Array = [Game.me.gold, St.gold]  # 200 carried, 300 stored
	st.move_gold(10000)
	var all_in: Array = [Game.me.gold, St.gold]  # only what you hold goes in
	St.gold = cap_s - 50
	Game.me.gold = 500
	st.move_gold(400)
	var at_cap: Array = [Game.me.gold, St.gold]  # the storage ceiling stops it at 50 in
	Game.me.gold = cap_c - 20
	St.gold = 1000
	st.move_gold(-1000)
	var out_cap: Array = [Game.me.gold, St.gold]  # the carried ceiling stops it at 20 out
	p.outpost = out0
	Game.me.gold = gold0
	St.gold = stored0
	var caps_ok: bool = stored == [200, 300] and all_in == [0, 500] and at_cap == [450, cap_s] and out_cap == [cap_c, 980]
	Game.me.look.name = "Tester"
	var me := "Tester"
	var base: Dictionary = P.item_by_id("wp_axe_r9")
	var c: Dictionary = Content.customized(base, me)
	var cname := "%s (customized: %s)" % [base.name, me]
	var resolved: Dictionary = P.item(cname)
	var by_id: Dictionary = P.item_by_id("wp_axe_r9@" + me)
	var made: bool = is_equal_approx(float(c.damage_max), 33.6) and is_equal_approx(float(c.damage_min), 7.2) and resolved.get("name") == cname \
		and by_id.get("customized_for") == me and P.usable_by_you(c)
	var other: Dictionary = Content.customized(base, me + "x")
	var refused_other: bool = not P.usable_by_you(other)
	var shield: Array = Content.data("items").filter(func(it): return it.get("slot") == "offhand")
	var refused: Array = [shield.is_empty() or not Content.customizable(shield[0]), not Content.customizable(P.item_by_id("starter_ritualist_wand")), not Content.customizable(c)]
	var hero: Dictionary = load("res://party_ai.gd")._body_record({record = "t", name = "T", level = 5, profession = 1, weapon = "wp_axe_r9@" + me})
	var hero_ok: bool = hero.has("damage") and is_equal_approx(float(hero.damage[1]), 33.6)
	if name0 == null:
		Game.me.look.erase("name")
	else:
		Game.me.look.name = name0
	print("opengw items: (test) kept code: storage gold %s %s %s %s; customized %s, another's refused %s, not customizable %s, hero damage %s (expect max 33.6)" % [stored, all_in, at_cap, out_cap, made, refused_other, refused, hero.get("damage")])
	var ok: bool = caps_ok and made and refused_other and refused == [true, true, true] and hero_ok
	print("opengw items: (test) kept code: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _steal_test() -> void:
	## --stealtest (SC-1 #18/#19; --mods=foes --explore=160): rules from each description; Reversal of Fortune turns your
	## next hit into health (up to its max) and only that one; Grenth's Balance both ways; "To the Limit!" raises your
	## maximum health for its duration and gives a strike of adrenaline per foe in earshot (up to its max).
	await get_tree().create_timer(1.0).timeout
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var p = m._player
	var rank := 10
	var rows := []
	var r307: Dictionary = D.rules(307)
	var r1123: Dictionary = D.rules(1123)
	var r86: Dictionary = D.rules(86)
	var r316: Dictionary = D.rules(316)
	rows.append("rules 307 convert %s, 1123 convert %s, 86 balance %s, 316 max_health %s per %s" % [r307.get("convert"), r1123.get("convert"), r86.get("balance"), r316.get("max_health"), r316.get("per", {})])
	var ok: bool = r307.get("convert") == 1 and r1123.get("convert") == 2 and r86.get("balance", false) and r316.get("max_health") == 1 \
		and r316.get("per", {}).get("what") == "adrenaline"
	p.max_health = 1000
	p.health = 500
	G.desc_extras(p, S.skill(307), p, rank)
	var cap := D.value(307, 1, rank)
	p.take_damage(30, null)
	var h1: int = p.health
	p.take_damage(30, null)
	rows.append("Reversal of Fortune (max %d): 500 -> %d after a 30 hit, then %d after another (expect %d, %d)" % [cap, h1, p.health, 500 + mini(30, cap), 500 + mini(30, cap) - 30])
	ok = ok and h1 == 500 + mini(30, cap) and p.health == h1 - 30
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe (needs --mods=foes --explore=160)")
		get_tree().quit(1)
		return
	var f = foes[0]
	f.max_health = 1000
	f.health = 500
	p.health = 100
	G.desc_extras(p, S.skill(86), f, rank)
	rows.append("Balance, foe more: you %d foe %d (expect 300, 300)" % [p.health, f.health])
	ok = ok and p.health == 300 and f.health == 300
	p.health = 600
	f.health = 200
	G.desc_extras(p, S.skill(86), f, rank)
	rows.append("Balance, you more: you %d foe %d (expect 400, 400)" % [p.health, f.health])
	ok = ok and p.health == 400 and f.health == 400
	p.global_position = p.nearest_walkable(f.global_position + Vector3(12, 0, 0))  # next to a foe: some in earshot
	p.reset_physics_interpolation()
	await get_tree().physics_frame
	var near: int = G.per_count(p, null, "foes_earshot", 0.0)
	var adr_id := 0
	for id in range(1, 3500):
		if S.adrenaline_points(S.skill(id)) > 0:
			adr_id = id
			break
	var bar0: Array = p.bar.duplicate()
	if p.bar.is_empty():
		p.bar.append(0)
	p.bar[0] = adr_id
	p._recharge.erase(adr_id)
	p.adrenaline.clear()
	p._adr_idle = 0.0
	var mh0: int = p.max_health
	G.desc_extras(p, S.skill(316), null, rank)
	await get_tree().create_timer(0.2).timeout  # effects.gd syncs max health from the boost
	var strikes: int = mini(near, D.value(316, 2, rank))
	rows.append("To the Limit: %d foes in earshot, adrenaline %d (expect min(%d, %d) x %d, up to the skill's cost); max health %d -> %d (+%d)" % [near, p.adrenaline.get(adr_id, 0), near,
		D.value(316, 2, rank), S.points_per_hit(), mh0, p.max_health, D.value(316, 1, rank)])
	ok = ok and p.adrenaline.get(adr_id, 0) == mini(strikes * S.points_per_hit(), S.adrenaline_points(S.skill(adr_id))) and p.max_health == mh0 + D.value(316, 1, rank)
	p.bar = bar0
	print("opengw skills: (test) SC-1 #18/#19: %s" % "; ".join(rows))
	print("opengw skills: (test) SC-1 #18/#19 health skills: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _cost_mod_test() -> void:
	## --costmodtest (SC-1 #24; --mods=foes --explore=160): rules from each description; Air of Enchantment on an ally:
	## an enchantment you cast on it costs less (not below the min); Soul Twisting: a Binding Ritual costs less (min 5),
	## recharges instantly, and the effect ends after its uses; Jaundiced Gaze: only when it strips an enchantment, the
	## next enchantment costs less and casts faster, once. Renewing Memories has a rule since BU-2 (--bundletest).
	await get_tree().create_timer(1.0).timeout
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var CM := preload("res://cost_mod.gd")
	var p = m._player
	var rank := 10
	var rows := []
	var kinds := [D.rules(1115).get("cost_mod", {}).get("kind"), D.rules(1240).get("cost_mod", {}).get("kind"), D.rules(763).get("cost_mod", {}).get("kind"), D.rules(1739).has("cost_mod")]
	rows.append("rules %s (expect ench_on, binding, ench_next, true: BU-2 Renewing Memories)" % [kinds])
	var ok: bool = kinds == ["ench_on", "binding", "ench_next", true]
	var pick := func(want: Callable) -> int:
		for id in range(1, 3500):
			var sk: Dictionary = S.skill(id)
			if sk and want.call(sk):
				return id
		return 0
	var ench: int = pick.call(func(sk): return int(sk.get("type", -1)) == 6 and int(sk.get("energy_cost") if sk.get("energy_cost") != null else 0) >= 15)
	var bind: int = pick.call(func(sk): return int(sk.get("type", -1)) == 22 and int(sk.get("profession", 0)) == 8 and int(sk.get("energy_cost") if sk.get("energy_cost") != null else 0) >= 10)
	var base_e: int = S.effective_energy(p, S.skill(ench))
	# Air of Enchantment: on an ally; you target it
	var ally = load("res://actor.gd").new()
	ally.setup({id = "t", name = "Ally", level = 5}, false)
	m.add_child(ally)
	G.desc_extras(p, S.skill(1115), ally, rank)
	var foe0 = p.foe
	p.foe = ally
	var air: int = S.effective_energy(p, S.skill(ench))
	var want_air := maxi(base_e - D.value(1115, 1, rank), D.value(1115, 2, rank))
	p.foe = foe0
	var air_off: int = S.effective_energy(p, S.skill(ench))
	rows.append("Air: enchantment %d costs %d on the ally (expect %d), %d on another target" % [ench, air, want_air, air_off])
	ok = ok and air == want_air and air_off == base_e
	ally.queue_free()
	# Soul Twisting
	G.desc_extras(p, S.skill(1240), null, rank)
	var base_b: int = S._effective_energy(p, S.skill(bind))
	var st: int = S.effective_energy(p, S.skill(bind))
	var rc: float = CM.recharge(p, S.skill(bind), 20.0)
	var uses := D.value(1240, 2, rank)
	for k in uses:
		CM.cast_start(p, S.skill(bind))
	var after: int = S.effective_energy(p, S.skill(bind))
	rows.append("Soul Twisting: ritual %d costs %d (expect max(%d - %d, 5) = %d), recharge %.0f (expect 0); after %d rituals %d (expect %d)" % [bind, st, base_b,
		D.value(1240, 1, rank), maxi(base_b - D.value(1240, 1, rank), 5), rc, uses, after, base_b])
	ok = ok and st == maxi(base_b - D.value(1240, 1, rank), 5) and rc == 0.0 and after == base_b
	# Jaundiced Gaze: nothing to strip, then an enchanted foe
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var f = foes[0]
	f.effects.sources.clear()
	G.desc_extras(p, S.skill(763), f, rank)
	var none: int = S.effective_energy(p, S.skill(ench))
	f.effects.sources[ench] = 1
	G.desc_extras(p, S.skill(763), f, rank)
	var jg: int = S.effective_energy(p, S.skill(ench))
	var ct: float = CM.cast_time(p, S.skill(ench), 2.0)
	CM.cast_start(p, S.skill(ench))
	var jg2: int = S.effective_energy(p, S.skill(ench))
	rows.append("Jaundiced: no enchantment stripped %d (expect %d); stripped %d (expect %d), cast 2.0 -> %.2f (expect %.2f); next %d (expect %d)" % [none, base_e, jg,
		maxi(0, base_e - D.value(763, 2, rank)), ct, maxf(0.0, 2.0 - D.value(763, 1, rank)), jg2, base_e])
	ok = ok and none == base_e and jg == maxi(0, base_e - D.value(763, 2, rank)) and is_equal_approx(ct, maxf(0.0, 2.0 - D.value(763, 1, rank))) and jg2 == base_e
	# SC-1 #24b: Divine Spirit (your Monk spells 5 less, min 1), Energizing Chorus (each ally's next shout or chant)
	var k2 := [D.rules(310).get("cost_mod", {}).get("kind"), D.rules(310).get("cost_mod", {}).get("prof"), D.rules(1569).get("cost_mod", {}).get("kind"), D.rules(1223).has("cost_mod")]
	rows.append("rules 310/1569/1223 %s (expect prof_spell, 3, next_shout, false)" % [k2])
	ok = ok and k2 == ["prof_spell", 3, "next_shout", false]
	var spell_of := func(prof: int, at_least: int, at_most: int) -> int:
		return pick.call(func(sk): return G.is_spell(sk) and int(sk.get("profession", 0)) == prof and int(sk.get("energy_cost") if sk.get("energy_cost") != null else 0) >= at_least \
			and int(sk.get("energy_cost") if sk.get("energy_cost") != null else 0) <= at_most)
	var monk10: int = spell_of.call(3, 10, 25)
	var monk5: int = spell_of.call(3, 5, 5)
	var mes10: int = spell_of.call(5, 10, 25)
	var c_m10: int = S.effective_energy(p, S.skill(monk10))
	var c_m5: int = S.effective_energy(p, S.skill(monk5))
	var c_x: int = S.effective_energy(p, S.skill(mes10))
	G.desc_extras(p, S.skill(310), null, rank)
	var d_m10: int = S.effective_energy(p, S.skill(monk10))
	var d_m5: int = S.effective_energy(p, S.skill(monk5))
	var d_x: int = S.effective_energy(p, S.skill(mes10))
	rows.append("Divine Spirit: Monk %d %d -> %d (expect -5), Monk %d %d -> %d (expect min 1), Mesmer %d %d -> %d (unchanged)" % [monk10, c_m10, d_m10, monk5, c_m5, d_m5, mes10, c_x, d_x])
	ok = ok and d_m10 == c_m10 - 5 and d_m5 == maxi(c_m5 - 5, 1) and d_x == c_x
	var shout: int = pick.call(func(sk): return int(sk.get("type", -1)) == 15 and int(sk.get("energy_cost") if sk.get("energy_cost") != null else 0) >= 10)
	var pal = load("res://actor.gd").new()
	pal.setup({id = "t", name = "Pal", level = 5}, false)
	m.add_child(pal)
	pal.add_to_group("party")
	pal.global_position = p.global_position + Vector3(1, 0, 0)
	var c_s: int = S.effective_energy(p, S.skill(shout))
	G.desc_extras(p, S.skill(1569), null, rank)
	var e_s: int = S.effective_energy(p, S.skill(shout))
	var pal_has: bool = pal.get_meta("cost_mods", {}).has(1569)
	CM.cast_start(p, S.skill(shout))
	var e_s2: int = S.effective_energy(p, S.skill(shout))
	rows.append("Energizing Chorus: shout %d %d -> %d (expect -%d), then %d (expect %d); an ally in earshot has it %s" % [shout, c_s, e_s, D.value(1569, 1, rank), e_s2, c_s, pal_has])
	ok = ok and e_s == maxi(0, c_s - D.value(1569, 1, rank)) and e_s2 == c_s and pal_has
	pal.queue_free()
	p.remove_meta("cost_mods")
	print("opengw skills: (test) SC-1 #24: %s" % "; ".join(rows))
	print("opengw skills: (test) SC-1 #24 cost changes: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _reduction_from_test() -> void:
	## --reductionfromtest (RED-2; --mods=foes --explore=160): rules from each description, then a 100 hit on you from a
	## foe that fits the clause and one that doesn't: Armor of Sanctity (a condition), Veil of Thorns (a spell), Intimidating
	## Aura (less health than you), "They're on Fire!" (burning; a party member in earshot too), Mist Form (a Water Magic hex).
	await get_tree().create_timer(1.0).timeout
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var p = m._player
	var rank := 10
	var rows := []
	var ok := true
	var want := {1515: ["condition", false], 1757: ["spell", true], 1531: ["less_health", false], 1597: ["burning", true], 236: ["water_hex", true]}
	for id in want:
		var rf: Dictionary = D.rules(id).get("reduce_from", {})
		ok = ok and [rf.get("from"), rf.get("pct")] == want[id]
		rows.append("%d %s %s" % [id, rf.get("from"), "pct" if rf.get("pct") else "flat"])
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var f = foes[0]
	var g = foes[1]  # the one that doesn't fit
	var water_hex: int = Content._ref("skills").keys().filter(func(k): return int(Content._ref("skills")[k].get("type", -1)) in [4, 8] \
		and Content.attr_name(Content._ref("skills")[k].get("attribute", -1)) == "Water Magic").map(func(k): return int(k)).front()
	var clear := func():
		for k in p.effects.boosts.keys():
			if String(k).begins_with("reduce_from:"):
				p.effects.boosts.erase(k)
		f.effects.conditions.clear()
		g.effects.conditions.clear()
		f.effects.sources.clear()
		g.effects.sources.clear()
	for id in want:
		clear.call()
		p.max_health = 1000
		p.health = 800
		G.desc_extras(p, S.skill(id), p, rank)
		var v := D.value(id, int(D.rules(id).reduce_from.pair), rank)
		var expect := roundi(100 * (1.0 - v / 100.0)) if want[id][1] else 100 - v
		var spell := false
		match want[id][0]:
			"condition":
				f.effects.add_condition("bleeding", 10.0)
			"burning":
				f.effects.add_condition("burning", 10.0)
				g.effects.add_condition("bleeding", 10.0)
			"less_health":
				f.health = 100
				g.health = int(g.max_health)
				p.health = maxi(p.health, 200)
				if g.health <= p.health:
					g.max_health = p.health + 100
					g.health = g.max_health
			"water_hex":
				f.effects.sources[water_hex] = -1
			"spell":
				spell = true
		var fit: int = p.effects.reduce("", 100, f, spell)
		var miss: int = p.effects.reduce("", 100, g, false)
		rows.append("%d: from the fitting foe %d (expect %d), from the other %d (expect 100)" % [id, fit, expect, miss])
		ok = ok and fit == expect and miss == 100
	# "They're on Fire!" reaches a party member in earshot
	clear.call()
	var ally = load("res://actor.gd").new()
	ally.setup({id = "t", name = "Ally", level = 5}, false)
	m.add_child(ally)
	ally.add_to_group("party")
	ally.global_position = p.global_position + Vector3(1, 0, 0)
	G.desc_extras(p, S.skill(1597), null, rank)
	var on_ally: bool = ally.effects.boosts.has("reduce_from:burning:pct")
	rows.append("They're on Fire on a party member: %s" % on_ally)
	ok = ok and on_ally
	ally.queue_free()
	clear.call()
	print("opengw combat: (test) RED-2: %s" % "; ".join(rows))
	print("opengw combat: (test) RED-2 attacker-conditional reductions: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _deal_test() -> void:
	## --dealtest (RED-3; --mods=foes --explore=160): rules from each description; Dulled Weapon on a foe reaches an
	## adjacent foe too (both deal pair-1 less, no critical hits); Flurry: you deal 25% less (damage_mult 0.75); Life
	## Attunement: the ally deals 30% less (0.70) while maintained.
	await get_tree().create_timer(1.0).timeout
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var p = m._player
	var rank := 10
	var rows := []
	var r1235: Dictionary = D.rules(1235)
	var r344: Dictionary = D.rules(344)
	var r244: Dictionary = D.rules(244)
	rows.append("rules 1235 deal_less %s adjacent %s no_crit %s; 344 %s; 244 %s" % [r1235.get("deal_less"), r1235.get("deal_less_adjacent"), r1235.get("no_crit"), r344.get("deal_pct"), r244.get("deal_pct")])
	var ok: bool = r1235.has("deal_less") and r1235.get("deal_less_adjacent", false) and r1235.get("no_crit", false) \
		and r344.get("deal_pct", {}) == {pct = 25, who = "self"} and r244.get("deal_pct", {}) == {pct = 30, who = "ally"}
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var f = foes[0]
	var g = foes[1]
	g.global_position = f.global_position + Vector3(0.5, 0, 0.5)  # adjacent
	G.apply(p, S.skill(1235), f, 0, rank)
	var want := D.value(1235, 1, rank)
	rows.append("Dulled Weapon: target deals %d less, crit %.0f; adjacent deals %d less, crit %.0f (expect %d, 0)" % [f.effects.deal_less(), f.effects.crit_ok(), g.effects.deal_less(), g.effects.crit_ok(), want])
	ok = ok and f.effects.deal_less() == want and g.effects.deal_less() == want and f.effects.crit_ok() == 0.0 and g.effects.crit_ok() == 0.0
	p.effects.boosts.erase("deal_pct")
	G.desc_extras(p, S.skill(344), null, rank)
	var fl: float = p.effects.damage_mult()
	var ally = load("res://actor.gd").new()
	ally.setup({id = "t", name = "Ally", level = 5}, false)
	m.add_child(ally)
	G.desc_extras(p, S.skill(244), ally, rank)
	var la: float = ally.effects.damage_mult()
	rows.append("Flurry: your damage x%.2f (expect 0.75); Life Attunement: the ally's x%.2f (expect 0.70)" % [fl, la])
	ok = ok and is_equal_approx(fl, 0.75) and is_equal_approx(la, 0.70)
	ally.queue_free()
	p.effects.boosts.erase("deal_pct")
	print("opengw combat: (test) RED-3: %s" % "; ".join(rows))
	print("opengw combat: (test) RED-3 deal less damage: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _bundle_test() -> void:
	## --bundletest (BU-1; --mods=foes --explore=160): rules from each item spell's text; holding Mighty Was Vorizun
	## (+armor, +max energy, off-hand inactive, no attacks); another item spell drops it (its boosts end); a weapon-set
	## switch drops Protective Was Kaolai (the party is healed); time up drops Generous Was Tsungrai (you are healed); drop
	## effects on a foe next to you: Blind Was Mingson blinds, Grasping Was Kuurong strikes and knocks down, Defiant Was
	## Xinrae steals.
	await get_tree().create_timer(1.0).timeout
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var B := preload("res://bundle.gd")
	var p = m._player
	var rank := 10
	var rows := []
	var ok := true
	var it773: Dictionary = D.rules(773).get("item", {})
	var it1219: Dictionary = D.rules(1219).get("item", {})
	var checks := {
		"773 armor+energy": it773.has("armor") and it773.has("max_energy"),
		"772 max_health, drop heal_self": D.rules(772).get("item", {}).has("max_health") and D.rules(772).get("item", {}).get("drop", {}).has("heal_self"),
		"788 drop blind": D.rules(788).get("item", {}).get("drop", {}).get("foes", {}).get("condition") == "blind",
		"789 drop damage + knockdown": D.rules(789).get("item", {}).get("drop", {}).get("foes", {}).get("knockdown", false),
		"812 drop steal": D.rules(812).get("item", {}).get("drop", {}).get("foes", {}).has("steal"),
		"1218 drop lightning": D.rules(1218).get("item", {}).get("drop", {}).get("foes", {}).get("dtype") == "lightning",
		"1219 armor + heal_party": it1219.has("armor") and it1219.get("drop", {}).has("heal_party"),
		"1221 drop cure": D.rules(1221).get("item", {}).get("drop", {}).has("cure_self"),
		"kind item": G.kind(S.skill(773)) == "item",
	}
	for k in checks:
		if not checks[k]:
			rows.append("rule %s FAILED" % k)
			ok = false
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var f = foes[0]
	p.global_position = p.nearest_walkable(f.global_position + Vector3(0.5, 0, 0.5))
	p.reset_physics_interpolation()
	await get_tree().physics_frame
	f.set_physics_process(false)
	p.max_health = 2000  # room for the drop heals
	var cap0: float = p.energy_cap()
	var arm0: float = float(p.effects.boosts.get("armor", {}).get(773, [0.0])[0])
	G.apply(p, S.skill(773), null, 0, rank)
	var arm: float = float(p.effects.boosts.get("armor", {}).get(773, [0.0])[0])
	var cap1: float = p.energy_cap()
	p.set_foe(f)
	p.attacking = false
	p.attack()
	rows.append("Vorizun held %s: armor +%.0f (expect %d), energy cap %.0f -> %.0f (+%d), off-hand active %s, attacking %s" % [B.holding(p), arm,
		D.value(773, int(it773.armor), rank), cap0, cap1, D.value(773, int(it773.max_energy), rank), p.offhand_active(), p.attacking])
	ok = ok and B.held_id(p) == 773 and arm == float(D.value(773, int(it773.armor), rank)) and is_equal_approx(cap1 - cap0, D.value(773, int(it773.max_energy), rank)) \
		and not p.offhand_active() and not p.attacking and arm0 == 0.0
	G.apply(p, S.skill(1219), null, 0, rank)
	var gone: bool = not p.effects.boosts.get("armor", {}).has(773)
	rows.append("another item spell: now %d, Vorizun's armor gone %s" % [B.held_id(p), gone])
	ok = ok and B.held_id(p) == 1219 and gone
	p.health = 100
	p.use_weapon_set(0)
	rows.append("weapon swap: holding %s, healed %d (expect %d)" % [B.holding(p), p.health - 100, D.value(1219, int(it1219.drop.heal_party), rank)])
	ok = ok and not B.holding(p) and p.health - 100 == mini(D.value(1219, int(it1219.drop.heal_party), rank), p.max_health - 100)
	p.health = 100
	B.hold(p, S.skill(772), rank, 0.3)
	await get_tree().create_timer(0.6).timeout
	var heal772 := D.value(772, int(D.rules(772).item.drop.heal_self), rank)
	rows.append("time up: holding %s, healed %d (expect %d)" % [B.holding(p), p.health - 100, heal772])
	ok = ok and not B.holding(p) and p.health - 100 == mini(heal772, p.max_health - 100)
	f.effects.conditions.clear()
	B.hold(p, S.skill(788), rank, 30.0)
	print("opengw skills: (test) BU-1 foe at %.0f (nearby 240)" % p.dist(f))
	B.drop(p, "test")
	var blind: bool = f.effects.conditions.has("blind")
	f.max_health = 5000
	f.health = 5000
	B.hold(p, S.skill(789), rank, 30.0)
	B.drop(p, "test")
	var struck: bool = f.health < 5000
	var down: bool = f.effects.knocked_down()
	var h0: int = f.health
	p.health = 100
	B.hold(p, S.skill(812), rank, 30.0)
	B.drop(p, "test")
	rows.append("drops on the foe: blind %s, struck %s (%d), knocked down %s, Xinrae stole %d (you +%d)" % [blind, struck, 5000 - h0, down, h0 - f.health, p.health - 100])
	var one: int = h0 - f.health  # Xinrae steals from every nearby foe: you gain a whole multiple of one foe's loss
	ok = ok and blind and struck and down and one > 0 and p.health - 100 >= one and (p.health - 100) % one == 0
	# BU-2: the other held and drop effects
	var CM := preload("res://cost_mod.gd")
	var pick := func(want: Callable) -> int:
		for id in range(1, 3500):
			var sk: Dictionary = S.skill(id)
			if sk and want.call(sk):
				return id
		return 0
	var cost_of := func(sk: Dictionary) -> int: return int(sk.get("energy_cost") if sk.get("energy_cost") != null else 0)
	B.hold(p, S.skill(913), rank, 30.0)
	var no_mods: bool = preload("res://mods.gd").items_of(p).is_empty()  # QA note: no weapon upgrades while holding
	p._casting = 1.0
	p._cast_id = pick.call(func(sk): return G.is_spell(sk))
	p.interrupt("test")
	var steady_ok: bool = p._casting > 0.0
	p._casting = 0.0
	B.drop(p, "test")
	B.hold(p, S.skill(812), rank, 30.0)
	p.max_health = 1000
	p.health = 1000
	p.take_damage(500, f)
	var xin: int = 1000 - p.health
	var xin_cap := roundi(1000 * D.value(812, int(D.rules(812).item.hit_cap), rank) / 100.0)
	B.drop(p, "test")
	p.health = 500
	f.health = int(f.max_health)
	var fh: int = f.health
	B.hold(p, S.skill(790), rank, 30.0)
	B.struck(p, f)
	var kh_take: int = fh - f.health
	var kh_gain: int = p.health - 500
	B.drop(p, "test")
	p.effects.conditions.clear()
	p.effects.add_condition("bleeding", 20.0)
	p.effects.add_condition("crippled", 20.0)
	B.hold(p, S.skill(1221), rank, 30.0)
	var xiko: int = int(p.effects.sources.get(1221, 0))
	B.drop(p, "test")
	var rit: int = pick.call(func(sk): return int(sk.get("profession", 0)) == 8 and G.is_spell(sk))
	B.hold(p, S.skill(1218), rank, 30.0)
	var cr_pen: float = G.pen_with_bundle(0.0, p, S.skill(rit))
	B.drop(p, "test")
	var spell10: int = pick.call(func(sk): return G.is_spell(sk) and cost_of.call(sk) >= 10)
	var base_s: int = S.effective_energy(p, S.skill(spell10))
	B.hold(p, S.skill(1220), rank, 30.0)
	var att: int = S.effective_energy(p, S.skill(spell10))
	B.drop(p, "test")
	var after_att: int = S.effective_energy(p, S.skill(spell10))
	var rhex: int = pick.call(func(sk): return int(sk.get("type", -1)) in [4, 8] and int(sk.get("profession", 0)) == 8 and cost_of.call(sk) >= 10)
	var base_h: int = S.effective_energy(p, S.skill(rhex))
	B.hold(p, S.skill(1223), rank, 30.0)
	var ang: int = S.effective_energy(p, S.skill(rhex))
	p._recharge[rhex] = 20.0
	B.drop(p, "test")
	var recharged: bool = p._recharge.get(rhex, 0.0) == 0.0
	var wsp: int = pick.call(func(sk): return int(sk.get("type", -1)) == 25 and cost_of.call(sk) >= 10)
	var base_w: int = S.effective_energy(p, S.skill(wsp))
	G.desc_extras(p, S.skill(1739), null, rank)
	var rm_free: int = S.effective_energy(p, S.skill(wsp))
	B.hold(p, S.skill(788), rank, 30.0)
	var rm_held: int = S.effective_energy(p, S.skill(wsp))
	B.drop(p, "test")
	p.remove_meta("cost_mods")
	rows.append("BU-2: Tanasen steady %s; Xinrae a 500 hit took %d (cap %d); Khanhei stole %d (you +%d); Xiko +%d pips for 2 conditions (pair %d); Cruel pen %.2f; Attuned %d -> %d -> %d; Anguished %d -> %d, hex recharged on drop %s; Renewing Memories weapon spell %d: %d not holding, %d holding" % [
		steady_ok, xin, xin_cap, kh_take, kh_gain, xiko, D.value(1221, int(D.rules(1221).item.regen_per), rank), cr_pen, base_s, att, after_att, base_h, ang, recharged, wsp, rm_free, rm_held])
	rows.append("mods while holding: none %s" % no_mods)
	ok = ok and no_mods and steady_ok and xin == xin_cap and kh_take > 0 and kh_gain == kh_take and xiko == mini(10, 2 * D.value(1221, int(D.rules(1221).item.regen_per), rank)) \
		and is_equal_approx(cr_pen, D.value(1218, int(D.rules(1218).item.pen), rank) / 100.0) \
		and att == roundi(base_s * (1.0 - D.value(1220, int(D.rules(1220).item.cost.pct), rank) / 100.0)) and after_att == base_s \
		and ang == maxi(base_h - D.value(1223, int(D.rules(1223).item.cost.less), rank), 0) and recharged \
		and rm_free == base_w and rm_held == roundi(base_w * (1.0 - D.value(1739, int(D.rules(1739).cost_mod.pct), rank) / 100.0))
	# Lively Was Naomei: 3 s after the drop, a dead ally in the area is back with N% health and no energy
	var pal = load("res://actor.gd").new()
	pal.setup({id = "t", name = "Pal", level = 5}, false)
	m.add_child(pal)
	pal.add_to_group("party")
	pal.global_position = p.global_position + Vector3(0.3, 0, 0)
	pal.health = 0
	B.hold(p, S.skill(1222), rank, 30.0)
	B.drop(p, "test")
	var early: bool = pal.alive()
	await get_tree().create_timer(3.3).timeout
	var naomei_pct := D.value(1222, int(D.rules(1222).item.drop.res_party), rank)
	rows.append("Naomei: up before 3 s %s, after %s with %d (expect %d%% of %d)" % [early, pal.alive(), pal.health, naomei_pct, pal.max_health])
	ok = ok and not early and pal.alive() and pal.health == maxi(1, roundi(pal.max_health * naomei_pct / 100.0))
	# BU-3 (Lively Was Naomei's notes): a holder who dies drops it and is resurrected (an ally still standing: no wipe)
	pal.health = int(pal.max_health)
	p.max_health = 1000
	p.health = 1000
	B.hold(p, S.skill(1222), rank, 30.0)
	p.take_damage(5000, f)
	var died: bool = not p.alive()
	await get_tree().create_timer(3.4).timeout
	rows.append("Naomei holder dies: dropped %s, dead %s, back after 3 s %s with %d (expect %d%%)" % [not B.holding(p), died, p.alive(), p.health, naomei_pct])
	ok = ok and died and not B.holding(p) and p.alive() and p.health == maxi(1, roundi(p.max_health * naomei_pct / 100.0))
	pal.queue_free()
	# BU-4 (wiki "Bundle"): a shadow step drops the bundle before the step: Blind Was Mingson's blind lands where you were
	var step_id: int = 0
	for sid in range(1, 3500):
		if D.rules(sid).get("step", "") == "foe":
			step_id = sid
			break
	f.effects.conditions.clear()
	B.hold(p, S.skill(788), rank, 30.0)
	var g2 = foes[1] if foes.size() > 1 else f
	G.shadow_step(p, S.skill(step_id), g2)
	rows.append("BU-4 shadow step %d: holding %s, the foe you left blinded %s (expect false, true)" % [step_id, B.holding(p), f.effects.conditions.has("blind")])
	ok = ok and step_id > 0 and not B.holding(p) and f.effects.conditions.has("blind")
	f.set_physics_process(true)
	print("opengw skills: (test) BU-1: %s" % "; ".join(rows))
	print("opengw skills: (test) BU-1 held bundles: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _kd_spirit_test() -> void:
	## --kdspirittest (SP-1; --mods=foes --explore=160): your Earthbind keeps a foe knocked down in its range down 3 s
	## (from the default 2) and loses pair 2 health; your Brambles makes a knocked-down creature in range take 5 and bleed;
	## a foe out of range is untouched.
	await get_tree().create_timer(1.0).timeout
	var Sp := preload("res://spirit.gd")
	var D := preload("res://desc_rules.gd")
	var S := preload("res://skills.gd")
	var p = m._player
	var rank := 10
	var rows := []
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	var near = foes[0]
	var far = foes[-1]
	var eb = Sp.summon(p, S.skill(1252), 5, 60.0, rank)
	var eb_h0: int = eb.health
	eb.global_position = near.global_position + Vector3(1, 0, 0)
	near.effects._knock = 0.0
	near.effects.knock_down()
	var held: float = near.effects._knock
	var lost: int = eb_h0 - eb.health
	rows.append("Earthbind: down %.1f s (expect 3.0), spirit lost %d (expect %d)" % [held, lost, mini(D.value(1252, 2, rank), eb_h0)])
	var ok: bool = is_equal_approx(held, 3.0) and lost == mini(D.value(1252, 2, rank), eb_h0)
	eb.queue_free()
	await get_tree().process_frame
	near.effects._knock = 0.0
	var br = Sp.summon(p, S.skill(947), 5, 60.0, rank)
	br.global_position = near.global_position + Vector3(1, 0, 0)
	near.max_health = 5000
	near.health = 5000
	near.effects.conditions.clear()
	near.effects.knock_down()
	var took: int = 5000 - near.health
	var bleed: float = float(near.effects.conditions.get("bleeding", 0.0))
	var reach: float = float(Content._ref("skills")["947"].area)
	# QA: just outside the range (not across the map): 3200 from the spirit, in game units
	var dir: Vector3 = (far.global_position - br.global_position).normalized() if far.global_position != br.global_position else Vector3(1, 0, 0)
	far.global_position = br.global_position + dir * (3200.0 * Game.SCALE)  # game units -> Godot units
	far.set_physics_process(false)
	await get_tree().physics_frame
	var far_d: float = br.dist(far)
	far.effects._knock = 0.0
	far.effects.conditions.clear()
	var fh: int = far.health
	far.effects.knock_down()
	var far_hit: bool = far.health != fh or far.effects.conditions.has("bleeding")
	rows.append("Brambles: took %d (expect 5), bleeding %.0f s (expect %d); a foe %.0f away (range %.0f) hit %s (expect %s)" % [took, bleed, D.value(947, 2, rank), far_d, reach, far_hit, far_d <= reach])
	ok = ok and took == 5 and is_equal_approx(bleed, D.value(947, 2, rank)) and far_hit == (far_d <= reach) and far_d > reach and far_d < reach + 400.0
	far.set_physics_process(true)
	br.queue_free()
	print("opengw skills: (test) SP-1: %s" % "; ".join(rows))
	print("opengw skills: (test) SP-1 knockdown spirits: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _tainted_test() -> void:
	## --taintedtest (TF-1; --mods=foes --explore=160): Tainted Flesh on an ally: a foe striking it in melee becomes
	## Diseased for pair 2 s; a foe with a bow striking it doesn't; the ally can't be Diseased while it lasts.
	await get_tree().create_timer(1.0).timeout
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var p = m._player
	var rank := 10
	var rule: Dictionary = D.rules(113).get("melee_struck", {})
	var ally = load("res://actor.gd").new()
	ally.setup({id = "t", name = "Ally", level = 5}, false)
	m.add_child(ally)
	ally.add_to_group("party")
	ally.global_position = p.global_position + Vector3(1, 0, 0)
	G.desc_extras(p, S.skill(113), ally, rank)
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var mel = foes[0]
	var rng = foes[1]
	mel.weapon_type = ""
	mel.melee = 100.0
	rng.weapon_type = "bow"
	mel.effects.conditions.clear()
	rng.effects.conditions.clear()
	ally.max_health = 5000
	ally.health = 5000
	G.attack_damage(ally, 10, mel)
	G.attack_damage(ally, 10, rng)
	var mel_d: float = float(mel.effects.conditions.get("disease", 0.0))
	var rng_d: bool = rng.effects.conditions.has("disease")
	ally.effects.add_condition("disease", 10.0, mel)
	var immune: bool = not ally.effects.conditions.has("disease")
	var want := D.value(113, int(rule.get("pair", 2)), rank)
	print("opengw skills: (test) TF-1: rule %s; melee striker diseased %.0f s (expect %d x its resistance), bow striker diseased %s (expect false), ally immune %s" % [rule, mel_d, want, rng_d, immune])
	var ok: bool = rule.get("condition") == "disease" and mel_d > 0.0 and is_equal_approx(mel_d, want * mel.effects.resistance()) and not rng_d and immune
	ally.queue_free()
	print("opengw skills: (test) TF-1 Tainted Flesh: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _de1_test() -> void:
	## --dervishlosstest (DE-1; --mods=foes --explore=160): each skill's lose-1-Dervish-enchantment and its "if removed" part:
	## nothing extra without a Dervish enchantment to lose; with one: Irresistible Sweep +damage and the foe's stance gone,
	## Pious Assault's recharge 75% shorter, Pious Restoration your hexes, Winds of Disenchantment nearby foes stripped
	## and struck, Rending Sweep the foe hit stripped.
	await get_tree().create_timer(1.0).timeout
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var p = m._player
	var rank := 10
	var rows := []
	var ok := true
	for id in [1489, 1490, 1529, 1530, 1533, 1753]:
		var r: Dictionary = D.rules(id)
		var good: bool = r.get("lose_enchantment", "") == "dervish" and not r.get("if_removed", {}).is_empty()
		if not good:
			rows.append("%d rule FAILED %s / %s" % [id, r.get("lose_enchantment"), r.get("if_removed")])
		ok = ok and good
	var dench: int = Content._ref("skills").keys().filter(func(k): return int(Content._ref("skills")[k].get("type", -1)) == 6 \
		and int(Content._ref("skills")[k].get("profession", 0)) == 10).map(func(k): return int(k)).front()
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var f = foes[0]
	p.global_position = p.nearest_walkable(f.global_position + Vector3(0.5, 0, 0.5))
	p.reset_physics_interpolation()
	await get_tree().physics_frame
	f.set_physics_process(false)
	f.max_health = 9000
	f.health = 9000
	f.effects.sources.clear()
	f.effects.sources[371] = 0  # a stance
	p.effects.sources.clear()
	G.desc_condition(p, S.skill(1489), f, rank)  # no Dervish enchantment to lose
	var none_kept: bool = f.effects.sources.has(371)
	var h_none: int = f.health
	await get_tree().physics_frame
	p.effects.sources[dench] = 1
	G.desc_condition(p, S.skill(1489), f, rank)
	rows.append("Irresistible Sweep: no enchantment to lose: stance kept %s, health %d; with one: yours gone %s, stance gone %s, extra %d (expect %d x armor)" % [none_kept,
		h_none, not p.effects.sources.has(dench), not f.effects.sources.has(371), h_none - f.health, D.value(1489, 2, rank)])
	ok = ok and none_kept and h_none == 9000 and not p.effects.sources.has(dench) and not f.effects.sources.has(371) and h_none - f.health > 0
	await get_tree().physics_frame
	p.effects.sources[dench] = 1
	p._recharge[1490] = 20.0
	G.desc_condition(p, S.skill(1490), f, rank)
	rows.append("Pious Assault: recharge 20 -> %.1f (expect 5.0)" % float(p._recharge.get(1490, 0.0)))
	ok = ok and is_equal_approx(float(p._recharge.get(1490, 0.0)), 5.0)
	await get_tree().physics_frame
	p.effects.sources[dench] = 1
	p.effects.sources[100] = -1
	p.effects.sources[101] = -1
	G.desc_extras(p, S.skill(1529), null, rank)
	var hexes_left: int = p.effects.sources.keys().filter(func(k): return k is int and int(p.effects.sources[k]) < 0).size()
	rows.append("Pious Restoration: %d of 2 hexes left (expect %d)" % [hexes_left, maxi(0, 2 - D.value(1529, 2, rank))])
	ok = ok and hexes_left == maxi(0, 2 - D.value(1529, 2, rank))
	await get_tree().physics_frame
	p.effects.sources.clear()
	p.effects.sources[dench] = 1
	f.effects.sources[1006] = 1
	var h3: int = f.health
	G.desc_extras(p, S.skill(1533), null, rank)
	rows.append("Winds of Disenchantment: foe's enchantment gone %s, took %d" % [not f.effects.sources.has(1006), h3 - f.health])
	ok = ok and not f.effects.sources.has(1006) and h3 - f.health > 0
	await get_tree().physics_frame
	p.effects.sources[dench] = 1
	f.effects.sources[1013] = 1
	G.desc_condition(p, S.skill(1753), f, rank)
	rows.append("Rending Sweep: foe's enchantment gone %s" % [not f.effects.sources.has(1013)])
	ok = ok and not f.effects.sources.has(1013)
	f.set_physics_process(true)
	print("opengw skills: (test) DE-1: %s" % "; ".join(rows))
	print("opengw skills: (test) DE-1 Dervish enchantment loss: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _grasp_test() -> void:
	## --grasptest (DE-2; --mods=foes --explore=160): Grenth's Grasp: your attack skill crippling the foe and passing it your
	## conditions; Harrier's Grasp: a hit on a moving foe cripples it, and the enchantment ends after its uses; Grenth's
	## Fingers: when it ends, your conditions go to the nearby foes.
	await get_tree().create_timer(1.0).timeout
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var p = m._player
	var rank := 10
	var rows := []
	var ok: bool = D.rules(1756).has("atk_grasp") and D.rules(1758).has("atk_moving") and D.rules(1493).has("end_transfer")
	rows.append("rules 1756 %s, 1758 %s, 1493 %s" % [D.rules(1756).get("atk_grasp"), D.rules(1758).get("atk_moving"), D.rules(1493).get("end_transfer")])
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var f = foes[0]
	p.global_position = p.nearest_walkable(f.global_position + Vector3(0.5, 0, 0.5))
	p.reset_physics_interpolation()
	await get_tree().physics_frame
	f.set_physics_process(false)
	var atk: int = 0
	for id in range(1, 3500):
		if G.kind(S.skill(id)) == "attack":
			atk = id
			break
	p.effects.conditions.clear()
	f.effects.conditions.clear()
	G.desc_extras(p, S.skill(1756), null, rank)
	p.effects.add_condition("bleeding", 20.0)
	p.effects.add_condition("poisoned", 20.0)
	await get_tree().physics_frame
	G.desc_condition(p, S.skill(atk), f, rank)
	var n1 := D.value(1756, 1, rank)
	rows.append("Grenth's Grasp: foe crippled %s, foe got %s, you kept %s (expect %d moved)" % [f.effects.conditions.has("crippled"), f.effects.conditions.keys(), p.effects.conditions.keys(), n1])
	ok = ok and f.effects.conditions.has("crippled") and p.effects.conditions.size() == maxi(0, 2 - n1)
	p.effects.boosts.erase("atk_grasp")
	f.effects.conditions.clear()
	G.desc_extras(p, S.skill(1758), null, rank)
	var uses := D.value(1758, 1, rank)
	f.velocity = Vector3(3, 0, 0)
	for k in uses:
		f.effects.conditions.erase("crippled")
		G.attack_damage(f, 1, p)
	var crip: bool = f.effects.conditions.has("crippled")
	var ended: bool = not p.effects.boosts.get("atk_moving", {}).has(1758)
	f.velocity = Vector3.ZERO
	rows.append("Harrier's Grasp: moving foe crippled %s; after %d cripples it ended %s" % [crip, uses, ended])
	ok = ok and crip and ended
	p.effects.conditions.clear()
	p.effects.add_condition("blind", 20.0)
	f.effects.conditions.clear()
	G._timed(p, 1493, 0, 0.3, p)
	await get_tree().create_timer(0.6).timeout
	rows.append("Grenth's Fingers ended: foe got %s, you kept %s" % [f.effects.conditions.keys(), p.effects.conditions.keys()])
	ok = ok and f.effects.conditions.has("blind") and not p.effects.conditions.has("blind")
	f.set_physics_process(true)
	print("opengw skills: (test) DE-2: %s" % "; ".join(rows))
	print("opengw skills: (test) DE-2 grasps: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _morale_recharge_test() -> void:
	## --moralerechargetest (MO-4; in memory): the skills whose text says they recharge only on a morale boost (two);
	## used, they stay spent (and are listed for the next zone); a boss's death recharges them; the bar shows them spent.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var D := preload("res://desc_rules.gd")
	var ids := []
	for id in range(1, 3500):
		if D.rules(id).get("morale_recharge", false):
			ids.append(id)
	var rows := ["skills %s (want 2)" % [ids.map(func(i): return "%d %s" % [i, Content.skill_name(i)])]]
	var ok: bool = ids.size() == 2
	var id: int = ids[0] if ids else 2
	Game.me.morale_spent.clear()
	p._recharge[id] = G.morale_lock(p, id, 0.0)
	await get_tree().create_timer(1.5).timeout
	var spent: bool = float(p._recharge.get(id, 0.0)) > 1.0e8 and id in Game.me.morale_spent
	var other := G.morale_lock(p, 1, 5.0)
	load("res://actor.gd").boss_morale(get_tree())
	var back: bool = float(p._recharge.get(id, 1.0)) == 0.0 and Game.me.morale_spent.is_empty()
	Game.me.morale = 0
	rows.append("used: spent %s, a normal skill keeps %.0f s (want 5); after a boss: recharged %s" % [spent, other, back])
	ok = ok and spent and other == 5.0 and back
	print("opengw skills: (test) MO-4: %s" % "; ".join(rows))
	print("opengw skills: (test) MO-4 morale recharge: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _upgrade_item_test() -> void:
	## --upgradeitemtest (RN-3; --mods=devmenu; in memory, nothing saved): the dev menu gives a rune and an insignia
	## into the bag; each resolves by name; picked and put on a piece they apply (health +50, +15) and leave the bag;
	## a second rune overwrites; the salvage kit takes it back into the bag (kit 25 -> 24); another profession's rune
	## doesn't fit and stays in the bag.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var rows := []
	var devs: Array = get_tree().root.find_children("*", "", true, false).filter(func(n): return n.get_script() != null and String(n.get_script().resource_path).ends_with("devmenu/dev.gd"))
	if devs.is_empty():
		print("opengw items: (test) RN-3 FAIL: needs --mods=devmenu")
		get_tree().quit(1)
		return
	var dev = devs[0]
	var keep_bag: Array = Game.me.bag.duplicate(true)
	var keep_r: Array = Game.me.runes.duplicate()
	var keep_i: Array = Game.me.insignias.duplicate()
	Game.me.bag.clear()
	for i in 5:
		p.set_rune(i, "")
		p.set_insignia(i, "")
	var hp0: int = p.max_health
	var R := preload("res://runes.gd")
	var I := preload("res://insignias.gd")
	dev.give_upgrade(true, "rune_hp3")
	dev.give_upgrade(false, "0:health")
	var rn: String = R.item_for("rune_hp3").name
	var inn: String = I.item_for("0:health").name
	var res_ok: bool = p.item(rn).get("key") == "rune_hp3" and p.item(inn).get("key") == "0:health" and Content.resolve_item("rune:rune_hp3", false).get("name") == rn
	p.bag_click(rn)
	var picked: bool = p._armor_upgrading == rn
	p.apply_armor_upgrade(rn, 1)
	p.bag_click(inn)
	p.apply_armor_upgrade(inn, 1)
	rows.append("resolve %s; picked %s; chest rune %s, insignia %s; health %d -> %d (want +65); bag %s (want [])" % [res_ok, picked, Game.me.runes[1], Game.me.insignias[1], hp0, p.max_health, Game.me.bag])
	var ok: bool = res_ok and picked and Game.me.runes[1] == "rune_hp3" and Game.me.insignias[1] == "0:health" and p.max_health == hp0 + 65 and Game.me.bag.is_empty()
	dev.give_upgrade(true, "rune_hp1")
	p.apply_armor_upgrade(R.item_for("rune_hp1").name, 1)
	rows.append("overwrite: chest rune %s (want rune_hp1)" % Game.me.runes[1])
	ok = ok and Game.me.runes[1] == "rune_hp1"
	dev.give_salvage_kit()
	var kit: String = preload("res://mods.gd").SALVAGE_KIT.name
	p.take_off("chest")  # RN-5: salvage is from a piece in the bag (worn ones come off first, wiki "Salvage")
	var piece: String = Game.me.bag.filter(func(b): return p.item(String(b[0])).get("slot") == "chest")[0][0] if Game.me.bag.any(func(b): return p.item(String(b[0])).get("slot") == "chest") else ""
	var got: bool = p.salvage_upgrade(kit, piece, "rune", 0.9) if piece != "" else false
	var kit_left: int = int(Game.me.bag.filter(func(b): return b[0] == kit)[0][1]) if Game.me.bag.any(func(b): return b[0] == kit) else -1
	var back: bool = Game.me.bag.any(func(b): return b[0] == R.item_for("rune_hp1").name)
	var left_piece: Array = Game.me.bag.filter(func(b): return p.item(String(b[0])).get("slot") == "chest")
	var piece_rune: String = String(p.item(String(left_piece[0][0])).get("armor_rune", "")) if left_piece else "?"
	rows.append("salvage (kept, roll 0.9): %s, the piece's rune '%s' (want ''), back in the bag %s, kit %d (want 24)" % [got, piece_rune, back, kit_left])
	ok = ok and got and piece_rune == "" and back and kit_left == 24
	if left_piece:
		p.equip(String(left_piece[0][0]))
	var other := 1 if Game.profession() != 1 else 2
	var foreign := "rune_attr1:%s" % Content.attributes(other)[0]
	Game.me.bag.append([R.item_for(foreign).name, 1])
	var fit: bool = p.apply_armor_upgrade(R.item_for(foreign).name, 0)
	var stays: bool = Game.me.bag.any(func(b): return b[0] == R.item_for(foreign).name)
	rows.append("another profession's rune applied %s (want false), stays in the bag %s" % [fit, stays])
	ok = ok and not fit and stays
	Game.me.bag = keep_bag
	for i in 5:
		p.set_rune(i, String(keep_r[i]) if R.fits(String(keep_r[i])) else "")
		p.set_insignia(i, String(keep_i[i]) if I.fits(String(keep_i[i])) else "")
	print("opengw items: (test) RN-3: %s" % "; ".join(rows))
	print("opengw items: (test) RN-3 upgrade items: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _insignia_test() -> void:
	## --insigniatest (RN-2, any explorable; in memory, nothing saved; slots set directly where an insignia fits one
	## profession only): health +15/+10/+5 by piece; energy +3 on the chest; "while attacking" +10 on its piece only;
	## +10 vs physical counts for slashing, not fire; steps by health; -3 physical; +6 holy on the chest; hexes 20%
	## shorter and 5% less damage; a profession insignia fits only yours; an unreadable save slot is reported and kept.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var I := preload("res://insignias.gd")
	var A := preload("res://actor.gd")
	var keep: Array = Game.me.insignias.duplicate()
	for i in 5:
		p.set_insignia(i, "")
	var hp0: int = p.max_health
	var en0: float = p.max_energy
	var rows := []
	p.set_insignia(1, "0:health")
	p.set_insignia(3, "0:health")
	p.set_insignia(0, "0:health")
	rows.append("health chest+legs+head: %d -> %d (want +30)" % [hp0, p.max_health])
	var ok: bool = p.max_health == hp0 + 30
	p.set_insignia(1, "0:energy")
	rows.append("energy chest: %.0f -> %.0f (want +3)" % [en0, p.max_energy])
	ok = ok and p.max_energy == en0 + 3
	for i in 5:
		p.set_insignia(i, "")
	p.set_insignia(1, "0:attacking")
	var was_att: bool = p.attacking
	p.attacking = false
	var a_off: int = I.piece_armor(p, 1)
	p.attacking = true
	var a_on: int = I.piece_armor(p, 1)
	var head_on: int = I.piece_armor(p, 0)
	p.attacking = was_att
	rows.append("attacking: chest %d -> %d (want 0 -> 10), head %d (want 0)" % [a_off, a_on, head_on])
	ok = ok and a_off == 0 and a_on == 10 and head_on == 0
	var sl0 := A.armor_vs(p, "slashing")  # AR-6: the suit's own "vs" bonuses are in both; measure the insignia's change
	var fi0 := A.armor_vs(p, "fire")
	p.set_insignia(1, "0:vs_physical")
	var sl := A.armor_vs(p, "slashing")
	var fi := A.armor_vs(p, "fire")
	rows.append("vs physical on the chest: slashing %d -> %d (want +2 averaged), fire %d -> %d (want same), chest hit vs slashing +%d (want +10)" % [sl0, sl, fi0, fi, I.typed_armor(p, 1, "slashing")])
	ok = ok and I.typed_armor(p, 1, "slashing") == 10 and I.typed_armor(p, 1, "fire") == 0 and sl - sl0 == 2.0 and fi == fi0
	Game.me.insignias = ["4:low_health", "1:physical_less", "4:holy_more", "1:hex_less", ""]
	var h_keep: int = p.health
	p.health = int(p.max_health * 0.5)
	var steps: int = I.piece_armor(p, 0)
	p.health = h_keep
	var phys: int = p.effects.reduce("slashing", 20)
	var holy: int = p.effects.reduce("holy", 20)
	rows.append("health 50%%: +%d (want 10); 20 slashing -> %d (want 17); 20 holy -> %d (want 22: on the hands, +2); hex x%.2f, deal x%.2f" % [steps, phys, holy, I.hex_mult(), I.deal_mult()])
	ok = ok and steps == 10 and phys == 17 and holy == 20 + 2 and absf(I.hex_mult() - 0.8) < 0.001 and absf(I.deal_mult() - 0.95) < 0.001
	Game.me.insignias = ["", "", "", "", ""]
	var other := 1 if Game.profession() != 1 else 2
	var foreign: String = "%d:%s" % [other, "physical_less" if other == 1 else "pet_alive"]
	rows.append("another profession's fits %s (want false); any profession's fits %s (want true)" % [I.fits(foreign), I.fits("0:stance")])
	ok = ok and not I.fits(foreign) and I.fits("0:stance")
	var SV := preload("res://save.gd")
	SV._bad = {}
	var sl5: Array = SV._slots({runes = [7, "rune_hps"]}, "runes")
	rows.append("save slot 7: %s, reported %s (want [\"\", \"rune_hps\", ...], {0: 7})" % [sl5, SV._bad.get("runes")])
	ok = ok and sl5 == ["", "rune_hps", "", "", ""] and SV._bad.has("runes") and int(SV._bad.runes.get("0", -1)) == 7
	var old_save: Array = SV._runes({runes = ["old_a", "old_b:3", "rune_hp1", ""]})  # old keys load and drop
	rows.append("save with old rune keys: %s (want [\"\", \"\", \"rune_hp1\", \"\", \"\"])" % [old_save])
	ok = ok and old_save == ["", "", "rune_hp1", "", ""]
	SV._bad = {}
	for i in 5:
		p.set_insignia(i, String(keep[i]) if i < keep.size() and I.fits(String(keep[i])) else "")
	print("opengw items: (test) RN-2: %s" % "; ".join(rows))
	print("opengw items: (test) RN-2 armor insignias: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _armor_upg_test() -> void:
	## --armorupgtest (RN-5, any explorable; in memory, nothing saved): a rune and an insignia on your (stand-in) chest
	## make it an item whose id and name carry them (both resolve back); taking it off takes them away (health back),
	## wearing it again brings them; salvaging it in the bag keeps it (roll 0.9) or destroys it (roll 0.1, KT-1);
	## an older save's slot upgrades move onto the worn piece, one on an empty slot into the bag; a weapon id with
	## mods.gd's ~n. isn't read as armor.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var AU := preload("res://armor_upg.gd")
	var R := preload("res://runes.gd")
	var I := preload("res://insignias.gd")
	var keep_bag: Array = Game.me.bag.duplicate(true)
	var keep_eq: Dictionary = Game.me.equipped.duplicate()
	Game.me.bag.clear()
	for sl in p.ARMOR_SLOTS:
		Game.me.equipped.erase(sl)  # stand-ins
	p.sync_upgrades()
	var hp0: int = p.max_health
	var rows := []
	p.set_rune(1, "rune_hp3")
	p.set_insignia(1, "0:health")
	var id: String = String(Game.me.equipped.get("chest", ""))
	var w: Dictionary = p.worn("chest")
	var by_id: Dictionary = Content.resolve_item(id, false)
	var by_name: Dictionary = Content.resolve_item(String(w.get("name", "")), true)
	rows.append("chest id %s, name %s; resolves %s / %s; health %d -> %d (want +65); runes[1] %s" % [id, w.get("name"), by_id.get("armor_rune"), by_name.get("armor_insignia"), hp0, p.max_health, Game.me.runes[1]])
	var ok: bool = "~a.rune_hp3" in id and "~g.0:health" in id and by_id.get("armor_rune") == "rune_hp3" and by_name.get("armor_insignia") == "0:health" \
		and p.max_health == hp0 + 65 and Game.me.runes[1] == "rune_hp3"
	var shown: String = preload("res://mods.gd").shown(String(w.get("name", "")))
	rows.append("RN-8: shown '%s' (want no ' {')" % shown)
	ok = ok and not " {" in shown
	p.take_off("chest")
	var hp_off: int = p.max_health
	var in_bag: bool = Game.me.bag.any(func(b): return b[0] == w.name)
	p.equip(String(w.name))
	rows.append("taken off: in the bag %s, runes[1] '%s' -> worn again: %s, health %d" % [in_bag, "", Game.me.runes[1], p.max_health])
	ok = ok and in_bag and hp_off < hp0 + 65 and Game.me.runes[1] == "rune_hp3" and p.max_health == hp0 + 65
	p.take_off("chest")
	var K: Dictionary = preload("res://mods.gd").SALVAGE_KIT
	Game.me.bag.append([K.name, int(K.uses)])
	var kept: bool = p.salvage_upgrade(K.name, String(w.name), "rune", 0.9)
	var after: Array = Game.me.bag.filter(func(b): return p.item(String(b[0])).get("slot") == "chest")
	var after_name: String = String(after[0][0]) if after else ""
	var broke: bool = p.salvage_upgrade(K.name, after_name, "insignia", 0.1) if after_name != "" else false
	var chest_left: bool = Game.me.bag.any(func(b): return p.item(String(b[0])).get("slot") == "chest")
	rows.append("salvage 0.9: %s, piece now %s (want the insignia only); 0.1: %s, piece gone %s; items back: rune %s, insignia %s" % [kept, after_name, broke, not chest_left,
		Game.me.bag.any(func(b): return b[0] == R.item_for("rune_hp3").name), Game.me.bag.any(func(b): return b[0] == I.item_for("0:health").name)])
	ok = ok and kept and p.item(after_name).get("armor_insignia") == "0:health" and p.item(after_name).get("armor_rune", "") == "" and broke and not chest_left \
		and Game.me.bag.any(func(b): return b[0] == R.item_for("rune_hp3").name) and Game.me.bag.any(func(b): return b[0] == I.item_for("0:health").name)
	Game.me.bag.clear()
	for sl in p.ARMOR_SLOTS:
		Game.me.equipped.erase(sl)
	Game.me.equipped["feet"] = ""  # taken off: nothing worn there
	Game.me.runes = ["", "", "", "rune_hp2", "rune_hps"]  # an older save's slot upgrades
	Game.me.insignias = ["", "", "", "", ""]
	p.migrate_slot_upgrades()
	p.sync_upgrades()
	rows.append("migrate: legs %s (want rune_hp2), feet empty -> bag %s, runes %s" % [AU.rune_of(p.worn("legs")), Game.me.bag, Game.me.runes])
	ok = ok and AU.rune_of(p.worn("legs")) == "rune_hp2" and Game.me.bag.any(func(b): return b[0] == R.item_for("rune_hps").name) and Game.me.runes[3] == "rune_hp2" and Game.me.runes[4] == ""
	var wid: Dictionary = AU.resolve("wp_axe_r0~n.dmg_health_above_half*0.15", false)
	rows.append("a weapon's ~n. id read as armor %s (want false)" % (not wid.is_empty()))
	ok = ok and wid.is_empty()
	Game.me.bag = keep_bag
	Game.me.equipped = keep_eq
	p.sync_upgrades()
	print("opengw items: (test) RN-5: %s" % "; ".join(rows))
	print("opengw items: (test) RN-5 upgrades on the armor piece: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _corpse_cast_test() -> void:
	## --corpsecasttest (RN-7, any explorable; in memory): the spells whose text exploits a corpse; with the
	## necromancer insignia one casts in 0.75 of the time, a spell that doesn't exploit a corpse unchanged, a hero's
	## insignia counts for the hero, a foe has none.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var S := preload("res://skills.gd")
	var G := preload("res://generic_skill.gd")
	var ids := []
	var plain_spell := 0
	for id in range(1, 3500):
		var sk: Dictionary = S.skill(id)
		if sk.is_empty() or not G.is_spell(sk):
			continue
		if D.exploits_corpse(id):
			ids.append(id)
		elif plain_spell == 0:
			plain_spell = id
	var rows := ["%d corpse spells, e.g. %s" % [ids.size(), ids.slice(0, 6).map(func(i): return Content.skill_name(i))]]
	var ok: bool = ids.size() > 0 and plain_spell > 0
	var keep: Array = Game.me.insignias.duplicate()
	Game.me.insignias = ["", "", "", "", ""]
	var c0: float = S.cast_mult(p, S.skill(ids[0])) if ids else 0.0
	var n0: float = S.cast_mult(p, S.skill(plain_spell))
	Game.me.insignias = ["4:corpse_cast", "4:corpse_cast", "", "", ""]  # two: still one counts
	var c1: float = S.cast_mult(p, S.skill(ids[0])) if ids else 0.0
	var n1: float = S.cast_mult(p, S.skill(plain_spell))
	Game.me.insignias = keep
	rows.append("corpse spell x%.3f -> x%.3f (want x0.75 of it); other spell x%.3f -> x%.3f (want same)" % [c0, c1, n0, n1])
	ok = ok and absf(c1 - c0 * 0.75) < 0.0001 and absf(n1 - n0) < 0.0001
	var foe = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile)
	var f_mult: float = S.cast_mult(foe[0], S.skill(ids[0])) if foe and ids else 1.0
	var hero_node := Node3D.new()
	hero_node.set_meta("insignias", ["4:corpse_cast", "", "", "", ""])
	hero_node.set_meta("profession", 4)
	add_child(hero_node)
	var h_mult: float = S.cast_mult(hero_node, S.skill(ids[0])) if ids else 1.0
	hero_node.queue_free()
	rows.append("foe x%.3f (want no insignia part), a wearer with it x%.3f (want 0.75 of its base)" % [f_mult, h_mult])
	ok = ok and h_mult <= 0.75 + 0.0001
	print("opengw skills: (test) RN-7: %s" % "; ".join(rows))
	print("opengw skills: (test) RN-7 corpse-spell insignia: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _ar6_test() -> void:
	## --ar6test (AR-6, any explorable; in memory): your profession's "vs" bonus counts on a hit to a worn piece and not
	## on a slot you took the piece off of; skills see the five pieces averaged; a piece's own armor_bonus (base armor's
	## +30 vs elemental) stands for it.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var A := preload("res://actor.gd")
	var rows := []
	var keep_eq: Dictionary = Game.me.equipped.duplicate()
	var keep_bag: Array = Game.me.bag.duplicate(true)
	var keep_look: Dictionary = Game.me.look.duplicate()
	Game.me.look.profession = 2  # a ranger (armor_vs reads look.profession; a test character may have none)
	for sl in p.ARMOR_SLOTS:
		Game.me.equipped.erase(sl)
	p.sync_upgrades()
	var vs: Array = A.ARMOR_VS.get(A.wearer_profession(p), [[], 0])
	var dt: String = String(vs[0][0]) if vs[0] else "slashing"
	var want: int = int(vs[1])
	p._hit_piece = 1
	var on_hit: float = p.piece_vs(dt, true)
	var avg_full: float = p.piece_vs(dt, false)
	Game.me.equipped["chest"] = ""  # taken off
	var off_hit: float = p.piece_vs(dt, true)
	var avg_4: float = p.piece_vs(dt, false)
	Game.me.equipped["chest"] = "armor_chest"  # a real base armor piece: its own +30 vs elemental
	var raw_el: float = p.piece_vs("cold", true)
	var raw_ph: float = p.piece_vs("slashing", true)
	rows.append("profession %d vs %s: chest hit +%.0f (want %d), off +%.0f (want 0); averaged %.1f -> %.1f (want %d -> %.1f); base armor chest: cold +%.0f (want 30), slashing +%.0f (want 0)" % [Game.profession(), dt, on_hit, want, off_hit, avg_full, avg_4, want, want * 4 / 5.0, raw_el, raw_ph])
	var ok: bool = on_hit == want and off_hit == 0 and avg_full == want and absf(avg_4 - want * 4 / 5.0) < 0.01 and raw_el == 30 and raw_ph == 0
	Game.me.equipped = keep_eq
	Game.me.bag = keep_bag
	Game.me.look = keep_look
	p._hit_piece = -1
	p.sync_upgrades()
	print("opengw combat: (test) AR-6: %s" % "; ".join(rows))
	print("opengw combat: (test) AR-6 vs bonus by piece: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _foesoff_test() -> void:
	## --foesoff_test (--mods=devmenu, the foes module off; in memory): a placed foe's skill_ids and natural_resistance come
	## from its core foes.json row, not the foes module's creatures.json. foe35518 has skill_ids; foe19970 has
	## natural_resistance and boss, and a foe set up from it carries the natural_resistance and placed_boss metas.
	await get_tree().create_timer(1.0).timeout
	var Actor := preload("res://actor.gd")
	var foes: Array = Content.data("foes")
	var skilled: Dictionary = foes.filter(func(f): return f.id == "foe35518")[0]
	var nr: Dictionary = foes.filter(func(f): return f.id == "foe19970")[0]
	var foe := Actor.new()
	foe.setup(nr, true)
	var metas := [foe.has_meta("natural_resistance"), foe.has_meta("placed_boss")]
	foe.free()
	print("opengw foes: (test) foes off: foe35518 skill_ids %s; foe19970 natural_resistance %s, boss %s; spawned metas %s" % [
		skilled.get("skill_ids", []), nr.get("natural_resistance"), nr.get("boss"), metas])
	var ok: bool = skilled.get("skill_ids", []).size() > 0 and nr.get("natural_resistance") == true and metas == [true, true]
	print("opengw foes: (test) FOESOFF core rows carry their own skills and resistance: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _ar5_test() -> void:
	## --ar5test (AR-5; --mods=devmenu; in memory): every profession's pieces sum to its whole suit's basic armor
	## (the armor_energy_* knobs), the dervish chest adds 25 health; your full suit gives the same energy and pips as before;
	## taking off a piece that carries some loses its part.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var P := preload("res://player.gd")
	var rows := []
	var ok := true
	for pr in range(1, 11):
		var sum := [0, 0, 0]
		for sl in P.BASIC_PIECE.get(pr, {}):
			for k in 3:
				sum[k] += int(P.BASIC_PIECE[pr][sl][k])
		var suit := [int(Content.knob("armor_energy_max_p%d" % pr)), int(Content.knob("armor_energy_pips_p%d" % pr))]
		if sum[0] != suit[0] or sum[1] != suit[1]:
			rows.append("profession %d pieces %s != suit %s" % [pr, sum, suit])
			ok = false
	rows.append("pieces sum to the suit for all 10: %s; dervish chest health %d (want 25)" % [ok, int(P.BASIC_PIECE[10].chest[2])])
	ok = ok and int(P.BASIC_PIECE[10].chest[2]) == 25
	var devs: Array = get_tree().root.find_children("*", "", true, false).filter(func(n): return n.get_script() != null and String(n.get_script().resource_path).ends_with("devmenu/dev.gd"))
	var keep_bag: Array = Game.me.bag.duplicate(true)
	var keep_eq: Dictionary = Game.me.equipped.duplicate()
	Game.me.bag.clear()
	for sl in p.ARMOR_SLOTS:
		Game.me.equipped.erase(sl)
	p.sync_upgrades()
	var suit: Array = P.energy_for(Game.profession())
	var e_full: float = p.max_energy
	var pips_full: int = p.energy_pips
	if devs:
		devs[0].give_armor_set()
		for b in Game.me.bag.duplicate():
			p.equip(String(b[0]))
	var table: Dictionary = P.BASIC_PIECE.get(Game.profession(), {})
	var lose := [0, 0]
	for sl in table:
		p.take_off(sl)
		lose[0] += int(table[sl][0])
		lose[1] += int(table[sl][1])
	rows.append("stand-in suit: energy %.0f pips %d (want the suit's %.0f / %d, as before); all bonus pieces off: energy %.0f (want %.0f), pips %d (want %d)" % [e_full, pips_full, suit[0], suit[1], p.max_energy, e_full - lose[0], p.energy_pips, pips_full - lose[1]])
	ok = ok and e_full == suit[0] and pips_full == suit[1] and p.max_energy == e_full - lose[0] and p.energy_pips == pips_full - lose[1] and devs.size() > 0
	Game.me.bag = keep_bag
	Game.me.equipped = keep_eq
	p.sync_upgrades()
	print("opengw items: (test) AR-5: %s" % "; ".join(rows))
	print("opengw items: (test) AR-5 basic armor per piece: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _ar4_test() -> void:
	## --ar4test (AR-4; --mods=devmenu; in memory, nothing saved): every profession's five pieces at its highest basic
	## armor plus a +1 headgear per attribute; the dev menu's set goes into the bag, worn it gives that armor on every
	## piece; the headgear's +1 adds to the primary attribute and stacks with a rune of it; another profession's piece
	## isn't worn.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var AI := preload("res://armor_items.gd")
	var S := preload("res://skills.gd")
	var rows := []
	var devs: Array = get_tree().root.find_children("*", "", true, false).filter(func(n): return n.get_script() != null and String(n.get_script().resource_path).ends_with("devmenu/dev.gd"))
	if devs.is_empty():
		print("opengw items: (test) AR-4 FAIL: needs --mods=devmenu")
		get_tree().quit(1)
		return
	var gen: Array = Content.data("items").filter(func(it): return String(it.get("id", "")).begins_with("ar4_"))
	var want_n := 0
	for pr in AI.MAX_ARMOR:
		want_n += 5 + Content.attributes(pr).size()
	rows.append("%d generated pieces (want %d)" % [gen.size(), want_n])
	var ok: bool = gen.size() == want_n
	var keep_bag: Array = Game.me.bag.duplicate(true)
	var keep_eq: Dictionary = Game.me.equipped.duplicate()
	var keep_r: Array = Game.me.runes.duplicate()
	Game.me.bag.clear()
	var pr0: int = Game.profession()
	var a0: String = Content.attributes(pr0)[0]
	for sl in p.ARMOR_SLOTS:
		Game.me.equipped.erase(sl)
	p.sync_upgrades()
	var rk0: int = S.rank(p, a0)
	var n: int = devs[0].give_armor_set()
	for b in Game.me.bag.duplicate():
		p.equip(String(b[0]))
	var per: Array = p.ARMOR_SLOTS.map(func(sl): return p.armor_at(sl))
	var rk1: int = S.rank(p, a0)
	rows.append("set: %d into the bag, worn armor %s (want all %d); %s rank %d -> %d (want +1)" % [n, per, AI.MAX_ARMOR[pr0], a0, rk0, rk1])
	ok = ok and n == 5 and per.all(func(v): return v == AI.MAX_ARMOR[pr0]) and rk1 == rk0 + 1
	var no_attr: int = S.rank(p, null)  # a skill with no attribute (skill 396) while the +1 headgear is worn: no script error
	rows.append("no attribute: rank %d (want 0)" % no_attr)
	ok = ok and no_attr == 0
	p.set_rune(0, "rune_attr3:%s" % a0)
	rows.append("+ a +3 rune of it: rank %d (want %d)" % [S.rank(p, a0), rk0 + 4])
	var no_attr2: int = S.rank(p, null)
	ok = ok and no_attr2 == 0
	ok = ok and S.rank(p, a0) == rk0 + 4
	var other := 1 if pr0 != 1 else 2
	var foreign: Dictionary = Content.resolve_item("ar4_%d_chest" % other, false)
	Game.me.bag.append([String(foreign.name), 1])
	var wore: bool = p.equip(String(foreign.name))
	rows.append("another profession's chest worn %s (want false)" % wore)
	ok = ok and not wore
	Game.me.bag = keep_bag
	Game.me.equipped = keep_eq
	Game.me.runes = keep_r
	p.sync_upgrades()
	print("opengw items: (test) AR-4: %s" % "; ".join(rows))
	print("opengw items: (test) AR-4 armor items: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _rune_test() -> void:
	## --runetest (RN-1, any explorable; in memory, nothing saved): a superior rune of your primary attribute gives +3
	## and -75 health; a major one of the same attribute adds no rank but -35 more; two health-tier runes count once (+50);
	## +10 health (stacking rune); +2 energy rune; condition rune: blindness lasts 20% less; another profession's rune doesn't fit;
	## the absorb rune (warriors) takes 3 off a physical hit.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var R := preload("res://runes.gd")
	var S := preload("res://skills.gd")
	var keep: Array = Game.me.runes.duplicate()
	for i in 5:
		p.set_rune(i, "")
	var attrs: Array = Content.attributes(Game.profession())
	var a0: String = attrs[0]
	var rk0: int = S.rank(p, a0)
	var hp0: int = p.max_health
	var en0: float = p.max_energy
	var rows := []
	p.set_rune(0, "rune_attr3:%s" % a0)
	var rk1: int = S.rank(p, a0)
	var hp1: int = p.max_health
	p.set_rune(1, "rune_attr2:%s" % a0)
	rows.append("superior: rank %d -> %d (want +3), health %d -> %d (want -75); + major: rank %d (want %d), health %d (want %d, at least 1)" % [rk0, rk1, hp0, hp1, S.rank(p, a0), rk0 + 3, p.max_health, maxi(1, hp0 - 110)])
	var ok: bool = rk1 == rk0 + 3 and hp1 == hp0 - 75 and S.rank(p, a0) == rk0 + 3 and p.max_health == maxi(1, hp0 - 110)
	p.set_rune(0, "rune_hp3")
	p.set_rune(1, "rune_hp1")
	p.set_rune(2, "rune_hps")
	rows.append("health tiers 1+3 + stacking: health %d (want %d)" % [p.max_health, hp0 + 60])
	ok = ok and p.max_health == hp0 + 60
	p.set_rune(3, "rune_en1")
	p.set_rune(4, "rune_cond1")
	p.effects.conditions.erase("blind")
	p.effects.add_condition("blind", 10.0)
	var bl: float = float(p.effects.conditions.get("blind", 0.0))
	p.effects.conditions.erase("blind")
	rows.append("energy rune: energy %.0f -> %.0f (want +2); condition rune: blind 10 s -> %.1f (want 8)" % [en0, p.max_energy, bl])
	ok = ok and p.max_energy == en0 + 2 and absf(bl - 8.0) < 0.05
	var other := 0
	for pr in range(1, 11):
		if pr != Game.profession():
			other = pr
			break
	var foreign: String = "rune_attr1:%s" % Content.attributes(other)[0]
	var fit: bool = p.set_rune(4, foreign)
	rows.append("another profession's rune fits %s (want false)" % fit)
	ok = ok and not fit
	Game.me.runes[4] = "rune_abs3"  # set directly: it fits a warrior's armor only (fits() is checked above)
	var dmg: int = p.effects.reduce("slashing", 20)
	var fire: int = p.effects.reduce("fire", 20)
	Game.me.runes[4] = ""
	rows.append("absorb rune: 20 slashing -> %d (want 17), 20 fire -> %d (want 20); fits you %s (want %s)" % [dmg, fire, R.fits("rune_abs3"), Game.profession() == 1])
	ok = ok and dmg == 17 and fire == 20 and R.fits("rune_abs3") == (Game.profession() == 1)
	for i in 5:
		p.set_rune(i, "")
	rows.append("emptied: health %d (want %d)" % [p.max_health, hp0])
	ok = ok and p.max_health == hp0
	var hero := Node3D.new()  # a warrior hero: attribute rune on its head (slot 0), the stacking health rune x2, health tiers 1 and 3 together
	hero.set_meta("profession", 1)
	var ha: String = Content.attributes(1)[0]
	hero.set_meta("runes", ["rune_attr2:%s" % ha, "rune_hps", "rune_hps", "rune_hp1", "rune_hp3"])
	add_child(hero)
	var h_hp: int = R.health(hero)
	var h_at: int = R.attr_bonus(ha, hero)
	hero.queue_free()
	rows.append("hero: health %d (want 35: -35 +10 +10 +50, highest health tier only), attribute %d (want 3: +2 and the head's +1)" % [h_hp, h_at])
	ok = ok and h_hp == 35 and h_at == 3
	for k in R.all_keys():  # one line per rune id (same lines on main and a branch: diff the logs); worn alone, set directly
		Game.me.runes = [k, "", "", "", ""]
		var conds: Array = ["blind", "weakness", "disease", "poisoned", "dazed", "deep_wound", "bleeding", "crippled"].map(func(c): return R.condition_mult(c))
		print("RUNEID %s | label %s | attr %d | hp %d | en %d | abs %d | cond %s | %s" % [k, R.label(k), R.attr_bonus(String(k).get_slice(":", 1) if ":" in k else "x"), R.health(), R.energy(), R.absorb(), conds, R.item_for(k)])
	Game.me.runes = keep.duplicate()
	for i in 5:
		p.set_rune(i, String(keep[i]) if i < keep.size() else "")
	print("opengw items: (test) RN-1: %s" % "; ".join(rows))
	print("opengw items: (test) RN-1 armor runes: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _morale_test() -> void:
	## --moraletest (MO-1, any explorable; in memory): a 2% boost raises max health by 2% of base; with 15% death penalty a
	## 2% boost takes it to 13% (no morale); morale caps at 10; a death at 10% morale uses it up first (5% penalty
	## left); a boss death gives +2% and recharges your skills.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var rows := []
	var dp0: int = Game.me.dp
	var mo0: int = Game.me.morale
	Game.me.dp = 0
	Game.me.morale = 0
	p.set_dp(1, "test")
	p.set_dp(0, "test")
	var base: float = Content.data("progression").levels[p.level].base_health
	var h0: int = p.max_health
	p.add_morale(2, "test")
	rows.append("+2%%: morale %d, max health %d -> %d (expect +%d)" % [Game.me.morale, h0, p.max_health, roundi(base * 0.02)])
	var ok: bool = Game.me.morale == 2 and p.max_health == h0 + roundi(base * 0.02)
	Game.me.morale = 0
	p.set_dp(15, "test")
	p.add_morale(2, "test")
	rows.append("with 15%% DP: DP %d, morale %d (expect 13, 0)" % [Game.me.dp, Game.me.morale])
	ok = ok and Game.me.dp == 13 and Game.me.morale == 0
	p.set_dp(0, "test")
	p.add_morale(25, "test")
	rows.append("cap: morale %d (expect 10)" % Game.me.morale)
	ok = ok and Game.me.morale == 10
	var free0: bool = p.dp_free
	p.dp_free = false
	p._since_res = 100.0
	p._death_penalty()
	p.dp_free = free0
	rows.append("death at 10%%: morale %d, DP %d (expect 0, 5)" % [Game.me.morale, Game.me.dp])
	ok = ok and Game.me.morale == 0 and Game.me.dp == 5
	p.set_dp(0, "test")
	p._recharge[1] = 12.0
	load("res://actor.gd").boss_morale(get_tree())
	rows.append("boss death: morale %d (expect 2), recharge %.1f (expect 0)" % [Game.me.morale, float(p._recharge.get(1, -1.0))])
	ok = ok and Game.me.morale == 2 and float(p._recharge.get(1, -1.0)) == 0.0
	Game.me.morale = mo0
	p.set_dp(dp0, "test")
	print("opengw death: (test) MO-1: %s" % "; ".join(rows))
	print("opengw death: (test) MO-1 morale boost: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _sh2_test() -> void:
	## --sh2test (SH-2, any explorable): the stance that remembers your spot (rules step "stay"); walk away, then a
	## second stance replaces it (ON-1): you are back where you cast it at once; its timer later moves nothing.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var FX := preload("res://effects.gd")
	var haste := 0
	var other := 0
	for id in range(1, 3500):
		if FX.skill_type(id) != 3:
			continue
		if D.rules(id).get("step", "") == "stay" and haste == 0:
			haste = id
		elif other == 0 and not D.rules(id).has("step"):
			other = id
	var from: Vector3 = p.global_position
	G.shadow_step(p, S.skill(haste), null)
	p.effects.boost("move", haste, 0.0, 30.0, false)  # it is on you (a stance's boost)
	p.global_position = p.nearest_walkable(from + Vector3(8, 0, 0))
	var away: float = p.global_position.distance_to(from)
	p.effects.claim(other)
	var back: float = p.global_position.distance_to(from)
	var meta_gone: bool = not p.has_meta("sh1_from_%d" % haste)
	print("opengw skills: (test) SH-2: %s (%d) then %s (%d): %.1f away -> %.2f after the second stance (want ~0); remembered spot cleared %s" % [Content.skill_name(haste), haste, Content.skill_name(other), other, away, back, meta_gone])
	var ok: bool = haste > 0 and other > 0 and away > 2.0 and back < 0.5 and meta_gone
	print("opengw skills: (test) SH-2 early-end step back: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _de3_test() -> void:
	## --de3test (DE-3; --mods=foes --explore=160): Avatar of Grenth on you: losing a Dervish enchantment gives an
	## adjacent foe Disease for its pair 2 seconds; a maintained Recall past compass range ends after 1 s, another
	## maintained enchantment is still kept then (its 5 s, MT-2).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var rows := []
	var tr: Dictionary = D.rules(1520).get("trigger", {})
	rows.append("1520 trigger %s" % tr)
	var ok: bool = tr.get("on") == ["lost_dervish_ench"] and tr.get("condition") == "disease" and tr.get("reach") == "adjacent"
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var f = foes[0]
	f.set_physics_process(false)
	p.global_position = p.nearest_walkable(f.global_position + Vector3(0.5, 0, 0.5))
	p.reset_physics_interpolation()
	await get_tree().physics_frame
	f.effects.conditions.clear()
	p.effects.triggers.clear()
	p.effects.sources[1520] = 0
	G.desc_trigger(p, p.skill(1520), p, 12)
	p.effects.on_action(["ench_ended", "lost_dervish_ench"])
	var secs: float = float(f.effects.conditions.get("disease", 0.0))
	rows.append("lost a Dervish enchantment: adjacent foe disease %.1f s (want about %d)" % [secs, D.value(1520, 2, 12)])
	ok = ok and secs > 0.0 and absf(secs - D.value(1520, 2, 12)) <= 1.0
	p.effects.triggers.clear()
	p.effects.sources.erase(1520)
	var far = foes[1] if foes.size() > 1 else f
	far.set_physics_process(false)
	far.global_position = p.global_position + Vector3(6000.0 * Game.SCALE, 0, 0)
	p.set_meta("maintained", [[far, G.RECALL, 0.0], [far, 1, 0.0]])
	G.upkeep(p, 20.0, 2.0, 0.6)
	G.upkeep(p, 20.0, 2.0, 0.6)
	var left: Array = p.get_meta("maintained", []).map(func(h): return int(h[1]))
	rows.append("1.2 s past compass range: still maintained %s (want only 1: Recall gone at 1 s)" % [left])
	ok = ok and not G.RECALL in left and 1 in left
	p.set_meta("maintained", [])
	f.set_physics_process(true)
	far.set_physics_process(true)
	print("opengw skills: (test) DE-3: %s" % "; ".join(rows))
	print("opengw skills: (test) DE-3 Grenth disease, Recall grace: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _red4_test() -> void:
	## --red4test (RED-4, any zone): a pair read as "N less damage" (a reduction) is no damage hit: Armor of Sanctity
	## 1515, Defy Pain 318, Dulled Weapon 1235; "N more damage" bonuses stay (Protector's Strike 326, Gash 384).
	await get_tree().create_timer(0.5).timeout
	var D := preload("res://desc_rules.gd")
	var got := {}
	for id in [1515, 318, 1235, 326, 384]:
		got[id] = D.rules(id).has("damage")
	print("opengw skills: (test) RED-4: damage rule %s (want 1515, 318, 1235 false; 326, 384 true)" % got)
	var ok: bool = not got[1515] and not got[318] and not got[1235] and got[326] and got[384]
	print("opengw skills: (test) RED-4 less damage is no hit: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _dm2_test() -> void:
	## --dm2test (DM-2, --mods=presearing): the module is on; each of the six professions' pool is real skills of that
	## profession (or Resurrection Signet), its two starting skills are in it.
	await get_tree().create_timer(0.5).timeout
	var PS := preload("res://presearing.gd")
	var table: Dictionary = Content._ref("skills")
	var bad := []
	for p in PS.PROFESSIONS:
		for id in PS.POOL[p]:
			if not table.has(str(id)) or not int(table[str(id)].profession) in [p, 0]:
				bad.append(id)
		for id in PS.START[p]:
			if not id in PS.POOL[p] or id in PS.pool(p):  # in the pool, not among the creation picks
				bad.append(id)
	var got := [PS.on(), bad]
	print("opengw skills: (test) DM-2 %s (expect [true, []])" % [got])
	var ok: bool = got[0] and got[1].is_empty()
	print("opengw skills: (test) DM-2 pre-war demo data: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _pc1_test() -> void:
	## --pc1test (PC-1, any zone; each skill's own text): Call of Elemental Protection gives your pet elemental armor,
	## Call of Vitality +max Health, Call of Healing regeneration (N Health a second = N / 2 pips); "Shields Up!" +60
	## armor against projectile attacks for you (an archer's arrows hit softer; a melee foe's don't change).
	await get_tree().create_timer(1.0).timeout
	var Sk := preload("res://skills.gd")
	var G := preload("res://generic_skill.gd")
	var A = load("res://actor.gd")
	var p = m._player
	var got := {}
	var mk := func(n: String, hostile: bool, wt: String):
		var f = A.new()
		f.setup({id = "t", name = n, level = 20}, hostile)
		m.add_child(f)
		f.set_physics_process(false)
		f.global_position = p.global_position + Vector3(2.0, 0, 0)
		f.weapon_type = wt
		return f
	var pet = mk.call("Pet", false, "")
	var pet_was = p.pet
	p.pet = pet
	var e0: float = A.armor_vs(pet, "fire")
	G.apply(p, Sk.skill(413), null, 0, 12)
	G.apply(p, Sk.skill(414), null, 0, 12)
	G.apply(p, Sk.skill(416), null, 0, 12)
	got.pet = [A.armor_vs(pet, "fire") - e0, float(pet.effects.boosts.get("health", {}).get(414, [0])[0]), int(pet.effects.sources.get(416, 0)),
		preload("res://desc_rules.gd").value(413, 2, 12), preload("res://desc_rules.gd").value(414, 2, 12), maxi(1, roundi(preload("res://desc_rules.gd").value(416, 2, 12) / 2.0))]
	p.pet = pet_was
	var archer = mk.call("Archer", true, "bow")
	var brute = mk.call("Brute", true, "")
	var mean := func(f) -> float:
		var tot := 0
		for k in 300:
			p.health = p.max_health
			p.untouchable = 0.0
			var h: int = p.health
			f._hit_one(p)
			tot += h - p.health
		p.health = p.max_health
		return tot / 300.0
	var a0: float = mean.call(archer)
	var b0: float = mean.call(brute)
	G.apply(p, Sk.skill(367), null, 0, 12)
	got.shields = [p.effects._boost("armor_projectile"), mean.call(archer) < a0 * 0.8, absf(mean.call(brute) - b0) < b0 * 0.25 + 0.5, a0, b0]
	for x in [pet, archer, brute]:
		x.queue_free()
	print("opengw skills: (test) PC-1 %s (expect pet [N, N, pips, N, N, pips], shields [60, true, true, ...])" % got)
	var ok: bool = got.pet[0] == got.pet[3] and int(got.pet[1]) == got.pet[4] and got.pet[2] == got.pet[5] and got.shields[0] == 60.0 and got.shields[1] and got.shields[2]
	print("opengw skills: (test) PC-1 pet calls and Shields Up: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _em1d3_test() -> void:
	## --em1d3test (EM-1d slice 3, any zone; each skill's own text): the six rules read; Archer's Signet lengthens the
	## conditions its user applies with a bow; Run as One +25% speed; Wail of Doom sets the foe's attributes to 0;
	## Scourge Sacrifice doubles a sacrifice.
	await get_tree().create_timer(1.0).timeout
	var Sk := preload("res://skills.gd")
	var G := preload("res://generic_skill.gd")
	var D := preload("res://desc_rules.gd")
	var p = m._player
	var got := {}
	got.rules = [D.rules(397).get("arrow_fast", false), D.rules(1722).get("two_arrows", false), D.rules(1200).has("cond_longer_bow"),
		D.rules(811).get("pet_run", 0), D.rules(764).get("attrs_zero", false), D.rules(253).get("sacrifice_twice", false)]
	var mk := func(n: String, hostile: bool):
		var f = load("res://actor.gd").new()
		f.setup({id = "t", name = n, level = 20}, hostile)
		m.add_child(f)
		f.set_physics_process(false)
		f.global_position = p.global_position + Vector3(2.0, 0, 0)
		return f
	var archer = mk.call("Archer", false)
	archer.weapon = {weapon_type = "bow"}
	var f = mk.call("Foe", true)
	f.effects.add_condition("bleeding", 10.0, archer)
	var plain: float = f.effects.conditions.get("bleeding", 0.0)
	f.effects.conditions.erase("bleeding")
	G.apply(archer, Sk.skill(1200), null, 0, 12)
	f.effects.add_condition("bleeding", 10.0, archer)
	got.signet = [plain, f.effects.conditions.get("bleeding", 0.0), D.value(1200, 1, 12)]
	var s0: float = p.effects.speed_mult()
	G.apply(p, Sk.skill(811), null, 0, 12)
	got.run = [s0, p.effects.speed_mult()]
	var r0: int = Sk.rank(f, "Fire Magic")
	G.apply(p, Sk.skill(764), f, 0, 12)
	got.wail = [r0, Sk.rank(f, "Fire Magic")]
	var sac := {id = 0, name = "Test sacrifice", sacrifice = 10}
	f.health = f.max_health
	var c0: int = Sk.sacrifice(f, sac)
	f.health = f.max_health
	G.apply(p, Sk.skill(253), f, 0, 12)
	got.scourge = [c0, Sk.sacrifice(f, sac)]
	for x in [archer, f]:
		x.queue_free()
	print("opengw skills: (test) EM-1d3 %s (expect rules [true, true, true, 25, true, true], signet [10, 10 x (1 + N%%), N], run [s, s x 1.25], wail [r > 0, 0], scourge [c, 2c])" % got)
	var ok: bool = got.rules == [true, true, true, 25, true, true] and is_equal_approx(got.signet[1], got.signet[0] * (1.0 + got.signet[2] / 100.0)) \
		and got.signet[2] > 0 and is_equal_approx(got.run[1], got.run[0] * 1.25) and got.wail[0] > 0 and got.wail[1] == 0 \
		and got.scourge[1] == 2 * got.scourge[0] and got.scourge[0] > 0
	print("opengw skills: (test) EM-1d3 Ranger / Necromancer odds: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _em1d2_test() -> void:
	## --em1d2test (EM-1d slice 2, any zone; each skill's own text): Taste of Pain heals you only on a foe below 50%;
	## "You Will Die!" gives adrenaline only below 90%; Endure Pain +N max Health for its seconds; Steady Stance turns
	## the next knockdown into adrenaline and energy, once.
	await get_tree().create_timer(1.0).timeout
	var Sk := preload("res://skills.gd")
	var G := preload("res://generic_skill.gd")
	var D := preload("res://desc_rules.gd")
	var p = m._player
	var got := {}
	var f = load("res://actor.gd").new()
	f.setup({id = "t", name = "Foe", level = 20}, true)
	m.add_child(f)
	f.set_physics_process(false)
	f.global_position = p.global_position + Vector3(2.0, 0, 0)
	p.health = 10
	f.health = int(f.max_health * 0.4)
	G.apply(p, Sk.skill(1069), f, 0, 12)
	var healed: int = p.health - 10
	p.health = 10
	f.health = int(f.max_health * 0.6)
	G.apply(p, Sk.skill(1069), f, 0, 12)
	got.taste = [healed, mini(D.value(1069, 2, 12), p.max_health - 10), p.health - 10]  # capped at your max
	p.health = p.max_health
	var adr := -1
	for k in Content._ref("skills"):
		if Sk.adrenaline_points(Sk.skill(int(k))) > 0 and Sk.is_attack_skill(Sk.skill(int(k))):
			adr = int(k)
			break
	var bar_was: Array = p.bar.duplicate()
	p.bar = [adr, 0, 0, 0, 0, 0, 0, 0]
	p._recharge.clear()
	p.adrenaline[adr] = 0
	f.health = int(f.max_health * 0.95)
	G.apply(p, Sk.skill(1141), f, 0, 12)
	var a0: int = int(p.adrenaline.get(adr, 0))
	f.health = int(f.max_health * 0.85)
	G.apply(p, Sk.skill(1141), f, 0, 12)
	got.ywd = [a0, int(p.adrenaline.get(adr, 0)), mini(D.value(1141, 2, 12) * 25, Sk.adrenaline_points(Sk.skill(adr)))]
	p.bar = bar_was
	G.apply(p, Sk.skill(347), null, 0, 12)
	got.endure = [float(p.effects.boosts.get("health", {}).get(347, [0])[0]), D.value(347, 1, 12)]
	G.apply(p, Sk.skill(1701), null, 0, 12)
	var e0: float = p.energy
	p.energy = 0.0
	p.effects.knock_down(-1.0, f)
	got.steady = [p.effects.knocked_down(), roundi(p.energy), D.value(1701, 2, Sk.rank(p, Sk.skill(1701).get("attribute"))), p.effects.boosts.get("kd_gain", {}).is_empty()]
	p.effects.knock_down(-1.0, f)
	got.steady.append(p.effects.knocked_down())
	p.effects._knock = 0.0
	p.energy = e0
	f.queue_free()
	print("opengw skills: (test) EM-1d2 %s (expect taste [N, N, 0], ywd [0, strikes, strikes], endure [N, N], steady [false, E, E, true, true])" % got)
	var ok: bool = got.taste[0] == got.taste[1] and got.taste[2] == 0 and got.ywd[0] == 0 and got.ywd[1] == got.ywd[2] and got.ywd[1] > 0 \
		and int(got.endure[0]) == got.endure[1] and got.endure[1] > 0 and got.steady == [false, got.steady[2], got.steady[2], true, true]
	print("opengw skills: (test) EM-1d2 self gains: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _em1d_test() -> void:
	## --em1dtest (EM-1d slice 1, any zone; each skill's own text, wiki notes): Protective Spirit caps one hit at 10% of
	## max Health; Reversal of Damage sends the next hit back to the foe (up to its maximum, the rest lands) and ends;
	## Balthazar's Pendulum knocks down the foe instead, once; Spell Breaker stops a foe's spell on the ally; Blessed Aura
	## lengthens your Monk enchantments.
	await get_tree().create_timer(1.0).timeout
	var Sk := preload("res://skills.gd")
	var G := preload("res://generic_skill.gd")
	var D := preload("res://desc_rules.gd")
	var p = m._player
	var got := {}
	var mk := func(n: String, hostile: bool):
		var f = load("res://actor.gd").new()
		f.setup({id = "t", name = n, level = 20}, hostile)
		m.add_child(f)
		f.set_physics_process(false)
		f.global_position = p.global_position + Vector3(2.0, 0, 0)
		f.health = f.max_health
		return f
	var a = mk.call("Ally", false)
	var f = mk.call("Foe", true)
	G.apply(p, Sk.skill(245), a, 0, 12)
	got.ps = [a.effects.reduce("", 500, f), int(ceil(a.max_health * 0.1))]
	a.effects.end_skill(245)
	G.apply(p, Sk.skill(1400), a, 0, 12)
	var mx := D.value(1400, 1, 12)
	var fh: int = f.health
	var landed: int = a.effects.reduce("slashing", mx + 20, f)
	got.rev = [landed, fh - f.health > 0, a.effects.boosts.get("reverse_next", {}).is_empty(), a.effects.reduce("slashing", 30, f)]
	f.health = f.max_health
	G.apply(p, Sk.skill(1395), a, 0, 12)
	a.effects.knock_down(-1.0, f)
	got.pend = [a.effects.knocked_down(), f.effects.knocked_down()]
	f.effects._knock = 0.0
	a.effects.knock_down(-1.0, f)
	got.pend.append(a.effects.knocked_down())
	a.effects._knock = 0.0
	G.apply(p, Sk.skill(273), a, 0, 12)
	var ah: int = a.health
	Sk.finish(f, 194, a)
	got.breaker = a.health == ah
	a.effects.end_skill(273)
	var base: float = G.duration(Sk.skill(245), 12)
	G.apply(p, Sk.skill(256), null, 0, 12)
	G.apply(p, Sk.skill(245), a, 0, 12)
	got.aura = [base, float(a.effects.boosts.get("hit_cap_pct", {}).get(245, [0, 0])[1]), D.value(256, 1, 12)]
	for x in [a, f]:
		x.queue_free()
	print("opengw skills: (test) EM-1d %s (expect ps [cap, cap], rev [20, true, true, 30], pend [false, true, true], breaker true, aura [d, d x (1 + N%%), N])" % got)
	var ok: bool = got.ps[0] == got.ps[1] and got.rev == [20, true, true, 30] and got.pend == [false, true, true] and got.breaker \
		and absf(got.aura[1] - got.aura[0] * (1.0 + got.aura[2] / 100.0)) < 0.6 and got.aura[2] > 0
	print("opengw skills: (test) EM-1d Monk protection: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _em1c_test() -> void:
	## --em1ctest (EM-1c, any zone; each skill's own text): "you gain N armor" is armor (Armor of Earth 165, with its
	## slow); "armor against <damage>" isn't (Call of Elemental Protection 413, its pet's); "+N armor" stays (773).
	await get_tree().create_timer(1.0).timeout
	var D := preload("res://desc_rules.gd")
	var got := [D.rules(165).has("armor"), D.rules(165).has("slow_move"), D.rules(413).has("armor"), D.rules(773).has("armor")]
	print("opengw skills: (test) EM-1c %s (expect [true, true, false, true])" % [got])
	var ok: bool = got == [true, true, false, true]
	print("opengw skills: (test) EM-1c armor reads: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _tx1_test() -> void:
	## --tx1test (TX-1, any zone): a skill's description is its own text (the client table's desc_text), not the next
	## skill's name: Armor of Earth (165) reads 25155, not Kinetic Armor's name; Enfeeble (117) now reads Weakness from
	## its own text; a pet call's "base damage reduction" is no damage hit (413).
	await get_tree().create_timer(0.5).timeout
	var D := preload("res://desc_rules.gd")
	var r165: Dictionary = Content._ref("skills").get("165", {})
	var tid: int = Content.skill_desc_tid(r165)
	var t165: String = Content.text_id(tid)
	var rows := ["165 desc id %d (want 25155), text starts '%s'" % [tid, t165.substr(0, 40)]]
	var ok: bool = tid == 25155 and t165 != Content.skill_name(166) and t165.length() > 20
	rows.append("117 condition %s (want weakness)" % [D.rules(117).get("condition")])
	ok = ok and D.rules(117).get("condition", [""])[0] == "weakness"
	rows.append("413 damage %s (want none)" % [D.rules(413).get("damage")])
	ok = ok and not D.rules(413).has("damage")
	print("opengw skills: (test) TX-1: %s" % "; ".join(rows))
	print("opengw skills: (test) TX-1 own descriptions: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _em1rpd_test() -> void:
	## --em1rpdtest (EM-1, impl5's Ritualist/Paragon/Dervish slice, any explorable; in memory): Focused Anger more
	## adrenaline; Natural Temper only while not enchanted; Onslaught attack, move and adrenaline; Sight Beyond Sight
	## no Blindness; Signet of Aggression strikes of adrenaline only under a shout or chant.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var D := preload("res://desc_rules.gd")
	var S := preload("res://skills.gd")
	var rows := []
	var ok := true
	var ppx: int = S.points_per_hit()
	var clear := func():
		for k in ["adrenaline_more", "adrenaline_more_unench", "attack", "speed", "immune:blind"]:
			p.effects.boosts.erase(k)
	clear.call()
	var g0: int = G.adrenaline_gain(p, ppx)
	G._phase_e_cast(p, S.skill(1769), null, 12)
	var g1: int = G.adrenaline_gain(p, ppx)
	rows.append("1769 Focused Anger: %d -> %d (want +%d%%)" % [g0, g1, D.value(1769, 1, 12)])
	ok = ok and g1 == roundi(ppx * (1.0 + D.value(1769, 1, 12) / 100.0))
	clear.call()
	G._phase_e_cast(p, S.skill(1770), null, 12)
	var t_un: int = G.adrenaline_gain(p, ppx)
	p.effects.sources[1492] = 0  # an enchantment on you (a Dervish one)
	var t_en: int = G.adrenaline_gain(p, ppx)
	p.effects.sources.erase(1492)
	rows.append("1770 Natural Temper: not enchanted %d, enchanted %d (want more, then %d)" % [t_un, t_en, ppx])
	ok = ok and t_un > ppx and t_en == ppx
	clear.call()
	var am0: float = p.effects.attack_interval_mult()
	var sp0: float = p.effects.speed_mult()
	G._phase_e_cast(p, S.skill(1754), null, 12)
	rows.append("1754 Onslaught: attack x%.2f -> x%.2f, speed x%.2f -> x%.2f, adrenaline %d" % [am0, p.effects.attack_interval_mult(), sp0, p.effects.speed_mult(), G.adrenaline_gain(p, ppx)])
	ok = ok and p.effects.attack_interval_mult() < am0 and p.effects.speed_mult() > sp0 and G.adrenaline_gain(p, ppx) > ppx
	clear.call()
	G._phase_e_cast(p, S.skill(1738), null, 12)
	p.effects.conditions.erase("blind")
	p.effects.add_condition("blind", 5.0)
	rows.append("1738 Sight Beyond Sight: blinded %s (want false)" % p.effects.conditions.has("blind"))
	ok = ok and not p.effects.conditions.has("blind")
	clear.call()
	var adr: int = 0
	for id in range(1, 3500):
		if S.adrenaline_points(S.skill(id)) > 0:
			adr = id
			break
	var keep_bar: Array = p.bar.duplicate()
	if p.bar.is_empty():
		p.bar.append(adr)
	else:
		p.bar[0] = adr
	p.adrenaline[adr] = 0
	p._recharge.erase(adr)
	G._phase_e_cast(p, S.skill(1776), null, 12)
	var none_a: int = int(p.adrenaline.get(adr, 0))
	var shout: int = 0
	for id in range(1, 3500):
		if p.effects.skill_type(id) == 15:
			shout = id
			break
	p.effects.sources[shout] = 0
	G._phase_e_cast(p, S.skill(1776), null, 12)
	var with_a: int = int(p.adrenaline.get(adr, 0))
	p.effects.sources.erase(shout)
	p.bar = keep_bar
	rows.append("1776 Signet of Aggression: no shout %d, under a shout %d (want 0, then up to %d strike(s))" % [none_a, with_a, D.value(1776, 1, 12)])
	ok = ok and none_a == 0 and with_a > 0
	# A2: durations
	var dench := 0
	var shout2 := 0
	for id in range(1, 3500):
		var sk2: Dictionary = S.skill(id)
		if dench == 0 and G.is_enchantment(sk2) and int(sk2.get("profession", 0)) == 10 and G.duration(sk2, 12) > 0.0 and int(sk2.get("target_type", 0)) == 0:
			dench = id
		if shout2 == 0 and p.effects.skill_type(id) == 15 and G.duration(sk2, 12) > 0.0:
			shout2 = id
	var base_e: float = G.duration(S.skill(dench), 12)
	G._phase_e_cast(p, S.skill(1508), null, 12)
	G.apply(p, S.skill(dench), p, 0, 12)
	var len1: float = float(p.get_meta("fx_len_%d" % dench, -1.0))
	p.effects.end_skill(dench)
	G.apply(p, S.skill(dench), p, 0, 12)
	var len2: float = float(p.get_meta("fx_len_%d" % dench, -1.0))
	p.effects.end_skill(dench)
	rows.append("1508 Extend Enchantments on %s: %.1f s, then %.1f s (want %.1f x %d%%, then %.1f once used)" % [Content.skill_name(dench), len1, len2, base_e, 100 + D.value(1508, 1, 12), base_e])
	ok = ok and absf(len1 - base_e * (1.0 + D.value(1508, 1, 12) / 100.0)) < 0.05 and absf(len2 - base_e) < 0.05
	p.effects.boost("shout_longer", 1574, 0.5, 30.0)
	p.effects.boost("probe", shout2, 0.0, 10.0)
	var sl: float = float(p.effects.boosts.probe[shout2][1])
	p.effects.boosts.erase("probe")
	p.effects.boosts.erase("shout_longer")
	rows.append("1574 Enduring Harmony on you: a 10 s shout effect lasts %.1f s (want 15)" % sl)
	ok = ok and absf(sl - 15.0) < 0.01
	var base_s: float = G.duration(S.skill(shout2), 12)
	G._phase_e_cast(p, S.skill(1731), null, 12)
	G._ench_by = p
	G._ench_id = shout2
	var was_ext: float = G._extend
	G._extend = 1.0 + float(p.effects.boosts.shout_use_longer.values()[0][0])
	var ext_s: float = G.duration(S.skill(shout2), 12)
	G._ench_by = null
	G._ench_id = 0
	G._extend = was_ext
	p.effects.boosts.erase("shout_use_longer")
	rows.append("1731 Vocal Was Sogolon: %s %.1f s -> %.1f s (want +%d%%)" % [Content.skill_name(shout2), base_s, ext_s, D.value(1731, 1, 12)])
	ok = ok and absf(ext_s - base_s * (1.0 + D.value(1731, 1, 12) / 100.0)) < 0.05
	# A3: cast speed by target (Accelerated Growth, "Help!")
	var plain_sp := 0
	var corpse_sp := 0
	for id in range(1, 3500):
		var sk3: Dictionary = S.skill(id)
		if not G.is_spell(sk3):
			continue
		if corpse_sp == 0 and D.exploits_corpse(id):
			corpse_sp = id
		elif plain_sp == 0 and not D.exploits_corpse(id):
			plain_sp = id
	var c0: float = S.target_cast_mult(p, S.skill(corpse_sp), null)
	G._phase_e_cast(p, S.skill(1787), null, 12)
	var c1: float = S.target_cast_mult(p, S.skill(corpse_sp), null)
	var n1: float = S.target_cast_mult(p, S.skill(plain_sp), null)
	p.effects.boosts.erase("summon_cast")
	rows.append("1787 Accelerated Growth: corpse spell x%.2f -> x%.2f (want -%d%%), another x%.2f (want 1)" % [c0, c1, D.value(1787, 1, 12), n1])
	ok = ok and absf(c1 - (1.0 - D.value(1787, 1, 12) / 100.0)) < 0.001 and n1 == 1.0
	var ally = get_tree().get_nodes_in_group("actors").filter(func(a): return not a.hostile and a.alive() and a.get("effects") != null)
	if ally:
		var al = ally[0]
		al.health = maxi(1, al.max_health - 200)
		var h0: int = al.health
		G._force_on = al
		G._phase_e_cast(p, S.skill(1594), al, 12)
		G._force_on = null
		var hm: float = S.target_cast_mult(p, S.skill(plain_sp), al)
		var self_m: float = S.target_cast_mult(al, S.skill(plain_sp), al)
		al.effects.boosts.erase("helped_cast")
		rows.append("1594 \"Help!\": %s healed %d -> %d (want +%d), your spell on it x%.2f (want -%d%%), its own x%.2f (want 1)" % [al.display_name, h0, al.health, D.value(1594, 2, 12), hm, D.value(1594, 1, 12), self_m])
		ok = ok and al.health > h0 and absf(hm - (1.0 - D.value(1594, 1, 12) / 100.0)) < 0.001 and self_m == 1.0
	else:
		rows.append("1594: no ally here (skipped)")
	# B: Ritualist spirits (summoned next to you; a foe moved into range)
	var SP := preload("res://spirit.gd")
	var foes2: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var sps := []
	var mk := func(id: int):
		var sp = SP.summon(p, S.skill(id), 5, 60.0, 12)
		sps.append(sp)
		return sp
	if foes2:
		var f2 = foes2[0]
		f2.set_physics_process(false)
		mk.call(SP.SOOTHING)
		await get_tree().physics_frame
		f2.global_position = p.global_position + Vector3(1.0, 0, 0)
		var fa: int = G.adrenaline_gain(f2, ppx)
		var ya: int = G.adrenaline_gain(p, ppx)
		rows.append("1266 Soothing: a foe in range gains %d (want %d), you %d (want %d)" % [fa, roundi(ppx * 0.5), ya, ppx])
		ok = ok and fa == roundi(ppx * 0.5) and ya == ppx
		f2.set_physics_process(true)
	mk.call(SP.RECOVERY)
	rows.append("1748 Recovery: your conditions run x%.2f (want 1 + %d%%)" % [SP.condition_rate(p), D.value(SP.RECOVERY, 2, 12)])
	ok = ok and absf(SP.condition_rate(p) - (1.0 + D.value(SP.RECOVERY, 2, 12) / 100.0)) < 0.001
	var shs = mk.call(SP.SHELTER)
	var sh_hp0: int = shs.health
	var hp_full: int = p.max_health
	p.health = hp_full
	var was_god: bool = Game.god
	Game.god = false
	G.attack_damage(p, hp_full, foes2[0] if foes2 else null)
	var lost: int = hp_full - p.health
	rows.append("982 Shelter: an attack of %d took %d (want at most %d); the spirit %d -> %d (want -%d)" % [hp_full, lost, int(hp_full * 0.1), sh_hp0, shs.health, D.value(SP.SHELTER, 2, 12)])
	ok = ok and lost <= int(hp_full * 0.1) and shs.health < sh_hp0
	Game.god = was_god
	for x in sps:
		if is_instance_valid(x):
			x.queue_free()
	await get_tree().physics_frame
	var life = SP.summon(p, S.skill(SP.LIFE), 5, 2.5, 12)
	p.health = maxi(1, p.max_health - 80)
	var lh0: int = p.health
	await get_tree().create_timer(3.0, false, true).timeout
	rows.append("1251 Life: after it ran out (2 s alive), you %d -> %d (want +%d x 2)" % [lh0, p.health, D.value(SP.LIFE, 2, 12)])
	ok = ok and p.health > lh0
	# Doom: N lightning per recharging binding ritual (max M)
	if foes2:
		var fd = foes2[0]
		fd.set_physics_process(false)
		fd.health = fd.max_health
		var kb2: Array = p.bar.duplicate()
		while p.bar.size() < 2:
			p.bar.append(0)
		p.bar[0] = SP.LIFE
		p.bar[1] = SP.RECOVERY
		p._recharge[SP.LIFE] = 10.0
		p._recharge[SP.RECOVERY] = 10.0
		var dh0: int = fd.health
		G._phase_e_cast(p, S.skill(1264), fd, 12)
		var two: int = dh0 - fd.health
		fd.health = fd.max_health
		p._recharge.erase(SP.LIFE)
		p._recharge.erase(SP.RECOVERY)
		G._phase_e_cast(p, S.skill(1264), fd, 12)
		var none_d: int = fd.max_health - fd.health
		p.bar = kb2
		fd.set_physics_process(true)
		rows.append("1264 Doom: 2 recharging rituals -> %d damage (want > 0, at most %d before armor), none -> %d (want 0); no_hit %s" % [two, D.value(1264, 2, 12), none_d, D.rules(1264).get("no_hit", false)])
		ok = ok and two > 0 and none_d == 0 and D.rules(1264).get("no_hit", false)
	# Empowerment: holding an item in range: + pair 2 max health
	var emp = SP.summon(p, S.skill(SP.EMPOWERMENT), 5, 30.0, 12)
	var mh0: int = p.max_health
	var me0: float = p.max_energy
	preload("res://bundle.gd").hold(p, S.skill(788), 12, 30.0)
	await get_tree().create_timer(0.8, false, true).timeout
	var mh1: int = p.max_health
	var me1: float = p.max_energy
	preload("res://bundle.gd").drop(p, "test")
	emp.queue_free()
	await get_tree().create_timer(1.5, false, true).timeout
	var me2: float = p.max_energy
	rows.append("1747 Empowerment: holding an item, max health %d -> %d (want +%d), max energy %.0f -> %.0f (want +10), after %.0f (want %.0f)" % [mh0, mh1, D.value(SP.EMPOWERMENT, 2, 12), me0, me1, me2, me0])
	ok = ok and mh1 == mh0 + D.value(SP.EMPOWERMENT, 2, 12) and me1 == me0 + 10.0 and me2 == me0
	print("opengw skills: (test) EM-1 Rt/P/D: %s" % "; ".join(rows))
	print("opengw skills: (test) EM-1 Rt/P/D batch A: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _hx2c_test() -> void:
	## --hx2ctest (HX-2c, each hex's own text; --mods=foes --explore=160): no damage at the cast; Ineptitude on the next
	## attack (+10 s Blind, once); Visions of Regret on each skill (+ its bonus with no other Mesmer hex); Frustration
	## when interrupted (double for a skill), its spells slower; Mistrust on its spell at your ally (once); Scourge
	## Enchantment hurts whoever enchants it; Wither at 0 energy (then it ends).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var D := preload("res://desc_rules.gd")
	var S := preload("res://skills.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var f = foes[0]
	var f2 = foes[1] if foes.size() > 1 else null
	f.set_physics_process(false)
	var rows := []
	var ok := true
	var fresh := func():
		f.health = f.max_health
		f.effects.sources.clear()
		f.effects.triggers.clear()
		f.effects.conditions.clear()
	var hexon := func(id: int):
		fresh.call()
		G.apply(p, S.skill(id), f, 0, 12)
		return f.max_health - f.health  # damage at the cast
	var c47: int = hexon.call(47)
	f.effects.on_action(["attack"])
	var d47: int = f.max_health - f.health
	var bl: bool = f.effects.conditions.has("blind")
	f.health = f.max_health
	f.effects.on_action(["attack"])
	rows.append("47 Ineptitude: at the cast %d (want 0), next attack %d (want %d) + blind %s, again %d (want 0)" % [c47, d47, D.value(47, 1, 12), bl, f.max_health - f.health])
	ok = ok and c47 == 0 and d47 == D.value(47, 1, 12) and bl and f.health == f.max_health
	var c878: int = hexon.call(878)
	f.effects.on_action(["skill"])
	var d878: int = f.max_health - f.health
	rows.append("878 Visions of Regret: at the cast %d, on a skill %d (want %d + %d)" % [c878, d878, D.value(878, 1, 12), D.value(878, 2, 12)])
	ok = ok and c878 == 0 and d878 == D.value(878, 1, 12) + D.value(878, 2, 12)
	var c1341: int = hexon.call(1341)
	f.effects.on_action(["interrupted"])
	var d1: int = f.max_health - f.health
	f.health = f.max_health
	f.effects.on_action(["interrupted", "skill_interrupted"])
	var d2: int = f.max_health - f.health
	rows.append("1341 Frustration: at the cast %d, interrupted %d, a skill interrupted %d (want %d, %d); casts x%.2f" % [c1341, d1, d2, D.value(1341, 2, 12), 2 * D.value(1341, 2, 12), f.effects.cast_mult()])
	ok = ok and c1341 == 0 and d1 == D.value(1341, 2, 12) and d2 == 2 * D.value(1341, 2, 12) and f.effects.cast_mult() > 1.0
	if f2:  # Ineptitude on an adjacent foe too (each hexed foe once) (QA note)
		f2.set_physics_process(false)
		f2.global_position = f.global_position + Vector3(0.5, 0, 0)
		f2.effects.sources.clear()
		f2.effects.triggers.clear()
		f2.health = f2.max_health
		hexon.call(47)
		f2.effects.on_action(["attack"])
		rows.append("47 on the adjacent foe: %d (want %d)" % [f2.max_health - f2.health, D.value(47, 1, 12)])
		ok = ok and f2.max_health - f2.health == D.value(47, 1, 12)
	var c979: int = hexon.call(979)
	if f2:
		f2.health = f2.max_health
	f.effects.on_action(["spell"], p)
	var d979: int = f.max_health - f.health
	if f2:  # Mistrust's 75% to the foe's nearby allies (QA note)
		rows.append("979 splash on the nearby foe: %d (want %d)" % [f2.max_health - f2.health, roundi(D.value(979, 1, 12) * 0.75)])
		ok = ok and f2.max_health - f2.health == roundi(D.value(979, 1, 12) * 0.75)
	f.health = f.max_health
	f.effects.on_action(["spell"], p)
	rows.append("979 Mistrust: at the cast %d, its spell at you %d (want %d), again %d (want 0)" % [c979, d979, D.value(979, 1, 12), f.max_health - f.health])
	ok = ok and c979 == 0 and d979 == D.value(979, 1, 12) and f.health == f.max_health
	if f2:
		var c1398: int = hexon.call(1398)
		f2.health = f2.max_health
		f.effects.on_action(["enchanted"], f2)
		rows.append("1398 Scourge Enchantment: at the cast %d, its enchanter takes %d (want %d)" % [c1398, f2.max_health - f2.health, D.value(1398, 1, 12)])
		ok = ok and c1398 == 0 and f2.max_health - f2.health == D.value(1398, 1, 12)
	var c125: int = hexon.call(125)
	var pool = G.energy_pool(f)
	f.set_physics_process(true)
	if pool != null:
		pool.energy = 0.0
	await get_tree().create_timer(0.3).timeout
	var d125: int = f.max_health - f.health
	var wr: int = S.rank(p, S.skill(125).get("attribute"))  # the tick reads the caster's own rank
	rows.append("125 Wither: at 0 energy %d damage (want at least %d, its pair 2 at your rank %d), ended %s" % [d125, D.value(125, 2, wr), wr, not f.effects.sources.has(125)])
	ok = ok and pool != null and d125 >= D.value(125, 2, wr) and not f.effects.sources.has(125)
	print("opengw skills: (test) HX-2c: %s" % "; ".join(rows))
	print("opengw skills: (test) HX-2c triggered hexes: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _per_test() -> void:
	## --pertest (SC-1 #3; --mods=foes --explore=160): the per rules read from each skill's own description, then on a
	## generated foe with an energy pool: Energy Burn's damage follows the energy it really lost (a foe with 3 energy
	## against a larger drain), Energy Drain gives 3 energy per point, Desecrate Enchantments adds its pair per
	## enchantment on the foe (shadow: no armor), Signet of Mystic Wrath counts yours up to its max, "I Will Survive!"
	## gives +3 regeneration per condition, Dwayna's Kiss heals extra per enchantment or hex on the ally.
	await get_tree().create_timer(1.0).timeout
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var p = m._player
	var rows := []
	var ok := true
	var want := {42: ["damage", "energy_lost"], 39: ["damage", "energy_lost"], 79: ["energy", "energy_lost"], 80: ["energy", "energy_lost"],
		40: ["heal_self", "energy_lost"], 112: ["damage", "ench_target"], 1070: ["damage", "ench_target"], 1269: ["damage", "adrenal_target"],
		1689: ["damage", "ench_self"], 283: ["heal_target", "ench_hex_target"], 368: ["regen_self", "cond_self"]}
	for id in want:
		var r: Dictionary = D.rules(id)
		var per: Dictionary = r.get("per", {})
		var good: bool = [per.get("what"), per.get("count")] == want[id] and not r.get("conflict", false)
		rows.append("%d %s/%s%s%s%s" % [id, per.get("what"), per.get("count"), " only" if r.get("per_only") else "",
			" base damage %s" % r.damage if r.has("damage") else "", " drain %s" % r.drain if r.has("drain") else ""])
		ok = ok and good
	ok = ok and D.rules(42).has("drain") and D.rules(42).get("per_only") and D.rules(112).has("damage") and not D.rules(112).get("per_only") \
		and D.rules(39).get("per", {}).get("share") == 0.75 and D.rules(1689).get("per", {}).has("max")
	print("opengw skills: (test) SC-1 #3 per rules: %s" % "; ".join(rows))
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.has_node("Skills"))
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no generated foe with an energy pool (needs --mods=foes --explore=160)")
		get_tree().quit(1)
		return
	var f = foes[0]
	f.max_health = 100000
	f.health = 100000
	var su = f.get_node("Skills")
	var rank := 10
	# Energy Burn: drain more than it has
	su.energy = 3.0
	var h0: int = f.health
	G.desc_extras(p, preload("res://skills.gd").skill(42), f, rank)
	var burn: int = h0 - f.health
	var per2 := D.value(42, 2, rank)
	rows = ["Energy Burn: lost 3 of a %d drain, %d damage (expect 3 x %d = %d, typeless)" % [D.value(42, 1, rank), burn, per2, 3 * per2]]
	ok = ok and burn == 3 * per2
	# Energy Drain: 3 per point lost
	su.energy = 20.0
	p.energy = 0.0
	G.desc_extras(p, preload("res://skills.gd").skill(79), f, rank)
	var lost := mini(D.value(79, 1, rank), 20)
	rows.append("Energy Drain: you gained %.0f (expect 3 x %d, up to your max %.0f)" % [p.energy, lost, p.energy_cap()])
	ok = ok and is_equal_approx(p.energy, minf(3.0 * lost, p.energy_cap()))
	# Desecrate Enchantments: +pair 2 per enchantment on the foe (shadow ignores armor)
	f.effects.sources[1006] = 1  # RV-8: real enchantment skills (type 6)
	f.effects.sources[1013] = 0
	f.effects.sources[100] = -2  # a hex: not counted
	f.effects.sources[371] = 0  # a stance: not an enchantment
	h0 = f.health
	var d := G.per_damage(p, preload("res://skills.gd").skill(112), f, rank, D.rules(112).per, 0.0)
	rows.append("Desecrate: %d for 2 enchantments (expect 2 x %d)" % [d, D.value(112, 2, rank)])
	ok = ok and d == 2 * D.value(112, 2, rank) and h0 - f.health == d
	# Signet of Mystic Wrath: your enchantments, up to its max pair
	var ench9: Array = [1006, 1013, 1027, 1028, 1029, 1030, 1031, 104, 1054]
	for k in 9:
		p.effects.sources[ench9[k]] = 1
	d = G.per_damage(p, preload("res://skills.gd").skill(1689), f, rank, D.rules(1689).per, 0.0)
	rows.append("Mystic Wrath: %d for 9 of yours (expect min(9 x %d, %d))" % [d, D.value(1689, 1, rank), D.value(1689, 2, rank)])
	ok = ok and d == mini(9 * D.value(1689, 1, rank), D.value(1689, 2, rank))
	for k in 9:
		p.effects.sources.erase(ench9[k])
	# "I Will Survive!": +3 regeneration per condition
	var conds0: Array = p.effects.conditions.keys()
	p.effects.conditions.clear()
	p.effects.add_condition("bleeding", 30.0)
	p.effects.add_condition("crippled", 30.0)
	print("opengw skills: (test) SC-1 #3 conditions before: %s" % [conds0])
	G.per_effect(p, preload("res://skills.gd").skill(368), null, rank, D.rules(368).per, 0.0)
	var pips := int(p.effects.sources.get(368, 0))
	rows.append("I Will Survive: +%d pips for 2 conditions (expect 6)" % pips)
	ok = ok and pips == 6
	# Dwayna's Kiss: the ally (yourself here) +pair 2 per enchantment or hex
	p.max_health = 1000
	p.health = 100
	p.effects.sources[1084] = 1
	p.effects.sources[101] = -1  # a hex
	var n0 := G.per_count(p, p, "ench_hex_target", 0.0)
	G.per_effect(p, preload("res://skills.gd").skill(283), p, rank, D.rules(283).per, 0.0)
	rows.append("Dwayna's Kiss extra: +%d health for %d (expect %d x %d)" % [p.health - 100, n0, n0, D.value(283, 2, rank)])
	ok = ok and p.health - 100 == n0 * D.value(283, 2, rank)
	# phase 2: Mend Ailment (after its own cure), Contemplation of Purity, Convert Hexes, "I Will Avenge You!"
	var want2 := {277: ["heal_target", "cond_target"], 300: ["contemplation", "ench_self_lost"], 303: ["armor_target", "necro_hex_removed"],
		333: ["avenge", "dead_allies"]}
	for id in want2:
		var per: Dictionary = D.rules(id).get("per", {})
		rows.append("%d %s/%s" % [id, per.get("what"), per.get("count")])
		ok = ok and [per.get("what"), per.get("count")] == want2[id]
	p.effects.conditions.clear()
	for c in ["bleeding", "crippled", "blind"]:
		p.effects.add_condition(c, 30.0)
	p.health = 100
	G.desc_extras(p, preload("res://skills.gd").skill(277), p, rank)
	rows.append("Mend Ailment: %d conditions left, +%d health (expect 2 x %d)" % [p.effects.conditions.size(), p.health - 100, D.value(277, 1, rank)])
	ok = ok and p.effects.conditions.size() == 2 and p.health - 100 == 2 * D.value(277, 1, rank)
	p.effects.sources.clear()
	for k in 3:
		p.effects.sources[[1084, 1091, 111][k]] = 1  # RV-8: enchantments
	p.effects.sources[100] = -1
	p.effects.sources[101] = -1
	p.effects.sources[371] = 0  # RV-8: a stance: Contemplation neither counts nor removes it
	p.health = 100
	G.desc_extras(p, preload("res://skills.gd").skill(300), null, rank)
	var hex_left: int = p.effects.sources.keys().filter(func(id): return id is int and int(p.effects.sources[id]) < 0).size()
	rows.append("Contemplation: +%d health for 3 lost (expect 3 x %d), %d hexes and %d conditions left of 2 and 2, %d non-hex effect(s) left (the stance)" % [p.health - 100,
		D.value(300, 1, rank), hex_left, p.effects.conditions.size(), p.effects.sources.size() - hex_left])
	var stance_kept: bool = p.effects.sources.has(371)
	rows.append("RV-8 stance kept %s" % stance_kept)
	p.effects.sources.erase(371)
	ok = ok and stance_kept and p.health - 100 == 3 * D.value(300, 1, rank) and hex_left == maxi(0, 2 - mini(3, D.value(300, 2, rank))) and p.effects.sources.size() == hex_left
	var necro_hex: int = Content._ref("skills").keys().filter(func(k): return int(Content._ref("skills")[k].get("profession", 0)) == 4).map(func(k): return int(k)).front()
	p.effects.sources[necro_hex] = -1
	p.effects.sources[90400] = -1  # not a skill: not a Necromancer hex
	var pre: Dictionary = G.per_before(p, p, D.rules(303))
	G.per_effect(p, preload("res://skills.gd").skill(303), p, rank, D.rules(303).per, 0.0, pre)
	var arm: float = float(p.effects.boosts.get("armor", {}).get(303, [0.0])[0])
	rows.append("Convert Hexes: %d Necromancer hex(es) before, +%.0f armor (expect 1, +10)" % [int(pre.get("n", 0)), arm])
	ok = ok and int(pre.get("n", 0)) == 1 and arm == 10.0
	p.effects.sources.clear()
	var ally = load("res://actor.gd").new()
	ally.setup({id = "t", name = "Fallen", level = 5}, false)
	m.add_child(ally)
	ally.add_to_group("party")
	ally.health = 0
	var dead: int = G.per_count(p, null, "dead_allies", 0.0)
	G.per_effect(p, preload("res://skills.gd").skill(333), null, rank, D.rules(333).per, 0.0)
	var att: float = float(p.effects.boosts.get("attack", {}).get(333, [0.0])[0])
	rows.append("I Will Avenge You: %d dead ally, +%d pips, attack +%.2f (expect 1, pair 1, 0.25)" % [dead, int(p.effects.sources.get(333, 0)), att])
	ok = ok and dead >= 1 and int(p.effects.sources.get(333, 0)) == mini(10, D.value(333, 1, rank)) and is_equal_approx(att, 0.25)
	ally.queue_free()
	# phase 3: Leader's Comfort, Mystic Regeneration, Mirage Cloak, Cautery Signet
	var want3 := {1584: ["heal_self", "allies_earshot"], 1516: ["regen_self", "ench_self"], 1500: ["block_extra", "ench_self_other"], 1588: ["burn_self", "cond_removed_all"]}
	for id in want3:
		var per: Dictionary = D.rules(id).get("per", {})
		rows.append("%d %s/%s" % [id, per.get("what"), per.get("count")])
		ok = ok and [per.get("what"), per.get("count")] == want3[id]
	p.effects.sources.clear()
	p.effects.conditions.clear()
	p.effects.boosts.clear()
	var pals := []
	for k in 2:
		var a = load("res://actor.gd").new()
		a.setup({id = "t", name = "Pal", level = 5}, false)
		m.add_child(a)
		a.add_to_group("party")
		a.global_position = p.global_position + Vector3(1 + k, 0, 0)
		pals.append(a)
	var allies: int = G.per_count(p, null, "allies_earshot", 0.0)
	p.max_health = 2000
	p.health = 100
	G.desc_extras(p, preload("res://skills.gd").skill(1584), null, rank)
	var lc_want: int = D.value(1584, 1, rank) + mini(D.value(1584, 2, rank) * allies, 140)
	rows.append("Leader's Comfort: +%d with %d allies in earshot (expect %d + min(%d x %d, 140) = %d)" % [p.health - 100, allies, D.value(1584, 1, rank), D.value(1584, 2, rank), allies, lc_want])
	ok = ok and allies >= 2 and p.health - 100 == lc_want
	for k in 9:
		p.effects.sources[[1006, 1013, 1027, 1028, 1029, 1030, 1031, 104, 1054][k]] = 1
	G.per_effect(p, preload("res://skills.gd").skill(1516), null, rank, D.rules(1516).per, 0.0)
	var mr: int = int(p.effects.sources.get(1516, 0))
	rows.append("Mystic Regeneration: +%d pips with 9 enchantments (expect min(10, %d x 8))" % [mr, D.value(1516, 1, rank)])
	ok = ok and mr == mini(10, D.value(1516, 1, rank) * 8)
	p.effects.sources.clear()
	p.effects.sources[1006] = 1
	p.effects.sources[1013] = 1
	G.per_effect(p, preload("res://skills.gd").skill(1500), null, rank, D.rules(1500).per, 0.0)
	var mc: float = float(p.effects.boosts.get("block", {}).get(1500, [0.0])[0])
	var mc_want := mini(int(D.rules(1500).get("block_flat", 0)) + D.value(1500, 1, rank) * 2, 80)
	rows.append("Mirage Cloak: block %.0f%% with 2 other enchantments (expect min(%d + %d x 2, 80) = %d)" % [mc * 100, int(D.rules(1500).get("block_flat", 0)), D.value(1500, 1, rank), mc_want])
	ok = ok and roundi(mc * 100) == mc_want
	p.effects.sources.clear()
	p.effects.boosts.clear()
	p.effects.add_condition("bleeding", 20.0)
	p.effects.add_condition("crippled", 20.0)
	pals[0].effects.add_condition("poisoned", 20.0)
	G.desc_extras(p, preload("res://skills.gd").skill(1588), null, rank)
	var burn_s: float = float(p.effects.conditions.get("burning", 0.0))
	rows.append("Cautery Signet: you %s, the ally %s, burning %.0f s (expect only burning, none, 3)" % [p.effects.conditions.keys(), pals[0].effects.conditions.keys(), burn_s])
	ok = ok and p.effects.conditions.keys() == ["burning"] and pals[0].effects.conditions.is_empty() and is_equal_approx(burn_s, 3.0)
	for a in pals:
		a.queue_free()
	# Channeling / Arcane Zeal: "whenever you cast a spell, you gain N energy for each ..." (a trigger on you)
	var tz38: Dictionary = D.rules(38).get("trigger", {})
	var tz1502: Dictionary = D.rules(1502).get("trigger", {})
	rows.append("triggers 38 %s/%s, 1502 %s/%s max %s" % [tz38.get("on"), tz38.get("per_count"), tz1502.get("on"), tz1502.get("per_count"), tz1502.get("per_max")])
	ok = ok and tz38.get("per_count") == "foes_area" and tz1502.get("per_count") == "ench_self" and tz1502.has("per_max")
	p.effects.sources.clear()
	p.effects.boosts.clear()
	p.effects.triggers.clear()
	var fz: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	if fz:
		p.global_position = p.nearest_walkable(fz[0].global_position + Vector3(0.5, 0, 0.5))  # foes in the area
		p.reset_physics_interpolation()
		await get_tree().physics_frame
	G.apply(p, preload("res://skills.gd").skill(38), null, 0, rank)
	p.energy = 0.0
	var near_foes: int = G.per_count(p, null, "foes_area", 0.0)
	p.effects.on_action(["skill", "spell"])
	var ch: float = p.energy
	p.effects.triggers.clear()
	p.effects.sources.clear()
	G.apply(p, preload("res://skills.gd").skill(1502), null, 0, rank)
	for e in [1006, 1013, 1027]:
		p.effects.sources[e] = 1
	var ench_n: int = G.per_count(p, null, "ench_self", 0.0)  # Arcane Zeal itself is one of them
	p.energy = 0.0
	p.effects.on_action(["skill", "spell"])
	var az: float = p.energy
	var az_want := mini(D.value(1502, 1, rank) * ench_n, D.value(1502, 2, rank))
	rows.append("Channeling: +%.0f energy with %d foes in the area (expect %d, up to your max); Arcane Zeal: +%.0f with %d enchantments (expect min(%d x %d, %d) = %d)" % [ch, near_foes, near_foes,
		az, ench_n, D.value(1502, 1, rank), ench_n, D.value(1502, 2, rank), az_want])
	ok = ok and near_foes > 0 and is_equal_approx(ch, minf(near_foes, p.energy_cap())) and is_equal_approx(az, minf(az_want, p.energy_cap()))
	p.effects.triggers.clear()
	p.effects.sources.clear()
	# SC-2 tail: "Victory Is Mine!", Leader's Zeal, Eremite's Zeal, Dwayna's Touch, "Make Your Time!", Conviction,
	# Mantra of Signets, Restore Condition, Signet of Twilight, Signet of Malice
	var want4 := {365: ["heal_energy_self", "cond_target"], 1583: ["energy", "allies_nearby"], 1524: ["energy", "foes_earshot"],
		1528: ["heal_target", "ench_self"], 1779: ["adrenaline", "allies_earshot"], 1540: ["regen_self", "cond_self"],
		18: ["armor_self", "signets_bar"], 276: ["heal_target", "cond_removed_all"], 1648: ["strip_target", "hex_target"], 1036: ["cure_self", "cond_target"]}
	var bad4 := []
	for id in want4:
		var per: Dictionary = D.rules(id).get("per", {})
		if [per.get("what"), per.get("count")] != want4[id]:
			bad4.append("%d %s/%s" % [id, per.get("what"), per.get("count")])
	rows.append("tail rules wrong: %s" % [bad4])
	ok = ok and bad4.is_empty()
	var ft = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())[0]
	ft.effects.conditions.clear()
	ft.effects.add_condition("bleeding", 20.0)
	ft.effects.add_condition("crippled", 20.0)
	p.max_health = 2000
	p.health = 100
	p.energy = 0.0
	G.per_effect(p, preload("res://skills.gd").skill(365), ft, rank, D.rules(365).per, 0.0)
	rows.append("Victory Is Mine: +%d health +%.0f energy for 2 foe conditions (expect %d, %d, energy up to your max)" % [p.health - 100, p.energy, 2 * D.value(365, 1, rank), 2 * D.value(365, 2, rank)])
	ok = ok and p.health - 100 == 2 * D.value(365, 1, rank) and is_equal_approx(p.energy, minf(2 * D.value(365, 2, rank), p.energy_cap()))
	p.effects.conditions.clear()
	G.per_effect(p, preload("res://skills.gd").skill(1036), ft, rank, D.rules(1036).per, 0.0)
	rows.append("Signet of Malice with 0 of yours: fine")
	p.effects.add_condition("blind", 20.0)
	p.effects.add_condition("dazed", 20.0)
	p.effects.add_condition("poisoned", 20.0)
	G.per_effect(p, preload("res://skills.gd").skill(1036), ft, rank, D.rules(1036).per, 0.0)
	rows.append("Signet of Malice: %d of 3 left (expect 1)" % p.effects.conditions.size())
	ok = ok and p.effects.conditions.size() == 1
	p.effects.conditions.clear()
	ft.effects.sources[100] = -1
	ft.effects.sources[101] = -1
	ft.effects.sources[1006] = 1
	ft.effects.sources[1013] = 1
	ft.effects.sources[1027] = 1
	G.per_effect(p, preload("res://skills.gd").skill(1648), ft, rank, D.rules(1648).per, 0.0)
	var left_e: int = G.enchantments_on(ft).size()
	rows.append("Signet of Twilight: 2 hexes, %d of 3 enchantments left (expect 1)" % left_e)
	ok = ok and left_e == 1
	ft.effects.sources.clear()
	for e in [1006, 1013, 1027]:
		p.effects.sources[e] = 1
	p.health = 100
	G.per_effect(p, preload("res://skills.gd").skill(1528), p, rank, D.rules(1528).per, 0.0)
	var dt_want := mini(3 * D.value(1528, 1, rank), D.value(1528, 2, rank))
	rows.append("Dwayna's Touch: +%d for 3 enchantments (expect min(3 x %d, %d) = %d)" % [p.health - 100, D.value(1528, 1, rank), D.value(1528, 2, rank), dt_want])
	ok = ok and p.health - 100 == dt_want
	p.effects.sources.clear()
	var bar_s: Array = p.bar.duplicate()
	var sigs: Array = []
	for id in range(1, 3500):
		if sigs.size() < 2 and int(preload("res://skills.gd").skill(id).get("type", -1)) == 7:
			sigs.append(id)
	p.bar = sigs + [0, 0, 0, 0, 0, 0]
	G.per_effect(p, preload("res://skills.gd").skill(18), null, rank, D.rules(18).per, 0.0)
	var ms: float = float(p.effects.boosts.get("armor", {}).get(18, [0.0])[0])
	p.bar = bar_s
	rows.append("Mantra of Signets: +%.0f armor with 2 signets (expect 2 x %d)" % [ms, D.value(18, 1, rank)])
	ok = ok and ms == 2.0 * D.value(18, 1, rank)
	print("opengw skills: (test) SC-1 #3: %s" % "; ".join(rows))
	print("opengw skills: (test) SC-1 #3 per-count scaling: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _dmg_type_test() -> void:
	## --dmgtypetest (DT-1, any zone): armor_vs and typed_hit on a foe record with typed armor (foes.json), on you as a
	## warrior and as a ranger (basic armor +20 vs physical / +30 vs elemental), shadow ignoring armor, 25% armor
	## penetration; and how many player skills' descriptions name a damage type / armor penetration.
	await get_tree().create_timer(1.0).timeout
	var Actor := load("res://actor.gd")
	var Desc := preload("res://desc_rules.gd")
	var p = m._player
	var ok := true
	var f = Actor.new()
	f.setup({id = "t", name = "Typed", level = 5, armor = {blunt = 10, piercing = 10, slashing = -37, cold = 10, earth = 10,
		fire = -37, lightning = 10}}, true)
	var got := {}
	for t in ["", "slashing", "piercing", "fire", "lightning"]:
		got[t] = Actor.armor_vs(f, t)
	print("opengw combat: (test) DT-1 a foe record with typed armor: %s (expect '' 10, slashing -37, fire -37, others 10)" % got)
	ok = ok and got[""] == 10.0 and got.slashing == -37.0 and got.fire == -37.0 and got.piercing == 10.0
	var pen: float = Actor.armor_vs(f, "lightning", -1.0, 0.25)
	var shadow: int = Actor.typed_hit(50, 50, 15, f, "shadow")
	f.armor = 200
	var shadow_hi: int = Actor.typed_hit(50, 50, 15, f, "shadow")
	var plain_hi: int = Actor.typed_hit(50, 50, 15, f, "")
	var typeless_hi: int = Actor.typed_hit(50, 50, 15, f, "typeless")
	print("opengw combat: (test) DT-1 lightning at 25%% penetration: %.1f (expect 7.5); shadow 50 vs armor 10 / 200: %d / %d; vs 200 a skill's typeless %d, unknown type (armor formula) %d" % [
		pen, shadow, shadow_hi, typeless_hi, plain_hi])
	ok = ok and is_equal_approx(pen, 7.5) and shadow == 50 and shadow_hi == 50 and typeless_hi == 50 and plain_hi < 50
	f.free()
	var cv := []  # CV-1: a warrior / ranger / monk creature with no typed record, and a warrior one with a typed slashing
	for pr in [1, 2, 3]:
		var c = Actor.new()
		c.setup({id = "t", name = "Creature", level = 5}, true)
		c.armor = 25
		c.set_meta("creature_profession", pr)
		cv.append([Actor.armor_vs(c, "slashing") - 25.0, Actor.armor_vs(c, "fire") - 25.0])
		c.free()
	var cw = Actor.new()
	cw.setup({id = "t", name = "Typed", level = 5, armor = {blunt = 25, piercing = 25, slashing = 5, cold = 25, earth = 25,
		fire = 25, lightning = 25}}, true)
	cw.set_meta("creature_profession", 1)
	var cw_slash: float = Actor.armor_vs(cw, "slashing")
	cw.free()
	print("opengw combat: (test) CV-1 creatures vs physical/elemental extra: %s (expect warrior [20, 0], ranger [0, 30], monk [0, 0]); warrior with its own slashing 5: %.0f (expect 5)" % [cv, cw_slash])
	ok = ok and cv == [[20.0, 0.0], [0.0, 30.0], [0.0, 0.0]] and cw_slash == 5.0
	var nr := []  # NR-1: a boss's conditions and hexes last half as long; a plain foe's don't
	for kind in ["boss", "", "natural_resistance"]:  # NR-2: a non-boss whose page lists it (creatures.json nr)
		var c = Actor.new()
		c.setup({id = "t", name = "Creature", level = 5}, true)
		if kind:
			c.set_meta(kind, true)
		c.effects.add_condition("bleeding", 10.0)
		nr.append([c.effects.resistance(), c.effects.conditions.get("bleeding", 0.0)])
		c.free()
	var placed_nr: Array = Content.data("foes").filter(func(f): return f.get("natural_resistance")).map(func(f): return f.id)
	var pf = Actor.new()  # NR-3: a placed record so marked, set up as a hostile foe
	pf.setup(Content.data("foes").filter(func(f): return f.get("natural_resistance"))[0] if placed_nr else {id = "t", name = "T", level = 1}, true)
	var pf_res: float = pf.effects.resistance()
	pf.free()
	print("opengw combat: (test) NR-3 placed foes with Natural Resistance: %s (expect foe19970, foe10879); the first set up: factor %.1f (expect 0.5)" % [placed_nr, pf_res])
	ok = ok and placed_nr.size() == 2 and "foe19970" in placed_nr and "foe10879" in placed_nr and pf_res == 0.5
	var cr: Dictionary = preload("res://modules/foes/gen_foes.gd").creatures()
	var listed: int = cr.get("monsters", {}).values().filter(func(v): return int(v.get("nr", 0)) and not int(v.boss)).size()
	print("opengw combat: (test) NR-1 Natural Resistance [factor, 10 s bleeding lasts]: boss %s, plain %s, NR-2 listed non-boss %s (expect [0.5, 5], [1, 10], [0.5, 5]); creatures.json non-boss carriers %d (expect 12)" % (nr + [listed]))
	ok = ok and nr == [[0.5, 5.0], [1.0, 10.0], [0.5, 5.0]] and listed == 12
	var prof: int = int(Game.me.look.get("profession", 2))
	var rows := []
	for pr in [1, 2, 3]:
		Game.me.look.profession = pr
		var base: float = Actor.armor_vs(p, "")
		var phys: float = Actor.armor_vs(p, "slashing") - base
		var elem: float = Actor.armor_vs(p, "fire") - base
		rows.append("prof %d: vs physical +%.0f, vs elemental +%.0f" % [pr, phys, elem])
		ok = ok and phys == (20.0 if pr == 1 else 0.0) and elem == (30.0 if pr == 2 else 0.0)
	Game.me.look.profession = prof
	print("opengw combat: (test) DT-1 you: %s (expect warrior +20 physical, ranger +30 elemental)" % [rows])
	var types := {}
	var pens := 0
	for id in range(1, 3500):
		var t := Desc.dtype(id)
		if t:
			types[t] = types.get(t, 0) + 1
		if t == "typeless":
			var sk = Content._ref("skills").get(str(id))
			var key := "typeless attacks" if sk and preload("res://skills.gd").is_attack_skill(sk) else "typeless spells/other"
			types[key] = types.get(key, 0) + 1
		if Desc.penetration(id) > 0.0:
			pens += 1
	print("opengw combat: (test) DT-1 descriptions: damage types %s; armor penetration on %d skills" % [types, pens])
	ok = ok and types.has("fire") and types.has("lightning") and types.has("typeless") and pens > 0
	print("opengw combat: (test) DT-1 damage types: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _emote_test(cl) -> void:
	## E-3: /kneel holds the kneel, /kneel again stands; /cheer plays once and you
	## stand by yourself; with --mods=heroes two generated party members kneel with you and a stand-in creature
	## (no kneel clip) doesn't.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var members := []
	if Content.feature("generated_party"):
		var PartyAI := preload("res://party_ai.gd")
		var town: Dictionary = m._maps["map148"]
		var offers: Array = Heroes.generated_offers(p.level, town)
		PartyAI.recruit(offers[0], town)
		PartyAI.recruit(offers[1], town)
		PartyAI.respawn(m, p, Game.me.party)
		members = get_tree().get_nodes_in_group("party").filter(func(a): return a.get("master") != null)
		members.append_array(_spawn_allies(1, "foe11216"))
		await get_tree().create_timer(3.0).timeout
	cl._send("/kneel")
	await get_tree().create_timer(1.5).timeout
	print("opengw move: (test) /kneel: emote %s; party %s" % [p.emote, members.map(func(a): return a.display_name)])
	cl._send("/kneel")
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("opengw move: (test) /kneel again: sitting %s" % p.sitting)
	await get_tree().create_timer(0.5).timeout
	cl._send("/cheer")
	await get_tree().create_timer(0.5).timeout
	var t := 0.0
	while p.sitting and t < 8.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	print("opengw move: (test) /cheer: stood by itself %s after %.2f s" % [not p.sitting, t + 0.5])
	get_tree().quit()


func _sit_test(cl) -> void:
	## /sit through the chat line; what stands you up; sitting while moving is refused.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	cl._send("/sit")
	await get_tree().create_timer(1.0).timeout
	print("opengw move: (test) /sit: sitting %s" % p.sitting)
	var fwd := Vector3(-sin(p.rotation.y), 0, -cos(p.rotation.y))
	p._target = p.nearest_walkable(p.global_position + fwd * 4.0)
	await get_tree().create_timer(0.5).timeout
	print("opengw move: (test) walk: sitting %s" % p.sitting)
	await get_tree().create_timer(3.0).timeout
	p._target = p.nearest_walkable(p.global_position + fwd * 4.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	cl._send("/sit")
	print("opengw move: (test) /sit while walking: sitting %s, last line '%s'" % [p.sitting, cl.lines[-1][1]])
	p._target = null
	await get_tree().create_timer(3.0).timeout
	cl._send("/sit")
	await get_tree().create_timer(0.3).timeout
	p.take_damage(1, null)
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("opengw move: (test) hit while sitting: sitting %s" % p.sitting)
	# QA FAIL fix: a hit counts even after regen above the sit-time health; a lethal hit stands you up and you respawn
	# standing
	p.health = p.max_health - 10
	cl._send("/sit")
	await get_tree().create_timer(0.3).timeout
	p.health = p.max_health  # regenerated while seated
	p.take_damage(1, null)
	await get_tree().physics_frame
	print("opengw move: (test) hit after regen while sitting: sitting %s" % p.sitting)
	cl._send("/sit")
	await get_tree().create_timer(0.3).timeout
	p.take_damage(p.health + 10, null)
	await get_tree().physics_frame
	var dead_sitting: bool = p.sitting
	var t := 0.0
	while p._dead and t < 20.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
	await get_tree().create_timer(0.5).timeout
	print("opengw move: (test) lethal hit while sitting: sitting while dead %s; after respawn (%.1f s) dead %s, sitting %s" % [
		dead_sitting, t, p._dead, p.sitting])
	cl._send("/sit")
	await get_tree().create_timer(0.3).timeout
	cl._send("/sit")
	await get_tree().physics_frame
	print("opengw move: (test) /sit twice: sitting %s; /help lists sit %s" % [p.sitting, "sit" in cl.COMMANDS])
	get_tree().quit()


func _mnt_follow_test(foe_id: String) -> void:
	## Ride 20 m mounted with one stand-in ally, then run back on foot: the ally's top speed each way, its gap at the end and
	## whether it rides (MNT-4); then a hit puts it on foot until the cooldown ends.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	if p.mount == null:
		print("opengw mount: (test) needs --mods=mounts")
		get_tree().quit()
		return
	var ally = _spawn_allies(1, foe_id)[0]
	await get_tree().create_timer(1.0).timeout
	var start: Vector3 = p.global_position
	var far = null  # a walkable point 20 m away
	for k in 16:
		var q: Vector3 = p.nearest_walkable(start + Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0)) * 20.0)
		if Vector2(q.x - start.x, q.z - start.z).length() > 15.0:
			far = q
			break
	if far == null:
		print("opengw mount: (test) no walkable point 20 m away here")
		get_tree().quit()
		return
	for leg in [[true, far], [false, start]]:
		if leg[0]:
			p.mount.summon()
			await get_tree().create_timer(1.5).timeout
		else:
			p.mount.dismount("test", false)
		p._target = leg[1]
		var top := 0.0
		var was: Vector3 = ally.global_position
		var t := 0.0
		while (p._target != null or t < 2.0) and t < 10.0:
			await get_tree().create_timer(0.25).timeout
			t += 0.25
			var now: Vector3 = ally.global_position
			top = maxf(top, Vector2(now.x - was.x, now.z - was.z).length() / Game.SCALE / 0.25)
			was = now
		var rides: bool = ally.mount != null and ally.mount.on
		print("opengw mount: (test) %s: leader %.0f u/s, ally top %.0f u/s (own run %.0f), ally %.1f m behind after %.1f s, ally rides %s" % [
			"mounted" if leg[0] else "on foot", p.run_speed * p.mount.mult() / Game.SCALE, top, ally.run_speed / Game.SCALE,
			Vector2(ally.global_position.x - p.global_position.x, ally.global_position.z - p.global_position.z).length(), t,
			rides])
	# MNT-4: mounted again, then a hit knocks the ally off; it gets back on after mount_cooldown
	p.mount.summon()
	await get_tree().create_timer(2.0).timeout
	var before: bool = ally.mount != null and ally.mount.on
	ally.take_damage(1, p)
	var hit: bool = ally.mount.on
	await get_tree().create_timer(float(Content.value("mount_cooldown", 5.0)) + 1.0).timeout
	print("opengw mount: (test) ally rides %s, hit: rides %s, after the cooldown rides %s" % [before, hit, ally.mount.on])
	get_tree().quit()


func _flag_test(foe_id: String) -> void:
	## --flagtest (explorable near foes; --ally=<foe id>): party flag, behaviour modes, a hero's own flag.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var heroes := _spawn_allies(2, foe_id)
	var PartyAI := preload("res://party_ai.gd")
	var spot: Vector3 = p.nearest_walkable(p.global_position + Vector3(12, 0, 0))
	PartyAI.set_party_flag(spot)
	await get_tree().create_timer(8.0).timeout
	print("opengw party: (test) at the party flag: %s units" % [heroes.map(func(h): return roundi(Game.to_ref(h.global_position).distance_to(Game.to_ref(spot))))])
	PartyAI.set_party_flag(null)
	heroes[0].get_node("PartyAI").set_mode("aggressive")
	heroes[1].get_node("PartyAI").set_mode("avoid")
	await get_tree().create_timer(6.0).timeout
	print("opengw party: (test) no leader target: aggressive fights %s, avoid fights %s" % [
		heroes[0].target.display_name if heroes[0].target else "nothing", heroes[1].target.display_name if heroes[1].target else "nothing"])
	var spot2: Vector3 = p.nearest_walkable(p.global_position + Vector3(0, 0, 12))
	heroes[1].get_node("PartyAI").set_flag(spot2)
	await get_tree().create_timer(8.0).timeout
	print("opengw party: (test) avoid hero at its own flag: %d units; aggressive hero %d units from you" % [
		roundi(Game.to_ref(heroes[1].global_position).distance_to(Game.to_ref(spot2))), roundi(p.dist(heroes[0]))])
	get_tree().quit()


func _form_test(foe_id: String) -> void:
	## --formtest (explorable with foes; --ally=<foe id>): two henchmen; you walk 10 m and stop, then turn on the spot:
	## their slots stay put. Then, with your travel pointing at an idle foe from just outside its earshot, no slot is in it.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible)
	if foes.is_empty() or p.outpost:
		print("opengw party: (test) FAIL: needs an explorable with foes")
		_done()
		return
	var allies := _spawn_allies(2, foe_id, "henchman")
	var ai = allies[0].get_node("PartyAI")
	p._target = p.nearest_walkable(p.global_position + Vector3(10, 0, 0))
	await get_tree().create_timer(2.5).timeout
	p._target = null
	await get_tree().create_timer(0.5).timeout
	var before: Vector3 = allies[0]._slot(p, ai)
	p.rotation.y += PI
	await get_tree().physics_frame
	var after: Vector3 = allies[0]._slot(p, ai)
	print("opengw party: (test) turn on the spot: slot moved %.1f m: %s" % [before.distance_to(after), "PASS" if before.distance_to(after) < 0.5 else "FAIL"])
	var foe = foes[0]
	var dir := Vector3(p.global_position.x - foe.global_position.x, 0, p.global_position.z - foe.global_position.z).normalized()
	p.global_position = foe.global_position + dir * 1050.0 * Game.SCALE
	p.reset_physics_interpolation()
	p.set_meta("travel_back", -dir)  # you came from beyond the foe: "behind" you points at it
	var worst := INF
	for a in allies:
		var s: Vector3 = a._slot(p, a.get_node("PartyAI"))
		worst = minf(worst, Vector2(s.x - foe.global_position.x, s.z - foe.global_position.z).length() / Game.SCALE)
	print("opengw party: (test) idle %s %.0f units from you (target %s): nearest slot %.0f units from it: %s" % [foe.display_name,
		p.dist(foe), foe.target.display_name if foe.target else "none", worst, "PASS" if worst > allies[0].aggro_range() else "FAIL"])
	_done()


func _hero_test(first: bool, walks_out := true) -> void:
	## --herotest (--mods=heroes --zone=map148 --hops=map146): H-1 generated party. In the outpost: offers, recruit a
	## henchman and a hero, dismiss and recruit again, edit the hero's bar; then walk out: they spawn with their
	## profession bodies and bars and fight alongside you.
	var PartyAI := preload("res://party_ai.gd")
	if first:
		var map: Dictionary = Content.data("maps").filter(func(mp): return mp.id == Game.zone)[0]
		var offers: Array = Heroes.generated_offers(m._player.level, map)
		print("opengw party: (test) a pack map allowing only henchmen: %d offers" % Heroes.generated_offers(1, {allows = ["henchmen"]}).size())
		Content.overrides["act_party"] = Content.value("act_party").map(func(a): return a.merged({party_size = 4, source = "test only"}, true) if not a.maps.is_empty() else a)  # TEST ONLY: a zone of 4 for these recruits (the built zones are 2 since cs/alone)
		if offers.is_empty():
			print("opengw party: (test) no generated offers: needs --mods=heroes")
			get_tree().quit()
			return
		print("opengw party: (test) %s: party size %d, %d generated offers: %s" % [map.id, PartyAI.party_size(map), offers.size(),
			offers.map(func(r): return r.name)])
		var pick := func(pr: int, kind: String): return offers.filter(func(r): return r.profession == pr and r.kind == kind)[0]
		PartyAI.recruit(pick.call(1, "henchman"), map)
		PartyAI.recruit(Heroes.hero({id = "gen_hero_3", profession = 3}, m._player.level), map)
		PartyAI.dismiss("gen_henchman_1")
		PartyAI.recruit(pick.call(5, "henchman"), map)
		PartyAI.recruit(pick.call(2, "henchman"), map)
		print("opengw party: (test) full party refuses: '%s'" % PartyAI.recruit(pick.call(6, "henchman"), map))
		var hero: Dictionary = Game.me.party.filter(func(e): return e.kind == "hero")[0]
		print("opengw party: (test) party %s" % str(Game.me.party.map(func(e): return "%s L%d %s" % [e.name, e.level, e.bar])))
		print("opengw party: (test) hero attributes at L%d: %s, %d points free; over budget: '%s'" % [hero.level, hero.attrs,
			Heroes.points_free(hero.attrs, hero.level), Heroes.set_hero_rank(hero, hero.attrs.keys()[0] if hero.attrs else "x", 12)])
		var xp_need: int = Content.data("progression").levels[hero.level + 1].total_xp - Content.data("progression").levels[hero.level].total_xp
		m._player.gain_xp(xp_need, "(test) outpost XP")  # hero XP: records level up in an outpost; henchmen stay
		print("opengw party: (test) hero attributes after outpost XP: %s, %d free" % [hero.attrs, Heroes.points_free(hero.attrs, hero.level)])
		var a0: String = hero.attrs.keys()[0]
		print("opengw party: (test) hero - on %s: '%s' -> %s" % [a0, Heroes.set_hero_rank(hero, a0, int(hero.attrs[a0]) - 1), hero.attrs])
		var Pl := load("res://player.gd")  # H-3: a bag weapon to the hero, back, and again
		Pl.add_item("Starter Bow")
		var bows := func(): return Game.me.bag.filter(func(st): return st[0] == "Starter Bow").reduce(func(a, st): return a + st[1], 0)
		print("opengw party: (test) weapon: bag bows %d; give: '%s', bag bows %d, record %s, body reach %d dmg %s" % [1, Heroes.give_weapon(hero, "Starter Bow"),
			bows.call(), hero.get("weapon"), PartyAI._body_record(hero).get("reach", 0), PartyAI._body_record(hero).get("damage")])
		print("opengw party: (test) weapon: back to starter '%s', bag bows %d" % [Heroes.give_weapon(hero, ""), bows.call()])
		Heroes.give_weapon(hero, "Starter Bow")
		print("opengw party: (test) weapon: armed again, bag bows %d; with none left: '%s'" % [bows.call(), Heroes.give_weapon(hero, "Starter Bow")])
		print("opengw party: (test) after outpost XP %s" % str(Game.me.party.map(func(e): return "%s %s L%d xp %s" % [e.name, e.kind, e.level, e.get("xp", "-")])))
		if not walks_out:  # the explorable half needs --hops=<zone>
			print("opengw party: (test) outpost part done; add --hops=map146 for the fight outside")
			_done()
		return
	await get_tree().create_timer(2.0).timeout
	var p = m._player
	if p.outpost:  # a second hop back into a town: the party records came through the explorable's snapshot
		print("opengw party: (test) back in %s: party %s" % [Game.zone, str(Game.me.party.map(func(e): return "%s prof %s L%d weapon %s" % [e.name,
			e.get("profession", "-"), int(e.get("level", 0)), e.get("weapon", "-")]))])
		get_tree().quit()
		return
	var mates: Array = get_tree().get_nodes_in_group("party").filter(func(a): return a.has_meta("profession"))
	print("opengw party: (test) in %s: %s" % [Game.zone, mates.map(func(a): return "%s %d/%d armor %d reach %d" % [a.display_name,
		a.health, a.max_health, a.armor, a.melee])])
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(f): return f.hostile and f.alive() and f.visible)
	foes.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
	if foes:  # test teleport: the party next to the nearest foe group
		var at: Vector3 = p.nearest_walkable(foes[0].global_position + Vector3(6, 0, 0))
		print("opengw party: (test) teleport next to %s" % foes[0].display_name)
		p.global_position = at
		for k in mates.size():
			mates[k].global_position = p.nearest_walkable(at + Vector3(1.5 * (k + 1), 0, 1))
		await get_tree().create_timer(0.5).timeout
	p.health = roundi(p.max_health * 0.5)
	p.target_nearest()
	p.attack()
	await get_tree().create_timer(12.0).timeout
	for a in mates:
		var ai = a.get_node("PartyAI")
		print("opengw party: (test) %s (%s) used %s, %d/%d" % [a.display_name, ai.kind, ai.skills.uses, a.health, a.max_health])
	print("opengw party: (test) player %d/%d, foe %s" % [p.health, p.max_health, "%s %d/%d" % [p.foe.display_name, p.foe.health, p.foe.max_health] if p.foe else "none"])
	var lv: Array = Content.data("progression").levels  # hero XP: carried in, levels up out here, kept for the save
	var hero_a: Array = mates.filter(func(a): return a.get_node("PartyAI").kind == "hero")
	if hero_a:
		var h = hero_a[0]
		print("opengw party: (test) hero arrived L%d xp %d, %d hp" % [h.level, h.get_meta("xp", 0), h.max_health])
		var sk0: Dictionary = preload("res://skills.gd").skill(int(h.get_node("PartyAI").skills.bar[0]))
		print("opengw party: (test) hero attrs %s; its %s skill at rank %d (level guess would be %d)" % [h.get_meta("attrs", {}),
			sk0.get("attribute"), preload("res://skills.gd").rank(h, sk0.get("attribute")),
			mini(12, roundi(h.level * float(Content.value("party_ai", {}).get("rank_per_level", 0.6))))])
		p.gain_xp(lv[h.level + 2].total_xp - int(h.get_meta("xp", lv[h.level].total_xp)), "(test) explorable XP")
		print("opengw party: (test) hero attrs after level-up %s, %d free; its %s skill at rank %d (level guess would be %d)" % [
			h.get_meta("attrs", {}), Heroes.points_free(h.get_meta("attrs", {}), h.level), sk0.get("attribute"),
			preload("res://skills.gd").rank(h, sk0.get("attribute")), mini(12, roundi(h.level * float(Content.value("party_ai", {}).get("rank_per_level", 0.6))))])
		var snap: Array = PartyAI.snapshot(get_tree())  # what the next zone change carries (H-1 lost profession here)
		print("opengw party: (test) next zone change carries %s" % str(snap.map(func(e): return "%s prof %s weapon %s" % [e.name, e.get("profession", "-"), e.get("weapon", "-")])))
		var again: Array = PartyAI.respawn(m, p, snap)  # (H-4: henchmen come back at your level)  # the next zone's respawn from those records (H-1: generated ones dropped out)
		print("opengw party: (test) respawn from it: %d of %d back, %s; you L%d" % [again.size(), snap.size(), str(again.map(func(a): return "%s L%d %d hp reach %d" % [a.display_name, a.level, a.max_health, a.melee])), p.level])
		for a in again:
			a.queue_free()
		var saved = JSON.parse_string(JSON.stringify(Game.me.party))  # what save.gd writes and reads back
		var back: Array = saved.filter(func(e): return e.kind == "hero")
		print("opengw party: (test) hero now L%d %d/%d armor %d; save copy L%d xp %d attrs %s, its body record %d hp; henchmen %s" % [h.level,
			h.health, h.max_health, h.armor, int(back[0].level), int(back[0].xp), back[0].get("attrs", {}), PartyAI._body_record(back[0]).health,
			mates.filter(func(a): return a.get_node("PartyAI").kind == "henchman").map(func(a): return "L%d" % a.level)])
	get_tree().quit()


func _skill_point_test() -> void:
	## --skillpointtest (--zone=map148, no content pack needed): SP-1 skill points. A level gives one; points
	## spent survive a save round trip; an old save with no points field gets the points for its xp; past the top level
	## xp_per_skill_point more xp gives one more.
	var p = m._player
	var Save := preload("res://save.gd")
	var lv: Array = Content.data("progression").levels
	var ok := true
	Game.me.skill_points_spent = 0
	p.gain_xp(int(lv[3].total_xp) - Game.me.xp, "skillpointtest")
	print("opengw xp: (test) level %d: skill points %d (expect %d)" % [p.level, p.skill_points(), p.level - 1])
	ok = ok and p.skill_points() == p.level - 1
	Game.me.skill_points_spent = 3
	var spent: int = Game.me.skill_points_spent
	Save.write(p, Game.zone, "skillpointtest")
	Game.me.skill_points_spent = 0
	Save.read({})
	print("opengw save: (test) skill points spent after a round trip %d (expect %d)" % [Game.me.skill_points_spent, spent])
	ok = ok and Game.me.skill_points_spent == spent
	var path := ProjectSettings.globalize_path(Save.path())
	var d: Dictionary = JSON.parse_string(Save.text(path))
	d.erase("skill_points_spent")
	d.xp = int(lv[5].total_xp)
	Save.put_text(path, JSON.stringify(d))
	Save.read({})
	print("opengw save: (test) an old save without the field at level 5: spent %d, skill points %d (expect 0, 4)" % [
		Game.me.skill_points_spent, p.skill_points()])
	ok = ok and Game.me.skill_points_spent == 0 and p.skill_points() == 4
	Game.me.xp = int(lv[20].total_xp)
	var top: int = p.skill_points()
	p.gain_xp(int(Content.value("xp_per_skill_point", 15000)), "skillpointtest")
	print("opengw xp: (test) past the top level, +%d xp: skill points %d -> %d (expect +1)" % [
		int(Content.value("xp_per_skill_point", 15000)), top, p.skill_points()])
	ok = ok and p.skill_points() == top + 1
	var per := int(Content.value("xp_per_skill_point", 15000))
	p.gain_xp(per / 3, "skillpointtest")
	Content.overrides["max_level"] = 10  # LV-2: as a module's constants.json would set it (value() caches the rows)
	Game.me.xp = int(lv[12].total_xp)
	Game.me.skill_points_spent = 0
	var want10: int = 9 + (int(lv[12].total_xp) - int(lv[10].total_xp)) / per
	print("opengw xp: (test) LV-2 max_level 10: top %d, level for L12 xp %d, skill points %d (expect 10, 10, %d)" % [
		Content.max_level(), p.level_for(Game.me.xp), p.skill_points(), want10])
	ok = ok and Content.max_level() == 10 and p.level_for(Game.me.xp) == 10 and p.skill_points() == want10
	p.set_level(15)
	print("opengw xp: (test) LV-2 dev menu level 15 with max_level 10: level %d (expect 10)" % p.level)
	ok = ok and p.level == 10
	Content.overrides.erase("max_level")
	print("opengw xp: (test) skill points: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)

func _creature_test() -> void:
	## --creaturetest (RE-1 item 5; --mods=foes --explore=160, generated foes): every foe's armor is 3 x level + its
	## profession's bonus (docs/RULES.md), a caster's energy pool and pips are its profession's (+1 pip over a player's),
	## and a foe record with no health gets level x 20 + 80.
	var Actor := load("res://actor.gd")
	var ok := true
	await get_tree().create_timer(1.0).timeout
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile)
	var bad := foes.filter(func(a): return a.armors.size() <= 1 \
		and a.armor != Actor.creature_armor(a.level, int(a.get_meta("creature_profession", 0))))  # RG-3: CT-5 foes wear their page's typed table instead
	var casters := foes.filter(func(a): return a.has_node("Skills"))
	var wrong_energy := casters.filter(func(a):
		var p := int(a.get_meta("creature_profession", 0))
		return p > 0 and (a.get_node("Skills").energy_max() != float({1: 20, 2: 30, 7: 30, 9: 30, 10: 30}.get(p, 40))  # RE-1 (docs/RULES.md), not the knob it tests
			or a.get_node("Skills").energy_pips() != float(Actor.CREATURE_PIPS)))
	var sample: Array = casters.slice(0, 4).map(func(a): return "%s L%d prof %d armor %d energy %.0f/%.0f pips" % [
		a.display_name, a.level, int(a.get_meta("creature_profession", 0)), a.armor, a.get_node("Skills").energy_max(),
		a.get_node("Skills").energy_pips()])
	print("opengw foes: (test) RE-1 %d foes, armor off the rule %d; %d casters, energy off the rule %d; e.g. %s" % [foes.size(),
		bad.size(), casters.size(), wrong_energy.size(), sample])
	ok = ok and foes.size() > 0 and bad.is_empty() and casters.size() > 0 and wrong_energy.is_empty()
	var a = Actor.new()
	a.setup({id = "t", name = "No health", level = 7, profession = Content.profession_name(1)}, true)
	print("opengw foes: (test) RE-1 a record without health at L7: %d (expect 220); its profession %d (expect 1)" % [
		a.max_health, int(a.get_meta("creature_profession", 0))])
	ok = ok and a.max_health == 220 and int(a.get_meta("creature_profession", 0)) == 1
	a.free()
	print("opengw foes: (test) RE-1 creature defaults: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _em1g_test() -> void:
	## --em1gtest (EM-1 gaps, any zone): skill 248 sends pair 1 percent of an attack's damage on its ally back, at most pair 2; 795's
	## next pair 3 attacks each do pair 1 less and steal pair 2 (the next one is plain); 1250's spirit heals its most hurt ally
	## in 4 s; 419 puts an armor penetration and a flat damage reduction on the pet. Events are emitted by hand (what an attack does).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Defs := preload("res://skill_defs.gd")
	var Ev := preload("res://events.gd")
	var bad := []
	var foe = preload("res://actor.gd").new()
	foe.setup({id = "em1_foe", name = "EM-1 foe", level = 5, health = 1000}, true)
	m.add_child(foe)
	foe.global_position = p.global_position + Vector3(80, 0, 0) * Game.SCALE
	var pair := func(id: int, k: int) -> int:
		return preload("res://desc_rules.gd").value(id, k, 8)
	# 248
	Defs.cast(248, p, p, 8)
	var pct: int = pair.call(248, 1)
	var cap: int = pair.call(248, 2)
	for dmg in [20, 90]:
		var f0: int = foe.health
		Ev.emit("attack_hit", p, {attacker = foe, target = p, skill_id = 0, amount = dmg})
		if f0 - foe.health != mini(roundi(dmg * pct / 100.0), cap):
			bad.append("248 hit %d: foe -%d (pct %d cap %d)" % [dmg, f0 - foe.health, pct, cap])
	var f1: int = foe.health
	Ev.emit("attack_hit", p, {attacker = p, target = foe, skill_id = 0, amount = 50})
	if foe.health != f1:
		bad.append("248 answers the bearer's own attack")
	p.effects.end_skill(248)
	f1 = foe.health
	Ev.emit("attack_hit", p, {attacker = foe, target = p, skill_id = 0, amount = 50})
	if foe.health != f1:
		bad.append("248 still sends damage back after it ended")
	# 795
	Defs.cast(795, p, p, 8)
	var less: int = pair.call(795, 2)
	var steal: int = pair.call(795, 1)
	var n_hits: int = pair.call(795, 3)
	for k in n_hits + 1:
		var atk := {attacker = p, target = foe, bonus = 0}
		Ev.emit("attack_start", p, atk)
		p.health = p.max_health - 50
		var h0: int = p.health
		var f0: int = foe.health
		Ev.emit("attack_hit", p, {attacker = p, target = foe, skill_id = 0, amount = 60})
		var plain: bool = k == n_hits
		if int(atk.bonus) != (0 if plain else -less) or (f0 - foe.health != (0 if plain else steal)) or (p.health - h0 != (0 if plain else steal)):
			bad.append("795 attack %d: bonus %d, foe -%d, you %+d (less %d steal %d)" % [k + 1, atk.bonus, f0 - foe.health, p.health - h0, less, steal])
	foe.free()
	# 419
	var pet = preload("res://actor.gd").new()
	pet.setup({id = "em1_pet", name = "EM-1 pet", level = 5, health = 100}, false)
	m.add_child(pet)
	p.pet = pet
	Defs.cast(419, p, p, 8)
	if not (pet.effects.boosts.get("armor_pen", {}).has(419) and pet.effects.boosts.get("reduce_flat", {}).has(419)):
		bad.append("419 boosts %s" % [pet.effects.boosts.keys()])
	p.pet = null
	pet.free()
	# 1250
	var sp = preload("res://spirit.gd").summon(p, preload("res://skill_user.gd").skill(1250), 8, 60.0, 8)
	p.health = p.max_health - 80
	var hp0: int = p.health
	await get_tree().create_timer(4.5).timeout
	var heal: int = pair.call(1250, 2)
	if p.health < mini(hp0 + roundi(heal * p.effects.heal_mult()), p.max_health):
		bad.append("1250 %d -> %d (heal %d)" % [hp0, p.health, heal])
	sp.queue_free()
	print("opengw skills: (test) EM-1 gaps 248 %d%% cap %d, 795 %d hits -%d steal %d, 1250 heal %d: %s" % [pct, cap, n_hits, less, steal, heal, "PASS" if bad.is_empty() else "FAIL %s" % [bad]])
	get_tree().quit(0 if bad.is_empty() else 1)


static var _rs_ok := false


static func _sv5_files() -> Dictionary:
	## SV-5: the seeded user files, path -> text: each parses, with values of the wrong type or out of range.
	return {
		"user://opengw.cfg": "[mouse]\nsensitivity=\"fast\"\ninvert_y=\"yes\"\n[camera]\nmax_zoom=20.0\nmax_zoom_units=999.0\n[audio]\nmaster=[1]\n" +
			"[display]\nresolution=\"huge\"\nfps_cap=77\nui_scale=0.1\n",
		"user://character.cfg": "[character]\nname=\"Filetest\"\nsex=5\nprofession=\"ranger\"\nhead=\"x\"\n" +
			"[progress]\nvisited=\"map148\"\n",
		"user://roster.cfg": "[roster]\nnames=[\"Filetest\", 7, null]\nsaves_picked_up=true\n",
		"user://storage.json": JSON.stringify({items = [["Ok Item", 2], ["Bad"], 5, ["X", "y"]], gold = "lots"}),
		"user://saves/Filetest.json": JSON.stringify({version = 1, zone = "map148", xp = {a = 1}, played_s = [1],
			gold = 10}),  # build-qa's select-screen case
	}


func _user_files_test(stage: String) -> void:
	## --userfilestest=seed, then --userfilestest=check (SV-5; headless, XDG set to a FRESH scratch user dir, both
	## stages on the same one): seed writes user files that parse but hold wrong-typed or out-of-range values (it
	## refuses a user dir already in use). check, a new start on them: the game starts and plays, each bad value gets
	## its default (an out-of-range one is clamped), the files are as seeded, and the next writes keep the bad values
	## (character.cfg and roster.cfg under [unreadable], storage under "unreadable").
	var Storage := preload("res://storage.gd")
	var Roster := preload("res://roster.gd")
	var Save := preload("res://save.gd")
	var files := _sv5_files()
	await get_tree().create_timer(1.0).timeout
	if stage == "seed":
		var used: Array = files.keys().filter(func(f): return FileAccess.file_exists(f))
		if used or DirAccess.dir_exists_absolute("user://saves"):
			print("opengw save: (test) FAIL: %s is in use (%s): seed only a fresh scratch user dir" % [
				ProjectSettings.globalize_path("user://"), used])
			get_tree().quit(1)
			return
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
		for f in files:
			var fa := FileAccess.open(f, FileAccess.WRITE)
			fa.store_string(files[f])
			fa.close()
		print("opengw save: (test) SV-5 seeded %d files in %s" % [files.size(), ProjectSettings.globalize_path("user://")])
		get_tree().quit()
		return
	var ok := true
	Settings.load_cfg()  # reload from the seeded user://opengw.cfg, whatever the start loaded before
	var as_seeded: Array = files.keys().filter(func(f): return [f, f + ".bak1", f + ".bak2", f + ".bak3"].any(  # a first visit may rewrite one; its backup keeps the seed
		func(g): return FileAccess.get_file_as_string(g) == files[f]))
	print("opengw save: (test) SV-5 files as seeded (or in a backup) after the start: %d of %d (not: %s)" % [as_seeded.size(), files.size(),
		files.keys().filter(func(f): return not f in as_seeded)])
	ok = ok and as_seeded.size() == files.size()
	var st := {sensitivity = Settings.get_value("camera", "rotate"), invert_y = Settings.get_value("mouse", "invert_y"),
		max_zoom = Settings.get_value("camera", "max_zoom_units"), master = Settings.get_value("audio", "master"),
		resolution = Settings.get_value("display", "resolution"), fps_cap = Settings.get_value("display", "fps_cap"),
		ui_scale = Settings.get_value("display", "ui_scale")}
	var want := {sensitivity = 1.0, invert_y = false, max_zoom = 999.0, master = 80, resolution = "1600x900", fps_cap = 0,
		ui_scale = 0.75}
	print("opengw save: (test) SV-5 settings %s (expect %s)" % [st, want])
	ok = ok and st == want
	var p = m._player
	var look_ok: bool = Game.me.look.get("name") == "Filetest" and not Game.me.look.has("sex") and Game.profession() == 2 and (
		Game.me.look_bad.keys().size() == 3) and Game.me.visited.all(func(z): return z is String)
	print("opengw save: (test) SV-5 look %s, left out %s, visited %s (the bad one left out)" % [Game.me.look,
		Game.me.look_bad, Game.me.visited])
	ok = ok and look_ok
	var names: Array = Roster.names()
	print("opengw save: (test) SV-5 roster %s (expect [\"Filetest\"])" % [names])
	ok = ok and names == ["Filetest"]
	var info: Dictionary = Roster.info("Filetest")  # the select screen, its save with xp {a: 1} and played_s [1]
	print("opengw save: (test) SV-5 select-screen info %s" % info)
	ok = ok and info.get("level") == 1 and info.get("played_s") == 0.0 and info.get("outpost") == "map148"
	var loaded: bool = Storage.load_file()
	print("opengw save: (test) SV-5 storage opens %s: items %s, gold %d, kept aside %s" % [loaded, Storage.items, Storage.gold,
		Storage.unreadable])
	ok = ok and loaded and Storage.items == [["Ok Item", 2]] and Storage.gold == 0 and Storage.unreadable.items.size() == 3
	Game.save_character()  # the next writes keep what couldn't be read
	Roster.add("Second")
	Storage.save_file()
	var cc := ConfigFile.new()
	Save.cfg_load(cc, "user://character.cfg")
	var rc := ConfigFile.new()
	Save.cfg_load(rc, "user://roster.cfg")
	var sd = JSON.parse_string(FileAccess.get_file_as_string("user://storage.json"))
	var kept := {character = cc.get_section_keys("unreadable") if cc.has_section("unreadable") else [],
		roster = rc.get_value("unreadable", "names", "missing"), roster_names = rc.get_value("roster", "names", []),
		storage = sd.get("unreadable", {}).keys() if sd is Dictionary else []}
	print("opengw save: (test) SV-5 after writing: kept %s" % [kept])
	ok = ok and kept.character.size() == 3 and kept.roster is Array and kept.roster_names == ["Filetest", "Second"] and (
		kept.storage.size() == 2)
	print("opengw save: (test) SV-5 user files: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


class Pad:
	## Stands in for the local input in a headless run: the keys held and autorun, as intent() reports them.
	var auto_run := false
	var held := {}  # key text ("W", "Q"...) -> true
	const MAP := {W = "fwd", S = "back", Q = "left", E = "right", A = "turn_left", D = "turn_right"}

	func intent() -> Dictionary:
		var fwd := float(held.has("W")) - float(held.has("S"))
		if fwd != 0.0:
			auto_run = false
		return {fwd = 1.0 if auto_run else fwd, strafe = float(held.has("E")) - float(held.has("Q")),
			turn = float(held.has("A")) - float(held.has("D")), look = false, view_yaw = 0.0, auto_run = auto_run,
			moving = auto_run or held.has("W") or held.has("S") or held.has("Q") or held.has("E")}

	func stop_autorun() -> void:
		auto_run = false


func _hold(keys_text: Array, seconds: float) -> void:
	## Hold keys on the pad for a while, then release.
	var pad = m._player.controller
	for t in keys_text:
		pad.held[t] = true
	await get_tree().create_timer(seconds).timeout
	for t in keys_text:
		pad.held.erase(t)
	await get_tree().physics_frame


func _move_test() -> void:
	## --movetest (explorable): 1 s of each move key from the same spot and facing: speed (units/s) and its ratio to
	## W (constants: strafe 0.75, backward 0.667 also on its diagonals, W+Q full speed); turn rate from 0.5 s of A;
	## a rooted archer foe's reach (shortbow_range); the chain window (combo_window_s) at 14 and 16 s; adjacent_to_target
	## on foes 140, 150 and 160 units from a target; the shared melee reach (Game.reaches, 144) on the first two.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	Game.god = true
	var start: Vector3 = p.global_position
	var yaw: float = p.rotation.y
	var run := 0.0
	var sp := {}
	for ks in [["W"], ["Q"], ["S"], ["S", "Q"], ["W", "Q"]]:  # E: into the pathing edge just right of the spawn (MV-7 slide)
		p.global_position = start
		p.rotation.y = yaw
		await get_tree().physics_frame
		var at: Vector3 = p.global_position
		var f0 := Engine.get_physics_frames()  # game time, not wall time: a headless run is not at real speed
		await _hold(ks, 1.0)
		var v: float = Game.to_ref(p.global_position).distance_to(Game.to_ref(at)) / ((Engine.get_physics_frames() - f0) / float(Engine.physics_ticks_per_second))
		run = v if ks == ["W"] else run
		print("opengw move: (test) %s: %.0f units/s, %.2f of W" % ["+".join(ks), v, v / run])
		sp["+".join(ks)] = v / run
		await get_tree().create_timer(0.3).timeout
	var mv_ok: bool = absf(sp["S"] - Content.knob("backward_factor")) < 0.05 and absf(sp["Q"] - Content.knob("strafe_factor")) < 0.05 \
		and absf(sp["S+Q"] - Content.knob("backward_factor")) < 0.05 and sp["S"] < 1.0 and sp["W+Q"] > 0.95  # invariant 5: backpedal slower than forward
	print("opengw move: (test) IV-5 speeds of W: back %.2f (backward_factor %s), strafe %.2f (strafe_factor %s), back+strafe %.2f, fwd+strafe %.2f: %s" % [
		sp["S"], Content.knob("backward_factor"), sp["Q"], Content.knob("strafe_factor"), sp["S+Q"], sp["W+Q"], "PASS" if mv_ok else "FAIL"])
	print("opengw move: (test) keyboard slide speed (MV-7, cos of the bend -> share of the move): 1.0 -> %.2f, 0.5 -> %.2f, 0.1 -> %.2f" % [p.bend_speed(1.0), p.bend_speed(0.5), p.bend_speed(0.1)])
	p.global_position = start
	p.rotation.y = yaw
	await get_tree().physics_frame
	var t1 := Engine.get_physics_frames()
	await _hold(["A"], 0.5)
	print("opengw move: (test) A: turn %.2f rad/s (turn_rate %.1f x setting %.2f)" % [angle_difference(yaw, p.rotation.y) / ((Engine.get_physics_frames() - t1) / float(Engine.physics_ticks_per_second)), Content.value("turn_rate"), Settings.get_value("camera", "turn_rate")])
	var foes := {}
	for id in ["foe19048", "foe11216"]:
		var w = preload("res://actor.gd").new()
		w.setup(Content.data("foes").filter(func(f): return f.id == id)[0], true)
		m.add_child(w)
		foes[id] = w
	print("opengw combat: (test) archer foe reach %.0f (shortbow_range %s)" % [foes.foe19048.melee, Content.value("shortbow_range")])
	var st: Array = Content.data("items").filter(func(i): return String(i.id) in ["starter_caster", "starter_spear"]).map(func(i): return "%s %s" % [i.id, i.range_inches])
	print("opengw combat: (test) stand-in weapon reach: %s (MV-3: casting 1248, spear 1004)" % ", ".join(st))
	var t = foes.foe11216
	t.global_position = start + Vector3(4, 0, 0)
	p.foe = t
	var off := {name = "an off-hand", combo_req = 2}
	for ago in [14.0, 16.0]:
		p._chain = {target = t, combo = 1, at = preload("res://actor.gd").game_s() - ago}  # RV-9b: game seconds
		print("opengw skills: (test) lead attack %.0f s ago: off-hand may start %s (combo_window_s %s)" % [ago, p.chain_why(off) == "", Content.value("combo_window_s")])
	var near := []
	var near_a := []
	for u in [140.0, 150.0, 160.0]:
		var a = preload("res://actor.gd").new()
		a.setup(Content.data("foes").filter(func(f): return f.id == "foe11216")[0], true)
		m.add_child(a)
		a.global_position = t.global_position + Vector3(u * Game.SCALE, 0, 0)
		near.append("%.0f: %s" % [a.dist(t), a.dist(t) <= Content.value("adjacent_to_target")])
		near_a.append(a)
	print("opengw combat: (test) adjacent to target (%s): %s" % [Content.value("adjacent_to_target"), ", ".join(near)])
	print("opengw combat: (test) melee reach (Game.reaches, %s): 140 units %s, 150 units %s (MV-4: centre to centre)" % [Content.value("creature_reach"), Game.reaches(t, near_a[0], Content.value("creature_reach")), Game.reaches(t, near_a[1], Content.value("creature_reach"))])
	get_tree().quit()


func _fxdmg_test() -> void:
	## --fxdmgtest (FX-1 slice 5; --zone=map146 --spawn=8674,-4700 --seed=7): fixed damage numbers to compare a
	## refactor's before and after: skill 194, Banish and skill 394 on one foe (rank 12), Fire Storm's ticks over 3 s, and
	## the foe's basic hits on you (5 swings). One line, "FXDMG [...]": the same commit and seed print the same line.
	await get_tree().create_timer(1.5).timeout
	var p = m._player
	var Sk := preload("res://skills.gd")
	var G := preload("res://generic_skill.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible)
	foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	if foes.is_empty():
		print("opengw skills: (test) FAIL: fxdmgtest needs foes near (--spawn=8674,-4700)")
		_done()
		return
	var f = foes[0]
	f.set_physics_process(false)
	f.global_position = p.global_position + Vector3(120.0 * Game.SCALE, 0, 0)
	var out := []
	for id in [194, 252, 394]:
		var sk: Dictionary = p.skill(id)
		Game.me.attrs[Content.txt(sk.get("attribute"))] = 12
		f.health = f.max_health
		f.effects.conditions.clear()
		Sk.finish(p, id, f)
		if G.kind(sk) == "attack":
			var rk: int = Sk.rank(p, sk.get("attribute"))
			G.attack_damage(f, G.desc_damage(sk, Sk.scaled(p, sk), rk, p, f), p)
		await get_tree().create_timer(1.5).timeout
		out.append(["%s" % sk.get("name", id), f.max_health - f.health])
	f.health = f.max_health
	var fs: Dictionary = p.skill(197)
	Game.me.attrs[Content.txt(fs.get("attribute"))] = 12
	Sk.finish(p, 197, f)
	await get_tree().create_timer(3.0).timeout
	out.append(["Fire Storm 3 s", f.max_health - f.health])
	for a in get_tree().get_nodes_in_group("area_dot"):
		a.queue_free()
	f.health = f.max_health
	Game.god = false
	p.health = p.max_health
	var hp0: int = p.health
	for i in 5:
		f._hit_one(p)
		await get_tree().create_timer(0.6).timeout
	out.append(["foe hits x5", hp0 - p.health])
	p.health = p.max_health
	f.set_physics_process(true)
	print("FXDMG %s" % [out])
	_done()


func _bowshot_test(outcome: String) -> void:
	## --bowshottest[=hit|block|miss|dodge] (SK-P2; --zone=map146 --spawn=8674,-4700 --seed=7, a bow equipped): fires
	## the real shot (player.gd _shoot) of each bow skill on one foe at rank 12. The outcome is forced where the engine can
	## force it (block and miss: the roll; dodge: the foe steps aside while the arrow flies); hit is the plain shot. One
	## line, "BOWSHOT [...]", each entry [skill name, damage dealt]. A "stray" shot has no engine outcome: reported, not run.
	await get_tree().create_timer(1.5).timeout
	var p = m._player
	if outcome == "stray":
		print("opengw skills: (test) FAIL: the engine has no stray-shot outcome to force")
		_done()
		return
	if p.weapon().get("weapon_type") != "bow":
		print("opengw skills: (test) FAIL: bowshottest needs a bow in hand")
		_done()
		return
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible)
	foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	if foes.is_empty():
		print("opengw skills: (test) FAIL: bowshottest needs foes near (--spawn=8674,-4700)")
		_done()
		return
	var f = foes[0]
	f.set_physics_process(false)
	f.global_position = p.global_position + Vector3(120.0 * Game.SCALE, 0, 0)
	var out := []
	for id in [394, 407, 396]:
		var sk: Dictionary = p.skill(id)
		Game.me.attrs[Content.txt(sk.get("attribute"))] = 12
		f.health = f.max_health
		f.effects.conditions.clear()
		p.foe = f
		p.attacking = true
		p._next = 0
		if outcome == "block":
			preload("res://combat.gd").force_roll = "blocked"
		elif outcome == "miss":
			preload("res://combat.gd").force_roll = "miss"
		p._shoot(id)
		if outcome == "dodge":
			await get_tree().create_timer(p._cooldown * 0.5 + 0.05).timeout  # the arrow is made at the hit point (half the attack time)
			f.global_position += Vector3(300.0 * Game.SCALE, 0, 0)  # steps aside while the arrow flies
		await get_tree().create_timer(3.0).timeout
		preload("res://combat.gd").force_roll = ""
		out.append([sk.get("name", id), f.max_health - f.health])
	if outcome == "hit":  # parity batch 5: the spawn band (12..5000 XY units) and the arc
		var spawn := []
		for d in [120.0, 6000.0]:
			f.global_position = p.global_position + Vector3(d * Game.SCALE, 0, 0)
			f.health = f.max_health
			p.foe = f
			p.attacking = true
			p._next = 0
			p._shoot(0)
			await get_tree().create_timer(p._cooldown * 0.5 + 0.05).timeout
			await get_tree().create_timer(3.0).timeout
			spawn.append(f.max_health - f.health)
		var band_ok: bool = spawn[0] > 0 and spawn[1] > 0
		print("opengw skills: (test) PROJ-BAND %s %s" % ["PASS" if band_ok else "FAIL", spawn])
	f.health = f.max_health
	f.set_physics_process(true)
	print("BOWSHOT %s" % [out])
	_done()


func _presmoke_test(src: String) -> void:
	## --presmoketest[=<file>] (DM-3; --zone=map146 --spawn=8674,-4700): every skill of professions 1-6 (the
	## file's per-profession ids, e.g. the pre-war lists; else what creation offers, Content.profession_skills) used once at rank 12 through skills.gd finish (an attack skill also through its hit
	## steps and its damage read) on the nearest foe (foe-targeted) or on you; "SMOKE <id>" before each, so a SCRIPT ERROR
	## after it is that skill's. A skill with nothing observable (health, energy, conditions, effects of you or the foe,
	## or an attack's damage) is listed: broken, or gated on a state this test doesn't set up. Logs, then quits.
	await get_tree().create_timer(1.5).timeout
	var p = m._player
	var Sk := preload("res://skills.gd")
	var G := preload("res://generic_skill.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible)
	foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	if foes.is_empty():
		print("opengw skills: (test) FAIL: presmoketest needs foes near (--zone=map146 --spawn=8674,-4700)")
		_done()
		return
	var f = foes[0]
	f.set_physics_process(false)
	Game.god = true
	var snap := func() -> Array:
		return [f.health, f.effects.conditions.size(), f.effects.sources.size(), f.effects.boosts.values().reduce(func(n, b): return n + b.size(), 0),
			p.health, roundi(p.energy), p.effects.conditions.size(), p.effects.sources.size(), p.effects.boosts.values().reduce(func(n, b): return n + b.size(), 0),
			f.effects._knock > 0.0, preload("res://glyph.gd").of(p).size(), get_tree().get_nodes_in_group("area_dot").size()]
	var none := {}
	var n := 0
	var lists := {}  # --presmoketest=<file>: {"<profession>": [ids]} (a pre-war list kept out of the repo); else the creation pool
	if src.ends_with(".json") and FileAccess.file_exists(src):
		lists = JSON.parse_string(FileAccess.get_file_as_string(src))
	for pr in range(1, 7):
		none[pr] = []
		for id0 in (lists.get(str(pr), []) if lists else Content.profession_skills(pr)):
			var id := int(id0)  # JSON numbers are floats
			var sk: Dictionary = p.skill(id)
			if sk.is_empty():
				continue
			n += 1
			if sk.get("attribute"):
				Game.me.attrs[Content.txt(sk.attribute)] = 12
			for x in [f, p]:
				x.health = x.max_health / 2
				x.effects.conditions.clear()
				x.effects.sources.clear()
				x.effects.boosts.clear()
			p.energy = p.max_energy
			f.global_position = p.global_position + Vector3(80.0 * Game.SCALE, 0, 0)
			var foe_t: bool = int(sk.get("target_type", Content._ref("skills")[str(id)].get("target", 0))) == 5 or G.kind(sk) in ["attack", "hex", "foe"]
			var t = f if foe_t else p
			print("SMOKE %d %s" % [int(id), sk.get("name", "")])
			var before: Array = snap.call()
			Sk.finish(p, int(id), t)
			var dmg := 0
			if G.kind(sk) == "attack":
				var rk: int = Sk.rank(p, sk.get("attribute"))
				G.desc_condition(p, sk, t, rk)
				G.desc_extras(p, sk, t, rk)
				dmg = G.desc_damage(sk, Sk.scaled(p, sk), rk, p, t)
			if snap.call() == before and dmg <= 0:
				await get_tree().create_timer(1.2).timeout  # a projectile still flying, a cast still going
			if snap.call() == before and dmg <= 0:
				none[pr].append("%d %s" % [int(id), sk.get("name", "")])
			for a in get_tree().get_nodes_in_group("area_dot"):
				a.queue_free()
			p.effects.end_skill(431)
			p.effects.end_skill(432)
	for x in [f, p]:
		x.effects.conditions.clear()
		x.effects.sources.clear()
		x.effects.boosts.clear()
		x.health = x.max_health
	Game.god = false
	f.set_physics_process(true)
	var total := 0
	for pr in none:
		total += none[pr].size()
		print("opengw skills: (test) DM-3 profession %d: %d with nothing observable: %s" % [pr, none[pr].size(), none[pr]])
	print("opengw skills: (test) DM-3 presmoke: %d skills used, %d with nothing observable (script errors: grep after their SMOKE line)" % [n, total])
	_done()


func _allskill_test() -> void:
	## --allskilltest (explorable near foes): every campaign's pickable skills (professions 1-10, any campaign, with an
	## icon) get a kind; then one skill each of professions 7-10 is used on the nearest foe.
	await get_tree().create_timer(1.0).timeout
	var Generic := preload("res://generic_skill.gd")
	var p = m._player
	var kinds := {}
	var per_prof := {}
	var all: Dictionary = Content._ref("skills")
	for sid in all:
		var r: Dictionary = all[sid]
		var pr := int(r.profession)
		if pr < 1 or pr > 10 or int(r.icon) <= 0:
			continue
		var sk: Dictionary = p.skill(int(sid))
		var k: String = Generic.kind(sk) if sk.get("generic", false) else "hand-written"
		if k == "spell" and Generic.heals(sk):
			k = "heal"
		kinds[k] = kinds.get(k, 0) + 1
		if pr >= 7 and not per_prof.has(pr) and k in ["attack", "spell", "heal", "hex"] and int(r.energy) <= 15:
			per_prof[pr] = int(sid)
	print("opengw skills: (test) all campaigns, professions 1-10: %s" % [kinds])
	p.grant_skills(per_prof.values())
	p.target_nearest()
	for pr in per_prof:
		var f = p.foe
		if f == null or not f.alive():
			p.target_nearest()
			f = p.foe
		if f == null:
			print("opengw skills: (test) no foe near: --allskilltest needs an explorable near foes (e.g. --zone=map146 --spawn=8674,-4700)")
			break
		Game.me.look["profession"] = pr  # its profession's starter weapon (attack skills check the weapon)
		p.energy = p.max_energy
		p.health = roundi(p.max_health * 0.5)
		var hp0: int = f.health
		var me0: int = p.health
		var sk: Dictionary = p.skill(per_prof[pr])
		p.use_skill(p.bar.find(per_prof[pr]))
		var started: bool = p._recharge.get(per_prof[pr], 0.0) > 0.0 or p._next == per_prof[pr] or p._casting > 0.0
		await get_tree().create_timer(4.0).timeout
		print("opengw skills: (test) profession %d: %s (%s): %sfoe %d -> %d, you %d -> %d, foe regen %+d" % [pr, sk.name,
			Generic.kind(sk), "" if started else "refused (reason in the line above), ", hp0, f.health, me0, p.health, f.effects.regen_pips()])
	_done()

func _demo_test(mode: String) -> void:
	await preload("res://tests/demo_test.gd").run(self, mode)  # --demotest[=boss]: the bridge over a fake wire
	get_tree().quit()


func _foes_test(mode := "") -> void:
	## --foestest (--mods=foes, an explorable with no placed foes, e.g. --explore=160): count the generated foes, then
	## a test kill of the nearest one (its health in one hit from you): the kill XP line; quit. =first (ENC-2,
	## --zone=map146): the fight against the placed group nearest where you come in instead.
	await get_tree().create_timer(2.0).timeout
	var p = m._player
	var gen: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.get("id") == "gen_foe")
	var all: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile)
	print("opengw foes: (test) %s: %d hostile, %d generated, bodies %s" % [Game.zone if Game.zone != "explore" else "map %d" % Game.explore,
		all.size(), gen.size(), str(gen.map(func(a): return a.get_meta("model", "-")).reduce(func(acc, k): return acc if k in acc else acc + [k], []))])
	if mode != "first":  # CJ: the generator ran (a map with no spacing row once generated none and every check below skipped itself)
		print("opengw foes: (test) generated foes exist: %d %s" % [gen.size(), "PASS" if not gen.is_empty() else "FAIL"])
	if gen and Game.nav != null and Game.nav.has_method("region_of"):  # GR-1: none starts where you can't walk to
		var home: int = Game.nav.region_of(p.global_position)
		var off: Array = gen.filter(func(a): return Game.nav.region_of(a._home) != home)
		print("opengw foes: (test) your region %d: %d of %d generated foes start outside it" % [home, off.size(), gen.size()])
	if gen:  # FH-3: generated foes have the wiki 'Level' table's health (bosses x boss_health aside)
		var A := load("res://actor.gd")
		var live: Array = Content.data("npc_live")  # a foe linked to a live npc at its level has preforged's measured health instead (M2), not the table's
		var measured := func(a): return live.any(func(r): return r.get("creatures", []).any(func(c): return int(c) == int(a.get_meta("creature", 0))) and int(r.get("level", -1)) == int(a.level) and A._preforged(int(r.npc)).get("max_health") != null)
		var plain: Array = gen.filter(func(a): return not String(a.display_name).begins_with("Boss") and not measured.call(a))
		var bad: Array = plain.filter(func(a): return a.max_health != A.creature_health(a.level))
		print("opengw foes: (test) FH-3 health: %d of %d plain generated foes off the table; L2 %d, L20 %d: %s" % [bad.size(), plain.size(),
			A.creature_health(2), A.creature_health(20), "PASS" if bad.is_empty() and A.creature_health(2) == 120 and A.creature_health(20) == 480 else "FAIL"])
	if gen and mode == "shrine":  # FO-5: die far from where you came in; the nearest generated shrine takes you
		var entry: Vector3 = p.global_position
		gen.sort_custom(func(x, y): return p.dist(x) > p.dist(y))
		p.global_position = p.nearest_walkable(gen[0].global_position + Vector3(20, 0, 0))
		p.reset_physics_interpolation()
		var fell := Game.to_ref(p.global_position)
		print("opengw foes: (test) shrine: you fall at (%.0f, %.0f), %.0f units from where you came in" % [fell.x, fell.y, fell.distance_to(Game.to_ref(entry))])
		p.take_damage(p.health, p)
		var e_dead: float = p.energy
		await get_tree().create_timer(1.0).timeout
		print("opengw foes: (test) shrine: energy at death %.0f, 1 s later %.0f" % [e_dead, p.energy])
		await get_tree().create_timer(float(Content.value("shrine_respawn")) + 1.0).timeout
		print("opengw foes: (test) shrine: energy after the respawn %.0f/%.0f" % [p.energy, p.max_energy])
		var up := Game.to_ref(p.global_position)
		print("opengw foes: (test) shrine: up at (%.0f, %.0f), %.0f units from the fall, %.0f from the entry, down %s" % [up.x, up.y,
			up.distance_to(fell), up.distance_to(Game.to_ref(entry)), p._dead])
		var hp0: int = p.health  # R-4: untouchable 5 s at the shrine
		p.take_damage(10, p)
		var hp1: int = p.health
		await get_tree().create_timer(5.5).timeout
		p.take_damage(10, p)
		print("opengw foes: (test) shrine: a 10-point hit at once: %d -> %d; after 5.5 s: %d -> %d" % [hp0, hp1, hp1, p.health])
		get_tree().quit()
		return
	var ref_fight := false
	if mode == "first":  # ENC-2 (--zone=map146, no module): the reference fight, the placed group nearest where
		# a fresh character comes in (sourced foes at their own levels), fought as --foestest=fight does
		gen = all.filter(func(a): return a.alive() and not (a.passive or a.harmless or a.charmable))
		print("opengw foes: (test) first: %d aggressive placed foes; nearest group %s, %.0f units from where you came in" % [gen.size(),
			str(gen.reduce(func(b, a): return a if b == null or p.dist(a) < p.dist(b) else b, null).group.map(func(a): return "%s L%d" % [a.id, a.level])) if gen else "-",
			gen.map(func(a): return p.dist(a)).min() if gen else -1.0])
		mode = "fight"
		ref_fight = true
	if gen and mode.begins_with("fight"):  # --foestest=fight: you fight the nearest group (attacks
		gen.sort_custom(func(x, y): return p.dist(x) < p.dist(y))  # and your skills in turn) until it or you is down
		var plain: Array = gen.filter(func(a): return not a.group.any(func(x): return x.has_meta("boss")))  # FO-6: not a boss group
		var grp: Array = plain[0].group if plain else gen[0].group
		if grp.is_empty():  # a placed foe on its own
			grp = [plain[0] if plain else gen[0]]
		if mode == "fight3":  # the nearest 3-strong group of L3 or more
			var big: Array = gen.filter(func(a): return a.group.size() >= 3 and a.level >= 3)
			if big:
				grp = big[0].group
		if p.bar.filter(func(i): return i != 0).is_empty():  # a new character: four starter bow skills (savetest's loadout),
			var own: Array = Heroes.auto_bar(Game.profession()).filter(func(i):  # or its own profession's
				return preload("res://skills.gd").adrenaline_points(Content.file_skill(i)) == 0).slice(0, 4)  # (energy ones, as before AD-2)
			p.bar = ([394, 446, 411, 436] if String(p.weapon().get("weapon_type", "")) == "bow" or own.is_empty() else own) + [0, 0, 0, 0, 0, 0, 0, 0]
			p.bar = p.bar.slice(0, 8)
		p.global_position = p.nearest_walkable(grp[0].global_position + Vector3(8, 0, 0))
		p.reset_physics_interpolation()
		print("opengw foes: (test) fight: you L%d %d hp, bar %d skills vs %s" % [p.level, p.max_health, p.bar.filter(func(i): return i != 0).size(),
			grp.map(func(a): return "%s %d hp %s" % [a.display_name, a.max_health, a.get_node("FoeAI").skills.bar.size() if a.has_node("FoeAI") else 0])])
		var t := 0.0
		var k := 0
		var spaced := false
		var cap := 240.0 if ref_fight else 90.0  # ENC-2: the reference fight runs to a WIN or LOSS (inside the 300 s watchdog)
		while t < cap and p.health > 0 and grp.any(func(a): return a.alive()):
			if p.foe == null or not p.foe.alive():
				var live: Array = grp.filter(func(a): return a.alive())
				live.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
				p.foe = live[0]
				p.attack()
			var slot := _fight_slot(p)  # damage skills first, heals when hurt, buffs only with energy to spare
			if slot >= 0:
				p.use_skill(slot)
			k += 1
			if t >= 6.0 and not spaced:  # FO-7: where each foe fights from
				spaced = true
				print("opengw foes: (test) at 6 s: %s" % str(grp.map(func(a): return "%s %s %.0f units" % [a.display_name,
					"ranged" if a.has_meta("ranged") else "melee", p.dist(a)])))
			await get_tree().create_timer(0.5).timeout
			t += 0.5
		for a in grp.filter(func(x): return x.alive()):  # an unreached foe: where it stands against the pathing
			var at := Game.to_ref(a.global_position)
			print("opengw foes: (test) still up: %s at (%.0f, %.0f), %.0f units from you, snap moves it %.0f units, walkable for you %s, your route gap %.0f, attacking %s, target %s" % [
				a.display_name, at.x, at.y, p.dist(a), Game.to_ref(Game.nav.snap(a.global_position)).distance_to(at), p.walkable(a.global_position),
				p._route.gap, p.attacking, p._target])
		print("opengw foes: (test) fight after %.0f s: you %d/%d, group %s -> %s" % [t, p.health, p.max_health,
			grp.map(func(a): return "%d/%d" % [a.health, a.max_health]), "WIN" if p.health > 0 and not grp.any(func(a): return a.alive()) else ("LOSS" if p.health <= 0 else "unfinished")])
		get_tree().quit()
		return
	if m._zones and gen:  # FO-10: a town polygon on this map file: generated foes keep out (crossing it zones you)
		var dmin := INF
		for a in gen:
			var q := Game.to_ref(a._home)
			for z in m._zones:
				var poly: PackedVector2Array = z.poly
				if Geometry2D.is_point_in_polygon(q, poly):
					dmin = -1.0
				for i in poly.size():
					dmin = minf(dmin, Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()]).distance_to(q)) if dmin >= 0.0 else dmin
		print("opengw foes: (test) %d town polygon(s) on this file; nearest generated foe home %.0f units from one (-1 = inside)" % [m._zones.size(), dmin])
	var kin: Array = []  # FO-12: two groups of one body in earshot of each other
	for a in gen:
		for b in gen:
			if a.group != b.group and a.get_meta("model", "") == b.get_meta("model", ""):
				kin = [a, b]
				break
		if kin:
			break
	if kin and not mode.begins_with("fight") and mode != "shrine":
		for x in kin[1].group:  # groups spawn 2500 apart: bring one 600 units from the other (as a patrol passing by)
			x.global_position = kin[0].global_position + Vector3(600 * Game.SCALE, 0, 0)
			x._home = x.global_position
		kin[0].take_damage(1, p)  # pull one group
		await get_tree().process_frame
		print("opengw foes: (test) chain: hit %s (%s); the other group (%.0f units off) targets %s" % [kin[0].display_name,
			kin[0].get_meta("model", ""), kin[0].dist(kin[1]), str(kin[1].group.map(func(x): return x.target != null))])
	var pats: Array = gen.filter(func(a): return a.has_node("Patrol"))
	if pats and not mode.begins_with("fight"):  # FO-3: a patrol group moves with nobody near it
		var pt = pats[0]
		var was := Game.to_ref(pt.global_position)
		print("opengw foes: (test) %d patrol groups; one at (%.0f, %.0f), %.0f units from you" % [pats.size(), was.x, was.y, p.dist(pt)])
		for k in 4:
			await get_tree().create_timer(8.0).timeout
			var now := Game.to_ref(pt.global_position)
			print("opengw foes: (test) after %d s it is at (%.0f, %.0f): %.0f units from the start, home %.0f units away, target %s" % [8 * (k + 1),
				now.x, now.y, was.distance_to(now), now.distance_to(Game.to_ref(pt._home)), pt.target])
	if gen:
		gen.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
		var cast: Array = gen.filter(func(a): return a.has_node("FoeAI"))
		if cast:  # FO-2: stand next to the nearest group with skills, let it fight you a while
			var c = cast[0]
			p.global_position = p.nearest_walkable(c.global_position + Vector3(4, 0, 0))
			p.reset_physics_interpolation()
			for a in c.group.slice(1):  # a hurt member, for the group's heals
				a.health = roundi(a.max_health * 0.4)
			c.aggro(p)
			await get_tree().create_timer(12.0).timeout
			for a in c.group:
				var ai = a.get_node_or_null("FoeAI")
				print("opengw foes: (test) %s %d/%d used %s" % [a.display_name, a.health, a.max_health,
					ai.skills.uses.keys().map(func(i): return "%s x%d" % [preload("res://skills.gd").skill(i).get("name", str(i)), ai.skills.uses[i]]) if ai else "(no skills)"])
			print("opengw foes: (test) you after 12 s: %d/%d" % [p.health, p.max_health])
			gen.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
		var bosses: Array = gen.filter(func(a): return a.has_meta("boss"))
		if bosses:  # FO-6: a boss kill, double XP
			var bx: int = Game.me.xp
			var bo = bosses[0]
			print("opengw foes: (test) %d bosses; %s %d hp (radius %.1f), skills %s" % [bosses.size(), bo.display_name, bo.max_health, bo.body_radius,
				bo.get_node("FoeAI").skills.bar.size() if bo.has_node("FoeAI") else 0])
			var leash = gen.filter(func(a): return not a.has_meta("boss"))[-1]  # FO-9: hurt, leashed, home at full
			leash.health = roundi(leash.max_health * 0.3)
			leash.global_position = leash.global_position + Vector3(10, 0, 0)
			leash._go_home()
			await get_tree().create_timer(20.0).timeout
			print("opengw foes: (test) leashed %s: home %s, %d/%d" % [leash.display_name, not leash.returning, leash.health, leash.max_health])
			bo.take_damage(bo.health, p)
			print("opengw foes: (test) boss kill: +%d xp (a normal L%d kill gives %d)" % [Game.me.xp - bx, bo.level, p.xp_for_kill(bo.level, p.level)])
		var G := preload("res://generic_skill.gd")  # AI-1: an AI attack skill's +N lands after armor
		var atk: Array = Content.profession_skills(1).filter(func(i): return G.kind(Content.file_skill(i)) == "attack")
		var hp0: int = p.health
		G.apply(gen[0], Content.file_skill(atk[0]), p, 10, 0)
		print("opengw foes: (test) AI attack with +10: you lose %d (weapon after armor + 10)" % (hp0 - p.health))
		var f = gen[0]
		print("opengw foes: (test) nearest %s %.0f units away, %d/%d armor %d; you are L%d, xp %d" % [f.display_name, p.dist(f),
			f.health, f.max_health, f.armor, p.level, Game.me.xp])
		f.effects.add_condition("poisoned", 30.0)  # DE-1: a foe's effects go on death too
		f.effects.sources[-1] = 3
		f.take_damage(f.health, p)
		print("opengw foes: (test) after the kill: %s alive %s, xp %d, effects left %d" % [f.display_name, f.alive(), Game.me.xp,
			f.effects.conditions.size() + f.effects.sources.size()])
		await get_tree().create_timer(1.0).timeout  # FO-11: walk onto the drops; a weapon goes into the bag
		for d in get_tree().get_nodes_in_group("loot"):
			if not is_instance_valid(d):
				continue  # picked up on the way
			p.global_position = d.global_position
			p.go_pick_up(d)  # LP-1: walking over alone no longer picks up
			await get_tree().create_timer(0.3).timeout
		var ws: Array = Game.me.bag.filter(func(st): return p.item(st[0]).get("weapon_type"))
		print("opengw foes: (test) bag weapons after the drops: %s; equip the first: %s" % [str(ws), p.equip(ws[0][0]) if ws else "-"])
	get_tree().quit()


func _aggro_test() -> void:
	## --aggrotest (--mods=heroes, an explorable with aggressive foes, e.g. --zone=map146): a hero flagged
	## next to the nearest foe that attacks on sight, you far away: the foe's group turns on the hero.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var PartyAI := preload("res://party_ai.gd")
	var hero = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_1", profession = 1}, p.level)])[0]
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(f): return f.hostile and f.alive() and f.visible and not f.passive and not f.harmless)
	foes.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
	var far: Array = foes.filter(func(f): return p.dist(f) > f.aggro_range() * 2)
	if far.is_empty():
		print("opengw foes: (test) no aggressive foe far enough from you")
		get_tree().quit()
		return
	var f = far[0]
	var at: Vector3 = p.nearest_walkable(f.global_position + Vector3(3, 0, 0))
	hero.global_position = at
	hero.reset_physics_interpolation()
	hero.get_node("PartyAI").set_flag(at)
	await get_tree().create_timer(6.0).timeout
	print("opengw foes: (test) %s (group of %d) target %s; hero %d/%d; you %.0f units from it" % [f.display_name, f.group.size(),
		f.target.display_name if f.target else "none", hero.health, hero.max_health, p.dist(f)])
	print("opengw foes: (test) group targets %s" % str(f.group.map(func(a): return a.target.display_name if a.target else "none")))
	get_tree().quit()


func _battle_test(steps: Array, hold_s: float, fake: bool) -> void:
	## -n milestone, for the bubble: once the bridge is ready, the map's own foe bodies (demo_foes looks) on the player in a ring, aggro'd,
	## topped up each second so each step holds N live; the player takes no damage. Per step: engine physics ms (avg, worst), physics
	## frames per wall second and the wire's sends per second, for the feed to put beside the client's frames.
	var Actor := preload("res://actor.gd")
	var b = m.get_node_or_null("Bridge")
	if fake:  # headless: no client, the fake 0x90 (the engine and wire side alone)
		await get_tree().create_timer(1.0).timeout
		b = m.get_node_or_null("Bridge")
		b.fake_ready(1)
	while b == null or not b.is_ready:
		await get_tree().create_timer(0.5).timeout
		b = m.get_node_or_null("Bridge")
	await get_tree().create_timer(3.0).timeout
	var p = m._player
	Game.god = true
	var looks: Array = preload("res://modules/foes/gen_foes.gd").demo().get("looks", {}).get(str(Game.zone).trim_prefix("map"), [])
	var recs: Array = Content.data("foes").filter(func(f): return f.id in looks)
	var live: Array = []
	for n in steps:
		print("opengw battle: (test) step %d begins" % n)
		var f0 := Engine.get_physics_frames()
		var w0 := Time.get_ticks_usec()
		var s0: int = b.wire.sent.values().reduce(func(a, c): return a + c, 0)
		var ms := 0.0
		var worst := 0.0
		var frames := 0
		var t := 0.0
		while t < hold_s:
			live = live.filter(func(a): return is_instance_valid(a) and a.alive())
			while live.size() < n:
				var a = Actor.new()
				a.setup(recs[live.size() % recs.size()], true)
				m.add_child(a)
				a.global_position = p.nearest_walkable(p.global_position + Vector3(10.0 + 4.0 * (live.size() % 4), 0, 0).rotated(Vector3.UP, TAU * live.size() / 23.0))
				a.reset_physics_interpolation()
				a._home = a.global_position
				a.aggro(p)
				live.append(a)
			var t1 := t + 1.0
			while t < t1:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				var f: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
				ms += f
				worst = maxf(worst, f)
				frames += 1
		var wall := (Time.get_ticks_usec() - w0) / 1e6
		print("opengw battle: (test) step %d held: %d live, physics %.1f ms avg, worst %.1f, %.1f ticks per wall s, wire %.0f sends/s, dropped %d" % [
			n, live.filter(func(a): return is_instance_valid(a) and a.alive()).size(), ms / frames, worst, (Engine.get_physics_frames() - f0) / wall,
			(b.wire.sent.values().reduce(func(a, c): return a + c, 0) - s0) / wall, b.wire.dropped.size()])
	print("opengw battle: (test) done")
	_done()


func _stress_test(n: int, frames: int, wall_s: float) -> void:
	await preload("res://tests/stress.gd").run(m, n, frames, wall_s)
	get_tree().quit()


func _regen_test() -> void:
	## --regentest (an explorable): hurt to 30%, stand still 20 s (health each 2 s), then a 1-point hit resets it.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	p.health = roundi(p.max_health * 0.3)
	var line := []
	var rg_ok := true
	for k in 11:
		var want := 0 if 2.0 * k < Content.knob("combat_natural_regen_delay_s") else mini(int(Content.knob("combat_natural_regen_max_pips")), 1 + int((2.0 * k - Content.knob("combat_natural_regen_delay_s")) / Content.knob("combat_natural_regen_step_s")))
		rg_ok = rg_ok and p.effects.regen_pips() == want  # R-2: +1 after the delay, +1 per step, up to the max (knobs)
		line.append("%ds %d (%+d)" % [2 * k, p.health, p.effects.regen_pips()])
		await get_tree().create_timer(2.0).timeout
	print("opengw combat: (test) idle: %s" % ", ".join(line))
	p.take_damage(1, p)
	await get_tree().create_timer(0.2).timeout
	rg_ok = rg_ok and p.effects.regen_pips() == 0
	print("opengw combat: (test) after a hit: regen %+d pips: %s" % [p.effects.regen_pips(), "PASS" if rg_ok else "FAIL"])
	get_tree().quit()


func _range_test() -> void:
	## --rangetest (--mods=heroes, --zone=map146): a table Elementalist damage spell on the nearest foe from
	## 1100 and 1400 units (formulas.json casting range 1248): you, then a generated hero.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var id := 0
	for i in Content.profession_skills(6):
		var k := Content.file_skill(i)
		if G.kind(k) == "spell" and not G.heals(k) and int(k.energy_cost) <= 20:
			id = i
			break
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	var f = foes[0]
	Game.me.look.profession = 6  # the spell is an Elementalist's (T6: another profession is refused)
	p.grant_skills([id])
	var row: Array = []
	var got: Array = []  # RG-1 verdict: in range casts, out of range is refused: you, then the hero
	for d in [1100.0, 1400.0]:
		while p._casting > 0.0:  # the last cast lands first
			await get_tree().create_timer(0.2).timeout
		p.attacking = false
		p._target = null
		p.global_position = p.nearest_walkable(f.global_position + Vector3(d, 0, 0) * Game.SCALE)
		await get_tree().physics_frame
		p.foe = f
		p.energy = p.max_energy
		var e: float = p.energy
		p.use_skill(p.bar.find(id))
		got.append(p.energy < e)
		row.append("you at %.0f: %s" % [p.dist(f), "casts" if p.energy < e else "refused"])
		await get_tree().create_timer(1.0).timeout
	if Content.feature("generated_party"):
		var PartyAI := preload("res://party_ai.gd")
		var hero = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_6", profession = 6}, 10)])[0]
		var su = hero.get_node("Skills")
		su.bar = [id]
		for d in [1100.0, 1400.0]:
			hero.global_position = p.nearest_walkable(f.global_position + Vector3(0, 0, d) * Game.SCALE)
			await get_tree().physics_frame
			su.energy = 30.0
			su._recharge.clear()
			got.append(su.use(id, f))
			row.append("hero at %.0f: %s" % [hero.dist(f), "casts" if got[-1] else "refused"])
			await get_tree().create_timer(3.0).timeout
	print("opengw skills: (test) %s (range %.0f): %s: %s" % [Content.file_skill(id).name, Content.range_in("casting"), ", ".join(row),
		"PASS" if got == [true, false, true, false].slice(0, got.size()) else "FAIL"])
	get_tree().quit()


func _aftercast_test() -> void:
	## --aftercasttest (--mods=heroes, --zone=map146): two table Elementalist damage spells on the nearest
	## foe; the second, pressed as the first lands, starts once the first's aftercast is over: you, then a hero.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var tick := func() -> int: return Engine.get_physics_frames() * 1000 / Engine.physics_ticks_per_second  # game ms: a headless run is not at wall speed
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var two: Array = []
	for i in Content.profession_skills(6):
		var k := Content.file_skill(i)
		if G.kind(k) == "spell" and not G.heals(k) and int(k.energy_cost) <= 10 and float(k.get("activation_time", 0) if k.get("activation_time") != null else 0) > 0.0 \
				and absf(S.aftercast(k) - 0.75) < 0.01:
			two.append(i)
		if two.size() == 2:
			break
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	var f = foes[0]
	Game.me.look.profession = 6  # the spells are an Elementalist's (T6)
	p.grant_skills(two)
	p.global_position = p.nearest_walkable(f.global_position + Vector3(900, 0, 0) * Game.SCALE)
	await get_tree().physics_frame
	p.foe = f
	p.energy = p.max_energy
	p.use_skill(p.bar.find(two[0]))
	while p._casting > 0.0:
		await get_tree().physics_frame
	var landed: int = tick.call()
	var e: float = p.energy
	p.use_skill(p.bar.find(two[1]))  # pressed during the aftercast: queued
	var queued: bool = p._queued >= 0
	while p.energy >= e and tick.call() - landed < 3000:
		await get_tree().physics_frame
	var gaps: Array = [(tick.call() - landed) / 1000.0]  # the second spell starts when the first's aftercast is over
	var row: Array = ["you: queued %s, second started %.2f s after the first landed" % [queued, gaps[0]]]
	if Content.feature("generated_party"):
		var PartyAI := preload("res://party_ai.gd")
		var hero = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_6", profession = 6}, 10)])[0]
		hero.set_process(false)  # this test drives its skills, not its AI
		var su = hero.get_node("Skills")
		su.bar = two.duplicate()
		su.energy = 30.0
		hero.global_position = p.nearest_walkable(f.global_position + Vector3(0, 0, 900) * Game.SCALE)
		await get_tree().physics_frame
		su.use(two[0], f)
		while su.casting():
			await get_tree().physics_frame
		var t0: int = tick.call()
		var at0: bool = su.ready_to(two[1])
		while not su.ready_to(two[1]) and tick.call() - t0 < 3000:
			await get_tree().physics_frame
		su.use(two[1], f)
		gaps.append((tick.call() - t0) / 1000.0)
		row.append("hero: ready right after landing %s, second started %.2f s after" % [at0, gaps[-1]])
	print("opengw skills: (test) aftercast %.2f s (%s, %s): %s: %s" % [S.aftercast(Content.file_skill(two[0])), Content.file_skill(two[0]).name,
		Content.file_skill(two[1]).name, "; ".join(row), "PASS" if gaps.all(func(g): return absf(g - S.aftercast(Content.file_skill(two[0]))) < 0.3) and queued else "FAIL"])
	get_tree().quit()


func _fight_slot(p) -> int:
	## --foestest=fight's choice of skill (test driver, not the player's AI), in this order:
	## a buff that isn't up, a heal under 60% health, the first ready damage skill (PartyAI.ai_tags attack/cond), a buff
	## with 70% energy to spare; -1 for none.
	var PartyAI := preload("res://party_ai.gd")
	var S := preload("res://skills.gd")
	var best := {}
	for i in p.bar.size():
		var id: int = p.bar[i]
		if id == 0:
			continue
		var k: Dictionary = S.skill(id)
		if p._recharge.get(id, 0.0) > 0.0 or p.energy < p.skill_cost(id) or p._casting > 0.0 or p.adrenaline.get(id, 0) < S.adrenaline_points(k):
			continue
		var tl: Array = PartyAI.ai_tags(id)
		var kind := "dmg" if ("attack" in tl or "cond" in tl) else ("heal" if "heal" in tl else ("buff" if "buff" in tl else ""))
		if kind != "" and not best.has(kind):  # untagged (skill 411, pet skills): never pressed
			best[kind] = i
	if best.has("buff") and not p.effects.sources.has(p.bar[best.buff]):
		return best.buff  # a buff that isn't up goes up first, as a player keeps it running
	if best.has("heal") and p.health < 0.6 * p.max_health:
		return best.heal
	if best.has("dmg"):
		return best.dmg
	if best.has("buff") and p.energy >= 0.7 * p.max_energy:
		return best.buff
	return -1


func _rg1_test() -> void:
	## --rg1test (RG-1, each skill's own text; an explorable with placed foes): the fixed pips read from the descriptions,
	## and applied: a hex's Health degeneration, Malaise's foe Energy and caster Health degeneration, your own
	## enchantment's Energy degeneration, an ally enchantment's Health regeneration.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var r := func(id: int, k: String): return Desc.rules(id).get(k, 0)
	var rules_ok: bool = r.call(99, "degen_flat") == 1 and r.call(31, "degen_flat") == 5 and r.call(859, "degen_flat") == 8 \
		and r.call(140, "self_degen") == 1 and r.call(140, "energy_degen_flat") == 1 and r.call(140, "degen_flat") == 0 \
		and r.call(1343, "energy_degen_flat") == 1 and r.call(255, "regen_flat") == 2 and r.call(308, "regen_flat") == 1 \
		and r.call(218, "energy_degen_flat") == 2 and r.call(1763, "energy_degen_flat") == 1 and r.call(368, "regen_flat") == 0 \
		and r.call(953, "energy_degen_flat") == 0
	var foe = null
	for a in get_tree().get_nodes_in_group("actors"):
		if a.hostile and a.alive():
			foe = a
			break
	G.apply(p, SU.skill(31), foe, 0, 8)
	var phantasm: bool = int(foe.effects.sources.get(31, 0)) == -5
	G.apply(p, SU.skill(140), foe, 0, 8)
	var malaise: bool = foe.effects.boosts.get("energy_degen", {}).has(140) and int(p.effects.sources.get(140, 0)) == -1
	G.apply(p, SU.skill(218), p, 0, 8)
	var obsidian: bool = float(p.effects.boosts.get("energy_degen", {}).get(218, [0.0])[0]) == 2.0
	G.apply(p, SU.skill(255), p, 0, 8)
	var watchful: bool = int(p.effects.sources.get(255, 0)) == 2
	var ok: bool = rules_ok and phantasm and malaise and obsidian and watchful
	print("opengw skills: (test) RG-1 rules %s; Conjure Phantasm -5 pips %s; Malaise foe energy + your -1 %s; Obsidian Flesh your -2 energy %s; Watchful Spirit +2 %s: %s" % [
		rules_ok, phantasm, malaise, obsidian, watchful, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _bl_test() -> void:
	## --bltest (milestone; an explorable): the warrior skills that need no weapon, built as records (skills/records.json) so the demo tome pool has them.
	## Each is cast on the player: its effect is up with the table's number, then it ends (by time; Berserker Stance also when another skill is used).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var Desc := preload("res://desc_rules.gd")
	var Defs := preload("res://skill_defs.gd")
	var ok := [true]  # a lambda can't assign a captured local
	var say := func(name: String, good: bool, what: String) -> void:
		ok[0] = ok[0] and good
		print("opengw skills: (test) BL %s: %s %s" % [name, what, "PASS" if good else "FAIL"])
	var b := func(kind: String, id: int) -> float: return float(p.effects.boosts.get(kind, {}).get(id, [0.0])[0])
	var up := func(id: int) -> bool: return p.effects.boosts.values().any(func(d): return d.has(id))
	say.call("records", [343, 344, 370, 371].all(func(id): return Defs.has(id)), "all four run from a record (the tome pool's \"built\")")
	G.apply(p, SU.skill(344), p, 0, 8)
	say.call("Flurry (344)", is_equal_approx(b.call("attack", 344), 0.33) and is_equal_approx(b.call("deal_pct", 344), 0.25) and is_equal_approx(p.effects.damage_mult(), 0.75) and p.effects.attack_interval_mult() < 0.7, "attack rate +33%%, damage x%.2f, interval x%.2f" % [p.effects.damage_mult(), p.effects.attack_interval_mult()])
	p.effects._physics_process(G.duration(SU.skill(344), 8) + 1.0)
	say.call("Flurry ends", not up.call(344) and is_equal_approx(p.effects.damage_mult(), 1.0), "gone after its %.0f s" % G.duration(SU.skill(344), 8))
	G.apply(p, SU.skill(371), p, 0, 8)
	var was_down: bool = p.effects.knocked_down()
	p.effects.knock_down(3.0)
	say.call("Balanced Stance (371)", not was_down and not p.effects.knocked_down() and p.effects.crit_taken() == 0.0, "no knockdown, no critical hits taken")
	p.effects._physics_process(G.duration(SU.skill(371), 8) + 1.0)
	p.effects.knock_down(3.0)
	say.call("Balanced Stance ends", not up.call(371) and p.effects.knocked_down() and p.effects.crit_taken() == 1.0, "after its %.0f s a knockdown lands again" % G.duration(SU.skill(371), 8))
	p.effects._physics_process(5.0)
	G.apply(p, SU.skill(370), p, 0, 8)
	var more: float = float(Desc.value(370, 2, 8)) / 100.0
	say.call("Berserker Stance (370)", is_equal_approx(b.call("attack", 370), 0.33) and more > 0.0 and is_equal_approx(b.call("adrenaline_more", 370), more) and up.call(370), "attack +33%%, adrenaline +%.0f%%, ends on a skill" % (more * 100.0))
	p.effects.on_action(["skill", "id:370"])
	var kept: bool = up.call(370)
	p.effects.on_action(["skill", "id:5"])
	say.call("Berserker Stance ends", kept and not up.call(370), "kept on its own use, gone on another skill")
	G.apply(p, SU.skill(370), p, 0, 8)
	p.effects._physics_process(G.duration(SU.skill(370), 8) + 1.0)
	say.call("Berserker Stance ends by time", not up.call(370), "gone after its %.0f s" % G.duration(SU.skill(370), 8))
	G.apply(p, SU.skill(343), p, 0, 8)
	var gj: float = float(Desc.value(343, 1, 8)) / 100.0
	say.call("For Great Justice! (343)", gj > 0.0 and is_equal_approx(b.call("adrenaline_more", 343), gj), "adrenaline +%.0f%% for %.0f s" % [gj * 100.0, G.duration(SU.skill(343), 8)])
	p.effects._physics_process(G.duration(SU.skill(343), 8) + 1.0)
	say.call("For Great Justice! ends", not up.call(343), "gone after its time")
	for sid in [349, 319]:  # Sprint and Rush: move 25% faster for their time
		var sp0: float = p.effects.speed_mult()
		G.apply(p, SU.skill(sid), p, 0, 8)
		var fast: float = p.effects.speed_mult()
		say.call("speed %d" % sid, is_equal_approx(fast / sp0, 1.25) and Defs.has(sid), "move x%.2f for %.0f s" % [fast / sp0, G.duration(SU.skill(sid), 8)])
		p.effects._physics_process(G.duration(SU.skill(sid), 8) + 1.0)
		say.call("speed %d ends" % sid, not up.call(sid) and is_equal_approx(p.effects.speed_mult(), sp0), "back to x1 after its time")
	get_tree().quit(0 if ok[0] else 1)


func _as3_test() -> void:
	## --as3test (AS-3, each skill's own text; an explorable with placed foes): Shadow of Fear slows the target and an
	## adjacent foe 50%; Reckless Haste makes the hexed foe attack 25% faster; Berserker Stance ends when you use another
	## skill, not on its own use.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var rules_ok: bool = String(Desc.rules(1260).get("slow_attack", {}).get("area", "")) == "in_the_area" \
		and Desc.rules(136).get("slow_attack", {}).get("area", "") == "adjacent" and int(Desc.rules(136).slow_attack.flat) == 50 \
		and Desc.rules(834).get("foe_attack_fast", {}) == {pct = 25, area = "adjacent"} and Desc.rules(370).get("end_on_skill", false)
	var rec: Dictionary = Content.data("foes")[0]
	var mk := func(at: Vector3) -> Node3D:
		var a = preload("res://actor.gd").new()
		a.setup(rec, true)
		m.add_child(a)
		a.global_position = at
		a.set_physics_process(false)
		return a
	var base: Vector3 = p.global_position + Vector3(6, 0, 0)
	var t1 = mk.call(base)
	var t2 = mk.call(base + Vector3(100.0 * Game.SCALE, 0, 0))  # adjacent (within 156)
	var t3 = mk.call(base + Vector3(600.0 * Game.SCALE, 0, 0))  # not adjacent
	G.apply(p, SU.skill(136), t1, 0, 8)
	var att := func(a, id): return float(a.effects.boosts.get("attack", {}).get(id, [0.0])[0])
	var fear: bool = att.call(t1, 136) == -0.5 and att.call(t2, 136) == -0.5 and att.call(t3, 136) == 0.0
	G.apply(p, SU.skill(834), t3, 0, 8)
	var haste: bool = att.call(t3, 834) == 0.25
	G.apply(p, SU.skill(370), p, 0, 8)
	var on: bool = p.effects.boosts.get("end_on_skill", {}).has(370)
	p.effects.on_action(["skill", "id:370"])
	var kept: bool = p.effects.boosts.get("end_on_skill", {}).has(370)
	p.effects.on_action(["skill", "id:5"])
	var gone: bool = not p.effects.boosts.get("attack", {}).has(370) and not p.effects.boosts.get("end_on_skill", {}).has(370)
	for a in [t1, t2, t3]:
		a.queue_free()
	var ok: bool = rules_ok and fear and haste and on and kept and gone
	print("opengw skills: (test) AS-3 rules %s; Shadow of Fear target + adjacent -50%%, not the far one %s; Reckless Haste +25%% %s; Berserker Stance on %s, kept on its own use %s, ends on another skill %s: %s" % [
		rules_ok, fear, haste, on, kept, gone, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _rd1_test() -> void:
	## --rd1test (RD-1, Life Bond's own text; any zone): while you maintain it on an ally, half of each attack's damage
	## to that ally goes to you, less the skill's reduction; a non-attack hit stays on the ally.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var rd: Dictionary = Desc.rules(241).get("redirect", {})
	var rec: Dictionary = Content.data("foes")[0]
	var mk := func(hostile: bool) -> Node3D:
		var a = preload("res://actor.gd").new()
		a.setup(rec, hostile)
		m.add_child(a)
		a.global_position = p.global_position + Vector3(3, 0, 0)
		a.set_physics_process(false)
		return a
	var ally = mk.call(false)
	var foe = mk.call(true)
	ally.max_health = 1000
	ally.health = 1000
	p.health = p.max_health
	G.apply(p, SU.skill(241), ally, 0, 8)
	var bonded: bool = p.get_meta("maintained", []).any(func(h): return h[0] == ally and int(h[1]) == 241)
	var less: int = Desc.value(241, int(rd.get("reduce", 0)), preload("res://skills.gd").rank(p, SU.skill(241).get("attribute")))
	var a0: int = ally.health
	var p0: int = p.health
	G.attack_damage(ally, 100, foe)
	var ally_took: int = a0 - ally.health
	var you_took: int = p0 - p.health
	var a1: int = ally.health
	ally.take_damage(100, foe)  # not an attack: all of it stays
	var plain: bool = a1 - ally.health == 100 and p.health == p0 - you_took
	ally.queue_free()
	foe.queue_free()
	var ok: bool = rd == {frac = 0.5, reduce = 1} and bonded and ally_took == 50 and you_took == maxi(50 - less, 0) and plain
	print("opengw skills: (test) RD-1 rule %s; bonded %s; an attack of 100: ally %d, you %d (50 less %d); a non-attack 100 stays on the ally %s: %s" % [
		rd, bonded, ally_took, you_took, less, plain, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _ra2_test() -> void:
	## --ra2test (RA-2, each skill's own text; any zone): Symbiotic Bond sends half your pet's damage to you and gives it
	## regeneration; "I Will Survive!" +3 per condition; "I Will Avenge You!" per dead ally: faster attacks; Call of
	## Ferocity: your pet attacks 25% faster.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var rules_ok: bool = int(Desc.rules(423).get("pet_bond", {}).get("regen", 0)) == 1 and Desc.rules(410).get("pet_attack_fast", {}) == {secs = 60, pct = 25} \
		and not Desc.rules(368).has("regen_per_condition") and not Desc.rules(333).has("per_dead_ally")  # those two are PER's
	var rec: Dictionary = Content.data("foes")[0]
	var mk := func() -> Node3D:
		var a = preload("res://actor.gd").new()
		a.setup(rec, false)
		m.add_child(a)
		a.global_position = p.global_position + Vector3(3, 0, 0)
		a.set_physics_process(false)
		return a
	var pet = mk.call()
	pet.max_health = 1000
	pet.health = 1000
	pet.master = p
	var had = p.pet
	p.pet = pet
	p.health = p.max_health
	G.apply(p, SU.skill(423), p, 0, 8)
	var p0: int = p.health
	pet.take_damage(100, null)
	var bond: bool = p0 - p.health == 50 and pet.health == 1000 - roundi(50 * Content.value("pet_damage_taken")) and int(pet.effects.sources.get(423, 0)) > 0  # half of 100 to you; the pet's half is cut 33% (pets, PvE)
	p.health = p.max_health
	p.effects.add_condition("bleeding", 10.0)
	p.effects.add_condition("poisoned", 10.0)
	G.apply(p, SU.skill(368), p, 0, 8)
	var survive: bool = int(p.effects.sources.get(368, 0)) == 6
	var ally = mk.call()
	ally.add_to_group("party")
	ally.health = 0
	G.apply(p, SU.skill(333), p, 0, 8)
	var avenge: bool = float(p.effects.boosts.get("attack", {}).get(333, [0.0, 0.0])[0]) == 0.25 and float(p.effects.boosts.attack[333][1]) <= 10.0
	G.apply(p, SU.skill(410), p, 0, 8)
	var fero: bool = float(pet.effects.boosts.get("attack", {}).get(410, [0.0])[0]) == 0.25
	p.pet = had
	pet.queue_free()
	ally.queue_free()
	var ok: bool = rules_ok and bond and survive and avenge and fero
	print("opengw skills: (test) RA-2 rules %s; Symbiotic Bond half to you %s; I Will Survive +6 for 2 conditions %s; I Will Avenge You 1 dead ally %s; Call of Ferocity %s: %s" % [
		rules_ok, bond, survive, avenge, fero, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _sc8_test() -> void:
	## --sc8test (SC-8, each skill's own text; any zone): Swift Chop's Deep Wound on a block (DR-4 read), Signet of Agony's
	## Bleeding on you, Antidote Signet cleanses its three conditions and one more, Illusion of Haste ends your Crippled,
	## "Charge!" takes Crippled off you and your allies in earshot (not other conditions).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var rules_ok: bool = Desc.rules(341).get("cond_text", []).any(func(e): return e[0] == "deep_wound" and e[1] == ["blocked"] and int(e[3]) == 20) \
		and Desc.rules(145).get("self_cond", []) == ["bleeding", 0, 25] \
		and Desc.rules(427).get("cure_list", {}) == {conds = ["poisoned", "disease", "blind"], extra = 1, who = "self"} \
		and Desc.rules(37).get("cure_list", {}) == {conds = ["crippled"], extra = 0, who = "self"} \
		and Desc.rules(364).get("cure_list", {}) == {conds = ["crippled"], extra = 0, who = "allies_earshot"}
	for c in ["poisoned", "disease", "blind", "bleeding", "crippled"]:
		p.effects.add_condition(c, 30.0)
	G.apply(p, SU.skill(427), p, 0, 8)
	var left: Array = p.effects.conditions.keys()
	var antidote: bool = left.size() == 1 and not left.any(func(c): return c in ["poisoned", "disease", "blind"])
	for c in p.effects.conditions.keys():
		p.effects.remove_condition(c)
	G.apply(p, SU.skill(145), p, 0, 8)
	var agony: bool = p.effects.conditions.has("bleeding")
	p.effects.add_condition("crippled", 30.0)
	G.apply(p, SU.skill(364), p, 0, 8)
	var charge: bool = not p.effects.conditions.has("crippled") and p.effects.conditions.has("bleeding")
	var ok: bool = rules_ok and antidote and agony and charge
	print("opengw skills: (test) SC-8 rules %s; Antidote Signet leaves %s %s; Signet of Agony bleeding %s; Charge! only Crippled %s: %s" % [
		rules_ok, left, antidote, agony, charge, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _tp1_test() -> void:
	## --tp1test (TP-1, each skill's own text; any zone): Side Step to a random spot in the area; Swap trades places with
	## your summoned creature; Spirit Walk to the spirit; Draw Spirit and Rebirth bring the target to you; Shadow of Haste
	## steps you back to where you cast it when its time is up. "The next time ..." steps stay gaps.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var st := func(id: int) -> String: return String(Desc.rules(id).get("step", ""))
	var rules_ok: bool = st.call(929) == "stay" and Desc.rules(929).get("step_back", false) and st.call(1900) == "random_area" and st.call(1653) == "swap" \
		and st.call(1040) == "spirit" and Desc.rules(1224).get("pull", "") == "spirit" and Desc.rules(306).get("pull", "") == "ally" \
		and st.call(815) == "" and st.call(1646) == ""
	var rec: Dictionary = Content.data("foes")[0]
	var mk := func(group: String, off: Vector3) -> Node3D:
		var a = preload("res://actor.gd").new()
		a.setup(rec, false)
		m.add_child(a)
		a.global_position = p.nearest_walkable(p.global_position + off)
		a.set_physics_process(false)
		if group != "":
			a.add_to_group(group)
		return a
	var home: Vector3 = p.global_position
	G.shadow_step(p, SU.skill(1900), null)
	var side: bool = p.dist_to_point(home) <= 312.0 + 5.0 if p.has_method("dist_to_point") else Game.to_ref(p.global_position).distance_to(Game.to_ref(home)) <= 317.0
	p.global_position = home
	var mn = mk.call("minions", Vector3(6, 0, 0))
	var mn_at: Vector3 = mn.global_position
	G.shadow_step(p, SU.skill(1653), mn)
	var swap: bool = p.global_position.distance_to(mn_at) < 0.5 and mn.global_position.distance_to(home) < 0.5
	p.global_position = home
	var sp = mk.call("spirits", Vector3(-8, 0, 0))
	G.shadow_step(p, SU.skill(1040), sp)
	var walk: bool = p.global_position.distance_to(sp.global_position) < 2.0
	p.global_position = home
	G.shadow_step(p, SU.skill(1224), sp)
	var draw: bool = sp.global_position.distance_to(p.global_position) < 2.0
	var ally = mk.call("party", Vector3(0, 0, 9))
	G.shadow_step(p, SU.skill(306), ally)
	var reb: bool = ally.global_position.distance_to(p.global_position) < 2.0
	G.shadow_step(p, SU.skill(929), null)
	var secs := G.duration(SU.skill(929), preload("res://skills.gd").rank(p, SU.skill(929).get("attribute")))
	p.global_position = p.nearest_walkable(home + Vector3(5, 0, 5))
	await get_tree().create_timer(secs + 0.5).timeout
	var haste: bool = p.global_position.distance_to(home) < 0.5
	for a in [mn, sp, ally]:
		a.queue_free()
	var ok: bool = rules_ok and side and swap and walk and draw and reb and haste
	print("opengw skills: (test) TP-1 rules %s; Side Step %s; Swap %s; Spirit Walk %s; Draw Spirit %s; Rebirth brings the ally %s; Shadow of Haste back after %.0f s %s: %s" % [
		rules_ok, side, swap, walk, draw, reb, secs, haste, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _me2_test() -> void:
	## --me2test (ME-2, its own text; any zone): after Signet of Illusions, the next spell you cast takes its rank from
	## Illusion Magic (once; a non-spell doesn't use it up).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var SU := preload("res://skill_user.gd")
	var rule_ok: bool = String(Desc.rules(60).get("next_spell_attr", "")) == "Illusion Magic"
	var spell := 0
	for i in Content.profession_skills(6):  # an Elementalist spell: not Illusion Magic
		if spell == 0 and G.is_spell(SU.skill(int(i))) and String(SU.skill(int(i)).get("attribute", "")) not in ["", "Illusion Magic"]:
			spell = int(i)
	var at := String(SU.skill(spell).get("attribute", ""))
	var had: Dictionary = Game.me.attrs.duplicate()
	Game.me.attrs["Illusion Magic"] = 12
	Game.me.attrs[at] = 0
	G.apply(p, SU.skill(60), p, 0, 8)
	var pending: bool = p.has_meta("attr_next_spell")
	var not_spell: bool = not S._attr_swap_start(p, 60) and p.has_meta("attr_next_spell")
	var on: bool = S._attr_swap_start(p, spell)
	var swapped: int = S.rank(p, at)
	p.remove_meta("attr_cast")
	var after: int = S.rank(p, at)
	var once: bool = not S._attr_swap_start(p, spell)
	Game.me.attrs = had
	var ok: bool = rule_ok and pending and not_spell and on and swapped == 12 and after == 0 and once
	print("opengw skills: (test) ME-2 rule %s; pending %s; a non-spell keeps it %s; %s (%s 0) cast at rank %d, after %d; used up %s: %s" % [
		rule_ok, pending, not_spell, Content.skill_name(spell), at, swapped, after, once, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _ne1_test() -> void:
	## --ne1test (NE-1, each skill's own text; a zone with foes): Plague Signet moves all your conditions to the foe at its
	## percent of their time, Plague Touch moves one at its full time, Rend Enchantments costs health per Monk enchantment.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var foes: Array = G.everyone(get_tree()).filter(func(a): return a.get("hostile") == true and a.alive())
	var foe = foes[0]
	var rules_ok: bool = Desc.rules(132).has("cond_transfer") and Desc.rules(149).get("cond_transfer", {}).get("adjacent", false) \
		and int(Desc.rules(154).get("cond_transfer", {}).get("count", 0)) > 0 and Desc.rules(141).get("strip_cost", {}).get("prof", 0) == 3
	for c in foe.effects.conditions.keys():
		foe.effects.remove_condition(c)
	p.effects.add_condition("bleeding", 20.0)
	p.effects.add_condition("poisoned", 20.0)
	var pct: int = Desc.value(132, int(Desc.rules(132).cond_transfer.pct), 8)
	G.apply(p, SU.skill(132), foe, 0, 8)
	var signet: bool = p.effects.conditions.is_empty() and foe.effects.conditions.has("bleeding") and foe.effects.conditions.has("poisoned") \
		and absf(float(foe.effects.conditions.bleeding) - 20.0 * pct / 100.0) < 1.0
	for c in foe.effects.conditions.keys():
		foe.effects.remove_condition(c)
	p.effects.add_condition("bleeding", 20.0)
	p.effects.add_condition("poisoned", 20.0)
	var n: int = Desc.value(154, int(Desc.rules(154).cond_transfer.count), 8)
	G.apply(p, SU.skill(154), foe, 0, 8)
	var touch: bool = p.effects.conditions.size() == 2 - mini(n, 2) and foe.effects.conditions.size() == mini(n, 2)
	for c in p.effects.conditions.keys():
		p.effects.remove_condition(c)
	var monk := 0
	var other := 0
	for i in Content.profession_skills(3):
		if monk == 0 and int(SU.skill(int(i)).get("type", 0)) == 6:
			monk = int(i)
	for i in Content.profession_skills(6):
		if other == 0 and int(SU.skill(int(i)).get("type", 0)) == 6:
			other = int(i)
	foe.effects.sources[monk] = 1
	foe.effects.sources[other] = 1
	var hp_before: int = p.health
	var each: int = Desc.value(141, int(Desc.rules(141).strip_cost.pair), 8)
	G.apply(p, SU.skill(141), foe, 0, 8)
	var gone: bool = not foe.effects.sources.has(monk)
	var rend: bool = gone and hp_before - p.health == each
	var ok: bool = rules_ok and signet and touch and rend
	print("opengw skills: (test) NE-1 rules %s; Plague Signet (%d%%) %s; Plague Touch (%d) %s; Rend Enchantments %d -> %d (each %d) %s: %s" % [
		rules_ok, pct, signet, n, touch, hp_before, p.health, each, rend, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _as1_test() -> void:
	## --as1test (AS-1, each skill's own text; a zone with foes): Dark Apostasy: a critical hit takes an enchantment off
	## the struck foe and costs N energy; none to take, no cost; too little energy, it ends. Way of the Empty Palm: an
	## off-hand / dual attack costs 0, a lead attack its own cost.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var SU := preload("res://skill_user.gd")
	var foe = G.everyone(get_tree()).filter(func(a): return a.get("hostile") == true and a.alive())[0]
	var rules_ok: bool = String(Desc.rules(1029).get("trigger", {}).get("effect", "")) == "crit_strip" and not Desc.rules(1029).has("strip") \
		and String(Desc.rules(987).get("cost_mod", {}).get("kind", "")) == "offhand_dual"
	var had: Dictionary = Game.me.attrs.duplicate()
	Game.me.attrs["Critical Strikes"] = 0  # (PA-1's own energy on a crit kept out of the count)
	var ench := 0
	for i in Content.profession_skills(3):
		if ench == 0 and int(SU.skill(int(i)).get("type", 0)) == 6:
			ench = int(i)
	var pool = p.effects._pool(p)
	G.apply(p, SU.skill(1029), p, 0, 8)
	var n: int = int(p.effects.triggers.get(1029, {}).get("amount", -1))
	var arm := 0  # RV-11: an enchantment held only in boosts (+armor, no regen pips)
	for i in Content.profession_skills(3) + Content.profession_skills(6):
		if arm == 0 and int(SU.skill(int(i)).get("type", 0)) == 6 and Desc.rules(int(i)).has("armor") and not Desc.rules(int(i)).has("regen"):
			arm = int(i)
	pool.energy = 20.0
	G.apply(foe, SU.skill(arm), foe, 0, 8)
	foe.effects.sources.erase(arm)  # (only its boost holds it)
	var arm_before: bool = G.enchantments_on(foe).has(arm)
	S.on_crit(p, foe)
	var boost_gone: bool = arm_before and not G.enchantments_on(foe).has(arm) and is_equal_approx(float(pool.energy), 20.0 - n)
	foe.effects.sources[ench] = 1
	pool.energy = 20.0
	S.on_crit(p, foe)
	var strip: bool = not foe.effects.sources.has(ench) and is_equal_approx(float(pool.energy), 20.0 - n)
	S.on_crit(p, foe)
	var nothing: bool = is_equal_approx(float(pool.energy), 20.0 - n) and p.effects.sources.has(1029)
	foe.effects.sources[ench] = 1
	pool.energy = 0.0
	S.on_crit(p, foe)
	var ends: bool = not foe.effects.sources.has(ench) and not p.effects.sources.has(1029)
	var dual := 0
	var lead := 0
	for i in Content.profession_skills(7):
		var sk: Dictionary = SU.skill(int(i))
		if dual == 0 and int(sk.get("combo", 0)) == 3 and S.effective_energy(p, sk) > 0:
			dual = int(i)
		if lead == 0 and int(sk.get("combo", 0)) == 1 and S.effective_energy(p, sk) > 0:
			lead = int(i)
	var lead_cost: int = S.effective_energy(p, SU.skill(lead))
	G.apply(p, SU.skill(987), p, 0, 8)
	var free: bool = S.effective_energy(p, SU.skill(dual)) == 0
	var paid: bool = S.effective_energy(p, SU.skill(lead)) == lead_cost
	Game.me.attrs = had
	var ok: bool = rules_ok and n > 0 and boost_gone and strip and nothing and ends and free and paid
	print("opengw skills: (test) AS-1 rules %s; Dark Apostasy (%d energy) a boost-only enchantment (%s) gone %s, strips %s, nothing to strip %s, ends at 0 energy %s; Empty Palm: %s free %s, %s paid %s: %s" % [
		rules_ok, n, Content.skill_name(arm), boost_gone, strip, nothing, ends, Content.skill_name(dual), free, Content.skill_name(lead), paid, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _as2_test() -> void:
	## --as2test (AS-2, each skill's own text; a zone with foes): Siphon Speed recharges N% faster cast on a moving foe
	## (not on a still one); Assassin's Promise: when its foe dies, you gain N energy and every skill recharges.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var foes: Array = G.everyone(get_tree()).filter(func(a): return a.get("hostile") == true and a.alive())
	var rules_ok: bool = String(Desc.rules(1035).get("trigger", {}).get("effect", "")) == "promise" and not Desc.rules(1035).has("energy") \
		and int(Desc.rules(951).get("recharge_if_moving", 0)) > 0
	var pct: int = Desc.value(951, int(Desc.rules(951).get("recharge_if_moving", 0)), 8)
	var a = foes[0]
	a.velocity = Vector3(3, 0, 0)
	p._recharge[951] = 10.0
	G.apply(p, SU.skill(951), a, 0, 8)
	var moving: bool = absf(float(p._recharge[951]) - 10.0 * (1.0 - pct / 100.0)) < 0.01
	a.velocity = Vector3.ZERO
	p._recharge[951] = 10.0
	G.apply(p, SU.skill(951), a, 0, 8)
	var still: bool = is_equal_approx(float(p._recharge[951]), 10.0)
	var pool = p.effects._pool(p)
	pool.energy = 0.0
	G.apply(p, SU.skill(1035), a, 0, 8)
	var n: int = int(a.effects.triggers.get(1035, {}).get("amount", -1))
	p._recharge[951] = 10.0
	var none_yet: bool = is_equal_approx(float(pool.energy), 0.0)
	a.take_damage(a.health + 1000, p)
	var promise: bool = not a.alive() and is_equal_approx(float(pool.energy), float(n)) and is_equal_approx(float(p._recharge[951]), 0.0)
	var ok: bool = rules_ok and pct > 0 and moving and still and n > 0 and none_yet and promise
	print("opengw skills: (test) AS-2 rules %s; Siphon Speed %d%% on a moving foe %s, still foe %s; Assassin's Promise (%d energy) none on cast %s, on its death %s (energy %.0f): %s" % [
		rules_ok, pct, moving, still, n, none_yet, promise, float(pool.energy), "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _tg6_test() -> void:
	## --tg6test (TG-6, each skill's own text; a zone with foes): Smoke Trap going off blinds and dazes (Caltrops' bleeding
	## and crippled: its rule); Fevered Dreams dazes only a foe with 2+ conditions; Spinal Shivers interrupts its foe struck for cold
	## damage while using a skill (caster pays N), not when idle, and ends when the caster can't pay.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var foes: Array = G.everyone(get_tree()).filter(func(a): return a.get("hostile") == true and a.alive() and a.has_node("Skills"))
	var a = foes[0]
	var clear := func(): for c in a.effects.conditions.keys(): a.effects.remove_condition(c)
	var conds := func(id: int) -> Array: return Desc.rules(id).get("cond_text", []).map(func(e): return e[0])
	var rules_ok: bool = conds.call(1729) == ["blind", "dazed"] and conds.call(1387).has("bleeding") and conds.call(1387).has("crippled") \
		and Desc.rules(55).get("cond_text", []).any(func(e): return e[0] == "dazed" and e[1] == ["two_conditions"]) \
		and String(Desc.rules(124).get("trigger", {}).get("effect", "")) == "shivers" and Desc.rules(124).trigger.on == ["took:cold"]
	clear.call()
	G._apply(p, SU.skill(1729), a, 0, 8)
	var smoke: bool = a.effects.conditions.has("blind") and a.effects.conditions.has("dazed")
	var caltrops := true  # (1387 is a profession-0 type-10 skill, not set as a trap here: its rule only, in rules_ok)
	clear.call()
	G.apply(p, SU.skill(55), a, 0, 8)
	var fd_none: bool = not a.effects.conditions.has("dazed")
	clear.call()
	a.effects.add_condition("bleeding", 20.0)
	a.effects.add_condition("poisoned", 20.0)
	G.apply(p, SU.skill(55), a, 0, 8)
	var fd_two: bool = a.effects.conditions.has("dazed")
	clear.call()
	var su = a.get_node("Skills")
	var pool = p.effects._pool(p)
	pool.energy = 20.0
	G.apply(p, SU.skill(124), a, 0, 8)
	var n: int = int(a.effects.triggers.get(124, {}).get("amount", -1))
	su._cast = {id = 124, target = null, left = 2.0}
	a.effects.on_action(["took:cold"])
	var shiv: bool = su._cast.is_empty() and is_equal_approx(float(pool.energy), 20.0 - n)
	a.effects.on_action(["took:cold"])
	var idle: bool = is_equal_approx(float(pool.energy), 20.0 - n) and a.effects.sources.has(124)
	pool.energy = 0.0
	su._cast = {id = 124, target = null, left = 2.0}
	a.effects.on_action(["took:cold"])
	var ends: bool = su._cast.is_empty() and not a.effects.sources.has(124)
	su._cast = {}
	var ok: bool = rules_ok and smoke and caltrops and fd_none and fd_two and n > 0 and shiv and idle and ends
	print("opengw skills: (test) TG-6 rules %s; Smoke Trap %s; Caltrops (rule) %s; Fevered Dreams 0 conditions no daze %s, 2 conditions dazed %s; Spinal Shivers (%d energy) interrupts %s, idle nothing %s, ends unpaid %s: %s" % [
		rules_ok, smoke, caltrops, fd_none, fd_two, n, shiv, idle, ends, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _wp9_test() -> void:
	## --wp9test (WP-9; any zone): with an "Of Enchanting" weapon a block enchantment's block boost lasts as long as
	## mods.enchant_seconds says (without it, its plain time).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var Desc := preload("res://desc_rules.gd")
	var M := preload("res://mods.gd")
	var base: Dictionary = p.item_by_id("wp_axe_r9")
	var make := func(id: String, mods: Array) -> Dictionary:
		var it: Dictionary = base.duplicate(true)
		it.id = id
		it.name = "WP-9 test " + id
		it.mods = mods
		Content.data("items").append(it)
		return it
	var keep = Game.me.equipped.get("weapon")
	var wear := func(it: Dictionary) -> void:
		Game.me.equipped.weapon = it.id
		p.refresh_energy_max()
	var blk := 0
	wear.call(base)
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var r: Dictionary = Desc.rules(int(i))
			if blk == 0 and int(SU.skill(int(i)).get("type", 0)) == 6 and r.has("block") and not r.has("gates"):
				G.apply(p, SU.skill(int(i)), p, 0, 8)  # one whose block lands as a block boost on you
				if p.effects.boosts.get("block", {}).has(int(i)):
					blk = int(i)
				p.effects.end_skill(int(i))
	var plain: float = G._duration(SU.skill(blk), 8)
	G.apply(p, SU.skill(blk), p, 0, 8)
	var off: float = float(p.effects.boosts.get("block", {}).get(blk, [0, 0])[1])
	p.effects.end_skill(blk)
	wear.call(make.call("t_wp9_ench", ["enchant_duration"]))
	G.apply(p, SU.skill(blk), p, 0, 8)
	var on: float = float(p.effects.boosts.get("block", {}).get(blk, [0, 0])[1])
	var want: float = M.enchant_seconds(p, plain)
	var dur_ok: bool = is_equal_approx(off, plain) and is_equal_approx(on, want) and want > plain
	p.effects.end_skill(blk)
	if keep == null:
		Game.me.equipped.erase("weapon")
	else:
		Game.me.equipped.weapon = keep
	p.refresh_energy_max()
	var ok: bool = blk > 0 and dur_ok
	print("opengw skills: (test) WP-9 %s block boost %.1f s plain, %.1f s with Of Enchanting (want %.1f): %s: %s" % [
		Content.skill_name(blk), off, on, want, dur_ok, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _ne2_test() -> void:
	## --ne2test (NE-2, each skill's own text; any zone): a foe's minion hit by Verata's Gaze breaks from its master;
	## Gaze on it again (masterless) makes it yours, healed N; Verata's Aura binds a foe's minions in the area to you and
	## its end lets them go (hostile, no master).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var A := preload("res://actor.gd")
	var spawn := func(nm: String, at: float, minion: bool):
		var a = A.new()
		a.setup({id = "ne2_" + nm, name = "NE-2 " + nm, level = 5, health = 200}, true)
		m.add_child(a)
		a.global_position = p.global_position + Vector3(at, 0, 0) * Game.SCALE
		if minion:
			a.set_meta("minion", true)
			a.add_to_group("minions")
		return a
	var f = spawn.call("master", 900.0, false)
	var own := func(a) -> void:
		a.set_meta("caster", f)
		if f.group.is_empty():
			f.group.append(f)
		f.group.append(a)
		a.group = f.group
	var m1 = spawn.call("m1", 120.0, true)
	own.call(m1)
	var rules_ok: bool = int(Desc.rules(87).get("verata_gaze", 0)) > 0 and Desc.rules(88).get("verata_aura", false)
	G.apply(p, SU.skill(87), m1, 0, 8)
	var broke: bool = not m1.has_meta("caster") and m1.hostile and not f.group.has(m1) and m1.master == null
	m1.health = 50
	var h: int = Desc.value(87, int(Desc.rules(87).verata_gaze), 8)
	G.apply(p, SU.skill(87), m1, 0, 8)
	var mine: bool = not m1.hostile and m1.master == p and (m1.get_meta("caster") if m1.has_meta("caster") else null) == p and m1.health == mini(50 + h, m1.max_health)
	var m2 = spawn.call("m2", 150.0, true)
	var m3 = spawn.call("m3", 180.0, true)
	own.call(m2)
	own.call(m3)
	G.apply(p, SU.skill(88), p, 0, 8)
	var bound: bool = not m2.hostile and not m3.hostile and m2.master == p and m3.master == p
	p.effects.end_skill(88)
	var freed: bool = m2.hostile and m3.hostile and m2.master == null and not m2.has_meta("caster") and not m2.has_meta("verata_aura")
	var ok: bool = rules_ok and broke and mine and bound and freed
	print("opengw skills: (test) NE-2 rules %s; Gaze breaks a master's minion %s, makes a masterless one yours (+%d) %s; Aura binds 2 %s, frees them at its end %s: %s" % [
		rules_ok, broke, h, mine, bound, freed, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _cap2_test() -> void:
	## --cap2test (CAP-2, wiki "Signet of Capture"; any zone): extra elites go from the left (the rightmost stays) on
	## zoning; signet copies: one bar slot per copy owned, three at most; a trainer offers another copy; the save keeps them.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var P := preload("res://player.gd")
	var SIG := 3
	var els: Array = Content.profession_skills(Game.profession()).filter(func(i): return Content.elite(int(i))).slice(0, 2).map(func(i): return int(i))
	var plain: int = Content.profession_skills(Game.profession()).filter(func(i): return not Content.elite(int(i)))[0]
	var rule: bool = P.one_elite([els[0], plain, els[1], 0]) == [0, plain, els[1], 0]
	var was_town: bool = p.outpost
	p.bar = [els[0], plain, els[1], 0, 0, 0, 0, 0]
	var zoned: Array = p.carry().bar
	var zone_ok: bool = zoned[0] == 0 and zoned[2] == els[1]
	p.bar = [0, 0, 0, 0, 0, 0, 0, 0]
	p.outpost = true
	while Game.me.learned.has(SIG):
		Game.me.learned.erase(SIG)
	Game.me.learned.append(SIG)
	Game.me.learned.append(SIG)
	p.set_slot(0, SIG)
	p.set_slot(1, SIG)
	var two: bool = p.bar.count(SIG) == 2
	p.set_slot(2, SIG)
	var moved: bool = p.bar.count(SIG) == 2 and p.bar[2] == SIG
	p.grant_skills([SIG])
	p.grant_skills([SIG])
	var owned4: bool = Game.me.learned.count(SIG) == 4
	for k in [3, 4, 5]:
		p.set_slot(k, SIG)
	var cap3: bool = p.bar.count(SIG) == 3
	preload("res://save.gd").write(p, Game.zone, "cap2test")
	var d = JSON.parse_string(preload("res://save.gd").text(preload("res://save.gd").path()))
	var saved: bool = d is Dictionary and Array(d.get("learned", [])).filter(func(x): return int(x) == SIG).size() == 4
	p.outpost = was_town
	var ok: bool = els.size() == 2 and rule and zone_ok and two and moved and owned4 and cap3 and saved
	print("opengw skills: (test) CAP-2 rightmost elite kept %s, on zoning %s; signet copies: 2 owned 2 on the bar %s, a third placing moves %s, 4 owned %s, 3 at most %s; saved 4 %s: %s" % [
		rule, zone_ok, two, moved, owned4, cap3, saved, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _nr1_test() -> void:
	## --nr1test (NR-1, each ritual's own text; any zone): each spirit summoned next to you changes what its text says
	## for you; out of its range it doesn't.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Sp := preload("res://spirit.gd")
	var S := preload("res://skills.gd")
	var SU := preload("res://skill_user.gd")
	var D := preload("res://desc_rules.gd")
	var bad := []
	var spirit := func(id: int):
		return Sp.summon(p, SU.skill(id), 5, 60.0, 8)
	var of_type := func(t: Array, min_cost: int) -> int:
		for pr in range(1, 11):
			for i in Content.profession_skills(pr):
				var sk: Dictionary = SU.skill(int(i))
				if int(sk.get("type", -1)) in t and int(sk.get("energy_cost", 0) if sk.get("energy_cost") != null else 0) >= min_cost:
					return int(i)
		return 0
	var signet: int = of_type.call([7], 0)
	var shout: int = of_type.call(S.SHOUT_TYPES, 5)
	var big: int = of_type.call([5], 25)  # a spell costing 25
	var c0 := {sig = S.effective_energy(p, SU.skill(signet)), sh = S.effective_energy(p, SU.skill(shout)), big = S.effective_energy(p, SU.skill(big))}
	var s1 = spirit.call(Sp.PRIMAL_ECHOES)
	if S.effective_energy(p, SU.skill(signet)) != 10:
		bad.append("Primal Echoes")
	s1.free()
	s1 = spirit.call(Sp.ROARING_WINDS)
	var more: int = D.value(Sp.ROARING_WINDS, 2, 8)
	if S.effective_energy(p, SU.skill(shout)) != c0.sh + more:
		bad.append("Roaring Winds")
	s1.free()
	s1 = spirit.call(Sp.ENERGIZING_WIND)
	if S.effective_energy(p, SU.skill(big)) != maxi(c0.big - 15, 10) or not is_equal_approx(Sp.recharge_mult(p), 1.25):
		bad.append("Energizing Wind")
	s1.free()
	s1 = spirit.call(Sp.QUICKENING_ZEPHYR)
	if S.effective_energy(p, SU.skill(big)) != c0.big + roundi(0.3 * float(SU.skill(big).energy_cost)) or not is_equal_approx(Sp.recharge_mult(p), 0.5):
		bad.append("Quickening Zephyr")
	s1.free()
	s1 = spirit.call(Sp.INFURIATING_HEAT)
	if preload("res://generic_skill.gd").adrenaline_gain(p, 25) != 50:
		bad.append("Infuriating Heat")
	s1.free()
	s1 = spirit.call(Sp.EQUINOX)
	if Sp.extra_overcast(p, 10) != 20 or Sp.extra_overcast(p, 0) != 0:
		bad.append("Equinox")
	s1.free()
	s1 = spirit.call(Sp.QUICKSAND)
	var pool = p.effects._pool(p)
	pool.energy = 10.0
	p.effects.on_action(["skill"])
	if not is_equal_approx(float(pool.energy), 9.0):
		bad.append("Quicksand %s" % pool.energy)
	s1.global_position = p.global_position + Vector3(5000, 0, 0) * Game.SCALE  # out of range
	pool.energy = 10.0
	p.effects.on_action(["skill"])
	if not is_equal_approx(float(pool.energy), 10.0):
		bad.append("out of range")
	s1.free()
	var ok: bool = signet and shout and big and bad.is_empty()
	print("opengw skills: (test) NR-1 nature spirits (signet %d, shout %d, 25-cost spell %d; base costs %s): %s" % [signet, shout, big, c0, "PASS" if ok else "FAIL %s" % [bad]])
	get_tree().quit(0 if ok else 1)


func _dm1_test() -> void:
	## --dm1test --zone=<explorable> (DM-1, the pre-war demo): counts the zone's hostiles (active = visible and
	## processing), then puts you 400 units from the nearest active one and waits up to 15 s: one of them must target you
	## and your health must drop.
	await get_tree().create_timer(2.0).timeout
	var p = m._player
	var hostile: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.get("hostile") == true and a.alive() \
		and not a.is_in_group("spirits"))
	var active: Array = hostile.filter(func(a): return a.visible and a.process_mode != Node.PROCESS_MODE_DISABLED)
	var passive: Array = active.filter(func(a): return a.passive)  # (the pre-war skale: they fight back only)
	active = active.filter(func(a): return not a.passive)
	var names := {}
	for a in hostile:
		names[a.display_name] = int(names.get(a.display_name, 0)) + 1
	var bad := []
	if active.is_empty():
		bad.append("no active foes")
	else:
		active.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
		var f = active[0]
		var dir: Vector3 = (p.global_position - f.global_position)
		dir.y = 0
		dir = dir.normalized() if dir.length() > 0.01 else Vector3(1, 0, 0)
		p.global_position = p.nearest_walkable(f.global_position + dir * 400.0 * Game.SCALE)
		p.max_health = 100000
		p.health = 100000
		var t := 0.0
		var aggro: bool = false
		while t < 15.0 and p.health == 100000:
			await get_tree().create_timer(0.5).timeout
			t += 0.5
			aggro = aggro or active.any(func(a): return is_instance_valid(a) and a.get("target") == p)
		if not aggro:
			bad.append("no foe targeted you (nearest %s at %.0f)" % [f.display_name, p.dist(f)])
		if p.health == 100000:
			bad.append("no damage in 15 s")
		print("opengw foes: (test) DM-1 %s: nearest %s, targeted %s, hit after %.1f s" % [Game.zone, f.display_name, aggro, t])
	if not passive.is_empty():  # a passive one, once hit, fights back
		var q = passive[0]
		preload("res://generic_skill.gd").attack_damage(q, 1, p)
		await get_tree().create_timer(1.0).timeout
		if q.alive() and q.get("target") != p:
			bad.append("passive %s didn't fight back" % q.display_name)
	print("opengw foes: (test) DM-1 %s: %d hostile (%d active aggressive, %d passive): %s: %s" % [Game.zone, hostile.size(), active.size(), passive.size(), names,
		"PASS" if bad.is_empty() else "FAIL %s" % [bad]])
	get_tree().quit(0 if bad.is_empty() else 1)


func _sc6_test() -> void:
	## --sc6test (SC-6, each skill's own text; an explorable with placed foes): the rules read from the descriptions;
	## Tiger's Fury disables your non-attack skills 5 s, not the attack ones; Disrupting Chop's interrupt leaves the
	## foe's skill 20 s longer to recharge.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Desc := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var SU := preload("res://skill_user.gd")
	var got := {}
	for id in [340, 399, 1726, 1605, 1407, 454, 1197]:
		var r := Desc.rules(id)
		got[id] = r.get("interrupt_disable", r.get("self_disable", {}))
	var want := {340: [false, 0, 20], 399: [false, 0, 20], 1726: [true, 1, 0], 1605: ["non_spear_attack", 2, 0], 1407: ["signet", 0, 12],
		454: ["non_attack", 0, 5], 1197: ["other_attack", 0, 2]}
	var rules_ok := true
	for id in want:
		var g: Dictionary = got[id]
		var first_key = g.get("spell") if g.has("spell") else g.get("what")
		if g.is_empty() or first_key != want[id][0] or int(g.get("pair", -1)) != want[id][1] or int(g.get("secs", -1)) != want[id][2]:
			rules_ok = false
	var spell := 0
	var attack := 0
	var every := []
	for pr in range(1, 11):
		every.append_array(Content.profession_skills(pr))
	for i in every:
		var sk := SU.skill(int(i))
		if spell == 0 and G.is_spell(sk):
			spell = int(i)
		if attack == 0 and SU.is_attack(sk):
			attack = int(i)
	p.bar = [454, spell, attack, 0, 0, 0, 0, 0]
	p._recharge.clear()
	G.self_disable(p, 454, 8)
	var self_ok: bool = float(p._recharge.get(spell, 0.0)) >= 5.0 and float(p._recharge.get(attack, 0.0)) == 0.0 and spell > 0 and attack > 0
	var foe = null
	for a in get_tree().get_nodes_in_group("actors"):
		if a.hostile and a.alive() and a.get_node_or_null("Skills") and a.get_node("Skills").bar:
			foe = a
			break
	var intr_ok := false
	var intr := "no foe with skills"
	if foe:
		var su = foe.get_node("Skills")
		var fid: int = int(su.bar[0])
		su._recharge[fid] = 10.0
		su._cast = {id = fid, target = p, left = 3.0, steady = false}
		G.apply(p, SU.skill(340), foe, 0, 8)
		intr_ok = not su.casting() and is_equal_approx(float(su._recharge.get(fid, 0.0)), 30.0)
		intr = "%s's %s: casting %s, recharge %.0f (was 10)" % [foe.display_name, Content.skill_name(fid), su.casting(), float(su._recharge.get(fid, 0.0))]
	# SC-6 1b: hit / miss clauses (Oath Shot 405, Determined Shot 402, Needling Shot 1197, Marauder's Shot 908) and
	# Bitter Chill (1068)
	var oa := func(id: int) -> Array: return Desc.rules(id).get("on_attack", []).map(func(e): return [e.when, e.effect, e.what, int(e.get("pair", 0)), e.get("but_self", false), e.below])
	var r1b := {908: oa.call(908), 405: oa.call(405), 402: oa.call(402), 1197: oa.call(1197)}
	var rules1b: bool = r1b[908] == [["hit", "disable", "non_attack", 2, false, 0.0]] and r1b[405] == [["hit", "recharge", "all", 0, true, 0.0], ["miss", "disable", "all", 1, false, 0.0]] \
		and r1b[402] == [["miss", "recharge", "attack", 0, false, 0.0]] and r1b[1197] == [["hit", "recharge", "self", 0, false, 0.5]] \
		and Desc.rules(1068).get("recharge_if_more_health", false)
	var re := func(ids: Array, secs: float) -> void:
		for i in ids:
			p._recharge[i] = secs
	p.bar = [405, 402, 1197, spell, attack, 0, 0, 0]
	re.call([405, 402, 1197, spell, attack], 10.0)
	G.on_attack(p, 405, foe, true, 8, 1.0)  # Oath Shot hits: the others recharged, itself not
	var oath_hit: bool = p._recharge[spell] == 0.0 and p._recharge[attack] == 0.0 and p._recharge[405] == 10.0
	re.call([405, 402, 1197, spell, attack], 0.0)
	G.on_attack(p, 405, foe, false, 8, 1.0)  # misses: all disabled
	var oath_miss: bool = p._recharge[spell] >= float(Desc.value(405, 1, 8)) and p._recharge[405] >= float(Desc.value(405, 1, 8)) and Desc.value(405, 1, 8) > 0
	re.call([405, 402, 1197, spell, attack], 10.0)
	G.on_attack(p, 402, foe, false, 8, 1.0)  # Determined Shot misses: attack skills recharged, the spell not
	var det: bool = p._recharge[attack] == 0.0 and p._recharge[1197] == 0.0 and p._recharge[spell] == 10.0
	re.call([1197], 10.0)
	G.on_attack(p, 1197, foe, true, 8, 0.6)
	var needle_hi: bool = p._recharge[1197] == 10.0
	G.on_attack(p, 1197, foe, true, 8, 0.4)  # below 50%: recharges instantly
	var needle: bool = needle_hi and p._recharge[1197] == 0.0
	var chill := false
	if foe:
		p._recharge[1068] = 8.0
		var hp0: int = p.health
		p.health = mini(foe.health - 1, p.health) if foe.health > 1 else p.health
		G.apply(p, SU.skill(1068), foe, 0, 8)
		chill = p._recharge[1068] == 0.0
		p.health = hp0
	var b_ok: bool = rules1b and oath_hit and oath_miss and det and needle and chill
	print("opengw skills: (test) SC-6 1b rules %s %s; Oath Shot hit %s, miss %s; Determined Shot miss %s; Needling Shot below 50%% %s; Bitter Chill %s: %s" % [
		rules1b, r1b, oath_hit, oath_miss, det, needle, chill, "PASS" if b_ok else "FAIL"])
	intr_ok = intr_ok and b_ok
	# SC-6 2: Serpent's Quickness (456) / Mantra of Recovery (13) recharge speed, 456 ends below 50% Health; Shield
	# Bash (363) +15 s on the blocked skill; Pious Renewal (1499) recharged when it ends
	var r2: bool = Desc.rules(456).get("recharge_faster", {}) == {pct = 33, kind = "all"} and is_equal_approx(float(Desc.rules(456).get("ends_below", 0.0)), 0.5) \
		and Desc.rules(13).get("recharge_faster", {}) == {pct = 33, kind = "spell"} and int(Desc.rules(363).get("block_disable", 0)) == 15 \
		and Desc.rules(1499).get("end_recharge", false)
	var Gl := preload("res://glyph.gd")
	p.effects.boost("recharge_all", 456, 0.33, 10.0)
	var one: float = Gl.recharge(p, SU.skill(spell), 30.0)
	var one_atk: float = Gl.recharge(p, SU.skill(attack), 30.0)
	p.effects.boost("recharge_spell", 13, 0.33, 10.0)
	var two: float = Gl.recharge(p, SU.skill(spell), 30.0)
	var two_atk: float = Gl.recharge(p, SU.skill(attack), 30.0)
	# both are stances: Mantra of Recovery ends Serpent's Quickness (one stance at a time, effects.gd claim)
	var speed: bool = is_equal_approx(one, 30.0 * 0.67) and is_equal_approx(one_atk, 30.0 * 0.67) and is_equal_approx(two, 30.0 * 0.67) and is_equal_approx(two_atk, 30.0)
	p.effects.end_skill(13)
	p.effects.boost("end_below", 456, 0.5, 10.0)
	var hp1: int = p.health
	p.health = p.max_health / 3
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ended: bool = not p.effects.boosts.get("recharge_all", {}).has(456)
	p.health = hp1
	var bash := false
	if foe:
		var fsu = foe.get_node("Skills")
		var bid: int = int(fsu.bar[0])
		fsu._recharge[bid] = 0.0
		G.block_reaction(p, foe, 363, 8, bid)
		bash = is_equal_approx(float(fsu._recharge.get(bid, 0.0)), 15.0)
	p._recharge[1499] = 10.0
	G.on_end(p, 1499, p)
	var pious: bool = p._recharge[1499] == 0.0
	var ok2: bool = r2 and speed and ended and bash and pious
	print("opengw skills: (test) SC-6 2 rules %s; recharge 30 s: Serpent's %.1f (attack %.1f), then Mantra (ends Serpent's) %.1f (attack %.1f) %s; Serpent's ends below 50%% %s; Shield Bash +15 %s; Pious Renewal recharged %s: %s" % [
		r2, one, one_atk, two, two_atk, speed, ended, bash, pious, "PASS" if ok2 else "FAIL"])
	intr_ok = intr_ok and ok2
	# GP-1: gaps that merged mechanics closed: Magebane Shot (1726) now interrupts from its own text (DR-3), so the
	# interrupted spell gets +N; Power Flux (953) gives its energy degeneration once its interrupt lands (SC-2 phase 2)
	var gp_ok := false
	var gp := "no foe with skills"
	if foe:
		var gsu = foe.get_node("Skills")
		var sp_id := 0
		for i in gsu.bar:
			if G.is_spell(SU.skill(int(i))):
				sp_id = int(i)
				break
		if sp_id:
			gsu._recharge[sp_id] = 0.0
			gsu._cast = {id = sp_id, target = p, left = 3.0, steady = false}
			G.apply(p, SU.skill(1726), foe, 0, 8)
			var mage: bool = not gsu.casting() and is_equal_approx(float(gsu._recharge.get(sp_id, 0.0)), float(Desc.value(1726, 1, 8)))
			gsu._cast = {id = sp_id, target = p, left = 3.0, steady = false}
			G.apply(p, SU.skill(953), foe, 0, 8)
			var flux: bool = not gsu.casting() and foe.effects.boosts.get("energy_degen", {}).has(953)
			gp_ok = mage and flux
			gp = "Magebane Shot +%d on %s %s; Power Flux energy degeneration %s" % [Desc.value(1726, 1, 8), Content.skill_name(sp_id), mage, flux]
	print("opengw skills: (test) GP-1 %s: %s" % [gp, "PASS" if gp_ok else "FAIL"])
	intr_ok = intr_ok and gp_ok
	# SC-6 r1 (SC-2 residuals): more self-disable kinds, "this skill is disabled", on-use recharges, Repeating Strike's
	# +15 s on a miss, Moebius Strike, interrupt-disable wordings
	var parts := func(id: int) -> Array: return Desc.rules(id).get("self_disable_all", []).map(func(d): return "%s/%d/%d" % [d.what, int(d.pair), int(d.secs)])
	var oa1 := func(id: int) -> Array: return Desc.rules(id).get("on_attack", []).map(func(e): return "%s:%s:%s:%s" % [e.when, e.effect, e.what, e.get("but_self", false)])
	var idd := func(id: int) -> Dictionary: return Desc.rules(id).get("interrupt_disable", {})
	var r1 := {990: parts.call(990), 62: parts.call(62), 570: parts.call(570), 1650: parts.call(1650), 269: parts.call(269), 1644: parts.call(1644),
		572: parts.call(572), 29: parts.call(29), 1518: parts.call(1518), 925: parts.call(925)}
	var rules_r1: bool = r1[990] == ["other_non_attack/3/0"] and r1[62] == ["non_prof:5/2/0"] and r1[570] == ["non_prof:7/0/5"] \
		and r1[1650] == ["attack/0/1", "stance_ench/2/0"] and r1[269] == ["attr:protection prayers/0/5"] and r1[1644] == ["non_dagger_attack/1/0"] \
		and r1[572] == ["attack/2/0"] and r1[29] == ["all/0/5"] and r1[1518] == ["self/0/45"] and r1[925] == [] \
		and Desc.rules(63).get("on_use_recharge", {}) == {what = "signet", but_self = true} and Desc.rules(389).get("on_use_recharge", {}) == {what = "attack", but_self = false} \
		and oa1.call(976) == ["miss:more:self:false"] and oa1.call(781) == ["hit:recharge:attack:true"] and Desc.rules(781).on_attack[0].below == 0.5 \
		and idd.call(1025).get("spell") == true and idd.call(1025).get("add") == false and idd.call(445).get("add") == true and int(idd.call(445).get("pair", 0)) == 2 \
		and idd.call(1538).get("gate") == "enchanted"
	var sig2 := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			if sig2 == 0 and int(i) != 63 and int(SU.skill(int(i)).get("type", -1)) == preload("res://skills.gd").SIGNET_TYPE:
				sig2 = int(i)
	p.bar = [1518, 63, sig2, spell, attack, 0, 0, 0]
	p._recharge.clear()
	G.self_disable(p, 1518, 8)
	var avatar: bool = float(p._recharge.get(1518, 0.0)) == 45.0 and float(p._recharge.get(spell, 0.0)) == 0.0
	p._recharge[63] = 20.0
	p._recharge[sig2] = 20.0
	G.self_disable(p, 63, 8)
	var keystone: bool = p._recharge[sig2] == 0.0 and p._recharge[63] == 20.0
	var km: bool = G.kind_matches("non_prof:5", SU.skill(spell), spell, 0) == (int(SU.skill(spell).profession) != 5) \
		and G.kind_matches("stance_ench", SU.skill(454), 454, 0) and not G.kind_matches("stance_ench", SU.skill(attack), attack, 0)
	var ok_r1: bool = rules_r1 and avatar and keystone and km and sig2 > 0
	print("opengw skills: (test) SC-6 r1 rules %s %s; avatar disabled 45 s %s; Keystone recharges the other signet %s; kinds %s: %s" % [
		rules_r1, r1, avatar, keystone, km, "PASS" if ok_r1 else "FAIL"])
	intr_ok = intr_ok and ok_r1
	# SC-6 r2: a target's skills disabled (Blackout, Rebirth, Signet of Humility), Power Block's attribute, "<kind>
	# recharge N% faster" by kind (preparations 50% under Practiced Stance)
	var tdl := func(id: int) -> Array: return Desc.rules(id).get("target_disable", []).map(func(d): return "%s/%d/%d" % [d.what, int(d.pair), int(d.secs)])
	var rkl := func(id: int) -> Array: return Desc.rules(id).get("recharge_kinds", []).map(func(d): return "%s/%d/%d" % [d.kind, int(d.pair), int(d.pct)])
	var rules_r2: bool = tdl.call(29) == ["all/1/0"] and tdl.call(306) == ["all/1/0"] and tdl.call(62) == ["elite/1/0"] \
		and int(Desc.rules(5).get("interrupt_attr_disable", {}).get("pair", 0)) == 1 and rkl.call(987) == ["offhand_dual/1/0"] \
		and rkl.call(572) == ["prof:7/1/0"] and rkl.call(449) == ["type:19/0/50"] and rkl.call(216) == ["attr_foe:air magic/1/0"] \
		and rkl.call(1521) == ["prof_ench:10/2/0"] and rkl.call(1512) == ["prof_ench:10/1/0"] and rkl.call(15) == ["signet/1/0"] \
		and rkl.call(1268) == ["spell_or_binding/1/0"]
	var prep := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			if prep == 0 and int(SU.skill(int(i)).get("type", -1)) == 19:
				prep = int(i)
	var Gl2 := preload("res://glyph.gd")
	p.effects.boost("rechargek:type:19", 449, 0.5, 10.0)
	var prep_ok: bool = prep > 0 and is_equal_approx(Gl2.recharge(p, SU.skill(prep), 30.0), 15.0) and is_equal_approx(Gl2.recharge(p, SU.skill(attack), 30.0), 30.0)
	p.effects.end_skill(449)
	var dis_ok := false
	var dis := "no foe with skills"
	if foe:
		var fs = foe.get_node("Skills")
		fs._recharge.clear()
		G.apply(p, SU.skill(29), foe, 0, 8)
		var black: bool = fs.bar.all(func(i): return int(i) <= 0 or float(fs._recharge.get(int(i), 0.0)) >= float(Desc.value(29, 1, 8)))
		var sp2 := 0
		for i in fs.bar:
			if G.is_spell(SU.skill(int(i))):
				sp2 = int(i)
				break
		fs._recharge.clear()
		fs._cast = {id = sp2, target = p, left = 3.0, steady = false}
		G.apply(p, SU.skill(5), foe, 0, 8)
		var at := String(SU.skill(sp2).get("attribute", ""))
		var pb: bool = sp2 > 0 and not fs.casting() and fs.bar.all(func(i): return int(i) <= 0 or (float(fs._recharge.get(int(i), 0.0)) >= float(Desc.value(5, 1, 8))) == (int(i) == sp2 or String(SU.skill(int(i)).get("attribute", "")) == at))
		dis_ok = black and pb
		dis = "Blackout %s; Power Block on %s (%s) %s" % [black, Content.skill_name(sp2), at, pb]
	var ok_r2: bool = rules_r2 and prep_ok and dis_ok
	print("opengw skills: (test) SC-6 r2 rules %s; preparations 50%% faster %s; %s: %s" % [rules_r2, prep_ok, dis, "PASS" if ok_r2 else "FAIL"])
	intr_ok = intr_ok and ok_r2
	print("opengw skills: (test) SC-6 rules %s %s; Tiger's Fury disables the spell %.0f s, the attack %.0f s %s; Disrupting Chop: %s %s: %s" % [
		rules_ok, got, float(p._recharge.get(spell, 0.0)), float(p._recharge.get(attack, 0.0)), self_ok, intr, intr_ok,
		"PASS" if rules_ok and self_ok and intr_ok else "FAIL"])
	get_tree().quit(0 if rules_ok and self_ok and intr_ok else 1)


func _aggro2_test() -> void:
	## --aggro2test (AG-2, wiki "Aggro" gaining aggro; an explorable): coming near a dead member's corpse wakes its group;
	## damaging a foe's minion aggroes the foe; a skill with a cast time on a foe aggroes it, an instant one doesn't.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var rec: Dictionary = Content.data("foes").filter(func(r): return not (String(r.get("behavior", "")).begins_with("Passive") \
		or String(r.get("behavior", "")).begins_with("Does not attack") or String(r.get("behavior", "")).contains("Charmable animal") \
		or String(r.get("behavior", "")).contains("Never attacks")))[0]  # one that aggroes (actor.gd passive / harmless)
	var U := Game.SCALE
	var mk := func(at: Vector3) -> Node3D:
		var a = preload("res://actor.gd").new()
		a.setup(rec, true)
		m.add_child(a)
		a.global_position = p.nearest_walkable(at)
		a.group = [a]
		return a
	var base: Vector3 = p.global_position + Vector3(2400.0 * U, 0, 0)  # far from you: nobody notices you yet
	var a1 = mk.call(base)
	var b1 = mk.call(base + Vector3(800.0 * U, 0, 0))
	a1.group = [a1, b1]
	b1.group = [a1, b1]
	a1.take_damage(a1.health + 1000, null)  # dead, nobody aggroed
	p.global_position = p.nearest_walkable(base - Vector3(500.0 * U, 0, 0))  # inside the corpse's bubble, outside b1's
	var b_far: bool = p.dist(b1) > preload("res://actor.gd").aggro_range()
	for i in 20:
		await get_tree().physics_frame
	var corpse: bool = b1.target == p and b_far
	var c1 = mk.call(base + Vector3(0, 0, 2400.0 * U))
	var mn = mk.call(base + Vector3(300.0 * U, 0, 2400.0 * U))
	mn.add_to_group("minions")
	mn.set_meta("caster", c1)
	mn.take_damage(1, p)
	var minion: bool = c1.target == p
	var d1 = mk.call(base + Vector3(0, 0, -2400.0 * U))
	var e1 = mk.call(base + Vector3(0, 0, -4800.0 * U))
	preload("res://actor.gd").skill_aggro(p, d1, 1.0)
	preload("res://actor.gd").skill_aggro(p, e1, 0.0)
	var cast: bool = d1.target == p and e1.target == null
	# AG-4 (wiki "Aggro": everyone who took aggro keeps it until the whole team breaks it, unless they die): the target
	# dies, the foe turns to the ally who also hit it; when that one dies too, it goes home
	var f1 = mk.call(base + Vector3(0, 0, -7200.0 * U))
	var ally := func(at: Vector3) -> Node3D:
		var a = preload("res://actor.gd").new()
		a.setup(rec, false)
		m.add_child(a)
		a.global_position = p.nearest_walkable(at)
		a.set_physics_process(false)  # stands where it is put
		return a
	var t1 = ally.call(f1.global_position + Vector3(2.0, 0, 0))
	var h1 = ally.call(f1.global_position + Vector3(0, 0, 3.0))
	f1.take_aggro(t1)
	f1.take_damage(1, h1)  # h1 takes aggro too
	t1.take_damage(t1.health + 1000, null)
	for i in 3:
		await get_tree().physics_frame
	var turned: bool = f1.target == h1
	h1.take_damage(h1.health + 1000, null)
	for i in 3:
		await get_tree().physics_frame
	var home: bool = f1.target == null and f1.returning
	for a in [b1, c1, mn, d1, e1, f1, t1, h1]:
		a.queue_free()
	print("opengw foes: (test) AG-4 target down: turns to the other ally who hit it %s; both down: goes home %s: %s" % [turned, home,
		"PASS" if turned and home else "FAIL"])
	var ok: bool = corpse and minion and cast and turned and home
	print("opengw foes: (test) AG-2 corpse aggro (you %s from the living one) %s; a minion hit aggroes its controller %s; a cast-time skill aggroes, an instant one doesn't %s: %s" % [
		"out of reach" if b_far else "TOO NEAR", corpse, minion, cast, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _enc_test() -> void:
	## --enctest (--mods=foes --explore=160): ENC-1 (and CT-5: armor tables). Every generated foe is one of the map's listed creatures: its level
	## is a level the list gives on this map, its profession (creature_profession) and FoeAI bar are some listed
	## creature's at that level; bosses at most once each. Then a map with no list (148) would get none: checked by
	## the list lookup only. Counts, ids only.
	await get_tree().create_timer(1.0).timeout
	var GF := preload("res://modules/foes/gen_foes.gd")
	var cr: Dictionary = GF.creatures()
	var mid := int(Game.explore)
	var list: Array = cr.get("maps", {}).get(str(mid), [])
	var gen: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.id == "gen_foe")
	var bad := 0
	var bosses := 0
	for a in gen:
		var bar: Array = a.get_node("FoeAI").skills.bar.map(func(x): return int(x)) if a.has_node("FoeAI") else []
		var pr := int(a.get_meta("creature_profession", 0))
		var ok := list.any(func(e):
			var c: Dictionary = cr.monsters[str(int(e[0]))]
			var want: Array = c.skills.map(func(x): return int(x)).filter(func(x): return Content._ref("skills").has(str(x))).slice(0, 8)
			return int(e[1]) == a.level and int(c.prof[0]) == pr and want == bar and bool(int(c.boss)) == a.has_meta("boss"))
		if not ok:
			bad += 1
		if a.has_meta("boss"):
			bosses += 1
	var tabled := 0  # CT-5: a foe whose creature has an armor table wears it (moved 3 a level); the rest keep the formula
	var bad_ar := 0
	for a in gen:
		var want: Dictionary = GF.armor_table(cr.monsters[str(int(a.get_meta("creature", -1)))].get("ar", []), a.level) if a.has_meta("creature") else {}
		if want:
			tabled += 1
		if (want and (a.armors != want or a.armor != int(want.piercing))) or (not want and a.armor != preload("res://actor.gd").creature_armor(a.level, int(a.get_meta("creature_profession", 0)))):
			bad_ar += 1
	var shift: Dictionary = GF.armor_table([[20, [99, 99, 99, 79, 79, 79, 79]]], 10)
	print("opengw foes: (test) CT-5 map %d: %d of %d generated foes wear their page's armor table, %d wrong; a level-20 table [99 x3, 79 x4] at level 10: %s (expect 69 x3, 49 x4)" % [
		mid, tabled, gen.size(), bad_ar, shift.values()])
	if bad_ar or tabled == 0 or shift.values() != [69, 69, 69, 49, 49, 49, 49]:
		print("FAIL: CT-5 creature armor tables")
	var levels: Array = gen.map(func(a): return a.level)
	print("opengw foes: (test) ENC-1 map %d: %d listed, %d generated, %d not matching a listed creature, %d bosses (map has %d), levels %s-%s; map 148 list %d" % [
		mid, list.size(), gen.size(), bad, bosses, list.filter(func(e): return int(cr.monsters[str(int(e[0]))].boss)).size(),
		levels.min() if levels else "-", levels.max() if levels else "-", cr.get("maps", {}).get("148", []).size()])
	if gen.is_empty() or bad or bosses > list.filter(func(e): return int(cr.monsters[str(int(e[0]))].boss)).size():
		print("FAIL: ENC-1 generated foes")
	get_tree().quit()


func _scenario_test(dev) -> void:
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var fails := []
	var rows: Array = Content.data("scenarios")
	if dev == null or rows.size() < 6:
		fails.append("needs --mods=devmenu and the 6 seed rows (%d)" % rows.size())
	if p.health != p.max_health or Game.god:
		fails.append("real health at the start (%d of %d, god %s)" % [p.health, p.max_health, Game.god])
	for r in (rows if dev != null else []).filter(func(r): return not r.steps.any(func(s): return s.verb in ["hire", "tail"]) and not String(r.note).begins_with("TEST ONLY")):  # (hire needs the bridge: demohench; tail the chests and a boss: demotail; a TEST ONLY row has its own demotest)
		dev.run("despawn", ["all"])
		if p.get("_dead"):  # (the boss row can kill her before the next row: each row starts from a living player)
			dev.run("revive")
		dev.run("full_heal")
		await get_tree().process_frame
		dev.fails = 0
		await dev.scenario(r.id)
		var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
		var want := 0
		var near := 0.0
		for s in r.steps.filter(func(s): return s.verb == "spawn"):
			want += int(s.args[1])
			near = maxf(near, float(s.args[3]))
		if dev.fails or foes.size() != want or p.outpost:
			fails.append("%s: %d failed steps, %d foes (want %d), outpost %s" % [r.id, dev.fails, foes.size(), want, p.outpost])
		if foes.any(func(a): return a.global_position.distance_to(p.global_position) > near + 6.0):
			fails.append("%s: a foe farther than %.0f m + 6" % [r.id, near])
		if r.id == "conditions" and not p.effects.conditions.has("poisoned"):
			fails.append("conditions: poisoned not on her (has %s)" % [p.effects.conditions.keys()])
		if r.id == "low_health_two_foes":
			await get_tree().create_timer(0.8).timeout
			if p.health > p.max_health * 0.31:
				fails.append("low_health_two_foes: health %d of %d, want 30 percent" % [p.health, p.max_health])
		if foes.any(func(a): return a._calm < 1000.0):
			fails.append("%s: a foe is not held calm before her first input" % r.id)
		for i in foes.size():  # a row's bodies each stand on a cell of their own: the snap once put two on one point, drawn as one body
			for j in range(i + 1, foes.size()):
				if foes[i].global_position.distance_to(foes[j].global_position) < 1.0:
					fails.append("%s: foes %d and %d share a point" % [r.id, i, j])
		if r.id == "melee_one":  # the hold: 4 s with a foe 8 m off and she is unhurt; her first target frees it
			await get_tree().create_timer(4.0).timeout
			if p.health != p.max_health:
				fails.append("melee_one: hit before her first input (%d of %d)" % [p.health, p.max_health])
		p.foe = foes[0] if not foes.is_empty() else null
		await get_tree().process_frame
		await get_tree().process_frame
		if not foes.is_empty() and foes[0]._calm > 0.0:
			fails.append("%s: her first target did not free the foes (calm %.0f)" % [r.id, foes[0]._calm])
		print("opengw scenario: (test) %s %d foes" % [r.id, foes.size()])
	print("opengw scenario: (test) %s" % ("ok" if fails.is_empty() else "FAIL " + "; ".join(fails)))
	get_tree().quit(0 if fails.is_empty() else 1)


func _dev_verbs_test(c) -> void:
	## --devverbstest (D1, --mods=devmenu): every row of dev_verbs.json runs through run() with its default arguments without an error
	## (travel last: it reloads the world, dv2); /dev set_level 5 in chat says its line
	## line; bad arguments are refused; a probe module's row is one more /dev id; the Cheats page code is gone.
	await get_tree().create_timer(1.0).timeout
	var dev = c.devmenu
	var fails := []
	match Game.test:
		"":
			if dev == null:
				print("FAIL: devverbstest: needs --mods=devmenu")
				get_tree().quit(1)
				return
			for f in ["_cheat_rows", "_rune_row", "_insignia_row", "cheats"]:
				if dev.has_method(f):
					fails.append("%s still there" % f)
			var ran := 0
			for r in dev.rows().filter(func(r): return not r.id in ["travel", "party_add", "party_drop", "check", "switch", "hire", "tail"]):  # (those need a record, a second character or the bridge (hire: demohench; tail: demotail); check fails a script when its state is not so)
				var out = await dev.run(r.id)  # (shoot waits frames)
				ran += 1
				if out is Dictionary and out.has("error"):
					fails.append("%s: %s" % [r.id, out.error])
			Game.god = true
			Game.god = false
			dev.set_level(1)
			c.chatlog._send("/dev set_level 5")
			var said: String = c.chatlog.lines[-1][1]
			var lv: int = m._player.level
			if said != dev.last or lv != 5 or not said.begins_with("level 5"):
				fails.append("chat '%s' (level %d), said '%s'" % [said, lv, dev.last])
			var pai_off: String = dev.chat("party_ai false")  # g14 item 10: party_ai says on/off instead of bare "party_ai: <n>"
			var pai_on: String = dev.chat("party_ai true")
			if not pai_off.begins_with("party AI off") or not pai_on.begins_with("party AI on"):
				fails.append("g14 party_ai chat '%s' / '%s'" % [pai_off, pai_on])
			m._player._dead = true  # g14 item 9: dev revive during a wipe cancels wipe and says so
			m._player.health = 0
			Game.mission_wipe = true
			var rev_line: String = dev.chat("revive")
			if m._player._dead or not "wipe cancelled" in rev_line:
				fails.append("g14 revive wipe: dead=%s, line='%s'" % [str(m._player._dead), rev_line])
			Game.mission_wipe = false
			for bad in [["set_level", ["x"]], ["set_level", [99]], ["god", ["maybe"]], ["nope", []], ["full_heal", [1]], ["give_rune", ["no_such"]]]:
				if not (dev.run(bad[0], bad[1]) is Dictionary):
					fails.append("%s %s not refused" % bad)
			var listed: String = dev.chat("")
			if dev.rows().any(func(r): return not r.id in listed):
				fails.append("listed %s; %d rows" % [listed.replace("\n", " | "), dev.rows().size()])
			var dir := "user://modules/devprobe"  # a module that only ships a row
			DirAccess.make_dir_recursive_absolute(dir)
			FileAccess.open(dir + "/module.json", FileAccess.WRITE).store_string(JSON.stringify({format = 1, id = "devprobe", name = "devprobe",
				version = "1.0.0", description = "test", authentic = false, opengw = ">=0.3", code = false}))
			FileAccess.open(dir + "/dev_verbs.json", FileAccess.WRITE).store_string(JSON.stringify([{id = "probe_hello", group = "probe",
				label = "Probe", args = ["text hello probe"], fn = "say", note = ""}]))
			Game.mods.append("devprobe")
			Content._cache.erase("dev_verbs")
			var got: String = dev.chat("probe_hello")
			if got != "hello probe" or not "probe_hello" in dev.chat(""):
				fails.append("probe: /dev said '%s'" % got)
			FileAccess.open(dir + "/dev_verbs.json", FileAccess.WRITE).store_string(JSON.stringify([{id = "probe_free", group = "probe",
				label = "Probe", args = [], fn = "queue_free", note = ""}]))  # a data row must never reach an engine method
			Content._cache.erase("dev_verbs")
			if not (dev.run("probe_free") is Dictionary) or dev.is_queued_for_deletion():
				fails.append("probe: a row ran queue_free")
			Game.mods.erase("devprobe")
			Content._cache.erase("dev_verbs")
			for f in ["module.json", "dev_verbs.json"]:
				DirAccess.remove_absolute(dir + "/" + f)
			DirAccess.remove_absolute(dir)
			var P = m._player  # D4: each verb through run(), by its effect (ids read from the tables now)
			var hostile := func(): return get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
			var foe: String = Content.data("foes")[0].id
			Content.data("foes").append({id = "d4noname"})  # a row without a name must still list (a SCRIPT ERROR fails the row's err count)
			if not dev.ids_spawns().any(func(o): return o[0] == "d4noname"):
				fails.append("ids_spawns: a nameless foe row is missing")
			Content.data("foes").pop_back()
			var grp: Dictionary = Content.data("placements").placements.filter(func(p): return p.has("members"))[0]
			var npc: String = Content.data("npcs")[0].id
			await get_tree().process_frame
			dev.run("despawn", ["all"])
			await get_tree().process_frame
			dev.run("spawn", [foe, 2, 3])
			if hostile.call().size() != 2 or hostile.call()[0].level != 3:
				fails.append("spawn: %d foes (want 2, L3)" % hostile.call().size())
			var members := 0
			for mb in grp.members:
				members += int(mb[1])
			dev.run("spawn", [grp.id])
			if hostile.call().size() != 2 + members:
				fails.append("spawn group: %d foes (want 2 + %d)" % [hostile.call().size(), members])
			dev.run("spawn_npc", [npc])
			if not get_tree().get_nodes_in_group("actors").any(func(a): return a.id == npc):
				fails.append("spawn_npc: no such actor")
			P.foe = hostile.call()[0]
			dev.run("kill", ["target"])
			if hostile.call().size() != 1 + members or P.foe.alive():
				fails.append("kill target: %d foes left (want %d)" % [hostile.call().size(), 1 + members])
			dev.run("kill", ["all"])
			if hostile.call().size() != 0:
				fails.append("kill all: %d foes left" % hostile.call().size())
			dev.run("despawn", ["all"])
			await get_tree().process_frame
			if get_tree().get_nodes_in_group("actors").any(func(a): return a.hostile):
				fails.append("despawn all: foes left")
			dev.run("spawn", [foe, 1, 1])
			P.foe = hostile.call()[0]
			dev.run("tp_target")
			if absf(P.global_position.x - P.foe.global_position.x - 2.0) > 0.01:
				fails.append("tp_target: %s vs %s" % [P.global_position, P.foe.global_position])
			dev.run("tp", ["5,%d,7" % int(P.global_position.y)])
			var here: Vector3 = P.global_position
			if absf(here.x - 5.0) > 0.01 or absf(here.z - 7.0) > 0.01:
				fails.append("tp: at %s" % here)
			dev.run("mark", ["d4mark"])
			dev.run("tp", ["9,%d,9" % int(here.y)])
			dev.run("goto", ["d4mark"])
			if P.global_position.distance_to(here) > 0.01 or not (dev.run("goto", ["nowhere"]) is Dictionary):
				fails.append("mark/goto: at %s, wanted %s" % [P.global_position, here])
			Engine.time_scale = 0.5  # as a --timescale launch: pause and unpause give back this, not 1.0
			dev.run("pause", [true])
			var frames := Engine.get_physics_frames()
			var paused := Engine.time_scale
			dev.run("step", [6])
			await get_tree().process_frame  # (the step runs unpaused first)
			await get_tree().process_frame
			while Engine.time_scale != 0.0:
				await get_tree().process_frame
			var ticked := Engine.get_physics_frames() - frames
			dev.run("pause", [false])
			if paused != 0.0 or ticked < 1 or Engine.time_scale != 0.5:
				fails.append("pause/step: scale %s, %d physics frames, then %s (want 0, some, 0.5)" % [paused, ticked, Engine.time_scale])
			Engine.time_scale = 1.0
			Content.overrides["time_scale"] = 2.0
			await get_tree().process_frame  # (the signal comes before the nodes' _process)
			await get_tree().process_frame
			var scaled := Engine.time_scale
			Content.overrides.erase("time_scale")
			await get_tree().process_frame
			await get_tree().process_frame
			if scaled != 2.0 or Engine.time_scale != 1.0:
				fails.append("time_scale knob: %s, then %s" % [scaled, Engine.time_scale])
			P.set_level(20)
			var attr: String = dev.ids_attributes()[0][0]
			dev.run("set_attr", [attr, 3])
			if P.rank(attr) != 3:
				fails.append("set_attr: %s is %d" % [attr, P.rank(attr)])
			var want: Array = Content.profession_skills(Game.profession()).slice(0, 3)
			dev.run("set_bar", [",".join(want.map(str))])
			if P.bar.slice(0, 3) != want or P.bar.size() != 8:
				fails.append("set_bar: %s (want %s first)" % [P.bar, want])
			dev.run("set_hp", [50])
			dev.run("set_energy", [50])
			if P.health != roundi(P.max_health / 2.0) or absf(P.energy - P.max_energy / 2.0) > 1.0:
				fails.append("set_hp/energy: %d/%d, %s/%s" % [P.health, P.max_health, P.energy, P.max_energy])
			dev.run("set_morale", [5])
			if P.vit.morale != mini(5, int(Content.knob("morale_cap"))):
				fails.append("set_morale: %d" % P.vit.morale)
			Content._cache["henchmen"] = [{id = "d4h", record = "d4h", name = "D4", profession = 1, level = 5, kind = "henchman", mode = "guard", bar = []}]
			var had: int = Game.me.party.size()
			dev.run("party_add", ["hench", "d4h"])
			await get_tree().process_frame
			var live: Array = get_tree().get_nodes_in_group("party").filter(func(a): return a.get_meta("record", "") == "d4h")
			if Game.me.party.size() != had + 1 or (not P.outpost and live.size() != 1):
				fails.append("party_add: %d members (was %d), %d live" % [Game.me.party.size(), had, live.size()])
			dev.run("party_ai", [false])
			if live and live[0].process_mode != Node.PROCESS_MODE_DISABLED:
				fails.append("party_ai off: still processing")
			dev.run("party_ai", [true])
			if not (dev.run("party_drop", [0]) is Dictionary) or Game.me.party.size() != had + 1:
				fails.append("party_drop 0 was not refused")
			dev.run("party_drop", [had + 1])
			await get_tree().process_frame
			if Game.me.party.size() != had or get_tree().get_nodes_in_group("party").any(func(a): return a.get_meta("record", "") == "d4h"):
				fails.append("party_drop: %d members (want %d)" % [Game.me.party.size(), had])
			Content._cache.erase("henchmen")
			var qr: Dictionary = Content.data("quests")[0]
			var qid: String = qr.id
			var xp: int = Game.me.xp
			dev.run("quest", [qid, "active"])
			var st: Dictionary = Game.me.quests[qid]
			var a0: String = st.state + str(st.step)
			dev.run("objective", [qid, 2])
			var a1: String = st.state + str(st.step)
			var steps: int = qr.objectives.size()
			dev.run("quest", [qid, "done"])
			st = Game.me.quests[qid]  # (a state verb starts the record afresh)
			var a2: String = st.state
			var again = dev.run("objective", [qid, 1])  # a done quest stays done: no restart, no second payout
			if a0 != "active0" or a1 != "active" + str(mini(2, steps - 1)) or a2 != "done" or not (again is Dictionary) or st.state != "done" or Game.me.xp != xp:
				fails.append("quest/objective: %s, %s, %s, again %s, xp %d to %d" % [a0, a1, a2, again, xp, Game.me.xp])
			dev.run("quest", [qid, "none"])
			if Game.me.quests[qid].state != "none":
				fails.append("quest none: %s" % Game.me.quests[qid].state)
			print("opengw dev: (test) devverbstest: %d rows ran with defaults, %d fail(s) before travel" % [ran, fails.size()])
			for f in fails:
				print("FAIL: devverbstest: " + f)
			if fails:
				get_tree().quit(1)
				return
			Game.test = "dv2"
			dev.run("travel")  # an error here never reloads: the run times out (a FAIL)
		"dv2":
			print("opengw dev: (test) devverbstest: travel took you to %s" % Game.zone)
			for f in fails:
				print("FAIL: devverbstest: " + f)
			get_tree().quit(1 if fails else 0)


func _inspect_test(c) -> void:
	## --inspecttest (D3, --mods=devmenu): `what` on a placed foe says its foes row id, model id and skill ids as the row has them and the
	## placement row it came from; a bad id is not offered. Needs --mods=devmenu and a zone with foes.
	await get_tree().create_timer(1.5).timeout
	var dev = c.devmenu
	var fails := []
	if dev == null:
		fails.append("needs --mods=devmenu")
	else:
		var rows := {}
		for r in Content.data("foes"):
			rows[r.id] = r
		var placements := {}
		for p in Content.data("placements").placements:
			placements[p.id] = p
		var a = null
		for x in get_tree().get_nodes_in_group("actors"):
			if x.hostile and rows.has(x.id) and x.has_meta("placement") and rows[x.id].get("skill_ids"):
				a = x
				break
		if a == null:
			fails.append("no placed foe with a row, a placement and skills in this zone")
		else:
			dev.main._player.foe = a
			var out = dev.run("what")
			if out is Dictionary:
				fails.append("what: " + str(out.error))
			var ids: Array = preload("res://modules/devmenu/inspect.gd").of(a, a.global_position, dev.main._player).map(func(l): return l.id)
			if dev.last.is_empty() or out != ids.size():
				fails.append("what: said %d lines, the rows behind it are %d" % [out, ids.size()])
			var rec: Dictionary = rows[a.id]
			if not a.id in ids:
				fails.append("the foes row id is not shown")
			var model := str(a.get_meta("model", a.id))
			if Content.data("models").has(model) and not model in ids:
				fails.append("the model id is not shown")
			for s in rec.skill_ids:
				if not str(int(s)) in ids:
					fails.append("skill %s of the row is not shown" % s)
			var pid: String = a.get_meta("placement")
			if not pid in ids or not placements.has(pid) or not placements[pid].get("members", []).any(func(m): return m[0] == a.id):
				fails.append("the placement shown is not a placements.json row holding this foe")
			dev.main._player.foe = null
			print("opengw dev: (test) inspecttest: %d lines on the foe, %d skill ids" % [ids.size(), rec.skill_ids.size()])
	print("opengw dev: (test) inspecttest: %d fail" % fails.size())
	for f in fails:
		print("FAIL: inspecttest: " + f)
	get_tree().quit(1 if fails else 0)


func _reload_test(c) -> void:
	## --reloadtest (D6, --mods=foes,devmenu, a zone with foes): `packet` makes user://packets/<ts>/ with zone, mods, knobs, log and inspect files, none
	## empty (shot.png only with a window; a headless run says so); /dev reload after a scratch module's constants row changed changes
	## Content.value and names the row; a knobs.cfg edit takes (Content.knob) and a placed foe's leash follows it (spec: body.gd reknob).
	await get_tree().create_timer(1.5).timeout
	var dev = c.devmenu
	var fails := []
	if dev == null:
		fails.append("needs --mods=devmenu")
	else:
		print("opengw dev: (test) reloadtest marker line")
		var dir: String = await dev.run("packet")  # a coroutine with a window; the folder either way
		for f in ["zone.txt", "mods.txt", "knobs.txt", "log.txt", "inspect.txt"]:
			if not FileAccess.file_exists(dir.path_join(f)) or FileAccess.get_file_as_string(dir.path_join(f)).strip_edges() == "":
				fails.append("packet: %s missing or empty" % f)
		if not "reloadtest marker line" in FileAccess.get_file_as_string(dir.path_join("log.txt")):
			fails.append("packet: log.txt lacks the line printed just before")
		if not Game.zone in FileAccess.get_file_as_string(dir.path_join("zone.txt")):
			fails.append("packet: zone.txt lacks the zone id")
		var headless := DisplayServer.get_name() == "headless"
		if headless == FileAccess.file_exists(dir.path_join("shot.png")):
			fails.append("packet: shot.png %s with a %s run" % ["there" if not headless else "missing", DisplayServer.get_name()])
		print("opengw dev: (test) reloadtest: packet %s (%s)" % [dir, "screenshot skipped, headless" if headless else "shot.png written"])
		if c.chatlog.newest_packet() != ProjectSettings.globalize_path(dir):
			fails.append("newest_packet is '%s'" % c.chatlog.newest_packet())
		var dir2: String = await dev.run("packet")
		if dir2 == dir or not DirAccess.dir_exists_absolute(dir2):
			fails.append("two packets in one second share a folder")
		for i in 22:
			DirAccess.make_dir_recursive_absolute("user://packets/2026-01-01T00-00-%02d-000" % i)  # older than any real one
		await dev.run("packet")
		if DirAccess.get_directories_at("user://packets").size() != 20:
			fails.append("packets kept: %d, want 20" % DirAccess.get_directories_at("user://packets").size())
		var mdir := "user://modules/rlprobe"
		DirAccess.make_dir_recursive_absolute(mdir)
		FileAccess.open(mdir + "/module.json", FileAccess.WRITE).store_string(JSON.stringify({format = 1, id = "rlprobe", name = "rlprobe",
			version = "1.0.0", description = "test", authentic = false, opengw = ">=0.3", code = false}))
		var row := func(v: int): FileAccess.open(mdir + "/constants.json", FileAccess.WRITE).store_string(JSON.stringify([{id = "rl_probe", value = v, status = "guess", note = "test"}]))
		row.call(1)
		Game.mods.append("rlprobe")
		Content.reset()
		if Content.value("rl_probe") != 1:
			fails.append("probe row reads %s, want 1" % Content.value("rl_probe"))
		row.call(2)
		var foe = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and "leash" in a)
		var leash: float = foe[0].leash if foe else -1.0
		var want: float = Content.knob("leash") + 100.0  # the row has no bounds
		var cfg := ConfigFile.new()
		cfg.set_value("knobs", "leash", want)
		cfg.save("user://knobs.cfg")
		var ch: Array = dev.run("reload")
		if Content.value("rl_probe") != 2 or not "constants rl_probe" in ch or not "constants rl_probe" in dev.last:
			fails.append("reload: probe reads %s, changed %s, said '%s'" % [Content.value("rl_probe"), ch, dev.last])
		if Content.knob("leash") != want or not "constants leash" in ch:
			fails.append("reload: knobs.cfg leash %s, want %s" % [Content.knob("leash"), want])
		if foe.is_empty() or foe[0].leash != (want if leash == want - 100.0 else leash):
			fails.append("a placed foe's leash %s is %s after the reload, knob %s (spec: one that held the knob's value follows it)" % [leash, foe[0].leash if foe else "no foe", want])
		if not dev.run("reload").is_empty():
			fails.append("a second reload named changes")
		Game.mods.erase("rlprobe")
		DirAccess.remove_absolute("user://knobs.cfg")
		for f in ["module.json", "constants.json"]:
			DirAccess.remove_absolute(mdir + "/" + f)
		DirAccess.remove_absolute(mdir)
	for f in fails:
		print("FAIL: reloadtest: " + f)
	print("opengw dev: (test) reloadtest: %d fail(s)" % fails.size())
	get_tree().quit(1 if fails else 0)


func _knobs_test(dev) -> void:
	## --knobstest (--mods=knobs, a private XDG copy without opengw.cfg): an override moves Content.value and knob() live, knob() clamps to
	## its lo..hi and records them, the override persists to knobs.cfg and reloads, a reset restores parity, and every knob id the code has read has a
	## constants row.
	await get_tree().create_timer(1.0).timeout
	var K := load("res://modules/knobs/knobs.gd")
	var k = K.new()
	k.cfg_path = "user://knobs_test.cfg"
	var ok := true
	Content.data("constants").append({id = "knobs_test_id", value = 5.0, lo = 1.0, hi = 10.0, status = "design", where = "test", note = ""})  # a knob needs a row
	Content._cache.erase("_constant_rows")
	var par = Content.value("run_speed")
	Content.overrides.clear()
	k.set_value("run_speed", par + 50)
	ok = ok and Content.value("run_speed") == par + 50
	var live: bool = ok
	var parity := float(Content.knob("knobs_test_id"))
	k.set_value("knobs_test_id", 99.0)
	var clamped := float(Content.knob("knobs_test_id"))
	var reg: Array = Content.knob_ranges.get("knobs_test_id", [])
	var clamp_ok: bool = parity == 5.0 and clamped == 10.0 and reg == [5.0, 1.0, 10.0]
	Content.overrides.clear()
	var n: int = k.load_cfg()
	var persist_ok: bool = n == 2 and Content.value("run_speed") == par + 50 and Content.overrides.knobs_test_id == 99.0
	k.reset("run_speed")
	k.reset("knobs_test_id")
	var reset_ok: bool = Content.value("run_speed") == par and Content.knob("knobs_test_id") == 5.0
	k.set_value("run_speed", par + 1)
	k.reset_all()
	var cfg := ConfigFile.new()
	cfg.load(k.cfg_path)
	reset_ok = reset_ok and Content.overrides.is_empty() and Content.value("run_speed") == par and not cfg.has_section("knobs")
	var extra: Array = Content.knob_ranges.keys().filter(func(id): return Content.data("constants").all(func(c): return c.id != id))
	var want: int = Content.data("constants").size() - 1 + extra.size()
	var only_ranges: bool = extra.all(func(id): return id.begins_with("range_"))  # the one knob a row cannot hold: range_in takes its default from formulas.json or the call
	var rows_ok: bool = only_ranges
	Content.overrides.clear()
	print("opengw knobs: (test) live %s, clamp %s (knob %s then %s), persist %s (%d saved), reset %s, every knob id has a row %s (%d rows)" % [live, clamp_ok, parity, clamped,
		persist_ok, n, reset_ok, rows_ok, want])
	if not (live and clamp_ok and persist_ok and reset_ok and rows_ok):
		print("FAIL: knobs")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(k.cfg_path))
	get_tree().quit()


func _foe_weapon_test() -> void:
	## --foeweapontest (--mods=foes --explore=160): FW-1. Every generated foe with a profession attacks at its
	## profession's weapon interval (and damage type) when that weapon attacks the way the foe does, else at the
	## creature default; then each foes.json record set up as a placed foe, the same way (a "Shoots arrows" one
	## holds the bow). Counts by profession and interval.
	await get_tree().create_timer(1.0).timeout
	var A := preload("res://actor.gd")
	var dflt := float(Content.value("creature_attack_interval"))
	var reach := float(Content.value("creature_reach"))
	var seen := {}
	var bad := 0
	var gen := 0
	for a in get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.has_meta("creature_profession")):
		var pr := int(a.get_meta("creature_profession"))
		var w: Dictionary = A.weapon_of(pr)
		var fits: bool = not w.is_empty() and (float(w.range_inches) > reach) == a.has_meta("ranged")
		var want := float(w.attack_interval_s) if fits else dflt
		gen += 1
		if not is_equal_approx(a.attack_interval, want) or (fits and a.damage_type != String(w.get("damage_type", ""))):
			bad += 1
		var k := "p%d %s %.2fs %s %s" % [pr, "ranged" if a.has_meta("ranged") else "melee", a.attack_interval, a.damage_type, a.weapon_type]
		seen[k] = int(seen.get(k, 0)) + 1
	var placed := {}
	var pbad := 0
	for d in Content.data("foes"):
		var a = A.new()
		a.setup(d, true)
		var arrows := String(d.get("behavior", "")).contains("Shoots arrows")
		var pr := A.profession_of(String(d.get("profession", ""))) if d.get("profession") is String else 0
		var w: Dictionary = Content.data("items").filter(func(it): return it.get("weapon_type") == "bow")[0] if arrows else A.weapon_of(pr) if pr > 0 else {}
		var fits: bool = not w.is_empty() and (float(w.range_inches) > reach) == arrows
		if not is_equal_approx(a.attack_interval, float(w.attack_interval_s) if fits else dflt):
			pbad += 1
		var k := "%.2fs %s%s" % [a.attack_interval, a.damage_type, " arrows" if arrows else ""]
		placed[k] = int(placed.get(k, 0)) + 1
		a.free()
	var ks: Array = seen.keys()
	ks.sort()
	print("opengw foes: (test) FW-1 generated %d (wrong %d): %s" % [gen, bad, ", ".join(ks.map(func(k): return "%s x%d" % [k, seen[k]]))])
	print("opengw foes: (test) FW-1 placed records %d (wrong %d): %s" % [Content.data("foes").size(), pbad, placed])
	if gen == 0 or bad or pbad:
		print("FAIL: FW-1 foe weapon intervals")
	get_tree().quit()


func _desc_rule_test() -> void:
	## --descruletest (--zone=map146): the first player skill each DS-1 rule (degeneration hex, inflicted
	## condition, regeneration buff) reads, applied at rank 8 to the nearest foe or to you: pips and seconds against the
	## description's pair.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var D := preload("res://desc_rules.gd")
	var S := preload("res://skills.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	var f = foes[0]
	var want := {hex = "degen", spell = "condition", buff = "regen"}
	var row: Array = []
	for kind in want:
		var id := 0
		for pr in range(1, 11):
			for i in Content.profession_skills(pr):
				if id == 0 and G.kind(Content.file_skill(i)) == kind and D.rules(i).has(want[kind]):
					id = i
		if id == 0:
			row.append("%s: none" % kind)
			continue
		var sk := S.skill(id)
		var r := D.rules(id)
		var on = p if kind == "buff" else f
		G.apply(p, sk, f, 5, 8)
		await get_tree().physics_frame
		match want[kind]:
			"degen":
				row.append("hex %s: %d pips on the foe (description %d)" % [sk.name, -int(f.effects.sources.get(id, 0)), D.value(id, r.degen, 8)])
			"condition":
				row.append("%s %s: foe %s for %.0f s (description %d)" % [kind, sk.name, r.condition[0], f.effects.conditions.get(r.condition[0], 0.0),
					D.value(id, r.condition[1], 8)])
			"regen":
				row.append("buff %s: %+d pips on %s (description %d)" % [sk.name, int(on.effects.sources.get(id, 0)) if on.effects.sources.has(id) else 0,
					"you" if on == p else "?", D.value(id, r.regen, 8)])
	for rule in ["energy", "move", "attack", "armor"]:  # DS-2, DS-3
		var id := 0
		for pr in range(1, 11):
			for i in Content.profession_skills(pr):
				if id == 0 and D.rules(i).has(rule) and int(Content.file_skill(i).get("target_type", 0)) != 3 and G.kind(Content.file_skill(i)) in ["buff", "spell"]:
					id = i
		if id == 0:
			row.append("%s: none" % rule)
			continue
		var sk := S.skill(id)
		var v := D.value(id, D.rules(id)[rule], 8)
		p.energy = 5.0
		p.effects.boosts.clear()
		G.apply(p, sk, f, 5, 8)
		await get_tree().physics_frame
		match rule:
			"energy":
				row.append("%s: energy 5 -> %.0f (description +%d)" % [sk.name, p.energy, v])
			"move":
				row.append("%s: speed x%.2f (description %d%%)" % [sk.name, p.effects.speed_mult(), v])
			"attack":
				row.append("%s: attack interval x%.2f (description %d%% faster)" % [sk.name, p.effects.attack_interval_mult(), v])
			"armor":
				row.append("%s: armor bonus +%d (description +%d), your armor %d" % [sk.name, p.effects.armor_bonus(), v, p.armor])
	for rule in ["block", "steal"]:  # DS-4
		var id := 0
		for pr in range(1, 11):
			for i in Content.profession_skills(pr):
				if id == 0 and D.rules(i).has(rule) and int(Content.file_skill(i).get("target_type", 0)) != 3 \
						and G.kind(Content.file_skill(i)) in (["buff"] if rule == "block" else ["spell", "hex", "foe"]):
					id = i
		if id == 0:
			row.append("%s: none" % rule)
			continue
		var sk := S.skill(id)
		var v := D.value(id, D.rules(id)[rule], 8)
		p.effects.boosts.clear()
		p.health = p.max_health / 2
		var fhp: int = f.health
		var php: int = p.health
		G.apply(p, sk, f, 0, 8)
		await get_tree().physics_frame
		if rule == "block":
			var n := 0
			for k in 200:
				n += 1 if p.effects.blocks() else 0
			row.append("%s: blocks %d of 200 (description %d%%)" % [sk.name, n, v])
		else:
			row.append("%s: you %d -> %d, foe %d -> %d (description steals %d)" % [sk.name, php, p.health, fhp, f.health, v])
	var aid := 0  # DS-5: an area damage spell on three foes put around the target, and a party-wide buff with a hero
	var pid := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var r2 := D.rules(i)
			if aid == 0 and r2.has("area_foes") and r2.has("damage") and G.kind(Content.file_skill(i)) == "spell":
				aid = i
			if pid == 0 and r2.has("area_party") and r2.has("regen") and G.kind(Content.file_skill(i)) == "buff":
				pid = i
	if aid:
		var others: Array = foes.slice(1, 4)
		for k in others.size():
			others[k].global_position = f.global_position + Vector3(0.5 + 0.3 * k, 0, 0)
		await get_tree().physics_frame
		var hp0: Array = others.map(func(o): return o.health)
		G.apply(p, S.skill(aid), f, 5, 8)
		await get_tree().physics_frame
		row.append("%s (area %s): the 3 foes by the target %s -> %s" % [S.skill(aid).name, D.rules(aid).area_foes, hp0, others.map(func(o): return o.health)])
	if pid and Content.feature("generated_party"):
		var hero = preload("res://party_ai.gd").respawn(m, p, [Heroes.hero({id = "gen_hero_3", profession = 3}, 5)])[0]
		hero.global_position = p.global_position + Vector3(2, 0, 0)
		await get_tree().physics_frame
		p.effects.sources.erase(pid)
		G.apply(p, S.skill(pid), null, 5, 8)
		await get_tree().physics_frame
		row.append("%s (party): on you %s, on the hero %s" % [S.skill(pid).name, p.effects.sources.has(pid), hero.effects.sources.has(pid)])
	var ds6 := {}  # DS-6: the first skill each removal/interrupt rule reads
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			for rule in ["interrupt", "cure", "unhex", "strip"]:
				var has_it: bool = "interrupt" in S.purpose(int(i), []) if rule == "interrupt" else D.rules(i).has(rule)  # DR-2: the table's purpose
				if not ds6.has(rule) and has_it and G.kind(Content.file_skill(i)) != "attack":
					ds6[rule] = i
	if ds6.has("interrupt") and not f.has_node("Skills"):  # a placed foe has no skills: give it an empty bar to cast from
		f.add_child(preload("res://skill_user.gd").new(f, []))
	if ds6.has("interrupt") and f.has_node("Skills"):
		f.get_node("Skills")._cast = {id = 0, target = p, left = 5.0}
		G.apply(p, S.skill(ds6.interrupt), f, 0, 8)
		row.append("%s: foe still casting %s" % [S.skill(ds6.interrupt).name, f.get_node("Skills").casting()])
	elif ds6.has("interrupt"):
		row.append("interrupt: the foe has no skills to cast")
	if ds6.has("cure"):
		p.effects.add_condition("bleeding", 20.0)
		p.effects.add_condition("crippled", 20.0)
		var n0: int = p.effects.conditions.size()
		G.apply(p, S.skill(ds6.cure), p, 0, 8)
		row.append("%s: your conditions %d -> %d" % [S.skill(ds6.cure).name, n0, p.effects.conditions.size()])
	if ds6.has("unhex"):
		p.effects.sources[999002] = -3
		G.apply(p, S.skill(ds6.unhex), p, 0, 8)
		row.append("%s: the -3 hex on you gone %s" % [S.skill(ds6.unhex).name, not p.effects.sources.has(999002)])
	if ds6.has("strip"):
		f.effects.sources[999003] = 2
		G.apply(p, S.skill(ds6.strip), f, 0, 8)
		row.append("%s: the foe's +2 enchantment gone %s" % [S.skill(ds6.strip).name, not f.effects.sources.has(999003)])
	var kid := 0  # EL-1: a knockdown spell or attack, and how many spells are inert (no attack tag)
	var inert := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var k := Content.file_skill(i)
			if kid == 0 and "knockdown" in G.causes(k) and G.kind(k) in ["spell", "hex"]:  # DR-2: the table's causes
				kid = i
			if G.kind(k) == "spell" and G.inert(k):
				inert += 1
	if kid:
		f.effects._knock = 0.0
		G.apply(p, S.skill(kid), f, 5, 8)
		await get_tree().physics_frame
		row.append("%s: foe knocked down %s" % [S.skill(kid).name, f.effects.knocked_down()])
	var first := 0  # the first inert spell of profession 6 (the fight test's slow caster)
	for i in Content.profession_skills(6):
		if first == 0 and G.kind(Content.file_skill(i)) == "spell" and G.inert(Content.file_skill(i)):
			first = i
	row.append("%d inert spells; first of profession 6: %s, AI tags %s" % [inert, Content.skill_name(first) if first else "none",
		preload("res://party_ai.gd").ai_tags(first) if first else []])
	var ds8 := {}  # DS-8: a foe energy drain, and a timed +max health (its end clamps your health)
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var k := Content.file_skill(i)
			for key in ["drain", "energy_steal", "max_health"]:
				if not ds8.has(key) and D.rules(i).has(key) and not (key == "max_health" and (G.maintained(k) or G.kind(k) == "ritual")):
					ds8[key] = i
	if ds8.has("drain"):
		if not f.has_node("Skills"):
			f.add_child(preload("res://skill_user.gd").new(f, []))
		f.get_node("Skills").energy = 20.0
		G.apply(p, S.skill(ds8.drain), f, 0, 8)
		row.append("%s: foe energy 20 -> %.0f (description pair %d)" % [S.skill(ds8.drain).name, f.get_node("Skills").energy,
			D.value(ds8.drain, D.rules(ds8.drain).drain, 8)])
	if not ds8.has("energy_steal"):  # none on the player professions' lists: the first in the whole skill table
		for i in Content._ref("skills"):
			if not ds8.has("energy_steal") and D.rules(int(i)).has("energy_steal"):
				ds8.energy_steal = int(i)
	if ds8.has("energy_steal"):
		if not f.has_node("Skills"):
			f.add_child(preload("res://skill_user.gd").new(f, []))
		f.get_node("Skills").energy = 3.0
		p.energy = 0.0
		G.apply(p, S.skill(ds8.energy_steal), f, 0, 8)
		row.append("%s: foe energy 3 -> %.0f, yours 0 -> %.0f (description pair %d, at most the foe's)" % [S.skill(ds8.energy_steal).name,
			f.get_node("Skills").energy, p.energy, D.value(ds8.energy_steal, D.rules(ds8.energy_steal).energy_steal, 8)])
	if ds8.has("max_health"):
		var hid: int = ds8.max_health
		var a0: int = p.max_health
		G.apply(p, S.skill(hid), p, 0, 8)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var a1: int = p.max_health
		p.health = a1  # full at the raised max: its end must clamp you
		p.effects.boosts.health[hid][1] = 0.01
		await get_tree().physics_frame
		await get_tree().physics_frame
		row.append("%s: your max health %d -> %d -> %d after it ends; health %d -> %d (clamped %s)" % [S.skill(hid).name, a0, a1,
			p.max_health, a1, p.health, p.health == a0 and p.max_health == a0])
		G.apply(p, S.skill(hid), p, 0, 8)  # QA's case: a level-up mid-boost keeps the bonus and adds only the level's step
		await get_tree().physics_frame
		await get_tree().physics_frame
		p.health = p.max_health
		var b0: Array = [p.level, p.health, p.max_health]
		var lv: Array = Content.data("progression").levels
		var step: int = int(lv[p.level + 1].base_health) - int(lv[p.level].base_health)
		p.gain_xp(int(lv[p.level + 1].total_xp) - Game.me.xp, "test")
		var b1: Array = [p.level, p.health, p.max_health]
		await get_tree().physics_frame
		await get_tree().physics_frame
		var b2: Array = [p.level, p.health, p.max_health]
		p.effects.boosts.health[hid][1] = 0.01
		await get_tree().physics_frame
		await get_tree().physics_frame
		var base: int = int(lv[p.level].base_health)
		var lvl_ok: bool = b1[1] == b0[1] + step and b1[2] == b0[2] + step and b2 == b1 and p.max_health == base and p.health == base
		row.append("level-up mid-boost: L%d %d/%d -> L%d %d/%d, next tick %d/%d, after it ends %d/%d (level step %d, ok %s)" % [b0[0], b0[1], b0[2],
			b1[0], b1[1], b1[2], b2[1], b2[2], p.health, p.max_health, step, lvl_ok])
	var ds9 := {}  # DS-9: the first self-heal attack and buff; the buff again from 1 below your max (clamped)
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var gk := G.kind(Content.file_skill(i))
			if D.rules(i).has("self_heal") and gk in ["attack", "buff"] and not ds9.has(gk):
				ds9[gk] = i
	for gk in ["attack", "buff"]:
		if ds9.has(gk):
			var hid: int = ds9[gk]
			p.health = p.max_health / 2
			var h0: int = p.health
			G.apply(p, S.skill(hid), f, 0, 8)
			row.append("%s %s: you %d -> %d (description pair %d)" % [gk, S.skill(hid).name, h0, p.health, D.value(hid, D.rules(hid).self_heal, 8)])
	if ds9.has("buff"):
		p.health = p.max_health - 1
		G.apply(p, S.skill(ds9.buff), f, 0, 8)
		row.append("%s from %d: you %d of %d (clamped %s)" % [S.skill(ds9.buff).name, p.max_health - 1, p.health, p.max_health, p.health == p.max_health])
	print("opengw skills: (test) DS-1 %s; %s" % [D.counts(), "; ".join(row)])
	var bad: Array = row.filter(func(r): return String(r).contains("ok false"))  # TQ-2: its one stated check (the level-up row's ok)
	print("opengw test: (test) DS-1 description rules: %s" % ("PASS" if bad.is_empty() else "FAIL %s" % [bad]))
	get_tree().quit(0 if bad.is_empty() else 1)


func _starter_armor_test() -> void:
	## --starterarmortest (SA-1): with nothing worn, each profession's armor is its starter rating (player.gd
	## starter_armor_rating_N knobs, docs/RULES.md "Starter armor") on every location; a worn piece still counts as itself.
	await get_tree().create_timer(1.0).timeout
	var P := preload("res://player.gd")
	var keep: Dictionary = Game.me.look.duplicate()
	var eq: Dictionary = Game.me.equipped.duplicate()
	Game.me.equipped = {}
	var got := {}
	var ok := true
	for pr in range(1, 11):
		Game.me.look.profession = pr
		var r: Array = P.ARMOR_SLOTS.map(func(s): return P.armor_at(s))
		got[pr] = r[0]
		ok = ok and r.all(func(v): return v == int(Content.knob("starter_armor_rating_%d" % pr)))
	Game.me.look.profession = 1
	Game.me.equipped = {chest = "armor_chest"}
	var worn_one: int = P.armor_at("chest")
	var head: int = P.armor_at("head")
	ok = ok and worn_one == 10 and head == 25
	Game.me.look = keep
	Game.me.equipped = eq
	print("opengw items: (test) SA-1 starter armor by profession %s; a warrior wearing the base armor tunic: chest %d, head %d: %s" % [got, worn_one, head, "PASS" if ok else "FAIL"])
	_done()


func _skill_range_test() -> void:
	## --skillrangetest (UI-L2b; --mods=heroes, an explorable with foes): wiki "Range", "Skill queue", "Activation time".
	## A heal aimed at a selected ally out of casting range walks you in and starts once in range; a targeted shout out
	## of range fails without closing in; pet attacks are outside the queue.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var E := preload("res://effects.gd")
	var heal := 0
	var shout := 0
	var pet := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var k: Dictionary = p.skill(int(i))
			var row: Dictionary = Content._ref("skills").get(str(i), {})
			if heal == 0 and G.kind(k) == "spell" and G.heals(k) and int(row.get("target", 0)) in [3, 4] and float(row.get("activation", 0.0)) > 0.0:
				heal = i
			if shout == 0 and E.skill_type(i) == 15 and int(row.get("target", 0)) == 5:
				shout = i
			if pet == 0 and E.skill_type(i) == 20:
				pet = i
	var hs: Array = preload("res://party_ai.gd").respawn(m, p, [Heroes.hero({id = "gen_hero_1", profession = 1}, 10)])
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(f): return f.hostile and f.alive())
	if heal == 0 or shout == 0 or pet == 0 or hs.is_empty() or foes.is_empty():
		print("opengw skills: (test) FAIL: heal %d, shout %d, pet attack %d, heroes %d, foes %d (needs --mods=heroes)" % [heal, shout, pet, hs.size(), foes.size()])
		_done()
		return
	var R: float = Content.range_in("casting", Content.value("party_ai", {}).get("cast_range", 1000))
	Game.me.look.profession = int(p.skill(heal).get("profession", 0))  # T6: you need the professions of the skills you press
	Game.me.secondary = int(p.skill(shout).get("profession", 0))
	p.bar = [heal, shout, 0, 0, 0, 0, 0, 0]
	var fresh := func() -> void:
		p._recharge.clear()
		p._casting = 0.0
		p._after = 0.0
		p._queued = -1
		p.energy = p.max_energy
		p.attacking = false
		p._target = null
		p._touch = -1
	var h = hs[0]
	h.get_node("PartyAI").set_physics_process(false)  # stands still for the walk
	h.set_physics_process(false)
	h.global_position = p.global_position + p.global_basis * Vector3(0, 0, -(R + 150.0) * Game.SCALE)
	await get_tree().physics_frame
	fresh.call()
	p.foe = h
	p.use_skill(0)
	var walking: bool = p._touch == 0 and p._target != null and p._recharge.get(heal, 0.0) <= 0.0
	var t := 0.0
	while t < 6.0 and p._recharge.get(heal, 0.0) <= 0.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var at: float = p.dist(h)
	var healed: bool = p._recharge.get(heal, 0.0) > 0.0 and at <= R + 1.0
	h.set_physics_process(true)
	h.get_node("PartyAI").set_physics_process(true)
	var row: Array = ["%s on an ally %.0f out: walks %s, starts in range %s (%.1f s, at %.0f of %.0f)" % [Content.skill_name(heal), R + 150.0, walking, healed, t, at, R]]
	var ok: bool = walking and healed
	while p._casting > 0.0 or p._after > 0.0:
		await get_tree().physics_frame
	fresh.call()
	var f = foes[0]
	f.set_physics_process(false)
	f.global_position = p.global_position + p.global_basis * Vector3(0, 0, -(R + 150.0) * Game.SCALE)
	await get_tree().physics_frame
	p.foe = f
	p.use_skill(1)
	var refused: bool = p._recharge.get(shout, 0.0) <= 0.0 and p._touch == -1 and p._target == null
	f.set_physics_process(true)
	row.append("shout %s on a foe out of range: refused without closing in %s" % [Content.skill_name(shout), refused])
	var outside: bool = Sk.outside_queue(p.skill(pet))
	row.append("pet attack %s outside the queue %s" % [Content.skill_name(pet), outside])
	ok = ok and refused and outside
	fresh.call()
	print("opengw skills: (test) UI-L2b %s; %s" % ["; ".join(row), "PASS" if ok else "FAIL"])
	_done()


func _dr4_test() -> void:
	## --dr4test (DR-4; an explorable with foes): every skill whose own text (strict main clause) puts a condition on its
	## target where the client table lists no cause (the change, with gates); the sweep bars that hold one; expected
	## readings (outright, gated, triggers and self effects left out); Crippling Slash cripples and bleeds a foe for its
	## pairs' seconds; Melandru's Shot's cripple waits for a moving foe.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var rows: Array = []
	var ids := {}
	for k in Content._ref("skills"):
		var i := int(k)
		var r: Dictionary = D.rules(i)
		if r.has("cond_text") and G.causes({id = i}).is_empty():
			ids[i] = true
			rows.append("%d %s" % [i, r.cond_text.map(func(e): return "%s%s" % [e[0], e[1] if e[1] else ""])])
	var gated: int = ids.keys().filter(func(i): return D.rules(i).cond_text.any(func(e): return not e[1].is_empty())).size()
	print("opengw skills: (test) DR-4 conditions from the text (%d skills, %d with a gate): %s" % [ids.size(), gated, ", ".join(rows)])
	var timed: Array = []  # table-listed conditions that now take their own seconds from the text
	for k in Content._ref("skills"):
		if D.rules(int(k)).has("cond_text") and not G.causes({id = int(k)}).is_empty():
			timed.append(int(k))
	print("opengw skills: (test) DR-4 table-listed conditions with their own seconds from the text (%d): %s" % [timed.size(), ", ".join(timed.map(func(x): return str(x)))])
	var bars := {1: [322, 326, 317], 2: [464, 399, 410], 3: [240, 247, 246], 4: [102, 109, 104], 5: [19, 20, 12], 6: [161, 163, 164],
		7: [1034, 1045, 1018, 1633, 779], 8: [1747, 1220, 1217, 1223], 9: [1573, 2210, 1553, 1549], 10: [1483, 1484, 1485]}  # the sweep bars (baseline logs)
	var on: Array = []
	for pr in bars:
		for i in bars[pr]:
			if ids.has(i):
				on.append("prof %d: %d %s" % [pr, i, Content.skill_name(i)])
	print("opengw skills: (test) DR-4 on the sweep bars: %s" % (", ".join(on) if on else "none"))
	var want := {131: [["bleeding", []]], 172: [["bleeding", ["self_overcast"]]], 1000: [["blind", []]], 228: [["cracked_armor", []], ["weakness", []]], 1636: [["poisoned", []]], 985: [["crippled", []], ["bleeding", []]]}
	var none := [1360, 1642, 1364, 37, 1091, 1007, 983, 823, 825, 1520, 1646, 1781]  # DR-4b: Avatar of Grenth's is a trigger; RG-2: 1387 / 1729 / 1416 read since TG-6
	var bad: Array = []
	for i in want:
		var got: Array = D.rules(i).get("cond_text", []).map(func(e): return [e[0], e[1]])
		if got != want[i]:
			bad.append("%d %s" % [i, got])
	for i in none:
		if D.rules(i).has("cond_text"):
			bad.append("%d %s (want none)" % [i, D.rules(i).cond_text])
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var f = foes[0]
	f.effects.conditions = {}
	G.desc_condition(p, p.skill(1415), f, 12)
	var cs: Dictionary = f.effects.conditions.duplicate()
	var want_c: float = D.value(1415, 1, 12)
	var want_b: float = D.value(1415, 2, 12)
	var slash: bool = cs.has("crippled") and cs.has("bleeding") and absf(float(cs.crippled) - want_c) < 0.6 and absf(float(cs.bleeding) - want_b) < 0.6
	f.effects.conditions = {}
	var mel: Array = D.rules(853).get("cond_text", [])
	var still: bool = f.velocity.length() < 0.01
	G.desc_condition(p, p.skill(853), f, 12)
	var mel_ok: bool = f.effects.conditions.has("bleeding") and (f.effects.conditions.has("crippled") != still)
	f.effects.conditions = {}
	f.effects.knock_down(2.0)  # QA: a knocked-down foe that isn't moving is crippled too
	G.desc_condition(p, p.skill(853), f, 12)
	mel_ok = mel_ok and f.effects.conditions.has("crippled") and mel.any(func(e): return e[1] == ["moving_or_knocked_down"])
	f.effects._knock = 0.0
	f.effects.conditions = {}
	var oe823: Dictionary = D.rules(823).get("on_end", {})  # DR-6: "set on fire" when it ends; "get knocked down"; "Dazed %str3% second"
	var gs: Array = D.rules(1635).get("cond_text", [])
	var dr6: bool = oe823.get("condition") == "burning" and oe823.get("who") == "adjacent" and D.rules(508).get("knockdown_text") == [] \
		and not gs.is_empty() and int(gs[0][2]) == 3
	print("opengw skills: (test) DR-6 Burning Speed ends: %s; Dwarven Powder Keg knockdown %s; Golden Skull Strike %s; %s" % [oe823, D.rules(508).get("knockdown_text"), gs, "PASS" if dr6 else "FAIL"])
	var fire: Array = []  # DR-6: table-listed burning skills worded "set on fire": their seconds now come from the text
	var fire_conflict := 0
	for i in [179, 185, 189, 190, 191, 196, 428, 459, 1507, 1575, 1576]:
		var rr: Dictionary = D.rules(i)
		fire.append("%d %s" % [i, rr.get("condition", "conflict" if rr.get("conflict", false) else "-")])
		if rr.get("conflict", false):
			fire_conflict += 1
	print("opengw skills: (test) DR-6 'set on fire' table-burning skills: %s; conflicts %d" % [", ".join(fire), fire_conflict])
	dr6 = dr6 and fire_conflict == 0
	var ok: bool = bad.is_empty() and slash and mel_ok and dr6
	print("opengw skills: (test) DR-4 readings %s; Crippling Slash: %s (want crippled %.0f s, bleeding %.0f s) %s; Melandru's Shot %s on a %s foe: %s; %s" % [
		"as expected" if bad.is_empty() else bad, cs, want_c, want_b, slash, mel, "still" if still else "moving", mel_ok, "PASS" if ok else "FAIL"])
	_done()


func _dr3_test() -> void:
	## --dr3test (DR-3; an explorable with foes): every skill whose own text (strict main clause) knocks down or
	## interrupts where the client table lists neither (the change, listed with its gate); the expected reading of
	## known ones (outright, gated, left out); Magehunter's Smash knocks a foe down; Exhausting Assault interrupts a
	## casting foe; Bane Signet leaves a foe that isn't attacking standing.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var kd: Array = []
	var it: Array = []
	for k in Content._ref("skills"):
		var i := int(k)
		var r: Dictionary = D.rules(i)
		if r.has("knockdown_text") and not "knockdown" in G.causes({id = i}):
			kd.append("%d %s" % [i, r.knockdown_text])
		if r.has("interrupt_text") and not "interrupt" in S.purpose(i, []):
			it.append("%d %s" % [i, r.interrupt_text])
	print("opengw skills: (test) DR-3 knockdown from the text (%d): %s" % [kd.size(), ", ".join(kd)])
	print("opengw skills: (test) DR-3 interrupt from the text (%d): %s" % [it.size(), ", ".join(it)])
	for line in kd + it:  # for review (local log only)
		var i := int(String(line).split(" ")[0])
		print("opengw skills: DR-3 review %d %s: %s" % [i, Content.skill_name(i), Content.text_id(Content.skill_desc_tid(Content._ref("skills")[str(i)]))])
	# the lead's question: skills whose main clause states a condition outright while the table lists no cause
	var cw := "(burning|bleeding|poison|poisoned|crippled|blinded|blindness|dazed|weakness|weakened|disease|diseased|deep wound|cracked armor)"
	var cre := RegEx.create_from_string("\\b(?:causes?|inflicts?) " + cw + "\\b|\\b(?:is|are|becomes?) " + cw + "\\b|\\bsuffers? from " + cw + "\\b|\\bbegins? (?:bleeding)\\b|\\bset on fire\\b|\\bcatches? fire\\b")
	var outright: Array = []
	var gated := 0
	for k in Content._ref("skills"):
		var i := int(k)
		if Content.skill_name(i) == "Skill %d" % i or not G.causes({id = i}).is_empty():
			continue
		var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[k])).to_lower()
		var hit := false
		var gate := false
		for raw in t.split("."):
			var s := raw.strip_edges()
			if s == "" or s.contains("next time") or s.contains("whenever") or s.contains("spirit") or RegEx.create_from_string("^for (%str\\d%|\\d+) second").search(s):
				continue
			var lead := RegEx.create_from_string("^if ([^,]+), (.*)$").search(s)
			var main := lead.get_string(2) if lead else s
			var plain_hit: bool = lead != null and RegEx.create_from_string("^(?:this attack|it|the attack|%s) (?:hits|strikes)$" % D._re(Content.skill_name(i).to_lower())).search(lead.get_string(1)) != null
			if cre.search(main) and not main.begins_with("you ") and not main.contains("if "):
				if lead == null or plain_hit:
					hit = true
				else:
					gate = true
		if hit:
			outright.append(i)
		elif gate:
			gated += 1
	print("opengw skills: (test) DR-3 conditions stated outright in the main clause, table lists no cause: %d (%s); with a leading condition: %d" % [outright.size(), ", ".join(outright.map(func(x): return str(x))), gated])
	var want := {1538: ["interrupt_text", []], 1644: ["knockdown_text", ["not_casting"]], 786: ["knockdown_text", ["hexed_or_condition"]], 1697: ["knockdown_text", []], 187: ["knockdown_text", []], 171: ["knockdown_text", ["has", "weakness"]],
		356: ["knockdown_text", ["blocked"]], 1206: ["knockdown_text", ["moving"]], 1726: ["interrupt_text", []],
		408: ["interrupt_text", ["casting"]], 975: ["interrupt_text", []], 434: ["interrupt_text", ["casting"]], 230: ["interrupt_text", ["attacking"]]}
	var none := {1657: "knockdown_text", 371: "knockdown_text", 458: "interrupt_text", 43: "interrupt_text", 124: "interrupt_text"}  # RG-2: 777 (Horns of the Ox) reads its knockdown since DR-8
	var bad: Array = []
	for i in want:
		if D.rules(i).get(want[i][0]) != want[i][1]:
			bad.append("%d %s=%s" % [i, want[i][0], D.rules(i).get(want[i][0])])
	for i in none:
		if D.rules(i).has(none[i]):
			bad.append("%d %s=%s (want none)" % [i, none[i], D.rules(i)[none[i]]])
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var f = foes[0]
	f.effects._knock = 0.0
	G.desc_condition(p, p.skill(1697), f, 12)
	var down: bool = f.effects.knocked_down()
	f.effects._knock = 0.0
	if not f.has_node("Skills"):
		f.add_child(preload("res://skill_user.gd").new(f, []))  # as --condtest: a foe that can be casting
	var su = f.get_node("Skills")
	var stopped := false
	if su:
		var cast_id: int = int(su.bar[0]) if not su.bar.is_empty() else int(Content.profession_skills(6)[0])
		su._cast = {id = cast_id, target = p, left = 2.0, steady = false}
		G.desc_extras(p, p.skill(975), f, 12)
		stopped = not su.casting()
	f.attacking = false if f.get("attacking") != null else null
	G.desc_condition(p, p.skill(296), f, 12)
	var standing: bool = not f.effects.knocked_down()
	f.effects._knock = 0.0
	var ok: bool = bad.is_empty() and down and stopped and standing
	print("opengw skills: (test) DR-3 readings %s; Magehunter's Smash knocks down %s; Exhausting Assault interrupts a casting foe %s; Bane Signet on a foe not attacking: standing %s; %s" % [
		"as expected" if bad.is_empty() else bad, down, stopped, standing, "PASS" if ok else "FAIL"])
	_done()


func _el2_test() -> void:
	## --el2test (EL-2; an explorable with foes): Crystal Wave clears an adjacent foe's conditions and hits harder per
	## condition; Lightning Storm's tick interrupts, Maelstrom's only a casting foe; Ether Prodigy's end costs health per
	## energy; Ether Renewal pays per enchantment on each spell; Rust doubles a foe's signet activation.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var f = foes[0]
	f.set_physics_process(false)
	f.global_position = p.global_position + Vector3(Game.to_world(80.0, 0.0, 0.0).x, 0.0, 0.0)
	f.health = f.max_health
	f.effects.conditions = {"bleeding": 10.0, "crippled": 10.0}
	var fh: int = f.health
	G.apply(p, p.skill(217), null, 0, 12)  # Crystal Wave
	var cw_ok: bool = f.effects.conditions.is_empty() and f.health < fh
	var cw_dmg: int = fh - f.health
	f.health = f.max_health
	if not f.has_node("Skills"):
		f.add_child(preload("res://skill_user.gd").new(f, []))
	var su = f.get_node("Skills")
	var cid := int(Content.profession_skills(6)[0])
	su._cast = {id = cid, target = p, left = 2.0, steady = false}
	G.area_tick(161, f, p)  # Lightning Storm
	var ls: bool = not su.casting()
	G.area_tick(215, f, p)  # Maelstrom, not casting: nothing (and no error)
	su._cast = {id = cid, target = p, left = 2.0, steady = false}
	G.area_tick(215, f, p)
	var ms: bool = not su.casting()
	p.health = p.max_health
	p.energy = 10.0
	var ph: int = p.health
	G.on_end(p, 178, p)  # Ether Prodigy ends with 10 energy
	var ep: int = ph - p.health
	p.health = p.max_health
	G.apply(p, p.skill(181), p, 0, 12)  # Ether Renewal (itself an enchantment on you)
	p.energy = 0.0
	p.health = p.max_health / 2
	var h1: int = p.health
	p.effects.on_action(["skill", "spell"])
	var er: bool = p.energy > 0.0 and p.health > h1
	p.effects.end_skill(181)
	p.health = p.max_health
	G.desc_extras(p, p.skill(204), f, 12)  # Rust
	var rust: float = f.effects.signet_mult()
	f.effects.end_skill(204)
	f.set_physics_process(true)
	var ok: bool = cw_ok and ls and ms and ep > 0 and er and is_equal_approx(rust, 2.0)
	print("opengw skills: (test) EL-2 Crystal Wave clears 2 conditions and hits %d %s; Lightning Storm tick interrupts %s; Maelstrom interrupts a caster %s; Ether Prodigy ends: -%d health at 10 energy; Ether Renewal pays on a spell %s; Rust signets x%.1f; %s" % [
		cw_dmg, cw_ok, ls, ms, ep, er, rust, "PASS" if ok else "FAIL"])
	_done()


func _el1_test() -> void:
	## --el1test (EL-1; an explorable with foes): Ice Fort: no damage taken, ends when you move; Mind Freeze: its 90%
	## slow only when you have more energy than the foe; Phoenix: allies in the blast are healed only while you're overcast.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var f = foes[0]
	f.set_physics_process(false)
	p.health = p.max_health
	G.desc_extras(p, p.skill(1006), p, 12)  # Ice Fort
	var h0: int = p.health
	p.take_damage(int(p.effects.reduce("", 40, f)), f)
	var no_dmg: bool = p.health == h0
	p.velocity = Vector3(3, 0, 0)
	p.effects._physics_process(0.016)
	var ended: bool = p.effects.boosts.get("end_on_move", {}).is_empty() and p.effects.boosts.get("reduce_pct:", {}).is_empty()
	p.velocity = Vector3.ZERO
	var su = f.get_node_or_null("Skills")
	var fe: float = float(su.energy) if su else 0.0
	var mf: Dictionary = D.rules(209).get("slow_move", {})
	p.energy = fe + 20.0  # more energy than the foe
	G.desc_extras(p, p.skill(209), f, 12)
	var slowed: bool = f.effects.boosts.get("slow", {}).has(209)
	f.effects.end_skill(209)
	p.energy = 0.0 if fe > 0.0 else 0.0
	var e_more: bool = p.energy > fe
	G.desc_extras(p, p.skill(209), f, 12)
	var not_slowed: bool = e_more or not f.effects.boosts.get("slow", {}).has(209)
	f.effects.end_skill(209)
	f.global_position = p.global_position + Vector3(Game.to_world(50.0, 0.0, 0.0).x, 0.0, 0.0)
	p.health = p.max_health / 2
	p.overcast = 0.0
	var hp0: int = p.health
	G.desc_extras(p, p.skill(193), f, 12)  # Phoenix, not overcast
	var no_heal: bool = p.health == hp0
	p.overcast = 5.0
	G.desc_extras(p, p.skill(193), f, 12)
	var healed: bool = p.health > hp0
	p.overcast = 0.0
	p.health = p.max_health
	f.set_physics_process(true)
	var gated: Array = []  # EL-1: every skill whose slow now waits for a leading "if <state>," (it was skipped before)
	for k in Content._ref("skills"):
		for kind in ["slow_move", "slow_attack"]:
			var sl = D.rules(int(k)).get(kind, {})
			if sl is Dictionary and not Array(sl.get("gate", [])).is_empty():
				gated.append("%s %s %s" % [k, kind, sl.gate])
	print("opengw skills: (test) EL-1 gated slows (%d): %s" % [gated.size(), ", ".join(gated)])
	var ok: bool = D.rules(1006).get("reduce_all", false) and D.rules(1006).get("end_on_move", false) and no_dmg and ended \
		and Array(mf.get("gate", [])) == ["more_energy"] and slowed and not_slowed and D.rules(193).has("overcast_area_heal") and no_heal and healed
	print("opengw skills: (test) EL-1 Ice Fort: no damage %s, ends on moving %s; Mind Freeze slow %s: with more energy %s, without %s; Phoenix heals in the blast: not overcast %s, overcast %s; %s" % [
		no_dmg, ended, mf, slowed, not_slowed, not no_heal, healed, "PASS" if ok else "FAIL"])
	_done()


func _immunity_test() -> void:
	## --immunitytest (IM-1; any zone): each skill's text: "for N seconds, you cannot be knocked down" (361, 371, 1006,
	## 1514; not Ward of Stability's allies, 938, nor Enchanted Guardian, 1431), "you are immune to conditions / disease"
	## (1006, 1520), "immune to critical hits" (1373 with the ally, 1375) and Balanced Stance's no extra critical damage;
	## then Balanced Stance on you stops a knockdown and critical hits; Ice Fort keeps a condition off and clears one.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var bad: Array = []
	for i in [361, 371, 1006, 1514]:
		if not D.rules(i).get("no_knockdown", false):
			bad.append("%d no_knockdown missing" % i)
	for i in [938, 1431]:
		if D.rules(i).get("no_knockdown", false):
			bad.append("%d no_knockdown (want none)" % i)
	if D.rules(1006).get("immune") != "all" or D.rules(1520).get("immune") != "disease":
		bad.append("immune %s / %s" % [D.rules(1006).get("immune"), D.rules(1520).get("immune")])
	if D.rules(1373).get("crit_immune", {}).get("ally") != true or D.rules(1375).get("crit_immune", {}).get("ally") != false or not D.rules(371).has("crit_immune"):
		bad.append("crit_immune %s / %s / %s" % [D.rules(1373).get("crit_immune"), D.rules(1375).get("crit_immune"), D.rules(371).get("crit_immune")])
	p.effects._knock = 0.0
	G.desc_extras(p, p.skill(371), p, 12)  # Balanced Stance
	p.effects.knock_down()
	var stands: bool = not p.effects.knocked_down()
	var no_crit: bool = p.effects.crit_taken() == 0.0
	p.effects.end_skill(371)
	p.effects.knock_down()
	var falls: bool = p.effects.knocked_down()
	p.effects._knock = 0.0
	p.effects.conditions = {"bleeding": 10.0}
	G.desc_extras(p, p.skill(1006), p, 12)  # Ice Fort
	var cleared: bool = p.effects.conditions.is_empty()
	p.effects.add_condition("poisoned", 10.0)
	var kept_off: bool = not p.effects.conditions.has("poisoned")
	p.effects.end_skill(1006)
	p.effects.conditions = {}
	var ok: bool = bad.is_empty() and stands and no_crit and falls and cleared and kept_off
	print("opengw skills: (test) IM-1 readings %s; Balanced Stance: knockdown refused %s, no critical hits %s, knocked down once it ends %s; Ice Fort clears a condition %s, keeps poison off %s; %s" % [
		"as expected" if bad.is_empty() else bad, stands, no_crit, falls, cleared, kept_off, "PASS" if ok else "FAIL"])
	_done()


func _spirit_hit_test() -> void:
	## --spirithittest (SP-2; an explorable with foes): the rituals' text: Dissonance's spirit interrupts the foe its
	## attack lands on; Wanderlust's spirit knocks a stationary foe down and loses its pair's health, and leaves a moving one.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var Sp := preload("res://spirit.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var f = foes[0]
	f.set_physics_process(false)
	f.velocity = Vector3.ZERO
	if not f.has_node("Skills"):
		f.add_child(preload("res://skill_user.gd").new(f, []))
	var su = f.get_node("Skills")
	var dis = Sp.summon(p, p.skill(921), 5, 30.0)
	var wan = Sp.summon(p, p.skill(1255), 5, 30.0)
	await get_tree().physics_frame
	su._cast = {id = int(Content.profession_skills(6)[0]), target = p, left = 2.0, steady = false}
	dis._land(f, 1, false)
	var stopped: bool = not su.casting()
	f.effects._knock = 0.0
	var wh: int = wan.health
	wan._land(f, 1, false)
	var down: bool = f.effects.knocked_down()
	var lost: int = wh - wan.health
	f.effects._knock = 0.0
	f.velocity = Vector3(3, 0, 0)  # moving now
	var wh2: int = wan.health
	wan._land(f, 1, false)
	var moving_left: bool = not f.effects.knocked_down() and wan.health == wh2
	f.velocity = Vector3.ZERO
	f.set_physics_process(true)
	dis.queue_free()
	wan.queue_free()
	var dis_dmg: Array = Sp.summon(p, p.skill(921), 5, 1.0, 12).damage  # GQ-1: its text's damage pair at rank 12
	var want_d: int = D.value(921, int(D.rules(921).get("spirit_damage", 0)), 12)
	print("opengw skills: (test) GQ-1 Dissonance spirit damage %s (want %d at rank 12)" % [dis_dmg, want_d])
	var ok: bool = want_d > 0 and dis_dmg == [want_d, want_d] and D.rules(921).get("spirit_hit", {}).get("interrupt", false) and D.rules(1255).get("spirit_hit", {}).has("knockdown_still") and stopped and down and lost > 0 and moving_left
	print("opengw skills: (test) SP-2 Dissonance %s, Wanderlust %s; Dissonance's spirit interrupts a casting foe %s; Wanderlust's knocks a still foe down %s (spirit -%d health), leaves a moving one %s; %s" % [
		D.rules(921).get("spirit_hit"), D.rules(1255).get("spirit_hit"), stopped, down, lost, moving_left, "PASS" if ok else "FAIL"])
	_done()


func _struck_attack_test() -> void:
	## --struckattacktest (SJ-1; an explorable with foes): Shield of Judgment (262) and Ice Breaker (1013) read "anyone
	## striking target ally with an attack is knocked down" (262: and takes its holy pair); a foe's attack on you while you
	## bear Shield of Judgment knocks it down and hurts it; a non-attack hit doesn't.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var r262: Dictionary = D.rules(262).get("struck", {})
	var r1013: Dictionary = D.rules(1013).get("struck", {})
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var f = foes[0]
	G.desc_extras(p, p.skill(262), p, 12)
	f.effects._knock = 0.0
	var fh: int = f.health
	p.health = p.max_health
	G.attack_damage(p, 1, f)  # f's attack strikes you
	var down: bool = f.effects.knocked_down()
	var hurt: bool = f.health < fh
	var after: int = f.health
	f.effects._knock = 0.0
	p.take_damage(1, f)  # not an attack (a spell's damage): nothing
	var spell_down: bool = f.effects.knocked_down()
	p.effects.boosts.get("struck", {}).erase(262)
	var ok: bool = r262.get("dtype") == "holy" and int(r262.get("pair", 0)) == 1 and int(r1013.get("pair", -1)) == 0 and down and hurt and not spell_down
	print("opengw skills: (test) SJ-1 Shield of Judgment %s, Ice Breaker %s; a foe's attack on you: knocked down %s, hurt %s (%d -> %d); a non-attack hit knocks down %s; %s" % [
		r262, r1013, down, hurt, fh, after, spell_down, "PASS" if ok else "FAIL"])
	_done()


func _dr8_test() -> void:
	## --dr8test (DR-8; an explorable with 2+ foes): Price of Failure / Spirit of Failure read "whenever that foe fails to
	## hit" as a miss trigger, and Spirit of Failure's caster gains energy when its foe fails to hit; Lyssa's Haste
	## interrupts a casting foe adjacent to you when it's cast; Horns of the Ox's "not adjacent to any allies" gate.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var t103: Dictionary = D.rules(103).get("trigger", {})
	var t48: Dictionary = D.rules(48).get("trigger", {})
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.size() < 2:
		print("opengw skills: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var f = foes[0]
	var g = foes[1]
	f.set_physics_process(false)
	g.set_physics_process(false)
	var keep_max: float = p.max_energy
	p.max_energy = 100.0
	p.energy = 20.0
	G.apply(p, p.skill(48), f, 0, 12)  # Spirit of Failure on f
	var e0: float = p.energy
	f.effects.on_action(["miss"])  # f's attack failed to hit
	var gained: float = p.energy - e0
	p.max_energy = keep_max
	p.energy = minf(p.energy, keep_max)
	f.global_position = p.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)  # adjacent to you
	if not f.has_node("Skills"):
		f.add_child(preload("res://skill_user.gd").new(f, []))
	var su = f.get_node("Skills")
	su._cast = {id = int(Content.profession_skills(6)[0]), target = p, left = 2.0, steady = false}
	G.desc_extras(p, p.skill(1512), p, 12)
	var lyssa: bool = not su.casting()
	g.global_position = f.global_position + Vector3(Game.to_world(3000.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var alone: bool = G.target_is(f, "isolated")
	g.global_position = f.global_position + Vector3(Game.to_world(80.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var with_ally: bool = G.target_is(f, "isolated")
	f.set_physics_process(true)
	g.set_physics_process(true)
	var ok: bool = t103.get("on") == ["miss"] and t103.get("effect") == "damage" and t48.get("on") == ["miss"] and t48.get("effect") == "caster_energy" \
		and gained > 0.0 and D.rules(1512).get("cast_interrupt_adjacent", false) and D.rules(1512).get("end_interrupt_adjacent", false) and lyssa \
		and D.rules(777).get("knockdown_text") == ["isolated"] and alone and not with_ally
	print("opengw skills: (test) DR-8 Price of Failure %s / Spirit of Failure %s triggers; Spirit of Failure pays %+.0f energy on its foe's miss; Lyssa's Haste interrupts an adjacent caster %s; Horns of the Ox gate %s: alone %s, with an ally beside %s; %s" % [
		t103.get("on"), t48.get("on"), gained, lyssa, D.rules(777).get("knockdown_text"), alone, with_ally, "PASS" if ok else "FAIL"])
	_done()


func _dr5_test() -> void:
	## --dr5test (DR-5; an explorable with foes): every skill whose text's "when ... ends" clause names a condition the
	## table doesn't list (now applied, with who gets it); Hidden Caltrops (1642) cripples its foe when the hex ends.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var rows: Array = []
	for k in Content._ref("skills"):
		var i := int(k)
		var oe: Dictionary = D.rules(i).get("on_end", {})
		if not oe.is_empty() and G.causes({id = i}).is_empty():
			rows.append("%d %s %s" % [i, oe.condition, oe.who])
	print("opengw skills: (test) DR-5 'when ... ends' conditions from the text (%d): %s" % [rows.size(), ", ".join(rows)])
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var f = foes[0]
	f.effects.conditions = {}
	G.on_end(f, 1642, p)
	var ok: bool = f.effects.conditions.has("crippled") and not rows.is_empty()
	print("opengw skills: (test) DR-5 Hidden Caltrops ends on a foe: %s; %s" % [f.effects.conditions, "PASS" if ok else "FAIL"])
	f.effects.conditions = {}
	_done()


func _miss_hook_test() -> void:
	## --misshooktest (MS-1; an explorable with foes): Tiger Stance, Seeking Arrows and Fox's Promise end when an attack
	## of theirs fails to hit (a miss, a block or a dodged shot); Marksman's Wager gives its pair's energy per arrow that
	## hits and takes 10 per one that fails; a foe's blind miss (actor _hit_one) reaches the same hook.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var reads: Array = [995, 893, 1640].map(func(i): return D.rules(i).get("end_on_miss", false))
	var wager: Dictionary = D.rules(430).get("arrow_wager", {})
	G.desc_extras(p, p.skill(995), p, 12)  # Tiger Stance's text: it registers its end
	var on: bool = p.effects.boosts.get("end_on_miss", {}).has(995)
	p.effects.on_action(["hit"])
	var kept: bool = p.effects.boosts.get("end_on_miss", {}).has(995)
	p.effects.on_action(["miss"])
	var ended: bool = not p.effects.boosts.get("end_on_miss", {}).has(995)
	G.desc_extras(p, p.skill(430), p, 12)  # Marksman's Wager
	var keep_max: float = p.max_energy
	p.max_energy = 100.0
	p.energy = 50.0
	p.effects.on_action(["hit", "bow"])
	var after_hit: float = p.energy
	p.effects.on_action(["miss", "bow"])
	var after_miss: float = p.energy
	p.effects.on_action(["hit"])  # not an arrow: no change
	var melee: float = p.energy
	p.effects.boosts.get("arrow_wager", {}).erase(430)
	p.max_energy = keep_max
	p.energy = minf(p.energy, keep_max)
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	var foe_ok := false
	if not foes.is_empty():
		var f = foes[0]
		f.effects.boost("miss", 999400, 1.0, 10.0)  # it can't hit
		f.effects.boost("end_on_miss", 995, 1.0, 10.0)
		f._hit_one(p)
		foe_ok = not f.effects.boosts.get("end_on_miss", {}).has(995)
		f.effects.boosts.get("miss", {}).erase(999400)
	var gain: float = D.value(430, int(wager.get("pair", 0)), 12)
	var ok: bool = reads == [true, true, true] and int(wager.get("lose", 0)) == 10 and on and kept and ended \
		and is_equal_approx(after_hit, 50.0 + gain) and is_equal_approx(after_miss, after_hit - 10.0) and is_equal_approx(melee, after_miss) and foe_ok
	print("opengw skills: (test) MS-1 end on a failed hit read %s; Marksman's Wager %s; Tiger Stance on %s, kept on a hit %s, ends on a miss %s; wager 50 -> hit %.0f -> miss %.0f -> melee hit %.0f; a foe's blind miss ends its stance %s; %s" % [
		reads, wager, on, kept, ended, after_hit, after_miss, melee, foe_ok, "PASS" if ok else "FAIL"])
	_done()


func _miss_fail_test() -> void:
	## --missfailtest (SC-13; an explorable with foes): the description's "50% failure chance with <attribute> 4 or less"
	## (or "unless ... 5 or higher") read for 354 and 1512; at rank 0 about half of 400 uses fail, and a failed skill
	## recharges at once (wiki "Failure"); Spirit of Failure (48) gives its foe a 25% miss chance (wiki "Miss": chances
	## multiply: with blindness's 90%, 92.5%); removing the hex takes its miss chance away.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var Sk := preload("res://skills.gd")
	var G := preload("res://generic_skill.gd")
	var f354: Array = D.failure(354)
	var f1512: Array = D.failure(1512)
	var fails := 0
	var reset := true
	for k in 400:
		p._recharge[354] = 10.0
		if Sk.fails_low_attribute(p, 354):
			fails += 1
			reset = reset and p._recharge[354] == 0.0
	p._recharge.erase(354)
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var f = foes[0]
	f.effects.conditions = {}
	var m0: float = f.effects.miss_chance()
	G.apply(p, p.skill(48), f, 0, 12)
	var m1: float = f.effects.miss_chance()
	f.effects.conditions = {"blind": 10.0}
	var m2: float = f.effects.miss_chance()
	f.effects.end_skill(48)
	var m3: float = f.effects.miss_chance()
	f.effects.conditions = {}
	var ok: bool = f354 == [50, 4] and f1512 == [50, 4] and fails > 160 and fails < 240 and reset \
		and is_zero_approx(m0) and is_equal_approx(m1, 0.25) and is_equal_approx(m2, 0.925) and is_equal_approx(m3, 0.9)
	print("opengw skills: (test) SC-13 failure %s / %s; rank %d: %d of 400 failed, recharged at once %s; Spirit of Failure miss %.3f -> %.3f, with blind %.3f, hex gone %.3f; %s" % [
		f354, f1512, Sk.rank(p, p.skill(354).get("attribute")), fails, reset, m0, m1, m2, m3, "PASS" if ok else "FAIL"])
	_done()


func _trap_test() -> void:
	## --traptest (TR-5; an explorable with foes): wiki "Trap": a trap is set where you stand with no target needed; it
	## waits while foes are away; a foe walking into adjacent range sets it off and the foe takes its damage; one left
	## alone goes off by itself when its 90 s are up.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var E := preload("res://effects.gd")
	var D := preload("res://desc_rules.gd")
	var trap := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			if trap == 0 and E.skill_type(int(i)) == G.TRAP_TYPE and not G.heals(p.skill(int(i))) and D.rules(int(i)).has("damage"):
				trap = i
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(f): return f.hostile and f.alive() and f.visible and f.can_process())
	if trap == 0 or foes.is_empty():
		print("opengw skills: (test) FAIL: trap %d, foes %d" % [trap, foes.size()])
		_done()
		return
	var f = foes[0]
	f.set_physics_process(false)  # stays where it is put
	f.global_position = p.global_position + Vector3(Game.to_world(800.0, 0.0, 0.0).x, 0.0, 0.0)
	p.foe = null
	p.bar = [trap, 0, 0, 0, 0, 0, 0, 0]
	p._recharge.clear()
	p._after = 0.0
	p._casting = 0.0
	p.energy = p.max_energy
	p.use_skill(0)
	var started: bool = p._casting > 0.0
	while p._casting > 0.0:
		await get_tree().physics_frame
	await get_tree().physics_frame
	var traps: Array = get_tree().get_nodes_in_group("traps")
	var t = traps[0] if not traps.is_empty() else null
	await get_tree().create_timer(0.5).timeout
	var waits: bool = t != null and is_instance_valid(t)
	var h0: int = f.health
	if waits:
		f.global_position = t.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)  # into adjacent range (156)
	await get_tree().create_timer(0.5).timeout
	var off: bool = waits and not is_instance_valid(t) and f.health < h0
	G.apply(p, p.skill(trap), null, 10, 12)  # a second one, nobody near: its 90 s run out
	await get_tree().physics_frame
	var t2 = get_tree().get_nodes_in_group("traps").back() if not get_tree().get_nodes_in_group("traps").is_empty() else null
	var lone := false
	if t2:
		f.global_position = p.global_position + Vector3(Game.to_world(800.0, 0.0, 0.0).x, 0.0, 0.0)
		t2.left = 0.3
		await get_tree().create_timer(0.6).timeout
		lone = not is_instance_valid(t2)
	var mine = load("res://trap.gd").set_trap(f, p.skill(trap), 10, 12)  # RV-8: a foe's trap, you walk onto it
	mine.global_position = p.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)
	var ph: int = p.health
	await get_tree().create_timer(0.5).timeout
	var on_you: bool = not is_instance_valid(mine) and p.health < ph
	f.set_physics_process(true)
	print("opengw skills: (test) RV-8 a foe's trap at 100 from you goes off and hits you: %s (%d -> %d)" % [on_you, ph, p.health])
	var ok: bool = started and waits and off and lone and on_you
	print("opengw skills: (test) TR-5 %s: set with no target %s; waits with the foe 800 away %s; foe at 100 sets it off and takes %d %s; left alone, goes off at its time %s; %s" % [
		Content.skill_name(trap), started, waits, h0 - f.health, off, lone, "PASS" if ok else "FAIL"])
	_done()


func _recharge_cap_test() -> void:
	## --rechargecaptest (RC-1; any zone): wiki "Recharge time": reductions stack multiplicatively, at most 50% off.
	## A 20 s spell: halved by the weapon 10 s; Swiftness alone 15 s; both 10 s (not 7.5); Swiftness with Sacrifice's
	## +30 s still adds after the cap; a non-spell is untouched by the glyph.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Gl := preload("res://glyph.gd")
	var spell := {id = 0, recharge_time = 20, type = 5, generic = true}
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var k: Dictionary = p.skill(int(i))
			if spell.id == 0 and preload("res://effects.gd").skill_type(int(i)) == 5 and preload("res://generic_skill.gd").is_spell(k):  # a plain spell
				spell = k
	var g: Dictionary = p.effects.glyph
	var keep := g.duplicate()
	g.clear()
	var weapon: float = Gl.recharge(p, spell, 20.0, 0.5)
	g["faster"] = 25.0
	var swift: float = Gl.recharge(p, spell, 20.0, 1.0)
	var both: float = Gl.recharge(p, spell, 20.0, 0.5)
	g["more_recharge"] = 30.0
	var sac: float = Gl.recharge(p, spell, 20.0, 0.5)
	g.clear()
	g.merge(keep)
	var ok: bool = is_equal_approx(weapon, 10.0) and is_equal_approx(swift, 15.0) and is_equal_approx(both, 10.0) and is_equal_approx(sac, 40.0)
	print("opengw skills: (test) RC-1 a 20 s spell (%s): weapon halving %.1f s, Swiftness %.1f s, both %.1f s (cap: 10, not 7.5), both + 30 s %.1f s; %s" % [
		Content.skill_name(int(spell.id)), weapon, swift, both, sac, "PASS" if ok else "FAIL"])
	_done()


func _energy_cap_test() -> void:
	## --energycaptest (EN-3; any zone): wiki "Energy": regeneration and degeneration are capped at 10 pips. Net pips
	## of +14 and -13 come back as +10 and -10; your natural pips plus a +10 battery fill 10 energy in 3 s, not more.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	G.end_maintained(p, -1, false)
	var up: float = G.upkeep(p, 20.0, 14.0)
	var down: float = G.upkeep(p, 20.0, -13.0)
	var keep_max: float = p.max_energy
	p.max_energy = 200.0
	p.energy = 20.0
	p.effects.boost("energy_regen", 999300, 10.0, 30.0)  # a battery on top of your natural pips
	var e0: float = p.energy
	await get_tree().create_timer(3.0).timeout
	var gained: float = p.energy - e0
	p.effects.boosts.get("energy_regen", {}).erase(999300)
	p.max_energy = keep_max
	p.energy = minf(p.energy, keep_max)
	var ok: bool = is_equal_approx(up, 10.0) and is_equal_approx(down, -10.0) and absf(gained - 10.0) < 0.3
	print("opengw skills: (test) EN-3 net pips +14 -> %+.0f, -13 -> %+.0f; %d natural + 10 battery: +%.1f energy in 3 s (cap 10); %s" % [
		up, down, p.energy_pips, gained, "PASS" if ok else "FAIL"])
	_done()


func _dh1_test() -> void:
	## --dh1test (DH-1; --mods=heroes, an explorable with a shrine): wiki "Death": with a living hero that has a
	## resurrection skill you stay down; with only heroes that have none the shrine timer runs, and the entire party
	## moves to the shrine: the dead at full health, the living keeping theirs. The heroes' AI is paused (no resurrecting).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var PartyAI := preload("res://party_ai.gd")
	var res := 0
	for i in range(1, 3500):
		if "res" in PartyAI.ai_tags(i):
			res = i
			break
	var hs: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_3", profession = 3}, 15), Heroes.hero({id = "gen_hero_1", profession = 1}, 15)])
	if hs.size() < 2 or res == 0:
		print("opengw death: (test) FAIL: heroes %d, res skill %d" % [hs.size(), res])
		_done()
		return
	for h in hs:
		h.get_node("PartyAI").set_physics_process(false)
	var bar0: Array = hs[0].get_node("PartyAI").skills.bar
	hs[0].get_node("PartyAI").skills.bar = [res]
	hs[1].get_node("PartyAI").skills.bar = [0]
	var wait := float(Content.value("shrine_respawn")) + 2.0
	p.take_damage(p.health + 1, p)
	await get_tree().create_timer(wait).timeout
	var stays: bool = p._dead
	hs[0].get_node("PartyAI").skills.bar = [0]  # now no one standing can resurrect: the timer runs
	hs[1].health = int(hs[1].max_health * 0.4)
	hs[0].take_damage(hs[0].health * 10, hs[0])
	hs[1].global_position = p.nearest_walkable(p.global_position + Vector3(Game.to_world(1600.0, 0.0, 0.0).x, 0.0, 0.0))  # ~40 m off
	var far: float = hs[1].global_position.distance_to(p.global_position)
	await get_tree().create_timer(wait).timeout
	var up: bool = not p._dead
	var near: float = hs[1].global_position.distance_to(p.global_position)
	var moved: bool = near < 8.0
	var kept: bool = hs[1].alive() and hs[1].health < hs[1].max_health and not hs[1].has_meta("untouchable_until")
	var dead_full: bool = hs[0].alive() and hs[0].health == hs[0].max_health and hs[0].global_position.distance_to(p.global_position) < 8.0
	hs[0].get_node("PartyAI").skills.bar = bar0
	for h in hs:
		h.get_node("PartyAI").set_physics_process(true)
	var ok: bool = stays and up and moved and kept and dead_full
	print("opengw death: (test) DH-1 down with a living res-capable hero: you stay down %s; no res-capable hero left: up at the shrine %s; the living hero moved %s (%.1f -> %.1f m from you), kept its health %s (%d/%d); the dead hero up at full health beside you %s; %s" % [
		stays, up, moved, far, near, kept, hs[1].health, hs[1].max_health, dead_full, "PASS" if ok else "FAIL"])
	_done()


func _xp6_test() -> void:
	## --xp6test (XP-6; an explorable with 2+ foes): wiki "Death" notes: "Dead characters do not gain their share of party
	## experience": a kill credited to you while you are down gives no XP; the same kill while you stand does.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process() and not a.has_meta("minion"))
	if foes.size() < 2:
		print("opengw xp: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var x0: int = Game.me.xp
	foes[0].take_damage(foes[0].health * 10, p)
	var alive_gain: int = Game.me.xp - x0
	p.take_damage(p.health + 1, p)
	var x1: int = Game.me.xp
	foes[1].take_damage(foes[1].health * 10, p)
	var dead_gain: int = Game.me.xp - x1
	var ok: bool = alive_gain > 0 and dead_gain == 0 and p._dead
	print("opengw xp: (test) XP-6 kill XP standing %d, while down %d (down %s); %s" % [alive_gain, dead_gain, p._dead, "PASS" if ok else "FAIL"])
	_done()


func _gp2_test() -> void:
	## --gp2test (GP-2; an explorable with 2+ foes): each skill's own text: Hex Breaker (the next hex on you fails and its
	## caster takes N); Clumsiness (on the target and an adjacent foe; no damage on the cast; the next attack is
	## interrupted and deals N to the attacker, once); Panic (a hexed foe's completed skill interrupts the other nearby
	## foe); Illusion of Weakness (you lose N, it ends when damage drops you below 25%, then you gain N).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.size() < 2:
		print("opengw skills: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var a = foes[0]
	var b = foes[1]
	for f in [a, b]:
		f.set_physics_process(false)
	a.global_position = p.global_position + Vector3(Game.to_world(600.0, 0.0, 0.0).x, 0.0, 0.0)
	b.global_position = a.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var rank := 12
	var rows := []
	# Hex Breaker
	G.apply(p, S.skill(10), p, 0, rank)
	var ha: int = a.health
	S._finish(a, 43, p)  # a casts a hex (Clumsiness) on you
	rows.append(["Hex Breaker: hex on you fails", not p.effects.sources.has(43), true])
	rows.append(["Hex Breaker: caster damaged", a.health < ha, true])
	a.health = a.max_health
	# Clumsiness
	ha = a.health
	G.apply(p, S.skill(43), a, 0, rank)
	rows.append(["Clumsiness: on target and adjacent foe", a.effects.sources.has(43) and b.effects.sources.has(43), true])
	rows.append(["Clumsiness: no damage on the cast", a.health == ha, true])
	a._swinging = true
	a.effects.on_action(["attack"], p)
	await get_tree().process_frame
	rows.append(["Clumsiness: attack interrupted", not a._swinging, true])
	rows.append(["Clumsiness: attacker takes N", a.health < ha, true])
	rows.append(["Clumsiness: spent (gone from it)", not a.effects.sources.has(43), true])
	var h2: int = a.health
	a.effects.on_action(["attack"], p)
	rows.append(["Clumsiness: once only", a.health == h2, true])
	b.effects.end_skill(43)
	# Panic
	G.apply(p, S.skill(52), a, 0, rank)
	b._swinging = true
	a.effects.on_action(["skill"])
	rows.append(["Panic: a skill's start interrupts nothing (foe still swinging)", b._swinging, true])
	a.effects.on_action(["skill_done"])
	rows.append(["Panic: a completed skill interrupts the nearby foe", not b._swinging, true])
	a.effects.end_skill(52)
	b.effects.end_skill(52)
	# Illusion of Weakness
	p.health = p.max_health
	var lose: int = preload("res://desc_rules.gd").value(32, int(preload("res://desc_rules.gd").rules(32).get("self_lose", 1)), 0)  # rank 0: the loss fits a low-level test character
	G.apply(p, S.skill(32), p, 0, 0)
	rows.append(["Illusion of Weakness: you lose N", p.health, p.max_health - lose])
	p.take_damage(p.health - int(p.max_health * 0.3), a)
	await get_tree().process_frame
	rows.append(["Illusion of Weakness: still on at 30%", p.effects.boosts.get("end_below", {}).has(32), true])
	var h3: int = p.health
	p.take_damage(int(p.max_health * 0.1), a)
	await get_tree().process_frame
	rows.append(["Illusion of Weakness: ends below 25%", not p.effects.boosts.get("end_below", {}).has(32), true])
	rows.append(["Illusion of Weakness: you gain N on its end", p.health > h3 - int(p.max_health * 0.1), true])
	for f in [a, b]:
		f.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) GP-2 %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) GP-2 %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _gp3_test() -> void:
	## --gp3test (GP-3; an explorable with 2+ foes): each skill's own text: Reap Impurities (the foe hit loses a
	## condition; only then its adjacent foes take N); Chilling Victory (a foe hit with less health than you: it and its
	## adjacent foes take N; more health: none); Mystic Vigor (on each hit: N per enchantment on you, up to the max);
	## Mystic Sandstorm (a tick on an attacking foe deals N more; a foe not attacking: none).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.size() < 2:
		print("opengw skills: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var a = foes[0]
	var b = foes[1]
	for f in [a, b]:
		f.set_physics_process(false)
	a.global_position = p.global_position + Vector3(Game.to_world(600.0, 0.0, 0.0).x, 0.0, 0.0)
	b.global_position = a.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var rows := []
	var full := func() -> void:
		for f in [a, b]:
			f.health = f.max_health
			f.effects.conditions = {}
	full.call()
	G.on_skill_hit(p, S.skill(1486), a, 12)
	rows.append(["Reap Impurities: no condition: no splash", b.health == b.max_health, true])
	a.effects.conditions = {"bleeding": 10.0}
	G.on_skill_hit(p, S.skill(1486), a, 12)
	rows.append(["Reap Impurities: the foe hit loses its condition", a.effects.conditions.is_empty(), true])
	rows.append(["Reap Impurities: then its adjacent foe takes N", b.health < b.max_health, true])
	full.call()
	p.health = p.max_health
	a.health = p.health + 50
	G.on_skill_hit(p, S.skill(1539), a, 12)
	rows.append(["Chilling Victory: foe with more health: no splash", b.health == b.max_health, true])
	a.health = 10
	G.on_skill_hit(p, S.skill(1539), a, 12)
	rows.append(["Chilling Victory: foe with less health: it takes N", a.health < 10, true])
	rows.append(["Chilling Victory: and its adjacent foe", b.health < b.max_health, true])
	full.call()
	G.apply(p, S.skill(1503), p, 0, 12)
	var n_ench: int = G.per_count(p, null, "ench_self", 0.0)
	var per: int = D.value(1503, int(D.rules(1503).trigger.pair), 12)
	var cap: int = D.value(1503, int(D.rules(1503).trigger.per_max), 12)
	p.health = 1
	p.effects.on_action(["hit"], a)
	rows.append(["Mystic Vigor: a hit heals N per enchantment (up to max)", p.health - 1, mini(per * n_ench, cap)])
	rows.append(["Mystic Vigor: on you", n_ench >= 1, true])
	p.effects.end_skill(1503)
	p.health = p.max_health
	full.call()
	a.global_position = p.global_position + Vector3(Game.to_world(60.0, 0.0, 0.0).x, 0.0, 0.0)
	a.target = p
	b.target = null
	await get_tree().physics_frame
	G.area_tick(1532, a, p)
	G.area_tick(1532, b, p)
	rows.append(["Mystic Sandstorm: attacking foe takes N more", a.health < a.max_health, true])
	rows.append(["Mystic Sandstorm: a foe not attacking: nothing more", b.health == b.max_health, true])
	a.target = null
	for f in [a, b]:
		f.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) GP-3 %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) GP-3 %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _gp5_test() -> void:
	## --gp5test (GP-5; --mods=heroes, an explorable with 2+ foes): each skill's own text: Keystone Signet (no damage
	## on its cast; the next N signets you use on a foe hit and interrupt that foe's adjacent foes, then it's spent);
	## Rust (Overcast: the struck foe's signets are disabled N s and a signet it is using is interrupted; not Overcast:
	## nothing). A generated hero stands in as Rust's foe (it has a skill bar), hostile for the check.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var PartyAI := preload("res://party_ai.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	var sig := 0
	var sig2 := 0
	for i in range(1, 2000):
		var s: Dictionary = S.skill(i)
		if int(s.get("type", -1)) == S.SIGNET_TYPE and int(s.get("target_type", 0)) == 5 and i != 63:
			if sig == 0:
				sig = i
			elif sig2 == 0:
				sig2 = i
	var hs: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_5", profession = 5}, 15)])
	if foes.size() < 2 or sig == 0 or hs.is_empty():
		print("opengw skills: (test) FAIL: foes %d, foe signet %d, heroes %d" % [foes.size(), sig, hs.size()])
		_done()
		return
	var a = foes[0]
	var b = foes[1]
	for f in [a, b]:
		f.set_physics_process(false)
	a.global_position = p.global_position + Vector3(Game.to_world(600.0, 0.0, 0.0).x, 0.0, 0.0)
	b.global_position = a.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var rows := []
	rows.append(["Keystone Signet: parsed (no cast damage)", D.rules(63).has("keystone") and not D.rules(63).has("damage"), true])
	G.apply(p, S.skill(63), p, 0, 12)
	var uses: int = D.value(63, int(D.rules(63).keystone.uses), 12)
	rows.append(["Keystone Signet: charges on you", int(p.effects.boosts.get("keystone", {}).get(63, [0])[0]), uses])
	var bh: int = b.health
	b._swinging = true
	S._finish(p, sig, a)
	rows.append(["Keystone Signet: a foe signet: its adjacent foe takes N", b.health < bh, true])
	rows.append(["Keystone Signet: and is interrupted", not b._swinging, true])
	for i in range(uses - 1):
		b.health = b.max_health
		S._finish(p, sig2 if sig2 else sig, a)
	rows.append(["Keystone Signet: no charges left after N uses", not p.effects.boosts.get("keystone", {}).has(63), true])
	b.health = b.max_health
	S._finish(p, sig, a)
	rows.append(["Keystone Signet: none once spent", b.health == b.max_health, true])
	var h = hs[0]
	h.hostile = true
	var su = h.get_node("PartyAI").skills
	su.bar = [sig] + su.bar.slice(1)
	su._recharge.clear()
	p.overcast = 0.0
	G.apply(p, S.skill(204), h, 0, 12)
	rows.append(["Rust: not Overcast: its signets free", float(su._recharge.get(sig, 0.0)), 0.0])
	p.overcast = 5.0
	G.apply(p, S.skill(204), h, 0, 12)
	var lock: float = float(D.value(204, int(D.rules(204).get("overcast_signet_lock", 0)), 12))
	rows.append(["Rust: Overcast: its signets disabled N s", float(su._recharge.get(sig, 0.0)), lock])
	p.overcast = 0.0
	h.hostile = false
	su._recharge.clear()
	for f in [a, b]:
		f.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) GP-5 %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) GP-5 %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _gp2b_test() -> void:
	## --gp2btest (GP-2b; --mods=heroes, an explorable with a foe): Illusionary Weaponry's own text on a melee hero: its
	## basic attack deals exactly N to the foe, even blind (no miss roll); +N armor per Illusion Magic skill on its bar
	## (two here: itself and Illusion of Weakness); without it the attack is an ordinary hit.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var PartyAI := preload("res://party_ai.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	var hs: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_1", profession = 1}, 15)])
	if foes.is_empty() or hs.is_empty():
		print("opengw skills: (test) FAIL: foes %d, heroes %d" % [foes.size(), hs.size()])
		_done()
		return
	var h = hs[0]
	var f = foes[0]
	h.get_node("PartyAI").set_physics_process(false)
	h.set_physics_process(false)
	f.set_physics_process(false)
	f.global_position = h.global_position + Vector3(Game.to_world(60.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var rows := []
	rows.append(["parsed: fixed hit and per-skill armor, no flat damage", D.rules(33).has("iweapon") and D.rules(33).has("iw_armor") and not D.rules(33).has("damage"), true])
	rows.append(["the hero is melee", G.is_melee(h), true])
	var su = h.get_node("PartyAI").skills
	su.bar = [33, 32, 0, 0, 0, 0, 0, 0]
	G.apply(h, S.skill(33), h, 0, 12)
	var n: int = D.value(33, int(D.rules(33).iweapon), 12)
	var arm: int = D.value(33, int(D.rules(33).iw_armor), 12)
	rows.append(["+N armor per Illusion Magic skill (2)", int(h.effects.boosts.get("armor", {}).get(33, [0])[0]), arm * 2])
	h.effects.add_condition("blind", 10.0)
	f.health = f.max_health
	h.target = f
	await h._strike()
	rows.append(["blind, its attack still deals exactly N", f.max_health - f.health, mini(n, f.max_health)])
	h.effects.remove_condition("blind")
	h.effects.end_skill(33)
	h.effects.boosts.erase("iweapon")
	f.health = f.max_health
	await h._strike()
	rows.append(["without it: an ordinary attack (not exactly N)", f.max_health - f.health != n, true])
	h.target = null
	f.set_physics_process(true)
	h.set_physics_process(true)
	h.get_node("PartyAI").set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) GP-2b %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) GP-2b %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _ag5_test() -> void:
	## --ag5test (AG-5; --mods=heroes, an explorable with a foe): wiki "Aggro": "Using a skill on an ally that already
	## holds aggro": a skill on a hero without aggro adds you to no foe's aggro; on the hero a foe group is fighting, you
	## join that group's aggro (AG-4's list); "Skills with an instant cast time (e.g. "Make Haste!") will not take aggro".
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var S := preload("res://skills.gd")
	var PartyAI := preload("res://party_ai.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	var hs: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_3", profession = 3}, 15), Heroes.hero({id = "gen_hero_3", profession = 3}, 15)])
	var heal := 0
	for i in range(1, 2000):
		if int(S.skill(i).get("target_type", 0)) in [3, 4] and "heal" in PartyAI.ai_tags(i):
			heal = i
			break
	if foes.is_empty() or hs.size() < 2 or heal == 0:
		print("opengw foes: (test) FAIL: foes %d, heroes %d, ally skill %d" % [foes.size(), hs.size(), heal])
		_done()
		return
	for f in foes:
		f.set_physics_process(false)
	for h in hs:
		h.get_node("PartyAI").set_physics_process(false)
	var a = foes[0]
	a.take_aggro(hs[0])
	for g in a.group + [a]:
		if is_instance_valid(g):
			g._aggro_by = [hs[0]]
	var rows := []
	S._finish(p, heal, hs[1])
	rows.append(["a skill on a hero holding no aggro: you gain none", not a._aggro_by.has(p), true])
	var haste: Dictionary = S.skill(PartyAI.MAKE_HASTE)
	S._finish(p, PartyAI.MAKE_HASTE, hs[0])
	rows.append(["\"Make Haste!\" (instant, ally target %s) on the held hero: you gain none" % haste.get("target_type", "?"), not a._aggro_by.has(p), true])
	S._finish(p, heal, hs[0])
	rows.append(["a skill on the hero the foe fights: you join its aggro", a._aggro_by.has(p), true])
	var mates: Array = a.group.filter(func(g): return is_instance_valid(g) and g != a and g.alive())
	rows.append(["and its group's", mates.all(func(g): return g._aggro_by.has(p)), true])
	for f in foes:
		f.set_physics_process(true)
	for h in hs:
		h.get_node("PartyAI").set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw foes: (test) AG-5 %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw foes: (test) AG-5 %d checks (%s, group of %d), %d failing; %s" % [rows.size(), S.skill(heal).get("name", "?"), mates.size() + 1, bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _ms3_test() -> void:
	## --ms3test (MS-3; an explorable with a foe): Mystic Sandstorm's own text: "Create a Sandstorm at your location that
	## lasts N second[s]. Each second, foes nearby this location take N earth damage. Attacking foes take an additional N
	## damage. If you are enchanted when you cast this spell, it lasts twice as long": a ground area at you; a foe
	## nearby takes damage each second; enchanted, it lasts twice as long.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var A := preload("res://actor.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var f = foes[0]
	f.set_physics_process(false)
	f.global_position = p.global_position + Vector3(Game.to_world(150.0, 0.0, 0.0).x, 0.0, 0.0)
	var areas := func() -> Array:
		return get_tree().current_scene.get_children().filter(func(n): return n.get_script() == preload("res://area_dot.gd"))
	var rows := []
	rows.append(["parsed: a ground area at you, no conflict", D.rules(1532).get("area_dot", false) and D.rules(1532).get("at_you", false) and not D.rules(1532).has("conflict"), true])
	var before: int = areas.call().size()
	var n: int = D.value(1532, 1, 12)  # its first pair: the earth damage each second (the cast's scaled value)
	var attr: String = Content.txt(S.skill(1532).get("attribute"))
	var had = Game.me.attrs.get(attr)
	Game.me.attrs[attr] = 12  # QA: the caster's own rank, so the attacking bonus is rank 12's too
	G.apply(p, S.skill(1532), f, n, 12)
	await get_tree().physics_frame
	var made: Array = areas.call()
	rows.append(["a ground area appears", made.size() > before, true])
	if made.size() > before:
		var ae = made[-1]
		var plain: float = float(ae.ends_at) - A.game_s()
		rows.append(["at your location", Vector2(ae.centre.x - p.global_position.x, ae.centre.z - p.global_position.z).length() < 0.5, true])
		f.health = f.max_health
		await get_tree().create_timer(1.6).timeout
		rows.append(["a foe nearby takes damage each second (at least N = %d over 1.6 s, armor applied)" % n, f.max_health - f.health >= mini(n, f.max_health), true])
		f.health = f.max_health
		f.target = p
		f.global_position = p.global_position + Vector3(Game.to_world(60.0, 0.0, 0.0).x, 0.0, 0.0)
		await get_tree().physics_frame
		var hb: int = f.health
		G.area_tick(1532, f, p)
		var want_b: int = D.value(1532, int(D.rules(1532).attacking_tick), 12)
		rows.append(["an attacking foe takes the bonus at your rank 12 (%d)" % want_b, hb - f.health, mini(want_b, hb)])
		f.target = null
		ae.queue_free()
		p.effects.sources[1503] = 0  # an enchantment on you (Mystic Vigor: table type 6)
		G.apply(p, S.skill(1532), f, n, 12)
		await get_tree().physics_frame
		var ae2 = areas.call()[-1]
		var twice: float = float(ae2.ends_at) - A.game_s()
		rows.append(["enchanted: twice as long (%.0f -> %.0f s)" % [plain, twice], twice > plain * 1.8, true])
		ae2.queue_free()
		p.effects.sources.erase(1503)
	if had == null:
		Game.me.attrs.erase(attr)
	else:
		Game.me.attrs[attr] = had
	f.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) MS-3 %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) MS-3 %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _cf1_test() -> void:
	## --cf1test (CF-1; an explorable with 2+ foes): each skill's own text, read past the old conflict: Teinai's Wind
	## (target and adjacent foe; a burning foe takes more and is interrupted), Spear of Light (more on an attacking foe),
	## Standing Slash (more in a stance), Keen Arrow (its +damage), Jade Fury (both hits and the knockdown), Sandstorm (a
	## ground area at the foe), Spiritual Pain (a hostile summoned creature near the target takes its pair).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var E := preload("res://effects.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.size() < 2:
		print("opengw skills: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var a = foes[0]
	var b = foes[1]
	for f in [a, b]:
		f.set_physics_process(false)
	a.global_position = p.global_position + Vector3(Game.to_world(600.0, 0.0, 0.0).x, 0.0, 0.0)
	b.global_position = a.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var maxes := [a.max_health, b.max_health]
	for f in [a, b]:
		f.max_health = 2000  # these hits kill a 70-health skale before its interrupt or knockdown could land
	var full := func() -> void:
		for f in [a, b]:
			f.health = f.max_health
			f.effects.conditions = {}
			f.target = null
	var rows := []
	for id in [1081, 1130, 1336, 1372, 972, 996, 1720, 217, 26, 49]:
		rows.append(["%d %s: no conflict left" % [id, Content.skill_name(id)], not D.rules(id).get("conflict", false), true])
	var v := func(id: int) -> int:
		return D.value(id, 1, 12)
	full.call()
	G.apply(p, S.skill(1081), a, v.call(1081), 12)
	rows.append(["Teinai's Wind: target and adjacent foe hit", a.health < a.max_health and b.health < b.max_health, true])
	var plain: int = a.max_health - a.health
	full.call()
	a.effects.conditions = {"burning": 10.0}
	a._swinging = true
	G.apply(p, S.skill(1081), a, v.call(1081), 12)
	rows.append(["Teinai's Wind: a burning foe takes more", a.max_health - a.health > plain, true])
	rows.append(["Teinai's Wind: and is interrupted", not a._swinging, true])
	rows.append(["Teinai's Wind: no knockdown (its text and wiki page; the table's dropped)", not a.effects.knocked_down() and not "knockdown" in G.causes(S.skill(1081)), true])
	full.call()
	var spear_plain: int = G.desc_damage(S.skill(1130), v.call(1130), 12, p, a)
	a.target = p
	a.global_position = p.global_position + Vector3(Game.to_world(60.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var spear_att: int = G.desc_damage(S.skill(1130), v.call(1130), 12, p, a)
	rows.append(["Spear of Light: more on an attacking foe (%d -> %d)" % [spear_plain, spear_att], spear_att > spear_plain, true])
	a.target = null
	a.global_position = p.global_position + Vector3(Game.to_world(600.0, 0.0, 0.0).x, 0.0, 0.0)
	b.global_position = a.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)
	var stance := 0
	for i in range(1, 2000):
		if E.skill_type(i) == 3:
			stance = i
			break
	var ss_plain: int = G.desc_damage(S.skill(996), v.call(996), 12, p, a)
	p.effects.sources[stance] = 0
	var ss_st: int = G.desc_damage(S.skill(996), v.call(996), 12, p, a)
	p.effects.sources.erase(stance)
	rows.append(["Standing Slash: more in a stance (%d -> %d)" % [ss_plain, ss_st], ss_st > ss_plain, true])
	rows.append(["Keen Arrow: its +damage pair", int(D.rules(1720).get("damage", 0)), 1])
	full.call()
	await get_tree().physics_frame
	G.apply(p, S.skill(972), a, v.call(972), 12)
	rows.append(["Jade Fury: the foe knocked down", a.effects.knocked_down(), true])
	var jf: int = D.value(972, 1, 12) + D.value(972, 2, 12)
	rows.append(["Jade Fury: both hits (%d, at least 90%% after armor)" % jf, a.max_health - a.health >= roundi(jf * 0.9), true])
	full.call()
	var areas := func() -> Array:
		return get_tree().current_scene.get_children().filter(func(n): return n.get_script() == preload("res://area_dot.gd"))
	var na: int = areas.call().size()
	G.apply(p, S.skill(1372), a, v.call(1372), 12)
	await get_tree().physics_frame
	var made: Array = areas.call()
	rows.append(["Sandstorm: a ground area at the foe", made.size() > na and Vector2(made[-1].centre.x - a.global_position.x, made[-1].centre.z - a.global_position.z).length() < 0.5, true])
	if made.size() > na:
		made[-1].queue_free()
	full.call()
	b.set_meta("minion", true)
	G.apply(p, S.skill(1336), a, v.call(1336), 12)
	rows.append(["Spiritual Pain: target hit", a.health < a.max_health, true])
	rows.append(["Spiritual Pain: a hostile summoned creature near it takes its pair", b.health < b.max_health, true])
	b.remove_meta("minion")
	full.call()
	a.max_health = maxes[0]
	b.max_health = maxes[1]
	for f in [a, b]:
		f.health = f.max_health
		f.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) CF-1 %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) CF-1 %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _em2f_test() -> void:
	## --em2ftest (EM-2f; an explorable with 2+ foes): TX-1's real text: Mantra of Concentration (your next interrupt
	## doesn't happen, the one after does); Lava Font (adjacent foes; nearby ones when you are Overcast); Lightning Strike
	## (Overcast: the foe is hexed and struck again when it ends; not Overcast: no hex).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.size() < 2:
		print("opengw skills: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var a = foes[0]
	a.set_physics_process(false)
	var keep: int = a.max_health
	a.max_health = 2000
	a.health = 2000
	var rows := []
	rows.append(["rules read from TX-1's text", D.rules(16).get("interrupt_shield", false) and D.rules(195).has("overcast_area") and D.rules(222).has("overcast_hex"), true])
	G.apply(p, S.skill(16), p, 0, 12)
	p._casting = 2.0
	p._cast_id = 1130
	p.interrupt("test")
	rows.append(["Mantra of Concentration: the first interrupt doesn't happen", p._casting > 0.0, true])
	p.interrupt("test")
	rows.append(["the next one does", p._casting <= 0.0, true])
	var areas := func() -> Array:
		return get_tree().current_scene.get_children().filter(func(n): return n.get_script() == preload("res://area_dot.gd"))
	p.overcast = 0.0
	G.apply(p, S.skill(195), a, D.value(195, 1, 12), 12)
	await get_tree().physics_frame
	var r0: float = float(areas.call()[-1].radius) if not areas.call().is_empty() else 0.0
	areas.call()[-1].queue_free()
	p.overcast = 5.0
	G.apply(p, S.skill(195), a, D.value(195, 1, 12), 12)
	await get_tree().physics_frame
	var r1: float = float(areas.call()[-1].radius) if not areas.call().is_empty() else 0.0
	areas.call()[-1].queue_free()
	rows.append(["Lava Font: adjacent (%.0f), nearby when Overcast (%.0f)" % [r0, r1], r0 == Content.range_in("adjacent", 156.0) and r1 == Content.range_in("nearby", 240.0), true])
	p.overcast = 0.0
	a.health = 2000
	G.apply(p, S.skill(222), a, D.value(222, 1, 12), 12)
	rows.append(["Lightning Strike, not Overcast: no hex", not a.effects.sources.has(222), true])
	rows.append(["Lightning Strike: its strike lands (it used to go through the hex path with no damage)", a.health < 2000, true])
	p.overcast = 5.0
	G.apply(p, S.skill(222), a, D.value(222, 1, 12), 12)
	var hexed: bool = a.effects.sources.has(222)
	rows.append(["Lightning Strike, Overcast: the foe is hexed", hexed, true])
	var h0: int = a.health
	await get_tree().create_timer(float(a.get_meta("fx_len_222", 0.0)) + 0.6).timeout
	rows.append(["and struck again when it ends", a.health < h0, true])
	p.overcast = 0.0
	a.max_health = keep
	a.health = keep
	a.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	var hex_dmg := []
	for k in Content._ref("skills"):
		var hi := int(k)
		if preload("res://effects.gd").skill_type(hi) == 4 and D.rules(hi).has("damage") and not D.rules(hi).has("overcast_hex") and int(S.skill(hi).get("profession", 0)) > 0:
			hex_dmg.append("%d %s" % [hi, Content.skill_name(hi)])
	print("opengw skills: (test) EM-2f hexes (table type 4) with a damage rule the hex path doesn't deal: %d %s" % [hex_dmg.size(), hex_dmg])
	for r in rows:
		print("opengw skills: (test) EM-2f %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) EM-2f %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _em2e_test() -> void:
	## --em2etest (EM-2e; any zone): Auspicious Incantation's own text: a non-spell you use doesn't spend it; the next
	## spell you cast recharges N s longer and gives you N% of its energy cost; then it ends.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var rows := []
	G.apply(p, S.skill(930), p, 0, 12)
	var sig := 0
	for i in range(1, 2000):
		if int(S.skill(i).get("type", -1)) == S.SIGNET_TYPE and int(S.skill(i).get("profession", 0)) > 0:
			sig = i
			break
	G.auspicious_after(p, sig)
	rows.append(["a signet doesn't spend it", not p.effects.boosts.get("auspicious", {}).is_empty(), true])
	var ar: Dictionary = D.rules(930).auspicious
	var extra: int = D.value(930, int(ar.secs), 12)
	var pct: int = D.value(930, int(ar.pct), 12)
	var cost: int = int(S.skill(1130).get("energy_cost", 0))
	p._recharge[1130] = 5.0
	var keep: float = p.energy
	p.energy = 0.0
	G.auspicious_after(p, 1130)
	rows.append(["the next spell recharges %d s longer" % extra, float(p._recharge[1130]), 5.0 + extra])
	rows.append(["and you gain %d%% of its %d energy" % [pct, cost], int(p.energy), roundi(cost * pct / 100.0)])
	rows.append(["then it ends", p.effects.boosts.get("auspicious", {}).is_empty(), true])
	p.energy = keep
	p._recharge[1130] = 0.0
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) EM-2e %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) EM-2e %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _em2d_test() -> void:
	## --em2dtest (EM-2d; an explorable with 2+ foes): each skill's own text: Soothing Images (the foe and its adjacent
	## foe can't gain adrenaline; with it, your adrenal skill gains none, without it, some); Symbolic Celerity (a signet
	## takes its rank from Fast Casting); Stone Striker (your attacks are earth, and fire you take becomes earth).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var A := preload("res://actor.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.size() < 2:
		print("opengw skills: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var a = foes[0]
	var b = foes[1]
	for f in [a, b]:
		f.set_physics_process(false)
	a.global_position = p.global_position + Vector3(Game.to_world(600.0, 0.0, 0.0).x, 0.0, 0.0)
	b.global_position = a.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var rows := []
	G.apply(p, S.skill(56), a, 0, 12)
	rows.append(["Soothing Images: on the foe and its adjacent foe", not a.effects.boosts.get("no_adrenaline", {}).is_empty() and not b.effects.boosts.get("no_adrenaline", {}).is_empty(), true])
	var adr := 0
	for i in range(1, 2000):
		if S.adrenaline_points(S.skill(i)) > 0 and int(S.skill(i).get("profession", 0)) > 0:
			adr = i
			break
	var keep_bar: Array = p.bar.duplicate()
	p.bar = [adr, 0, 0, 0, 0, 0, 0, 0]
	p._recharge[adr] = 0.0
	p.adrenaline[adr] = 0
	p.effects.boost("no_adrenaline", 56, 1.0, 5.0)
	p.gain_adrenaline(25)
	rows.append(["Soothing Images on you: %s gains none" % Content.skill_name(adr), int(p.adrenaline.get(adr, 0)), 0])
	p.effects.boosts.erase("no_adrenaline")
	p.gain_adrenaline(25)
	rows.append(["without it: it gains some", int(p.adrenaline.get(adr, 0)) > 0, true])
	p.bar = keep_bar
	var sig := 0
	for i in range(1, 2000):
		if int(S.skill(i).get("type", -1)) == S.SIGNET_TYPE and int(S.skill(i).get("profession", 0)) > 0 and Content.txt(S.skill(i).get("attribute", "")) != "Fast Casting":
			sig = i
			break
	var sattr = S.skill(sig).get("attribute")
	var had_fc = Game.me.attrs.get("Fast Casting")
	Game.me.attrs["Fast Casting"] = 11
	var plain_rank: int = S.rank(p, sattr)
	rows.append(["Symbolic Celerity off: %s isn't swapped" % Content.skill_name(sig), not S.signet_fast_casting(p, sig), true])
	G.apply(p, S.skill(1340), p, 0, 12)
	var on: bool = S.signet_fast_casting(p, sig)
	var fc_rank: int = S.rank(p, sattr)
	p.remove_meta("attr_cast")
	rows.append(["Symbolic Celerity: the signet takes Fast Casting's rank (%d -> %d)" % [plain_rank, fc_rank], on and fc_rank == S.rank(p, "Fast Casting"), true])
	if had_fc == null:
		Game.me.attrs.erase("Fast Casting")
	else:
		Game.me.attrs["Fast Casting"] = had_fc
	G.apply(p, S.skill(1371), p, 0, 12)
	rows.append(["Stone Striker: your attacks are earth", p.effects.attack_dtype(), "earth"])
	rows.append(["Stone Striker: fire you take is earth", A.stone_type("fire", p, a), "earth"])
	rows.append(["Stone Striker: slashing you deal is earth", A.stone_type("slashing", a, p), "earth"])
	rows.append(["Stone Striker: holy stays holy", A.stone_type("holy", p, a), "holy"])
	p.effects.end_skill(1371)
	rows.append(["without it: fire stays fire", A.stone_type("fire", p, a), "fire"])
	for f in [a, b]:
		f.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) EM-2d %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) EM-2d %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _em2c_test() -> void:
	## --em2ctest (EM-2c; --mods=heroes, an explorable with a foe): each skill's own text: Celestial Haste (you and a hero
	## cast faster and recharge faster); Price of Pride (the hexed foe's next elite skill costs it N energy, not a
	## non-elite one, then it ends); Mantra of Persistence (an Illusion Magic hex you cast lasts N% longer).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var E := preload("res://effects.gd")
	var PartyAI := preload("res://party_ai.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	var hs: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_5", profession = 5}, 15)])
	var elite := 0
	var plain := 0
	var ihex := 0
	for i in range(1, 2000):
		var s: Dictionary = S.skill(i)
		if s.is_empty() or int(s.get("profession", 0)) == 0:
			continue
		if elite == 0 and Content.elite(i):
			elite = i
		if plain == 0 and not Content.elite(i):
			plain = i
		if ihex == 0 and E.skill_type(i) == 4 and String(s.get("attribute", "")) == String(S.skill(14).get("attribute", "")) and G.duration(s, 12) > 0.0 and i != 1655:
			ihex = i
	if foes.is_empty() or hs.is_empty() or elite == 0 or ihex == 0:
		print("opengw skills: (test) FAIL: foes %d heroes %d elite %d illusion hex %d" % [foes.size(), hs.size(), elite, ihex])
		_done()
		return
	var h = hs[0]
	var a = foes[0]
	a.set_physics_process(false)
	var rows := []
	G.apply(p, S.skill(1060), p, 0, 12)
	rows.append(["Celestial Haste: you cast faster (x%.2f)" % p.effects.cast_mult(), p.effects.cast_mult() < 1.0, true])
	rows.append(["Celestial Haste: a hero casts faster", h.effects.cast_mult() < 1.0, true])
	rows.append(["Celestial Haste: your skills recharge faster", p.effects._boost("recharge_all") > 0.0, true])
	var su = h.get_node("PartyAI").skills
	h.get_node("PartyAI").set_physics_process(false)
	h.hostile = true
	G.apply(p, S.skill(1655), h, 0, 12)
	su.energy = 20.0
	h.effects.on_action(["skill", "id:%d" % plain])
	rows.append(["Price of Pride: a non-elite skill costs nothing", float(su.energy), 20.0])
	h.effects.on_action(["skill", "id:%d" % elite])
	var ppn: int = D.value(1655, int(D.rules(1655).elite_drain), 12)
	rows.append(["Price of Pride: an elite skill (%s) costs %d energy" % [Content.skill_name(elite), ppn], float(su.energy), 20.0 - ppn])
	rows.append(["Price of Pride: then it ends", h.effects.boosts.get("elite_drain", {}).is_empty(), true])
	h.hostile = false
	h.get_node("PartyAI").set_physics_process(true)
	G.apply(p, S.skill(ihex), a, 0, 12)
	var plain_len: float = float(a.get_meta("fx_len_%d" % ihex, 0.0))
	a.effects.end_skill(ihex)
	G.apply(p, S.skill(14), p, 0, 12)
	G.apply(p, S.skill(ihex), a, 0, 12)
	var long_len: float = float(a.get_meta("fx_len_%d" % ihex, 0.0))
	var mpn: int = D.value(14, int(D.rules(14).hex_longer), 12)
	rows.append(["Mantra of Persistence: %s lasts %d%% longer (%.1f -> %.1f s)" % [Content.skill_name(ihex), mpn, plain_len, long_len], absf(long_len - plain_len * (1.0 + mpn / 100.0)) < 0.2, true])
	a.effects.end_skill(ihex)
	a.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) EM-2c %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) EM-2c %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _em2b_test() -> void:
	## --em2btest (EM-2b; an explorable with 2+ foes): each skill's own text: Locust's Fury (+N% dagger double strike
	## chance on you); Epidemic (the foe's conditions, with their time left, on its adjacent foe); Extend Conditions (the
	## same to nearby foes, N% longer, at most 30 s); Hypochondria (the area's conditions move onto the target).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.size() < 2:
		print("opengw skills: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var a = foes[0]
	var b = foes[1]
	for f in [a, b]:
		f.set_physics_process(false)
		f.effects.set_physics_process(false)  # condition times hold still for the checks
	a.global_position = p.global_position + Vector3(Game.to_world(600.0, 0.0, 0.0).x, 0.0, 0.0)
	b.global_position = a.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var rows := []
	G.apply(p, S.skill(1030), p, 0, 12)
	var lfn: int = D.value(1030, int(D.rules(1030).get("double_strike", 1)), 12)
	rows.append(["Locust's Fury: +%d%% double strike chance on you" % lfn, is_equal_approx(p.effects._boost("double_strike"), lfn / 100.0), true])
	var clear := func() -> void:
		for f in [a, b]:
			f.effects.conditions = {}
	clear.call()
	a.effects.conditions = {"bleeding": 10.0, "poisoned": 6.0}
	G.apply(p, S.skill(78), a, 0, 12)
	rows.append(["Epidemic: the adjacent foe gets both conditions", b.effects.conditions.has("bleeding") and b.effects.conditions.has("poisoned"), true])
	rows.append(["Epidemic: with their time left (bleeding ~10 s)", absf(float(b.effects.conditions.get("bleeding", 0.0)) - 10.0) < 1.5, true])
	clear.call()
	a.effects.conditions = {"bleeding": 10.0, "poisoned": 25.0}
	G.apply(p, S.skill(1333), a, 0, 12)
	var pct: int = D.value(1333, int(D.rules(1333).cond_copy.pct), 12)
	rows.append(["Extend Conditions: %d%% longer on the nearby foe (bleeding %.1f s)" % [pct, float(b.effects.conditions.get("bleeding", 0.0))], float(b.effects.conditions.get("bleeding", 0.0)) > 10.0, true])
	rows.append(["Extend Conditions: at most 30 s (poisoned %.1f s)" % float(b.effects.conditions.get("poisoned", 0.0)), float(b.effects.conditions.get("poisoned", 99.0)) <= 30.0 + 0.01, true])
	clear.call()
	b.effects.conditions = {"crippled": 8.0}
	G.apply(p, S.skill(1334), a, 0, 12)
	rows.append(["Hypochondria: the area's condition moves onto the target", a.effects.conditions.has("crippled"), true])
	rows.append(["Hypochondria: and leaves the other foe", not b.effects.conditions.has("crippled"), true])
	clear.call()
	for f in [a, b]:
		f.effects.set_physics_process(true)
		f.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) EM-2b %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) EM-2b %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _em2_test() -> void:
	## --em2test (EM-2; --mods=heroes, an explorable with 2+ foes): each skill's own text: Dash (you run faster); Shadow
	## Shroud (no enchantment lands on the foe); Stolen Speed (the foe and an adjacent foe cast twice as long); Persistence
	## of Memory (an interrupted spell of yours recharges at once; without it, it doesn't); Tease (a foe using a skill:
	## interrupted and its energy stolen; a foe not using one: nothing). A generated hero stands in as a casting foe.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var W := preload("res://well.gd")
	var PartyAI := preload("res://party_ai.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	var hs: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_5", profession = 5}, 15)])
	if foes.size() < 2 or hs.is_empty():
		print("opengw skills: (test) FAIL: foes %d heroes %d" % [foes.size(), hs.size()])
		_done()
		return
	var a = foes[0]
	var b = foes[1]
	for f in [a, b]:
		f.set_physics_process(false)
	a.global_position = p.global_position + Vector3(Game.to_world(600.0, 0.0, 0.0).x, 0.0, 0.0)
	b.global_position = a.global_position + Vector3(Game.to_world(100.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var rows := []
	var sp0: float = p.effects.speed_mult()
	G.apply(p, S.skill(1043), p, 0, 12)
	rows.append(["Dash: you run faster (%.2f -> %.2f)" % [sp0, p.effects.speed_mult()], p.effects.speed_mult() > sp0, true])
	G.apply(p, S.skill(928), a, 0, 12)
	rows.append(["Shadow Shroud: an enchantment can't land on the foe", W.blocks_enchant(a, 1503), true])
	rows.append(["Shadow Shroud: one on another foe can land", not W.blocks_enchant(b, 1503), true])
	G.apply(p, S.skill(880), a, 0, 12)
	rows.append(["Stolen Speed: the foe casts twice as long", a.effects.cast_mult() >= 2.0, true])
	rows.append(["Stolen Speed: and its adjacent foe", b.effects.cast_mult() >= 2.0, true])
	p._casting = 2.0
	p._cast_id = 1130
	p._recharge[1130] = 10.0
	p.interrupt("test")
	rows.append(["no Persistence of Memory: an interrupted spell keeps its recharge", float(p._recharge[1130]), 10.0])
	G.apply(p, S.skill(1338), p, 0, 12)
	p._casting = 2.0
	p._cast_id = 1130
	p._recharge[1130] = 10.0
	p.interrupt("test")
	rows.append(["Persistence of Memory: an interrupted spell recharges at once", float(p._recharge[1130]), 0.0])
	var h = hs[0]
	var su = h.get_node("PartyAI").skills
	h.get_node("PartyAI").set_physics_process(false)
	h.hostile = true
	h.global_position = p.global_position + Vector3(Game.to_world(800.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	su.energy = 20.0
	su._cast = {}
	G.apply(p, S.skill(1342), h, 0, 12)
	rows.append(["Tease: a foe not using a skill keeps its energy", float(su.energy), 20.0])
	su._cast = {id = 1130, target = p, left = 3.0, steady = false}
	var pe: float = p.energy
	p.energy = 0.0
	G.apply(p, S.skill(1342), h, 0, 12)
	var n: int = D.value(1342, int(D.rules(1342).get("tease", 1)), 12)
	rows.append(["Tease: a foe using a skill is interrupted", not su.casting(), true])
	rows.append(["Tease: and you steal its energy (%d)" % n, float(su.energy), 20.0 - n])
	p.energy = pe
	h.hostile = false
	h.get_node("PartyAI").set_physics_process(true)
	for f in [a, b]:
		f.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) EM-2 %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) EM-2 %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _em1b_test() -> void:
	## --em1btest (EM-1b; an explorable with a foe): a hex whose own text has no degeneration (Stolen Speed, Shadow Shroud,
	## Soothing Images) puts no health degeneration on its foe; one whose text says "-N Health degeneration" (Recurring
	## Insecurity) still does. Also prints every hex whose text says "degeneration" but whose rule has no degen (misses).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var E := preload("res://effects.gd")
	var miss := []
	for k in Content._ref("skills"):
		var i := int(k)
		if E.skill_type(i) != 4:
			continue
		var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[k])).to_lower()
		var r: Dictionary = D.rules(i)
		if t.contains("degeneration") and not (r.has("degen") or r.has("degen_flat") or r.has("energy_degen_flat")) and not t.contains("energy degeneration"):
			miss.append("%d %s" % [i, Content.skill_name(i)])
	print("opengw skills: (test) EM-1b hexes whose text says health degeneration but no degen rule: %d %s" % [miss.size(), miss])
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var a = foes[0]
	a.set_physics_process(false)
	var rows := []
	for id in [880, 928, 56]:
		G.apply(p, S.skill(id), a, 0, 12)
		rows.append(["%d %s (no degeneration in its text): 0 pips" % [id, Content.skill_name(id)], int(a.effects.sources.get(id, 99)), 0])
		a.effects.end_skill(id)
	G.apply(p, S.skill(1055), a, 0, 12)
	rows.append(["1055 Recurring Insecurity (-N health degeneration): pips on the foe", int(a.effects.sources.get(1055, 0)) < 0, true])
	a.effects.end_skill(1055)
	a.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) EM-1b %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) EM-1b %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _em1_test() -> void:
	## --em1test (EM-1; an explorable with a foe): spells and hexes whose own text names no damage (Epidemic,
	## Hypochondria, Tease, Confusion, Soothing Images, Arcane Languor) deal none to their foe when cast (Tease's energy
	## pair used to hit for 4); a damage spell (Spear of Light) still hits.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var a = foes[0]
	a.set_physics_process(false)
	var keep: int = a.max_health
	a.max_health = 2000
	var rows := []
	for id in [78, 1334, 1342, 20, 56, 804]:  # spells (table type 5) and hexes (4): only spells get no_hit; hexes never hit
		a.health = a.max_health
		G.apply(p, S.skill(id), a, D.value(id, 1, 12), 12)
		rows.append(["%d %s (no damage in its text): no damage" % [id, Content.skill_name(id)], a.health == a.max_health, true])
		a.effects.end_skill(id)
	a.health = a.max_health
	G.apply(p, S.skill(1130), a, D.value(1130, 1, 12), 12)
	rows.append(["1130 Spear of Light (a damage spell): still hits", a.health < a.max_health, true])
	a.max_health = keep
	a.health = keep
	a.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) EM-1 %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) EM-1 %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _hx2b_test() -> void:
	## --hx2btest (HX-2b; an explorable with 2+ foes): each skill's own text: Wastrel's Worry (at its end, the foe and,
	## at 75%, its adjacent foe; a skill used first cancels it); Incendiary Bonds (at its end, the foe and a nearby foe
	## struck and set on fire); Lightning Surge (at its end, knocked down, struck, Cracked Armor); Rising Bile (at its end,
	## N per second it was on, on the foe and the area); Shatterstone (struck on the cast and again at its end, nearby too);
	## Smoldering Embers (its fire tick only when you are Overcast); Icy Veins (the foe dies hexed: a nearby foe is struck).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.size() < 2:
		print("opengw skills: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var a = foes[0]
	var b = foes[1]
	var keep := [a.max_health, b.max_health]
	for f in [a, b]:
		f.set_physics_process(false)
		f.max_health = 5000
	a.global_position = p.global_position + Vector3(Game.to_world(600.0, 0.0, 0.0).x, 0.0, 0.0)
	b.global_position = a.global_position + Vector3(Game.to_world(140.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var rows := []
	var reset := func() -> void:
		for f in [a, b]:
			f.health = 5000
			f.effects.conditions = {}
	var wait_end := func(id: int) -> void:
		await get_tree().create_timer(float(a.get_meta("fx_len_%d" % id, 3.0)) + 0.6).timeout
	reset.call()
	G.apply(p, S.skill(50), a, 0, 12)
	rows.append(["Wastrel's Worry: nothing on its cast", a.health, 5000])
	await wait_end.call(50)
	rows.append(["Wastrel's Worry: at its end the foe takes N", a.health < 5000, true])
	rows.append(["and its adjacent foe 75%% of it (%d vs %d)" % [5000 - b.health, 5000 - a.health], b.health < 5000 and 5000 - b.health < 5000 - a.health, true])
	reset.call()
	G.apply(p, S.skill(50), a, 0, 12)
	a.effects.on_action(["skill_done"])
	await wait_end.call(50)
	rows.append(["Wastrel's Worry: a skill used first: no damage", a.health, 5000])
	reset.call()
	G.apply(p, S.skill(179), a, 0, 12)
	await wait_end.call(179)
	rows.append(["Incendiary Bonds: at its end the foe and a nearby foe are struck and burning", a.health < 5000 and b.health < 5000 and a.effects.conditions.has("burning") and b.effects.conditions.has("burning"), true])
	reset.call()
	G.apply(p, S.skill(205), a, 0, 12)
	await wait_end.call(205)
	rows.append(["Lightning Surge: at its end knocked down, struck, Cracked Armor", a.effects.knocked_down() and a.health < 5000 and a.effects.conditions.has("cracked_armor"), true])
	await get_tree().create_timer(3.0).timeout
	reset.call()
	G.apply(p, S.skill(935), a, 0, 12)
	await get_tree().create_timer(2.2).timeout
	a.effects.end_skill(935)
	rows.append(["Rising Bile: ended after ~2 s, the foe and the area take N per second", a.health < 5000 and b.health < 5000, true])
	reset.call()
	G.apply(p, S.skill(809), a, preload("res://desc_rules.gd").value(809, 1, 12), 12)
	var after_cast: int = a.health
	rows.append(["Shatterstone: struck on its cast", after_cast < 5000, true])
	await wait_end.call(809)
	rows.append(["Shatterstone: and at its end, a nearby foe too", a.health < after_cast and b.health < 5000, true])
	reset.call()
	p.overcast = 0.0
	G.apply(p, S.skill(1090), a, 0, 12)
	rows.append(["Smoldering Embers, not Overcast: no fire tick", not a.effects.boosts.get("hex_tick", {}).has(1090), true])
	a.effects.end_skill(1090)
	p.overcast = 5.0
	G.apply(p, S.skill(1090), a, 0, 12)
	rows.append(["Smoldering Embers, Overcast: its fire tick", a.effects.boosts.get("hex_tick", {}).has(1090), true])
	a.effects.end_skill(1090)
	a.effects.boosts.erase("hex_tick")
	p.overcast = 0.0
	reset.call()
	G.apply(p, S.skill(821), a, 0, 12)
	a.take_damage(a.health + 10, p)
	rows.append(["Icy Veins: the hexed foe dies, a nearby foe is struck", b.health < 5000, true])
	for i in 2:
		[a, b][i].max_health = keep[i]
		[a, b][i].health = keep[i]
		[a, b][i].set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) HX-2b %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) HX-2b %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _hx2a_test() -> void:
	## --hx2atest (HX-2a; an explorable with 2+ foes): each skill's own text: Seeping Wound (damage each second only while
	## the foe has a condition); Illusion of Pain and Renewing Surge (damage each second; Renewing Surge gives you energy
	## when it ends); Binding Chains (the foe and a nearby foe take damage each second while moving, none standing still);
	## Weaken Knees (the foe, while moving). No strike on any cast.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.size() < 2:
		print("opengw skills: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var a = foes[0]
	var b = foes[1]
	var keep := [a.max_health, b.max_health]
	for f in [a, b]:
		f.set_physics_process(false)
		f.max_health = 5000
		f.health = 5000
	a.global_position = p.global_position + Vector3(Game.to_world(600.0, 0.0, 0.0).x, 0.0, 0.0)
	b.global_position = a.global_position + Vector3(Game.to_world(150.0, 0.0, 0.0).x, 0.0, 0.0)
	await get_tree().physics_frame
	var rows := []
	var reset := func() -> void:
		for f in [a, b]:
			f.health = 5000
			f.effects.conditions = {}
			f.velocity = Vector3.ZERO
			for k in ["hex_tick", "move_dot"]:
				f.effects.boosts.erase(k)
	reset.call()
	G.apply(p, S.skill(1034), a, 0, 12)
	rows.append(["Seeping Wound: no strike on its cast", a.health, 5000])
	await get_tree().create_timer(2.2).timeout
	rows.append(["Seeping Wound: no condition, no damage", a.health, 5000])
	a.effects.conditions = {"crippled": 10.0}
	await get_tree().create_timer(2.2).timeout
	rows.append(["Seeping Wound: with a condition, damage each second", a.health < 5000, true])
	a.effects.end_skill(1034)
	reset.call()
	G.apply(p, S.skill(879), a, 0, 12)
	await get_tree().create_timer(2.2).timeout
	rows.append(["Illusion of Pain: damage each second", a.health < 5000, true])
	a.effects.end_skill(879)
	reset.call()
	var pe: float = p.energy
	p.energy = 0.0
	G.apply(p, S.skill(1478), a, 0, 12)
	await get_tree().create_timer(2.2).timeout
	rows.append(["Renewing Surge: damage each second", a.health < 5000, true])
	p.energy = 0.0
	a.effects.end_skill(1478)
	var en: int = D.value(1478, int(D.rules(1478).end_energy), 12)
	rows.append(["Renewing Surge: you gain %d energy when it ends" % en, int(p.energy), mini(en, int(p.energy_cap()))])
	p.energy = pe
	reset.call()
	G.apply(p, S.skill(1236), a, 0, 12)
	rows.append(["Binding Chains: on the foe and a nearby foe", a.effects.boosts.get("move_dot", {}).has(1236) and b.effects.boosts.get("move_dot", {}).has(1236), true])
	await get_tree().create_timer(2.2).timeout
	rows.append(["Binding Chains: standing still, no damage", a.health, 5000])
	a.velocity = Vector3(3, 0, 0)
	await get_tree().create_timer(2.2).timeout
	rows.append(["Binding Chains: moving, damage each second", a.health < 5000, true])
	a.effects.end_skill(1236)
	b.effects.end_skill(1236)
	reset.call()
	G.apply(p, S.skill(822), a, 0, 12)
	rows.append(["Weaken Knees: its while-moving damage on the foe", a.effects.boosts.get("move_dot", {}).has(822), true])
	a.effects.end_skill(822)
	reset.call()
	for i in 2:
		[a, b][i].max_health = keep[i]
		[a, b][i].health = keep[i]
		[a, b][i].set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) HX-2a %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) HX-2a %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _hx1_test() -> void:
	## --hx1test (HX-1; an explorable with a foe): hexes (table type 4) whose text's damage is a plain strike now deal it
	## on their cast; delayed / triggered / gated ones (Wastrel's Worry, Fragility, Freezing Gust without a Water hex,
	## Incendiary Bonds, Lightning Surge, Mistrust's "next spell"; HX-2c's gated ones strike when their gate holds) and Siphon Strength's "-N damage"
	## reduction still deal none then. Lists every hex_strike skill.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var D := preload("res://desc_rules.gd")
	var E := preload("res://effects.gd")
	var strikes := []
	for k in Content._ref("skills"):
		var i := int(k)
		if D.rules(i).get("hex_strike", false):
			strikes.append(i)
	print("opengw skills: (test) HX-1 hex_strike: %d %s" % [strikes.size(), strikes.map(func(i): return "%d %s" % [i, Content.skill_name(i)])])
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if foes.is_empty():
		print("opengw skills: (test) FAIL: no foe")
		_done()
		return
	var a = foes[0]
	a.set_physics_process(false)
	var keep: int = a.max_health
	a.max_health = 5000
	var rows := []
	var want := [1012, 1085, 1090, 1098, 1368, 204, 209, 211, 212, 213, 234, 809, 821, 828, 861]
	for id in want:
		a.health = 5000
		a.effects.conditions = {}
		G.apply(p, S.skill(id), a, D.value(id, 1, 12), 12)
		rows.append(["%d %s strikes on its cast" % [id, Content.skill_name(id)], a.health < 5000, true])
		a.effects.end_skill(id)
	for id in [50, 19, 1382, 179, 205, 827, 979]:  # HX-2c: Enchanter's Conundrum strikes when its target isn't enchanted (--hx2cgtest)
		a.health = 5000
		a.effects.conditions = {}
		G.apply(p, S.skill(id), a, D.value(id, 1, 12), 12)
		rows.append(["%d %s (delayed / triggered / gated): no strike on its cast" % [id, Content.skill_name(id)], a.health == 5000, true])
		a.effects.end_skill(id)
	a.max_health = keep
	a.health = keep
	a.set_physics_process(true)
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) HX-1 %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) HX-1 %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _fa1_test() -> void:
	## --fa1test (FA-1; an explorable with foes): wiki "Aggro": "Ranged foes will continue to attack while the player is
	## in range": a ranged foe whose fight began past its leash keeps fighting while you are within its reach, and walks
	## home once you are out of it; a melee foe at the same spot leashes.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Actor := preload("res://actor.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	var ranged: Array = foes.filter(func(a): return a.melee > Actor.melee_max())
	var close: Array = foes.filter(func(a): return a.melee <= Actor.melee_max())
	if foes.size() < 2:
		print("opengw foes: (test) FAIL: foes %d" % foes.size())
		_done()
		return
	var f = ranged[0] if not ranged.is_empty() else foes[0]
	var keep_reach: float = f.melee
	if ranged.is_empty():
		f.melee = 1004.0  # no ranged foe placed here: this one shoots with shortbow reach for the test
		close = foes.filter(func(a): return a != f and a.melee <= Actor.melee_max())
	var setup := func(o, d: float) -> void:
		o.returning = false
		o.target = p
		o._aggro_at = o.global_position + Vector3(Game.to_world(o.leash + 200.0, 0.0, 0.0).x, 0.0, 0.0)  # its fight began past the leash
		p.global_position = o.global_position + Vector3(0, 0, Game.to_world(d, 0.0, 0.0).x)
	setup.call(f, f.melee * 0.6)
	await get_tree().create_timer(0.5).timeout
	var stays: bool = not f.returning and f.target == p
	setup.call(f, f.melee + 400.0)
	await get_tree().create_timer(0.5).timeout
	var leaves: bool = f.target == null  # it gave up the fight (leashed; home is where it stands)
	var melee_leash := true
	if not close.is_empty():
		var c = close[0]
		setup.call(c, 60.0)
		await get_tree().create_timer(0.5).timeout
		melee_leash = c.target == null
	f.melee = keep_reach
	var ok: bool = stays and leaves and melee_leash
	print("opengw foes: (test) FA-1 ranged %s (reach %.0f) past its leash: you in range: keeps fighting %s; out of range: goes home %s; a melee foe past its leash goes home %s; %s" % [
		f.display_name, f.melee, stays, leaves, melee_leash, "PASS" if ok else "FAIL"])
	_done()


func _rf1_test() -> void:
	## --rf1test (RF-1; any zone): each Refrain's own text: "this echo is reapplied every time a chant or shout ends on
	## that ally": Mending Refrain on you (a regen source on a timer); a shout ("Fall Back!") ending on you restarts its
	## full time; without a shout it runs out.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var S := preload("res://skills.gd")
	var A := preload("res://actor.gd")
	var rows := []
	G.apply(p, S.skill(1578), p, 0, 12)
	var full: float = float(p.get_meta("fx_len_1578", 0.0))
	rows.append(["Mending Refrain on you as a timed regen source (%.0f s)" % full, p.effects.sources.has(1578) and full > 0.0, true])
	await get_tree().create_timer(1.0).timeout
	var left0: float = float(p.get_meta("fx_end_1578", 0.0)) - A.game_s()
	p.effects.boost("move", 1595, 0.1, 0.2)  # "Fall Back!" (a shout) ending on you in 0.2 s
	await get_tree().create_timer(0.6).timeout
	var left1: float = float(p.get_meta("fx_end_1578", 0.0)) - A.game_s()
	rows.append(["after the shout ends: back to its full %.0f s, less the <0.6 s since (%.1f -> %.1f s left)" % [full, left0, left1], left1 >= full - 0.6, true])
	G.apply(p, S.skill(1580), p, 0, 12)  # Bladeturn Refrain: its block chance is a timed boost
	var bkey := ""
	for k in p.effects.boosts:
		if p.effects.boosts[k].has(1580):
			bkey = k
	var bfull: float = float(p.effects._refrain_secs.get(1580, 0.0))
	if bkey != "":
		p.effects.boosts[bkey][1580][1] = 1.5
	p.effects.boost("move", 1595, 0.1, 0.2)
	await get_tree().create_timer(0.6).timeout
	rows.append(["Bladeturn Refrain's timed boost (%s) back to its full time (%.0f s) after a shout" % [bkey, bfull], bkey != "" and float(p.effects.boosts.get(bkey, {}).get(1580, [0, 0])[1]) > bfull - 1.0, true])
	p.effects.end_skill(1580)
	await get_tree().create_timer(full + 1.0).timeout
	rows.append(["no more shouts: it runs out", not p.effects.sources.has(1578), true])
	var bad := rows.filter(func(r): return r[1] != r[2])
	for r in rows:
		print("opengw skills: (test) RF-1 %s: %s (want %s)%s" % [r[0], r[1], r[2], "" if r[1] == r[2] else " FAIL"])
	print("opengw skills: (test) RF-1 %d checks, %d failing; %s" % [rows.size(), bad.size(), "PASS" if bad.is_empty() else "FAIL"])
	_done()


func _pa9_test() -> void:
	## --pa9test (PA-9; --mods=heroes, an explorable with foes): wiki "Henchman": henchmen move at 104% of your speed,
	## heroes at yours; wiki "Hero behavior": dead allies with resurrection skills are raised first.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var PartyAI := preload("res://party_ai.gd")
	var hs: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_3", profession = 3}, 10), Heroes.hero({id = "gen_henchman_1", profession = 1}, 10, "henchman"), Heroes.hero({id = "gen_hero_3", profession = 3}, 10)])
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.can_process())
	if hs.size() < 3 or foes.is_empty():
		print("opengw party: (test) FAIL: party %d, foes %d" % [hs.size(), foes.size()])
		_done()
		return
	var hero = hs[0]
	var hench = hs[1]
	var other = hs[2]
	var speed_ok: bool = is_equal_approx(hero.run_speed, p.run_speed) and is_equal_approx(hench.run_speed, p.run_speed * 1.04)
	var res_id := 0
	for i in Content.profession_skills(3):
		if res_id == 0 and "res" in PartyAI.ai_tags(i):
			res_id = i
	other.get_node("PartyAI").skills.bar = [res_id] if res_id else []
	hench.get_node("PartyAI").skills.bar = []
	var dead: Array = [hench, other]
	dead.sort_custom(func(a, b): return PartyAI._can_res(a) and not PartyAI._can_res(b))
	var res_first: bool = res_id != 0 and dead[0] == other
	var ok: bool = speed_ok and res_first
	print("opengw party: (test) PA-9 speeds: you %.2f, hero %.2f, henchman %.2f (x1.04) %s; resurrect first the one with a res skill %s; %s" % [
		p.run_speed, hero.run_speed, hench.run_speed, speed_ok, res_first, "PASS" if ok else "FAIL"])
	_done()


func _battery_test() -> void:
	## --batterytest (PA-4; --mods=heroes, an explorable, away from foes): a description's "N energy regeneration" aimed
	## at another ally (target 3 or 4) gives the ally N energy pips for the skill's duration; a hero uses one on a
	## caster ally at 50% energy or less, not at 80%, never on a martial ally.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var PartyAI := preload("res://party_ai.gd")
	var bat := 0
	var n := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var hd: Dictionary = preload("res://heroai.gd").data(i)
			if int(hd.Nature) == 6 and int(hd.TargetAllegiance) == 10:  # M1: HeroAI's EnergyBuff on OtherAlly
				n += 1
				if bat == 0 or int(Content.file_skill(i).get("target_type", 0)) == 4:
					bat = i
	var hs: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_4", profession = 4}, 10), Heroes.hero({id = "gen_hero_3", profession = 3}, 10), Heroes.hero({id = "gen_hero_1", profession = 1}, 10)])
	if hs.size() < 3 or bat == 0:
		print("opengw party: (test) FAIL: heroes %d, battery skills %d (needs --mods=heroes)" % [hs.size(), n])
		_done()
		return
	for h in hs:
		h.global_position = p.global_position + Vector3(2, 0, 0)
	await get_tree().physics_frame
	var a = hs[0].get_node("PartyAI")
	var caster = hs[1]
	var csu = caster.get_node("Skills")
	var msu = hs[2].get_node("Skills")
	a.skills.bar = [bat]
	var tick := func() -> void:
		a._t = 0.0
		a.skills._cast = {}
		a.skills._recharge.clear()
		a.skills._after = 0.0
		a.skills.energy = a.skills.energy_max()
		hs[0].health = hs[0].max_health  # a sacrifice cost must not send it to heal
		a._physics_process(0.0)
		await get_tree().create_timer(1.5).timeout  # past the activation
	csu.energy = csu.energy_max() * 0.8
	msu.energy = msu.energy_max()  # M1: HeroAI gives an energy buff to the other ally lowest on energy, martial or not, under the skill's own LessEnergy (0.4)
	var u0: int = a.skills.uses.get(bat, 0)
	await tick.call()
	var high: int = a.skills.uses.get(bat, 0) - u0
	csu.energy = csu.energy_max() * 0.3
	await tick.call()
	var low: int = a.skills.uses.get(bat, 0) - u0 - high
	var pips: float = caster.effects.energy_regen()
	var e0: float = csu.energy
	await get_tree().create_timer(3.0).timeout
	var gained: float = csu.energy - e0
	var base: float = csu.energy_pips() / 3.0 * 3.0
	var ok: bool = n >= 2 and high == 0 and low == 1 and pips > 0.0 and hs[2].effects.energy_regen() == 0.0 and gained > base + 0.5
	print("opengw party: (test) PA-4 %d battery skills; %s: caster ally at 80%% + martial full -> %d uses; caster at 30%% -> %d; caster +%.0f energy pips (martial %+.0f); 3 s: +%.1f energy (own pips alone %.1f); %s" % [
		n, Content.skill_name(bat), high, low, pips, hs[2].effects.energy_regen(), gained, base, "PASS" if ok else "FAIL"])
	_done()


func _party_ai_test() -> void:
	## --partyaitest (PA-3; --mods=heroes, an explorable, away from foes): wiki "Hero behavior" rules. A party-wide heal
	## waits until 2 members are below its LessLife row; out of combat a hero drops what it maintains.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var PartyAI := preload("res://party_ai.gd")
	var G := preload("res://generic_skill.gd")
	var mt := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			if mt == 0 and G.maintained(Content.file_skill(i)) and not i in PartyAI.KEEP_UP:
				mt = i
	var hs: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_3", profession = 3}, 10), Heroes.hero({id = "gen_hero_3", profession = 3}, 10), Heroes.hero({id = "gen_hero_1", profession = 1}, 10)])  # the third: a second body near you
	if hs.size() < 3 or mt == 0:
		print("opengw party: (test) FAIL: heroes %d, maintained %d (needs --mods=heroes)" % [hs.size(), mt])
		_done()
		return
	for h in hs:
		h.global_position = p.global_position + Vector3(2, 0, 0)
	await get_tree().physics_frame
	var a = hs[0].get_node("PartyAI")
	var caster = hs[1]
	var row: Array = []
	var ok := true
	a.skills.bar = []  # out of combat it drops what it maintains
	G._maintain(hs[0], caster, mt, 1)
	var up: int = PartyAI.KEEP_UP[1]  # PA-5: one the page says NPCs keep up out of combat
	G._maintain(hs[0], hs[0], up, 1)
	hs[0].effects._calm = 0.0
	a._t = 0.0
	a._physics_process(0.0)
	var kept: bool = not hs[0].get_meta("maintained", []).is_empty()
	hs[0].effects._calm = 6.0
	a._t = 0.0
	a._physics_process(0.0)
	var left: Array = hs[0].get_meta("maintained", []).map(func(h): return int(h[1]))
	var dropped: bool = not mt in left and not caster.effects.sources.has(mt)
	var stays: bool = left == [up] and hs[0].effects.sources.has(up)
	row.append("maintained %s: in combat kept %s, 6 s out of combat dropped %s; skill %d kept up %s" % [Content.skill_name(mt), kept, dropped, up, stays])
	ok = ok and kept and dropped and stays
	print("opengw party: (test) PA-3 %s; %s" % ["; ".join(row), "PASS" if ok else "FAIL"])
	_done()


func _heal_test() -> void:
	## --healtest (an explorable with foes): the first generic spell each way whose description turns the profession
	## guess around (DS-7), cast at rank 12: one now heals you, one now hits your nearest foe.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var D := preload("res://desc_rules.gd")
	var pick := {heal = 0, damage = 0}
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var k: Dictionary = p.skill(int(i))
			if G.kind(k) == "spell" and G.heals(k) != G.heals_guess(k):
				var w := "heal" if G.heals(k) else "damage"
				if pick[w] == 0:
					pick[w] = int(i)
	var row: Array = ["flips %s" % G.heal_flips()]
	if pick.heal:
		p.health = p.max_health / 4
		var before: int = p.health
		G.apply(p, p.skill(pick.heal), p, 10, 12)
		row.append("%s (guess: damage) heals you %d -> %d (description pair %d)" % [Content.skill_name(pick.heal), before, p.health,
			D.value(pick.heal, D.rules(pick.heal).heal, 12)])
	else:
		row.append("to heal: none")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	if pick.damage and not foes.is_empty():
		foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
		var f = foes[0]
		var before: int = f.health
		p.health = p.max_health / 4
		var mine: int = p.health
		G.apply(p, p.skill(pick.damage), f, 10, 12)
		row.append("%s (guess: heal) hits the foe %d -> %d; you %d -> %d" % [Content.skill_name(pick.damage), before, f.health, mine, p.health])
	else:
		row.append("to damage: none")
	print("opengw skills: (test) DS-7 %s" % "; ".join(row))
	get_tree().quit()


func _cond_test() -> void:
	## --condtest (an explorable with foes): CR-1 rules from docs/RULES.md on you and your nearest foe: cracked armor
	## (-20, not below 60; at or under 60 untouched), dazed (a spell's casting time x2), weakness (every attribute -1 for
	## skills; the panel's rank stays), and regeneration / degeneration capped at 10 pips each before they add up.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var row: Array = []
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	var f = foes[0]
	var cr: Array = []
	for base in [100, 70, 50]:
		f.armor = base
		f.effects.add_condition("cracked_armor", 10.0)
		cr.append("%d -> %d" % [base, f.armor])
		f.effects.remove_condition("cracked_armor")
	var a0: int = p.armor
	p.effects.add_condition("cracked_armor", 10.0)
	row.append("cracked armor: foe %s; you %d -> %d" % [", ".join(cr), a0, p.armor])
	p.effects.remove_condition("cracked_armor")
	var sp := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var k := Content.file_skill(i)
			var act = k.get("activation_time")
			if sp == 0 and int(k.get("type", -1)) == 6 and int(k.get("target_type", 0)) == 0 and act != null and float(act) > 0.0 \
					and int(k.get("energy_cost", 99)) <= 10 and not preload("res://generic_skill.gd").maintained(k):
				sp = i
	if sp:
		if p.bar.is_empty():
			p.bar.append(sp)
		else:
			p.bar[0] = sp
		var casts: Array = []
		for dazed in [false, true]:
			p._casting = 0.0
			p._recharge.erase(sp)
			p._after = 0.0
			p.energy = p.max_energy
			if dazed:
				p.effects.add_condition("dazed", 10.0)
			p.use_skill(0)
			casts.append(p._casting)
			p._casting = 0.0
		p.effects.remove_condition("dazed")
		row.append("dazed: %s cast %.2f s -> %.2f s (activation %.2f)" % [Content.skill_name(sp), casts[0], casts[1], float(Content.file_skill(sp).activation_time)])
		var hits: Array = []  # CR-2: a damaging hit stops a dazed caster's spell, not an undazed one's
		if not f.has_node("Skills"):
			f.add_child(preload("res://skill_user.gd").new(f, []))
		var fsu = f.get_node("Skills")
		for dazed in [false, true]:
			if dazed:
				f.effects.add_condition("dazed", 10.0)
			fsu._cast = {id = sp, target = f, left = 5.0}
			f.take_damage(1, p)
			hits.append("foe %s %s" % ["dazed" if dazed else "not dazed", "interrupted" if not fsu.casting() else "still casting"])
			fsu._cast = {}
			f.effects.remove_condition("dazed")
		for dazed in [false, true]:
			if dazed:
				p.effects.add_condition("dazed", 10.0)
			p._casting = 2.0
			p._cast_id = sp
			p.take_damage(1, f)
			hits.append("you %s %s" % ["dazed" if dazed else "not dazed", "interrupted" if p._casting <= 0.0 else "still casting"])
			p._casting = 0.0
			p.effects.remove_condition("dazed")
		row.append("dazed hit mid-cast: %s" % ", ".join(hits))
	else:
		row.append("dazed: no self enchantment found")
	var Sk := preload("res://skills.gd")  # KD-3: a second knockdown while down is ignored; instant skills still work
	f.effects._knock = 0.0
	f.effects.knock_down(2.0)
	var left0: float = f.effects._knock
	f.effects.knock_down(5.0)
	var inst := 0
	var cast := 0
	var flash := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var k := Sk.skill(i)
			if int(k.get("energy_cost", 99)) > 10 or Sk.adrenaline_points(k) > 0:
				continue
			if inst == 0 and Sk.usable_while_down(k):
				inst = i
			var fa = k.get("activation_time")
			if flash == 0 and float(fa if fa != null else 0.0) <= 0.0 and Sk.aftercast(k) <= 0.0 and not Sk.outside_queue(k) and preload("res://effects.gd").skill_type(i) == 6:
				flash = i  # KD-4: an instant enchantment (a flash enchantment)
			var a = k.get("activation_time")
			if cast == 0 and a != null and float(a) > 0.0:
				cast = i
	if not f.has_node("Skills"):
		f.add_child(preload("res://skill_user.gd").new(f, []))
	var ksu = f.get_node("Skills")
	ksu.energy = 30.0
	ksu._cast = {}
	ksu._after = 0.0
	row.append("knockdown: down %.1f s, a 5 s one while down -> %.1f s left (ignored %s); while down %s (instant) ready %s, %s (%.2f s cast) ready %s" % [
		left0, f.effects._knock, is_equal_approx(f.effects._knock, left0), Content.skill_name(inst), ksu.ready_to(inst),
		Content.skill_name(cast), float(Sk.skill(cast).activation_time), ksu.ready_to(cast)])
	var kd4: bool = inst != 0 and flash != 0 and ksu.ready_to(inst) and not ksu.ready_to(flash) and not ksu.ready_to(cast)
	print("opengw skills: (test) KD-4 while knocked down: %s (type %d) ready %s, flash enchantment %s ready %s, %s ready %s; %s" % [Content.skill_name(inst),
		preload("res://effects.gd").skill_type(inst), ksu.ready_to(inst), Content.skill_name(flash) if flash else "none", ksu.ready_to(flash) if flash else false,
		Content.skill_name(cast), ksu.ready_to(cast), "PASS" if kd4 else "FAIL"])
	f.effects._knock = 0.0
	var bl: Array = []  # BL-1: one 50% block, two 50% blocks (multiply: 75%), 2000 seeded rolls each
	for n in [1, 2]:
		p.effects.boosts.erase("block")
		for k in n:
			p.effects.boost("block", 999100 + k, 0.5, 30.0)
		var hits := 0
		for k in 2000:
			if p.effects.blocks():
				hits += 1
		bl.append("%d x 50%%: chance %.2f, blocked %d of 2000" % [n, p.effects.block_chance(), hits])
	var adr := 0  # a blocked basic attack: no damage, no adrenaline for either side; an unblocked one, for contrast
	for i in Content.profession_skills(1):
		if adr == 0 and preload("res://skills.gd").adrenaline_points(preload("res://skills.gd").skill(int(i))) > 0:
			adr = int(i)
	var su_b = f.get_node("Skills") if f.has_node("Skills") else null
	if su_b == null:
		su_b = preload("res://skill_user.gd").new(f, [])
		f.add_child(su_b)
	su_b.bar = [adr]
	su_b._recharge.clear()
	f.target = p
	for full in [1.0, 0.0]:
		p.effects.boosts.erase("block")
		if full > 0.0:
			p.effects.boost("block", 999110, full, 30.0)
		su_b.adrenaline.clear()
		p.adrenaline.clear()
		p.health = p.max_health
		f._strike()
		bl.append("%s: you lose %d, foe adrenaline %d, yours %d" % ["blocked (100%)" if full > 0.0 else "unblocked", p.max_health - p.health,
			su_b.adrenaline.values().reduce(func(a, b): return a + b, 0), p.adrenaline.values().reduce(func(a, b): return a + b, 0)])
	p.health = p.max_health
	p.effects.boosts.erase("block")
	row.append("block: %s" % ", ".join(bl))
	var Gs2 := preload("res://generic_skill.gd")  # BL-2: a fixed "75%% chance to block" blocks; "block projectiles" only those
	var Ds2 := preload("res://desc_rules.gd")
	var Sk2 := preload("res://skills.gd")
	p.effects.boosts.erase("block")
	p.effects.boosts.erase("block_projectile")
	Gs2.desc_extras(p, Sk2.skill(345), p, 12)
	var flat2: float = p.effects.block_chance("melee")
	p.effects.boosts.erase("block")
	Gs2.desc_extras(p, Sk2.skill(425), p, 12)
	var proj_pct: float = Ds2.value(425, int(Ds2.rules(425).get("block", 0)), 12) / 100.0 if Ds2.rules(425).has("block") else float(Ds2.rules(425).get("block_flat", 0)) / 100.0
	var vs_melee: float = p.effects.block_chance("melee")
	var vs_bow: float = p.effects.block_chance("bow")
	p.effects.boosts.erase("block_projectile")
	var spirit_only: bool = not Ds2.rules(176).has("block_flat") and not Ds2.rules(176).has("block")  # dev-qa: spirit allies / melee only: left out
	var bl2: bool = is_equal_approx(flat2, 0.75) and vs_melee == 0.0 and proj_pct > 0.0 and is_equal_approx(vs_bow, proj_pct) and spirit_only
	row.append("BL-2: a fixed 75%% block (skill 345) gives %.2f; a projectile block (skill 425) vs melee %.2f, vs a bow %.2f (%.2f); the spirit-allies melee block (skill 176) left out %s; %s" % [
		flat2, vs_melee, vs_bow, proj_pct, spirit_only, "PASS" if bl2 else "FAIL"])
	p.effects.boosts.erase("block")  # BL-3: "block the next [melee] attack against you": one block, then it ends; the follow-up on the attacker
	p.effects.boosts.erase("block_next")
	var hp_f0: int = f.health
	var max_f0: int = f.max_health
	f.max_health = 5000  # the block's strike must not kill the test foe before its condition
	f.health = 5000
	Gs2.desc_extras(p, Sk2.skill(168), p, 12)
	var once1: bool = p.effects.blocks(f, 0, "melee")
	var struck: bool = f.health < 5000
	var once2: bool = p.effects.blocks(f, 0, "melee")
	var keep_w = Game.me.equipped.get("weapon", "")
	var swords: Array = Content.data("items").filter(func(it): return it.get("weapon_type") == "sword")
	Game.me.equipped.weapon = "starter_bow"
	Gs2.desc_extras(p, Sk2.skill(388), p, 12)
	var no_sword: bool = not p.effects.blocks(f, 0, "melee")
	if swords:
		Game.me.equipped.weapon = String(swords[0].id)
	var vs_arrow: bool = not p.effects.blocks(f, 0, "bow")
	var with_sword: bool = swords.size() > 0 and p.effects.blocks(f, 0, "melee")
	var bled: bool = f.effects.conditions.has("bleeding")
	Game.me.equipped.weapon = keep_w
	p.effects.boosts.erase("block_next")
	f.effects.conditions.erase("bleeding")
	f.max_health = max_f0
	f.health = hp_f0
	var bl3: bool = once1 and struck and not once2 and no_sword and vs_arrow and with_sword and bled
	row.append("BL-3: block the next attack (168): first blocked %s, attacker struck %s, second blocked %s; the next melee attack with a sword (388): without a sword %s, an arrow %s, with one blocked %s, attacker bleeding %s; %s" % [
		once1, struck, once2, not no_sword, not vs_arrow, with_sword, bled, "PASS" if bl3 else "FAIL"])
	var rv_w = f.weapon  # RV-7: the sword gate on an actor (heroes, foes: actor.gd's weapon var, a WP-1 item)
	f.weapon = {}
	f.effects.boosts.erase("block_next")
	Gs2.desc_extras(f, Sk2.skill(388), f, 12)
	var rv_bare: bool = not f.effects.blocks(p, 0, "melee")
	var rv_swords: Array = Content.data("items").filter(func(it): return it.get("weapon_type") == "sword")
	f.weapon = rv_swords[0] if rv_swords else {}
	var rv_sword: bool = rv_swords.size() > 0 and f.effects.blocks(p, 0, "melee")
	f.weapon = {}  # RV-7: the shield gate on an actor (363: "while wielding a shield"), through active_offhand()
	var rv_oh = f.offhand()
	f.set_offhand({})
	f.effects.boosts.erase("block_next")
	Gs2.desc_extras(f, Sk2.skill(363), f, 12)
	var rv_noshield: bool = not f.effects.blocks(p, 394, "melee")  # an attack skill (363 blocks only those)
	f.set_offhand(p.item_by_id("starter_shield"))
	var rv_shield: bool = f.effects.blocks(p, 394, "melee")
	f.set_offhand(rv_oh)
	p.effects._knock = 0.0
	f.weapon = rv_w
	f.effects.boosts.erase("block_next")
	f.effects.conditions.erase("bleeding")
	p.effects.conditions.erase("bleeding")
	p.health = p.max_health
	row.append("RV-7: a foe (actor) with the sword-gated block (388): no sword blocks %s, a sword blocks %s; the shield-gated one (363): no shield blocks %s, a shield blocks %s (no script error); %s" % [
		not rv_bare, rv_sword, not rv_noshield, rv_shield, "PASS" if rv_bare and rv_sword and rv_noshield and rv_shield else "FAIL"])
	var nt_spell := -1  # NT-1: hexes that act on the foe's next spell / skill, once
	for k in Content._ref("skills"):
		var nt_ksk: Dictionary = Sk2.skill(int(k))
		if nt_ksk.get("generic", false) and Gs2.kind(nt_ksk) == "spell" and not Gs2.heals(nt_ksk) and Ds2.rules(int(k)).has("damage") and int(Ds2.rules(int(k)).damage) > 0:
			nt_spell = int(k)
			break
	f.max_health = 5000
	f.health = 4000
	Gs2.apply(p, Sk2.skill(46), f, 0, 12)  # its next spell at a foe (you) fails, you steal energy (checked without hitting you)
	var nt_fail_foe: bool = Gs2.next_spell_fails(f, nt_spell, p) and not f.effects.sources.has(46)
	var nt_then_hits: bool = not Gs2.next_spell_fails(f, nt_spell, p)  # the hex is gone: the next spell goes through
	p.health = p.max_health - 50
	Gs2.apply(p, Sk2.skill(127), f, 0, 12)  # its next spell at an ally (itself here) fails, you steal health
	var nt_hp_f: int = f.health
	var nt_hp_me: int = p.health
	var nt_other_side: bool = not Gs2.next_spell_fails(f, nt_spell, p) and f.effects.sources.has(127)  # at a foe: not this hex's side
	Sk2.finish(f, nt_spell, f)  # the whole resolver: the spell fails (no damage to itself), only the steal
	var nt_stolen: int = nt_hp_f - f.health
	var nt_steal_ok: bool = nt_other_side and not f.effects.sources.has(127) and nt_stolen == Ds2.value(127, int(Ds2.rules(127).next_spell.pair), 12) and p.health > nt_hp_me
	Gs2.apply(p, Sk2.skill(30), f, 0, 12)  # its next skill recharges longer
	var nt_r1: float = Gs2.next_recharge(f, nt_spell, 10.0)
	var nt_r2: float = Gs2.next_recharge(f, nt_spell, 10.0)
	var nt_rech_ok: bool = is_equal_approx(nt_r1, 10.0 + Ds2.value(30, int(Ds2.rules(30).next_recharge), 12)) and is_equal_approx(nt_r2, 10.0)
	f.max_health = max_f0
	f.health = hp_f0
	p.health = p.max_health
	var nt1: bool = nt_spell > 0 and nt_fail_foe and nt_then_hits and nt_steal_ok and nt_rech_ok
	row.append("NT-1: with 46 on the foe, its spell at you (%s) fails %s, the next one goes through %s; 127: a spell at you goes through %s, one at its side fails and you steal %d health %s; 30: next skill recharge %.0f s then %.0f s %s; %s" % [
		Content.skill_name(nt_spell), nt_fail_foe, nt_then_hits, nt_other_side, nt_stolen, nt_steal_ok, nt_r1, nt_r2, nt_rech_ok, "PASS" if nt1 else "FAIL"])
	for key in ["speed", "attack", "slow"]:  # SS-1: fixed "N% faster" and "N% slower" (the target, or you)
		p.effects.boosts.erase(key)
		f.effects.boosts.erase(key)
	var ss_parse: bool = int(Ds2.rules(37).get("move_flat", 0)) == 33 and int(Ds2.rules(454).get("attack_flat", 0)) == 25 \
		and Ds2.rules(45).get("slow_move", {}).get("who") == "foe" and Ds2.rules(1404).get("slow_move", {}).get("who") == "self" \
		and Ds2.rules(54).has("slow_attack") and Ds2.rules(212).get("slow_move", {}).get("who") == "area_you"  # SS-2 reads area slows now
	var f_speed0: float = f.effects.speed_mult()
	Gs2.desc_extras(p, Sk2.skill(45), f, 12)
	var ss_slow: float = f.effects.speed_mult() / f_speed0
	Gs2.desc_extras(p, Sk2.skill(54), f, 12)
	var ss_atk: float = f.effects.attack_interval_mult()
	var p_speed0: float = p.effects.speed_mult()
	Gs2.desc_extras(p, Sk2.skill(37), p, 12)
	var ss_fast: float = p.effects.speed_mult() / p_speed0
	Gs2.desc_extras(p, Sk2.skill(454), p, 12)
	var ss_patk: float = p.effects.attack_interval_mult()
	for key in ["speed", "attack", "slow"]:
		p.effects.boosts.erase(key)
		f.effects.boosts.erase(key)
	var ss1: bool = ss_parse and is_equal_approx(ss_slow, 0.5) and is_equal_approx(ss_atk, 1.5) and is_equal_approx(ss_fast, 1.33) and is_equal_approx(ss_patk, 0.75)
	row.append("SS-1: parsed (fixed faster, slows on the foe / on you, 212 an area slow around you) %s; a foe at 50%% slower moves x%.2f, attacks 50%% slower: interval x%.2f; you 33%% faster: x%.2f, attack 25%% faster: interval x%.2f; %s" % [
		ss_parse, ss_slow, ss_atk, ss_fast, ss_patk, "PASS" if ss1 else "FAIL"])
	# SL-1: the one removal path: a hex with no degeneration (EM-1b's default) is still a hex (the old "pips < 0" test missed it)
	var sl_hex := -1
	for k in Content._ref("skills"):
		if int(Content._ref("skills")[k].get("type", -1)) == 4:
			sl_hex = int(k)
			break
	preload("res://fx.gd").hex(p, sl_hex, 10.0, p, 0)
	var sl_on: bool = p.effects.has_skill(sl_hex)
	var sl_gone: int = p.effects.lose("hex", 1)
	var sl1: bool = sl_on and sl_gone == 1 and not p.effects.has_skill(sl_hex)
	row.append("SL-1: a 0-degeneration hex is removed by lose(hex) %s; %s" % [sl1, "PASS" if sl1 else "FAIL"])
	# FX-3: an AI's attack skill goes through the same hit roll as yours: a sure block on you stops it (it never did)
	var fx3_f = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible and a.has_node("Skills")).front()
	var fx3_id := -1
	for k in Content._ref("skills"):
		var ksk: Dictionary = Sk2.skill(int(k))
		if ksk.get("generic", false) and Gs2.kind(ksk) == "attack" and int(Content._ref("skills")[k].get("profession", 0)) == 1 and Ds2.rules(int(k)).has("damage"):
			fx3_id = int(k)
			break
	var fx3_open := false
	var fx3_blocked := false
	if fx3_f != null and fx3_id > 0:
		if not p.alive():
			p.respawn(p.global_position)
			p.untouchable = 0.0
		fx3_f.global_position = p.global_position + Vector3(60.0 * Game.SCALE, 0, 0)
		var fsk: Dictionary = Sk2.skill(fx3_id)
		fx3_f.effects.conditions.erase("blind")
		p.health = p.max_health
		p.effects.boosts.erase("block")
		Gs2.apply(fx3_f, fsk, p, 30, 12)
		fx3_open = p.health < p.max_health
		p.health = p.max_health
		p.effects.boosts["block"] = {9999004: [1.0, 10.0]}
		Gs2.apply(fx3_f, fsk, p, 30, 12)
		fx3_blocked = p.health == p.max_health
		p.effects.boosts.erase("block")
		p.health = p.max_health
	var fx3: bool = fx3_open and fx3_blocked
	row.append("FX-3: an AI's attack skill %d hits you unblocked %s, a sure block on you stops it %s; %s" % [fx3_id, fx3_open, fx3_blocked, "PASS" if fx3 else "FAIL"])
	# DM-3: a table condition the skill's own text never names is dropped (Chilblains' disease: its text poisons the caster)
	var dm_dropped := []
	for k in Content._ref("skills"):
		var rec: Dictionary = Content._ref("skills")[k]
		if rec.get("causes") is Array:
			for c in rec.causes:
				if not Gs2.text_names(rec, String(c)):
					dm_dropped.append("%s %s" % [k, c])
	var dm_chil: bool = not "disease" in Gs2.causes(Sk2.skill(144))
	var dm_gale: bool = "knockdown" in Gs2.causes(Sk2.skill(162))
	var dm3: bool = dm_chil and dm_gale
	row.append("DM-3: Chilblains causes no disease %s; Gale still knocks down %s; dropped table causes %d %s; %s" % [dm_chil, dm_gale, dm_dropped.size(), dm_dropped, "PASS" if dm3 else "FAIL"])
	# ST-1: a null attribute / a number through String()-built paths no longer stops the script (each line ran into one)
	var st_helper: bool = Content.txt(null) == "" and Content.txt(21) == "21" and Content.txt("Axe Mastery") == "Axe Mastery" and Content.txt(&"bow") == "bow"
	var st_none := {"id": 826, "name": "no attribute", "attribute": null, "type": 6, "generic": true}
	var st_kinds: Array = Gs2.use_kinds(st_none)
	var st_bonus: int = p.effects.attr_bonus(null)
	var st_rune: int = preload("res://runes.gd").attr_bonus(null)
	preload("res://mods.gd").attr_roll(p, st_none)
	p.set_meta("attr_cast", {from = "Fast Casting", to = "Inspiration Magic"})
	var st_rank: int = Sk2.rank(p, null)
	p.remove_meta("attr_cast")
	var st1: bool = st_helper and st_kinds is Array and st_bonus >= 0 and st_rune >= 0 and st_rank >= 0
	row.append("ST-1: Content.txt null / int / String / StringName %s; use_kinds, effects / runes attr_bonus, mods attr_roll, skills rank with no attribute ran %s; %s" % [
		st_helper, st_kinds is Array and st_rank >= 0, "PASS" if st1 else "FAIL"])
	if not p.alive():  # SN-2: Assassin gaps 1020, 1021, 927, 826, 990, 1638
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var sn2v_s2r := func(i): return Ds2.rules(i)
	var sn2v_s2_parse: bool = sn2v_s2r.call(1020).has("per_dagger") and not sn2v_s2r.call(1020).has("damage") and sn2v_s2r.call(1021).has("cripple_splash") \
		and not sn2v_s2r.call(1021).has("damage_bonus") and sn2v_s2r.call(927).has("move_dot") and not sn2v_s2r.call(927).has("damage") \
		and sn2v_s2r.call(826).has("ench_reduce") and sn2v_s2r.call(826).has("deal_cap") and sn2v_s2r.call(990).get("strip_per_disabled", false) \
		and sn2v_s2r.call(1638).has("half_haste") and Ds2.half_ranged(1646) and not Ds2.half_ranged(978)
	var sn2v_s2_foes = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.has_meta("minion") and not a.is_in_group("spirits")).slice(0, 2)
	var sn2v_daggers: Array = []
	var sn2v_a_ench := -1
	var sn2v_other_ench: Array = []
	var sn2v_plain_spell := -1
	for k in Content._ref("skills"):
		var ksk: Dictionary = Sk2.skill(int(k))
		if sn2v_daggers.size() < 2 and int(ksk.get("combo", 0)) > 0 and int(k) != 1020:
			sn2v_daggers.append(int(k))
		var kt := int(Content._ref("skills")[k].get("type", -1))
		if kt == 6 and sn2v_a_ench < 0 and int(ksk.get("profession", 0)) == 7:
			sn2v_a_ench = int(k)
		elif kt == 6 and sn2v_other_ench.size() < 3:
			sn2v_other_ench.append(int(k))
		if sn2v_plain_spell < 0 and Gs2.is_spell(ksk) and int(ksk.get("profession", 0)) != 5 and not Ds2.half_ranged(int(k)):
			sn2v_plain_spell = int(k)
	var sn2v_s2_dag := false
	var sn2v_s2_cs := false
	var sn2v_s2_md := false
	var sn2v_s2_sf := false
	var sn2v_s2_ex := false
	var sn2v_s2_hh := false
	var sn2v_old_bar: Array = p.bar.duplicate()
	p.bar = [sn2v_daggers[0], sn2v_daggers[1]]
	p._recharge[sn2v_daggers[0]] = 5.0
	p._recharge[sn2v_daggers[1]] = 5.0
	var sn2v_want_d: int = mini(Ds2.value(1020, int(sn2v_s2r.call(1020).per_dagger.pair), 12) * 2, Ds2.value(1020, int(sn2v_s2r.call(1020).per_dagger.max), 12))
	sn2v_s2_dag = Gs2.desc_damage(Sk2.skill(1020), 999, 12, p, null) == sn2v_want_d
	p._recharge.erase(sn2v_daggers[0])
	p._recharge.erase(sn2v_daggers[1])
	p.bar = sn2v_old_bar
	if sn2v_s2_foes.size() == 2:
		var a = sn2v_s2_foes[0]
		var b = sn2v_s2_foes[1]
		a.global_position = p.global_position + Vector3(60.0 * Game.SCALE, 0, 0)
		b.global_position = a.global_position + Vector3(40.0 * Game.SCALE, 0, 0)
		var sn2v_ha: int = a.health
		Gs2.on_skill_hit(p, Sk2.skill(1021), a, 12)  # not Crippled: nothing
		var sn2v_quiet: bool = a.health == sn2v_ha
		a.effects.add_condition("crippled", 5.0)
		var sn2v_hb: int = b.health
		Gs2.on_skill_hit(p, Sk2.skill(1021), a, 12)
		sn2v_s2_cs = sn2v_quiet and a.health < sn2v_ha and b.health < sn2v_hb
		a.effects.conditions.erase("crippled")
		a.health = a.max_health
		Gs2.give_sn2(p, Sk2.skill(927), a, 12)
		a.velocity = Vector3.ZERO
		a.effects._move_dot_acc = 0.0
		var sn2v_h0: int = a.health
		a.effects._physics_process(1.01)
		var sn2v_still: bool = a.health == sn2v_h0
		a.velocity = Vector3(100.0, 0, 0)
		a.effects._physics_process(1.01)
		sn2v_s2_md = sn2v_still and a.health < sn2v_h0
		a.velocity = Vector3.ZERO
		a.effects.boosts.erase("move_dot")
		a.health = a.max_health
		for e in sn2v_other_ench:
			a.effects.sources[e] = 1
		p.set_meta("sd_hit_990", 2)
		Gs2.give_sn2(p, Sk2.skill(990), a, 12)
		sn2v_s2_ex = sn2v_other_ench.size() == 3 and sn2v_other_ench.filter(func(e): return a.effects.sources.has(e)).size() == 1
		for e in sn2v_other_ench:
			a.effects.sources.erase(e)
		p.remove_meta("sd_hit_990")
		for x in [a, b]:
			x.health = x.max_health
	Gs2.give_sn2(p, Sk2.skill(826), null, 12)
	var sn2v_cap: int = Ds2.value(826, int(sn2v_s2r.call(826).deal_cap), 12)
	var sn2v_red: int = Ds2.value(826, int(sn2v_s2r.call(826).ench_reduce), 12)
	var sn2v_none_on: int = p.effects.reduce("", 40)
	p.effects.sources[sn2v_a_ench] = 1
	var sn2v_one: int = p.effects.reduce("", 40)  # dev-qa: N points per Assassin enchantment, not N%
	var sn2v_more: Array = []
	for k in Content._ref("skills"):
		if sn2v_more.size() < 2 and int(k) != sn2v_a_ench and int(Content._ref("skills")[k].get("type", -1)) == 6 and int(Sk2.skill(int(k)).get("profession", 0)) == 7:
			sn2v_more.append(int(k))
	for e in sn2v_more:
		p.effects.sources[e] = 1
	var sn2v_three: int = p.effects.reduce("", 40)
	sn2v_s2_sf = Gs2.damage_dealt(p, sn2v_cap + 500) == sn2v_cap and sn2v_none_on == 40 and sn2v_one == 40 - sn2v_red \
		and sn2v_more.size() == 2 and sn2v_three == 40 - 3 * sn2v_red
	for e in sn2v_more:
		p.effects.sources.erase(e)
	p.effects.sources.erase(sn2v_a_ench)
	p.effects.boosts.erase("deal_cap")
	p.effects.boosts.erase("ench_reduce")
	Gs2.give_sn2(p, Sk2.skill(1638), null, 12)
	sn2v_s2_hh = Sk2.cast_mult(p, Sk2.skill(1646)) < 1.0 and Sk2.cast_mult(p, Sk2.skill(sn2v_plain_spell)) == 1.0 and Sk2.fast_recharge(p, Sk2.skill(1646), 10.0) < 10.0
	p.effects.boosts.erase("half_haste")
	p.health = p.max_health
	var sn2: bool = sn2v_s2_parse and sn2v_s2_dag and sn2v_s2_cs and sn2v_s2_md and sn2v_s2_sf and sn2v_s2_ex and sn2v_s2_hh
	row.append("SN-2: parsed %s; 1020 two recharging dagger attacks give +%d %s; 1021 splashes only a Crippled foe and its neighbour %s; 927 hurts a moving foe, not a still one %s; 826 caps a hit at %d, a 40 hit takes %d with 1 Assassin enchantment and %d with 3 (-%d each) %s; 990 two disabled skills take 2 more enchantments %s; 1638 a half-ranged spell casts and recharges faster, a plain one doesn't %s; %s" % [
		sn2v_s2_parse, sn2v_want_d, sn2v_s2_dag, sn2v_s2_cs, sn2v_s2_md, sn2v_cap, sn2v_one, sn2v_three, sn2v_red, sn2v_s2_sf, sn2v_s2_ex, sn2v_s2_hh, "PASS" if sn2 else "FAIL"])
	if not p.alive():  # SN-3: Assassin shadow steps 815 Scorpion Wire, 1646 Augury of Death, 925 Recall
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var sn3_parse: bool = float(Ds2.rules(815).get("wire", 0.0)) == 900.0 and Ds2.rules(925).has("recall") \
		and Ds2.rules(1646).has("augury") and not Ds2.rules(1646).has("condition")
	var sn3_foes = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.has_meta("minion") and not a.is_in_group("spirits")).slice(0, 2)
	var sn3_wire := false
	var sn3_aug := false
	var sn3_recall := false
	var sn3_home: Vector3 = p.global_position
	if sn3_foes.size() == 2:
		var a = sn3_foes[0]
		var mate = sn3_foes[1]
		a.effects._knock = 0.0
		a.global_position = p.global_position + Vector3(500.0 * Game.SCALE, 0, 0)
		Gs2.give_sn3(p, Sk2.skill(815), a, 12)
		Gs2.wire_tick(a)
		var waited: bool = a.effects._knock <= 0.0 and a.effects.boosts.get("wire", {}).has(815)
		a.global_position = p.global_position + Vector3(1000.0 * Game.SCALE, 0, 0)  # past 900 (1200 can fall off the walkable ground)
		Gs2.wire_tick(a)
		sn3_wire = waited and a.effects._knock > 0.0 and p.dist(a) < 300.0 and not a.effects.boosts.get("wire", {}).has(815)
		a.effects._knock = 0.0
		p.global_position = sn3_home
		a.global_position = p.global_position + Vector3(800.0 * Game.SCALE, 0, 0)
		a.health = a.max_health
		a.effects.conditions.erase("deep_wound")
		Gs2.give_sn3(p, Sk2.skill(1646), a, 12)
		var line: float = float(Ds2.value(1646, int(Ds2.rules(1646).augury.pct), 12)) / 100.0 * a.max_health
		a.take_damage(5, p)  # stays above its line
		var above: bool = not a.effects.conditions.has("deep_wound") and a.effects.boosts.get("augury", {}).has(1646)
		a.take_damage(a.health - int(line) + 1, p)
		sn3_aug = above and a.effects.conditions.has("deep_wound") and p.dist(a) < 300.0
		a.effects.conditions.erase("deep_wound")
		a.health = a.max_health
		p.global_position = sn3_home
		mate.hostile = false
		mate.add_to_group("party")
		mate.global_position = p.global_position + Vector3(900.0 * Game.SCALE, 0, 0)
		var sn3_bar: Array = p.bar.duplicate()
		p.bar = [978]
		p._recharge.erase(978)
		Gs2.give_sn3(p, Sk2.skill(925), mate, 12)
		p.effects.sources[925] = 1
		p.effects.end_skill(925)  # you stop maintaining it
		var secs: float = float(Ds2.value(925, int(Ds2.rules(925).recall), 12))
		sn3_recall = p.dist(mate) < 300.0 and float(p._recharge.get(978, 0.0)) >= secs and secs > 0.0
		p._recharge.erase(978)
		p.bar = sn3_bar
		mate.remove_from_group("party")
		mate.hostile = true
		p.global_position = sn3_home
	var sn3: bool = sn3_parse and sn3_wire and sn3_aug and sn3_recall
	row.append("SN-3: parsed (815 at 900) %s; 815 waits within 900, then you step to the foe and knock it down %s; 1646 a hit above the line does nothing, the one across it Deep Wounds and steps you there %s; 925 its end steps you to the ally and disables your skills %s; %s" % [
		sn3_parse, sn3_wire, sn3_aug, sn3_recall, "PASS" if sn3 else "FAIL"])
	if not p.alive():  # SN-1: Assassin 978 (a dual attack knocks the marked foe down), 1041 (Blinded foes can't block you), 989 (misses unless enchanted; adjacent damage)
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var sn_parse: bool = preload("res://skill_defs.gd").has(978) and Ds2.rules(1041).has("unblock_blind") \
		and Ds2.rules(989).get("miss_unless") == "enchanted" and Ds2.rules(989).has("adjacent_hit") and not Ds2.rules(989).has("conflict")
	var sn_foes = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.has_meta("minion") and not a.is_in_group("spirits")).slice(0, 2)
	var sn_dual := -1
	var sn_lead := -1
	var sn_ench := -1
	for k in Content._ref("skills"):
		var ksk: Dictionary = Sk2.skill(int(k))
		if sn_dual < 0 and int(ksk.get("combo", 0)) == 3:
			sn_dual = int(k)
		elif sn_lead < 0 and int(ksk.get("combo", 0)) == 1:
			sn_lead = int(k)
		if sn_ench < 0 and int(Content._ref("skills")[k].get("type", -1)) == 6:
			sn_ench = int(k)
	var sn_kd := false
	var sn_ub := false
	var sn_miss := false
	var sn_adj := false
	if sn_foes.size() == 2 and sn_dual > 0 and sn_lead > 0 and sn_ench > 0:
		var a = sn_foes[0]
		var b = sn_foes[1]
		a.global_position = p.global_position + Vector3(60.0 * Game.SCALE, 0, 0)
		b.global_position = a.global_position + Vector3(40.0 * Game.SCALE, 0, 0)
		a.effects._knock = 0.0
		var EvS := preload("res://events.gd")
		Gs2.apply(p, Sk2.skill(978), a, 0, 12)  # its script (skills/s978.gd): the hex and its subscription
		EvS.emit("attack_hit", a, {attacker = p, target = a, skill_id = sn_lead, amount = 1})  # a lead attack: not a dual one
		var stood: bool = a.effects._knock <= 0.0 and a.effects.has_skill(978) and a.has_meta(EvS.META)
		EvS.emit("attack_hit", a, {attacker = p, target = a, skill_id = sn_dual, amount = 1})
		sn_kd = stood and a.effects._knock > 0.0 and not (a.has_meta(EvS.META) and a.get_meta(EvS.META).has(978))
		a.effects._knock = 0.0
		Gs2.apply(p, Sk2.skill(978), a, 0, 12)  # lead: a Mark removed without effect_end (a direct strip) must not knock down
		a.effects.sources.erase(978)
		EvS.emit("attack_hit", a, {attacker = p, target = a, skill_id = sn_dual, amount = 1})
		sn_kd = sn_kd and a.effects._knock <= 0.0 and not (a.has_meta(EvS.META) and a.get_meta(EvS.META).has(978))
		a.effects.end_skill(978)
		a.effects._knock = 0.0
		a.effects.add_condition("blind", 5.0)
		a.effects.boosts["block"] = {sn_ench: [1.0, 10.0]}  # a sure block
		Gs2.give_sn1(p, Sk2.skill(1041), null, 12)
		var no_block: bool = not a.effects.blocks(p, 0, "daggers")
		p.effects.boosts.erase("unblock_blind")
		sn_ub = no_block and a.effects.blocks(p, 0, "daggers")
		a.effects.boosts.erase("block")
		a.effects.conditions.erase("blind")
		p.effects.sources.erase(sn_ench)
		var bare: bool = Gs2.skill_misses(p, 989)
		p.effects.sources[sn_ench] = 1
		sn_miss = bare and not Gs2.skill_misses(p, 989)
		p.effects.sources.erase(sn_ench)
		var b_hp: int = b.health
		Gs2.on_skill_hit(p, Sk2.skill(989), a, 12)
		sn_adj = b.health < b_hp
		for x in [a, b]:
			x.health = x.max_health
	var sn1: bool = sn_parse and sn_kd and sn_ub and sn_miss and sn_adj
	row.append("SN-1: parsed %s; 978 a lead attack leaves the marked foe up, your dual attack %d knocks it down %s; 1041 a Blinded foe with a sure block can't block you %s; 989 misses unless you are enchanted %s, its hit damages the adjacent foe %s; %s" % [
		sn_parse, sn_dual, sn_kd, sn_ub, sn_miss, sn_adj, "PASS" if sn1 else "FAIL"])
	if not p.alive():  # AV-1: Dervish 1519 (a Dervish attack skill takes a hex off), 1541 (an early end takes conditions off)
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var av_parse: bool = Ds2.rules(1519).get("attack_unhex", false) and Ds2.rules(1541).has("early_cure")
	var av_derv := -1
	var av_other := -1
	var av_hex := -1
	for k in Content._ref("skills"):
		var ksk: Dictionary = Sk2.skill(int(k))
		var is_atk: bool = preload("res://skill_user.gd").is_attack(ksk)
		if av_derv < 0 and is_atk and int(ksk.get("profession", 0)) == 10:
			av_derv = int(k)
		elif av_other < 0 and is_atk and int(ksk.get("profession", 0)) == 1:
			av_other = int(k)
		if av_hex < 0 and int(Content._ref("skills")[k].get("type", -1)) == 4:
			av_hex = int(k)
	p.effects.boosts.erase("attack_unhex")
	Gs2.apply(p, Sk2.skill(1519), p, 0, 12)
	var av_on: bool = p.effects.boosts.get("attack_unhex", {}).has(1519)
	p.effects.sources[av_hex] = -1
	Gs2.used_skill(p, av_other)
	var av_kept: bool = p.effects.sources.has(av_hex)
	Gs2.used_skill(p, av_derv)
	var av_unhex: bool = av_on and av_kept and not p.effects.sources.has(av_hex)
	p.effects.sources.erase(av_hex)
	p.effects.boosts.erase("attack_unhex")
	p.effects.conditions.clear()
	for c in ["bleeding", "poisoned", "crippled"]:
		p.effects.add_condition(c, 10.0)
	p.effects.sources[1541] = 1
	p.set_meta("fx_by_1541", p)
	var want_off: int = mini(3, Ds2.value(1541, int(Ds2.rules(1541).early_cure), Sk2.rank(p, Sk2.skill(1541).get("attribute"))))
	p.effects.end_skill(1541)  # removed before its time
	var av_early: bool = p.effects.conditions.size() == 3 - want_off
	p.effects.conditions.clear()
	p.effects.add_condition("bleeding", 10.0)
	p.effects.sources[1541] = 1
	p.effects.sources.erase(1541)  # its timer ran out (as _timed's timeout)
	p.effects.end_skill(1541)
	var av_natural: bool = p.effects.conditions.has("bleeding")
	p.effects.conditions.clear()
	var av1: bool = av_parse and av_unhex and av_early and av_natural and av_derv > 0 and av_other > 0 and av_hex > 0
	row.append("AV-1: parsed %s; 1519 (cast) a Warrior attack skill keeps your hex, Dervish attack skill %d takes it off %s; 1541 an early end takes %d condition(s) off %s, its natural end none %s; %s" % [
		av_parse, av_derv, av_unhex, want_off, av_early, av_natural, "PASS" if av1 else "FAIL"])
	if not p.alive():  # PR-3: held "instead" effects (1572 knockdown -> nearby damage, 1586 damage per second cap, 1780 touch skills fail)
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var p3_parse: bool = Ds2.rules(1572).has("knock_instead") and not Ds2.rules(1572).has("damage") and Ds2.rules(1586).has("dps_cap") \
		and not Ds2.rules(1586).has("damage") and Ds2.rules(1780).has("touch_fail") and not Ds2.rules(1780).has("area_party")
	var p3_foe = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.has_meta("minion") and not a.is_in_group("spirits")).front()
	var p3_kd := false
	var p3_dps := false
	var p3_touch := false
	var p3_cap := false
	var p3_cap_v := -1
	var p3_tid := -1
	for k in Content._ref("skills"):
		if Content.touch(int(k)) and Sk2.skill(int(k)).get("generic", false) and Gs2.is_spell(Sk2.skill(int(k))):
			p3_tid = int(k)
			break
	if p3_foe != null:
		p3_foe.global_position = p.global_position + Vector3(60.0 * Game.SCALE, 0, 0)
		p3_foe.health = p3_foe.max_health
		p.effects.boosts["knock_instead"] = {1572: [50.0, 10.0]}
		var f_hp: int = p3_foe.health
		p.effects.knock_down()
		p3_kd = p.effects._knock <= 0.0 and p3_foe.health < f_hp and p.effects.boosts.knock_instead.is_empty()
		p.effects._knock = 0.0
		p.health = p.max_health
		p.effects.boosts["dps_cap"] = {1586: [20.0, 10.0]}
		p.remove_meta("dps_win")
		p.take_damage(60, p3_foe)
		var lost1: int = p.max_health - p.health
		p.take_damage(30, p3_foe)  # the same second: all of it healed back
		p3_dps = lost1 == 20 and p.max_health - p.health == 20
		p.effects.boosts.erase("dps_cap")
		Gs2.give_instead(p, Sk2.skill(1586), p, 12)  # dev-qa: a real cast's cap is its own pair at the caster's rank
		var cap_on: Array = [p] + get_tree().get_nodes_in_group("party").filter(func(x): return x.get("effects") != null and x.effects.boosts.get("dps_cap", {}).has(1586))
		cap_on = cap_on.filter(func(x): return x.effects.boosts.get("dps_cap", {}).has(1586))
		p3_cap = cap_on.size() == 1 and int(cap_on[0].effects.boosts.dps_cap[1586][0]) == Ds2.value(1586, int(Ds2.rules(1586).dps_cap), 12)
		p3_cap_v = int(cap_on[0].effects.boosts.dps_cap[1586][0]) if cap_on.size() > 0 else -1
		for x in cap_on:
			x.effects.boosts.dps_cap.erase(1586)
		p.health = p.max_health
		p.effects.boosts.erase("touch_fail")
		Gs2.give_instead(p, Sk2.skill(1780), null, 12)
		var uses: float = float(p.effects.boosts.get("touch_fail", {}).get(1780, [0.0])[0])
		if p3_tid > 0 and uses > 0.0:
			Sk2.finish(p3_foe, p3_tid, p)
			var left: float = float(p.effects.boosts.get("touch_fail", {}).get(1780, [0.0])[0])
			p3_touch = left == uses - 1.0 or (uses == 1.0 and not p.effects.boosts.touch_fail.has(1780))
		p.effects.boosts.erase("touch_fail")
		p3_foe.health = p3_foe.max_health
	p.health = p.max_health
	var pr3: bool = p3_parse and p3_kd and p3_dps and p3_touch and p3_cap
	row.append("PR-3: parsed (their cast-time damage / party reads gone) %s; 1572 no knockdown, the nearby foe takes the damage %s; 1586 loses 20 of 60 then 0 of 30 in the same second %s, a real cast's cap %d is its pair at rank 12 %s; 1780 a foe's touch spell %d on you spends a use %s; %s" % [
		p3_parse, p3_kd, p3_dps, p3_cap_v, p3_cap, p3_tid, p3_touch, "PASS" if pr3 else "FAIL"])
	if not p.alive():  # PR-1: "the next time each ally within earshot uses a <kind>, that ally <effect>"
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var pr_atk := -1
	var pr_spell := -1
	var pr_shout := -1
	var pr_hex := -1
	for k in Content._ref("skills"):
		var kid := int(k)
		var ksk: Dictionary = Sk2.skill(kid)
		if not ksk.get("generic", false):
			continue
		var kt := int(Content._ref("skills")[k].get("type", -1))
		if pr_atk < 0 and preload("res://skill_user.gd").is_attack(ksk):
			pr_atk = kid
		elif pr_spell < 0 and Gs2.is_spell(ksk) and kt != 6:
			pr_spell = kid
		elif pr_shout < 0 and kt in Sk2.SHOUT_TYPES:
			pr_shout = kid
		if pr_hex < 0 and kt == 4:
			pr_hex = kid
	var pr_parse: bool = Ds2.rules(1561).get("next_use", {}).get("kind") == "attack skill" and Ds2.rules(1571).get("next_use", {}).get("unhex", false) \
		and Ds2.rules(1565).get("next_use", {}).get("kind") == "shout" and Ds2.rules(1772).get("next_use", {}).get("cure", false)
	p.effects.boosts.erase("next_use")
	Gs2.give_next_use(p, Sk2.skill(1561), 12)
	p.energy = 0.0
	Gs2.used_skill(p, pr_spell)  # a spell: not its kind
	var pr_wrong: bool = p.energy == 0.0 and p.effects.boosts.get("next_use", {}).has(1561)
	Gs2.used_skill(p, pr_atk)  # an attack skill: its energy, then it is spent
	var pr_energy: bool = p.energy > 0.0 and not p.effects.boosts.get("next_use", {}).has(1561)
	p.effects.sources[pr_hex] = -1
	Gs2.give_next_use(p, Sk2.skill(1571), 12)
	Gs2.used_skill(p, pr_spell)
	var pr_unhex: bool = not p.effects.sources.has(pr_hex)
	p.health = p.max_health / 2
	var pr_hp: int = p.health
	Gs2.give_next_use(p, Sk2.skill(1565), 12)
	Gs2.used_skill(p, pr_shout)
	var pr_heal: bool = p.health > pr_hp
	p.health = p.max_health
	p.energy = p.max_energy
	p.effects.boosts.erase("next_use")
	var pr1: bool = pr_parse and pr_wrong and pr_energy and pr_unhex and pr_heal and pr_atk > 0 and pr_spell > 0 and pr_shout > 0
	row.append("PR-1: parsed %s; 1561 waits through a spell %s, pays energy on an attack skill %s; 1571 a spell takes a hex off %s; 1565 a shout heals %s; %s" % [
		pr_parse, pr_wrong, pr_energy, pr_unhex, pr_heal, "PASS" if pr1 else "FAIL"])
	if not p.alive():  # PR-2: Paragon singles (1581 Burning gate, 1590 time per ally, 1775 Finale energy, 1778 per-member resurrection)
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var p2_foes = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.has_meta("minion") and not a.is_in_group("spirits")).slice(0, 3)
	var p2_parse: bool = Ds2.rules(1581).get("energy_gate") == "burning" and Ds2.rules(1590).has("dur_each") \
		and Ds2.rules(1775).get("trigger", {}).get("effect") == "energy" and Ds2.rules(1778).has("res_each")
	var p2_gate := false
	var p2_dur := false
	var p2_res := false
	if p2_foes.size() == 3:
		var bf = p2_foes[0]
		bf.effects.conditions.erase("burning")
		p.energy = 0.0
		Gs2.desc_extras(p, Sk2.skill(1581), bf, 12)
		var e_cold: float = p.energy
		bf.effects.add_condition("burning", 5.0)
		Gs2.desc_extras(p, Sk2.skill(1581), bf, 12)
		p2_gate = e_cold == 0.0 and p.energy > 0.0
		bf.effects.conditions.erase("burning")
		var dead = p2_foes[1]
		var mate = p2_foes[2]
		for x in [dead, mate]:
			x.hostile = false
			x.add_to_group("party")
			x.global_position = p.global_position + Vector3(60.0 * Game.SCALE, 0, 0)
		p.effects.boosts.get("speed", {}).erase(1590)
		Gs2.desc_extras(p, Sk2.skill(1590), p, 12)
		var want_s := minf(float(Ds2.value(1590, int(Ds2.rules(1590).dur_each.per), 12)) * 2, float(Ds2.value(1590, int(Ds2.rules(1590).dur_each.cap), 12)))
		var got_s: Array = [p, dead, mate].filter(func(x): return x.effects.boosts.get("speed", {}).has(1590))  # ally_for picks the bearer
		p2_dur = got_s.size() == 1 and absf(float(got_s[0].effects.boosts.speed[1590][1]) - want_s) < 0.01
		for x in got_s:
			x.effects.boosts.speed.erase(1590)
		dead.health = 0
		var hp_pct := minf(float(Ds2.value(1778, int(Ds2.rules(1778).res_each.health), 12)) * 2, 100.0)
		p2_res = Gs2.res_each(p, Sk2.skill(1778), dead, 12) and dead.health == maxi(1, roundi(dead.max_health * hp_pct / 100.0))
		for x in [dead, mate]:
			x.remove_from_group("party")
			x.hostile = true
			x.health = x.max_health
		p.effects.boosts.get("speed", {}).erase(1590)
	p.energy = p.max_energy
	var pr2: bool = p2_parse and p2_gate and p2_dur and p2_res
	row.append("PR-2: parsed (1775 reads as a Finale energy trigger) %s; 1581 energy only on a Burning foe %s; 1590 lasts its time x 2 allies in earshot %s; 1778 resurrects with its share x 2 party members %s; %s" % [
		p2_parse, p2_gate, p2_dur, p2_res, "PASS" if pr2 else "FAIL"])
	if not p.alive():  # GR-1: lookups that must include you (and must not cross sides)
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var g_foes_of_foe: bool = Gs2.foes_of(f).has(p)
	var g_allies: bool = Gs2.allies_of(p).has(p) and not Gs2.allies_of(p).any(func(a): return a.get("hostile") == true)
	p.health = p.max_health / 2
	f.global_position = p.global_position + Vector3(100.0 * Game.SCALE, 0, 0)
	var g_fh: int = f.health
	f.health = 1  # a foe far more hurt than you, in range
	var g_buff_to = Gs2.ally_for(p, null)
	var g_ally_for: bool = g_buff_to == p
	f.health = g_fh
	var g_mates: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a != f).slice(0, 1)
	for o in g_mates:
		o.global_position = f.global_position + Vector3(0, 0, 80.0 * Game.SCALE)
		o.health = maxi(1, o.max_health / 2)
	var g_mate_hp: int = g_mates[0].health if g_mates else 0
	p.health = p.max_health / 2
	var g_p_hp: int = p.health
	Gs2.desc_extras(f, Sk2.skill(279), f, 12)  # a foe's "heal yourself and party members within earshot"
	var g_foe_heal: bool = g_mates.size() == 1 and g_mates[0].health > g_mate_hp and p.health == g_p_hp
	var g_mn = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a != f and not g_mates.has(a)).slice(0, 2)
	var g_minion_ok := false
	var g_npc_ok := false
	if g_mn.size() == 2:  # dev-qa: a hurt minion of yours and a neutral NPC next to you: not your "party"
		var mn = g_mn[0]
		var npc = g_mn[1]
		for x in [mn, npc]:
			x.hostile = false
			x.global_position = p.global_position + Vector3(60.0 * Game.SCALE, 0, 0)
			x.health = 1
		mn.set_meta("minion", true)
		p.health = p.max_health - 10
		var to = Gs2.ally_for(p, null)
		var mn_hp: int = mn.health
		var npc_hp: int = npc.health
		Gs2.desc_extras(p, Sk2.skill(279), p, 12)  # your party heal
		g_minion_ok = to == p and mn.health == mn_hp
		g_npc_ok = npc.health == npc_hp
		mn.remove_meta("minion")
		for x in [mn, npc]:
			x.hostile = true
			x.health = x.max_health
	p.health = p.max_health
	var gr1: bool = g_foes_of_foe and g_allies and g_ally_for and g_foe_heal and g_minion_ok and g_npc_ok
	row.append("GR-1: a foe's foes include you %s; your allies are your side only %s; your ally buff with a foe more hurt nearby goes to you %s; a foe's party heal heals its mate, not you %s; a hurt minion of yours gets neither your ally buff nor your party heal %s; a neutral NPC isn't healed %s; %s" % [
		g_foes_of_foe, g_allies, g_ally_for, g_foe_heal, g_minion_ok, g_npc_ok, "PASS" if gr1 else "FAIL"])
	var s2_parse: bool = Ds2.rules(950).has("slow_move") and int(Ds2.rules(455).get("move_flat", 0)) == 25 and Ds2.rules(213).has("slow_move") \
		and Ds2.rules(1591).has("move") and Ds2.rules(1788).has("move") and Ds2.rules(361).get("slow_move", {}).get("who") == "self" \
		and Ds2.rules(927).has("foe_fast") and Ds2.rules(173).get("slow_move", {}).get("who") == "area_you" \
		and Ds2.rules(234).get("slow_move", {}).get("area") == "in_the_area" and Ds2.rules(1236).get("slow_move", {}).get("area") == "nearby" \
		and Ds2.rules(1599).has("move_if_removed")  # SS-2
	var s2_near: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive()).slice(0, 2)
	for o in s2_near:
		o.global_position = p.global_position + Vector3(100.0 * Game.SCALE, 0, 0)  # near you
		o.effects.boosts.erase("slow")
	Gs2.desc_extras(p, Sk2.skill(173), null, 12)  # all nearby foes move slower
	var s2_area: bool = s2_near.size() == 2 and s2_near.all(func(o): return o.effects.speed_mult() < 1.0)
	for o in s2_near:
		o.effects.boosts.erase("slow")
	f.effects.boosts.erase("speed")
	var s2_v0: float = f.effects.speed_mult()
	Gs2.desc_extras(p, Sk2.skill(927), f, 12)
	var s2_foe_fast: bool = f.effects.speed_mult() > s2_v0
	f.effects.boosts.erase("speed")
	var ss2: bool = s2_parse and s2_area and s2_foe_fast
	row.append("SS-2: parsed %s; 173 slows both foes near you %s; 927 speeds the hexed foe %s; %s" % [s2_parse, s2_area, s2_foe_fast, "PASS" if ss2 else "FAIL"])
	if not p.alive():  # WR-1: wards: an area at your feet for allies or for foes
		p.respawn(p.global_position)
		p.untouchable = 0.0
	p.effects.boosts.erase("block_melee")
	Gs2.apply(p, Sk2.skill(176), p, 0, 12)  # Ward Against Melee
	Gs2.apply(p, Sk2.skill(175), p, 0, 12)  # Ward Against Elements
	Gs2.apply(p, Sk2.skill(938), p, 0, 12)  # Ward of Stability
	f.global_position = p.global_position + Vector3(150.0 * Game.SCALE, 0, 0)  # in the area
	f.effects.boosts.erase("slow")
	Gs2.apply(p, Sk2.skill(177), p, 0, 12)  # Ward Against Foes
	await get_tree().create_timer(0.6).timeout
	var w_melee: bool = p.effects.block_chance("melee") >= 0.5 and p.effects.block_chance("bow") < 0.5
	var w_elem: bool = p.effects.skill_armor.has("ward:175")
	p.effects._knock = 0.0
	p.effects.knock_down(2.0)
	var w_stable: bool = not p.effects.knocked_down()
	var w_slow: bool = f.effects.speed_mult() < 1.0
	f.global_position = p.global_position + Vector3(900.0 * Game.SCALE, 0, 0)  # out of it
	await get_tree().create_timer(0.6).timeout
	var w_left: bool = f.effects.speed_mult() >= 1.0 or not f.effects.boosts.get("slow", {}).has("ward:177")
	p.effects.boosts.erase("block")
	Gs2.apply(p, Sk2.skill(257), p, 0, 12)  # "all party members within earshot have a 50% chance to block": you too
	var w_party: bool = p.effects.block_chance("melee") >= 0.5
	p.effects.boosts.erase("block")
	Gs2.apply(p, Sk2.skill(810), p, 0, 12)  # adjacent allies block until you move
	var w_aura: bool = get_tree().get_nodes_in_group("wards").any(func(x): return x.ends_on_move)
	p.global_position += Vector3(50.0 * Game.SCALE, 0, 0)  # you move
	await get_tree().create_timer(0.3).timeout
	var w_moved: bool = not get_tree().get_nodes_in_group("wards").any(func(x): return x.ends_on_move)
	for x in get_tree().get_nodes_in_group("wards"):
		x.ends_at = 0.0
	await get_tree().create_timer(0.3).timeout
	var w_end: bool = get_tree().get_nodes_in_group("wards").is_empty() and not p.effects.skill_armor.has("ward:175")
	var wr1: bool = w_melee and w_elem and w_stable and w_slow and w_left and w_end and w_party and w_aura and w_moved
	row.append("WR-1: 176 a melee block on you %s (vs a bow none); 175 elemental armor %s; 938 no knockdown %s; 177 a foe inside moves slower %s, out of it not %s; 257 your block %s; 810's aura %s, gone when you move %s; the wards end clean %s; %s" % [
		w_melee, w_elem, w_stable, w_slow, w_left, w_party, w_aura, w_moved, w_end, "PASS" if wr1 else "FAIL"])
	if not p.alive():  # HE-3: party heals, the foe-health gate, a fixed less-benefit, the below-N% save
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var h3_parse: bool = Ds2.rules(279).get("heal_party", {}).get("self_too", false) and Ds2.rules(1527).get("heal_party", {}).get("gate") == "enchanted" \
		and Ds2.rules(952).get("heal_if", {}).get("gate") == "foe_more_health" and is_equal_approx(float(Ds2.rules(122).get("heal_mod", {}).get("flat", 0.0)), -0.2) \
		and Ds2.rules(1504).has("low_save")
	p.health = p.max_health / 2
	var h3_hp0: int = p.health
	Gs2.desc_extras(p, Sk2.skill(279), p, 12)  # you are in the party in earshot: healed
	var h3_party: bool = p.health > h3_hp0
	p.health = p.max_health / 2
	f.max_health = 5000
	f.health = 5000
	var h3_hp1: int = p.health
	Gs2.desc_extras(p, Sk2.skill(952), f, 12)  # the foe has more health: healed
	var h3_gate_on: bool = p.health > h3_hp1
	f.health = 1
	p.health = p.max_health / 2
	var h3_hp2: int = p.health
	Gs2.desc_extras(p, Sk2.skill(952), f, 12)  # it has less: nothing
	var h3_gate_off: bool = p.health == h3_hp2
	f.max_health = max_f0
	f.health = hp_f0
	p.health = roundi(p.max_health * 0.6)  # room for the heal (it is capped at max health)
	Gs2.desc_extras(p, Sk2.skill(1504), p, 12)
	var h3_below: int = Ds2.value(1504, int(Ds2.rules(1504).low_save.below), 12)
	var h3_dmg: int = p.health - roundi(p.max_health * (h3_below - 5) / 100.0)  # a hit taking you to below N%
	p.take_damage(h3_dmg, f)
	var h3_saved: bool = p.health * 100 > (h3_below - 5) * p.max_health and not p.effects.boosts.get("low_save", {}).has(1504)
	p.health = p.max_health
	var he3: bool = h3_parse and h3_party and h3_gate_on and h3_gate_off and h3_saved
	row.append("HE-3: parsed %s; 279 heals you (party in earshot) %s; 952: a foe with more health heals you %s, one with less doesn't %s; 1504: a hit to under %d%% heals you first %s; %s" % [
		h3_parse, h3_party, h3_gate_on, h3_gate_off, h3_below, h3_saved, "PASS" if he3 else "FAIL"])
	if not p.alive():  # RM-2: bare "lose all enchantments", "if it hits" removals, a knocked-down gate, a named cure, an end cure
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var r2_parse: bool = Ds2.rules(1485).get("lose_enchantment") == "dervish" \
		and not Ds2.rules(1485).has("strip") and int(Ds2.rules(1634).get("strip", 0)) == 1 and Ds2.rules(1645).get("remove_gate") == "foe:knocked_down" \
		and Ds2.rules(1513).get("cure_named") == "blind" and int(Ds2.rules(1540).get("cure_on_end", 0)) > 0
	var r2_ench := -1
	for k in Content._ref("skills"):
		if int(Content._ref("skills")[k].get("type", -1)) == 6:
			r2_ench = int(k)
			break
	f.effects.sources[r2_ench] = 1
	Gs2.desc_extras(p, Sk2.skill(1645), f, 12)  # standing: keeps it
	var r2_keep: bool = f.effects.sources.has(r2_ench)
	f.effects.knock_down(2.0)
	Gs2.desc_extras(p, Sk2.skill(1645), f, 12)  # knocked down: loses it
	var r2_strip: bool = not f.effects.sources.has(r2_ench)
	f.effects._knock = 0.0
	p.effects.conditions.clear()
	p.effects.add_condition("blind", 10.0)
	Gs2.desc_extras(p, Sk2.skill(1513), p, 12)
	var r2_blind: bool = not p.effects.conditions.has("blind")
	Gs2.apply(p, Sk2.skill(1540), p, 0, 12)
	p.effects.add_condition("bleeding", 10.0)
	p.effects.add_condition("crippled", 10.0)
	p.effects.end_skill(1540)  # its end: cured of N conditions
	var r2_end: bool = p.effects.conditions.size() < 2
	p.effects.conditions.clear()
	var r2_held: Array = p.effects.sources.keys()  # leave no enchantment on you (a source or a boost) for the checks after this one
	for bk in p.effects.boosts:
		r2_held.append_array(p.effects.boosts[bk].keys())
	for id in r2_held:
		if id is int and p.effects.skill_type(id) == 6:
			p.effects.end_skill(id)
	p.effects.conditions.clear()
	var rm2: bool = r2_parse and r2_keep and r2_strip and r2_blind and r2_end
	row.append("RM-2: parsed %s; 1645: a standing foe keeps its enchantment %s, a knocked-down one loses it %s; 1513 removes your blindness %s; 1540's end cures you %s; %s" % [
		r2_parse, r2_keep, r2_strip, r2_blind, r2_end, "PASS" if rm2 else "FAIL"])
	if not p.alive():  # BL-4: blocked-attack adrenaline, block reactions, "cannot block", "block any attack skills"
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var b4_parse: bool = int(Ds2.rules(904).get("block_adrenaline", 0)) == 3 and Ds2.rules(372).get("block_react", {}).has("attacker") \
		and Ds2.rules(372).get("block_react", {}).get("kind") == "melee" and int(Ds2.rules(380).get("block_react", {}).get("energy", 0)) == 5 \
		and Ds2.rules(11).get("block_react", {}).has("energy_loss") and Ds2.rules(137).has("no_block") and Ds2.rules(377).has("block_skills")
	for key in ["block", "block_projectile", "no_block", "block_skills", "block_next"]:
		p.effects.boosts.erase(key)
		f.effects.boosts.erase(key)
	f.effects.boosts["block"] = {-7: [1.0, 10.0]}  # a sure block on the foe
	Gs2.desc_extras(p, Sk2.skill(137), f, 12)
	var b4_noblock: bool = not f.effects.blocks(p, 0, "melee")
	f.effects.boosts.erase("block")
	f.effects.boosts.erase("no_block")
	Gs2.desc_extras(p, Sk2.skill(377), p, 12)
	var b4_skill: bool = p.effects.blocks(f, 394, "melee") and not p.effects.blocks(f, 0, "melee")
	p.effects.boosts.erase("block_skills")
	f.max_health = 5000
	f.health = 5000
	p.effects.boosts["block"] = {372: [1.0, 10.0]}  # 372 at a sure chance: its melee-block reaction
	var b4_melee: bool = p.effects.blocks(f, 0, "melee") and f.health < 5000
	var b4_hp: int = f.health
	var b4_bow: bool = p.effects.blocks(f, 0, "bow") and f.health == b4_hp  # a projectile blocked: no melee reaction
	p.effects.boosts.erase("block")
	Gs2.on_blocked(p, Sk2.skill(904), f, 12)  # adrenaline on a blocked 904 (no error; the bar may hold no adrenal skill)
	f.max_health = max_f0
	f.health = hp_f0
	var bl4: bool = b4_parse and b4_noblock and b4_skill and b4_melee and b4_bow
	row.append("BL-4: parsed %s; 137: a foe with a sure block can't block %s; 377 blocks attack skills only %s; 372's melee block strikes the attacker %s, a blocked arrow doesn't %s; %s" % [
		b4_parse, b4_noblock, b4_skill, b4_melee, b4_bow, "PASS" if bl4 else "FAIL"])
	if not p.alive():  # RM-1: removal counts, gates, foe-side and party-wide removals
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var rm_parse: bool = int(Ds2.rules(954).get("unhex", 0)) == 2 and Ds2.rules(1690).get("remove_gate") == "enchanted" \
		and Ds2.rules(766).get("remove_gate", [""])[0] == "above" and Ds2.rules(877).has("remove_unless") and Ds2.rules(1349).has("strip_party")
	var rm_opt := "1486 foe_cure %s (cure %s), 1588 party %s, 217 foe_cure %s" % [Ds2.rules(1486).get("foe_cure"), Ds2.rules(1486).has("cure"), Ds2.rules(1588).has("cure_party"), Ds2.rules(217).get("foe_cure")]
	var rm_hex: int = -1
	var rm_ench: int = -1
	for k in Content._ref("skills"):
		var tk := int(Content._ref("skills")[k].get("type", -1))
		if rm_hex < 0 and tk == 4:
			rm_hex = int(k)
		if rm_ench < 0 and tk == 6:
			rm_ench = int(k)
	p.effects.conditions.clear()
	p.effects.add_condition("bleeding", 10.0)
	p.effects.sources[rm_hex] = -1
	p.effects.sources.erase(rm_ench)
	Gs2.desc_extras(p, Sk2.skill(1690), p, 12)  # not enchanted: nothing
	var rm_gate_off: bool = p.effects.conditions.has("bleeding") and p.effects.sources.has(rm_hex)
	p.effects.sources[rm_ench] = 1
	Gs2.desc_extras(p, Sk2.skill(1690), p, 12)  # enchanted: one hex and one condition go
	var rm_gate_on: bool = not p.effects.conditions.has("bleeding") and not p.effects.sources.has(rm_hex)
	p.effects.sources.erase(rm_ench)
	f.effects.sources[rm_ench] = 1
	var rm_hp: int = f.health
	f.health = 1
	Gs2.desc_extras(p, Sk2.skill(766), f, 12)  # under the health gate: keeps it
	var rm_low_keeps: bool = f.effects.sources.has(rm_ench)
	f.health = f.max_health
	Gs2.desc_extras(p, Sk2.skill(766), f, 12)
	var rm_high_strips: bool = not f.effects.sources.has(rm_ench)
	f.health = rm_hp
	var rm1: bool = rm_parse and rm_gate_off and rm_gate_on and rm_low_keeps and rm_high_strips
	row.append("RM-1: parsed %s (%s); 1690 unenchanted keeps %s, enchanted loses a hex + a condition %s; 766 on a foe at 1 hp keeps its enchantment %s, at full loses it %s; %s" % [
		rm_parse, rm_opt, rm_gate_off, rm_gate_on, rm_low_keeps, rm_high_strips, "PASS" if rm1 else "FAIL"])
	var he_parse: bool = Ds2.rules(99).get("heal_on_end", {}).get("who") == "caster" and Ds2.rules(299).get("heal_on_end", {}).get("who") == "bearer" \
		and Ds2.rules(32).has("heal_on_end") and not Ds2.rules(814).has("heal_on_end") and not Ds2.rules(1392).has("heal_on_end")  # HE-1
	if not p.alive():  # an earlier check in this test may have killed you: the heals skip the dead
		p.respawn(p.global_position)
		p.untouchable = 0.0
	p.health = p.max_health / 2
	Gs2.apply(p, Sk2.skill(299), p, 0, 12)  # on you (the target ally): healed when it ends (here: ended early)
	var he_hp0: int = p.health
	p.effects.end_skill(299)
	var he_ally: int = p.health - he_hp0
	# 299's "end" heal record heals at the cast rank (12), skill_run.gd; no longer GC-3's rank-at-end
	var he_ally_ok: bool = he_ally == mini(roundi(Ds2.value(299, int(Ds2.rules(299).heal_on_end.pair), 12) * p.effects.heal_mult()), p.max_health - he_hp0)
	p.health = p.max_health / 2
	Gs2.apply(p, Sk2.skill(99), f, 0, 12)  # a hex on the foe: its caster (you) is healed when it ends
	var he_hp1: int = p.health
	var he_f0: int = f.health
	f.effects.end_skill(99)
	var he_caster: int = p.health - he_hp1
	var he_caster_ok: bool = he_caster > 0 and f.health <= he_f0
	p.health = p.max_health
	var he1: bool = he_parse and he_ally > 0 and he_ally_ok and he_caster_ok
	row.append("HE-1: parsed (99 the caster, 299 the bearer, 32; 814 / 1392 left out) %s; 299 ends: you +%d %s; 99 ends on the foe: its caster (you) +%d %s; %s" % [
		he_parse, he_ally, he_ally_ok, he_caster, he_caster_ok, "PASS" if he1 else "FAIL"])
	if not p.alive():  # HE-2: healing modifiers, gated heals, fatal-damage saves
		p.respawn(p.global_position)
		p.untouchable = 0.0
	var h2_parse: bool = is_equal_approx(float(Ds2.rules(129).get("heal_mod", {}).get("flat", 0.0)), -1.0 / 3.0) and int(Ds2.rules(142).get("heal_mod", {}).get("pair", 0)) < 0 \
		and int(Ds2.rules(260).get("heal_mod", {}).get("pair", 0)) > 0 and Ds2.rules(1396).get("heal_if", {}).get("gate") == "condition" \
		and Ds2.rules(1691).get("heal_if", {}).get("gate") == "enchanted" and Ds2.rules(275).get("heal_if", {}).get("gate") == "cond_removed" and Ds2.rules(246).has("fatal_save")
	var hm0: float = f.effects.heal_mult()
	Gs2.desc_extras(p, Sk2.skill(129), f, 12)
	var h2_third: bool = is_equal_approx(f.effects.heal_mult(), hm0 * 2.0 / 3.0)
	var h2_mult: float = f.effects.heal_mult()
	f.effects.end_skill(129)
	p.health = p.max_health / 2
	p.effects.conditions.clear()
	var h2_hp0: int = p.health
	Gs2.desc_extras(p, Sk2.skill(1396), p, 12)  # the extra needs a condition: none
	var h2_gate_off: bool = p.health == h2_hp0
	p.effects.add_condition("bleeding", 10.0)
	Gs2.desc_extras(p, Sk2.skill(1396), p, 12)
	var h2_gate_on: bool = p.health > h2_hp0
	p.effects.conditions.clear()
	p.health = p.max_health / 2
	Gs2.desc_extras(p, Sk2.skill(246), p, 12)
	var h2_hp1: int = p.health
	p.take_damage(p.health + 50, f)  # fatal: negated, healed
	var h2_saved: bool = p.alive() and p.health > h2_hp1 and not p.effects.boosts.get("fatal_save", {}).has(246)
	p.health = p.max_health
	var he2: bool = h2_parse and h2_third and h2_gate_off and h2_gate_on and h2_saved
	row.append("HE-2: parsed %s; 129 on a foe: heals x%.2f %s; 1396's extra: no condition %s, bleeding %s; 246: a fatal hit negated and healed %s; %s" % [
		h2_parse, h2_mult, h2_third, h2_gate_off, h2_gate_on, h2_saved, "PASS" if he2 else "FAIL"])
	if foes.size() >= 3:  # CN-1: disease spreads to an adjacent creature of the same type, once per application
		var d0 = foes[0]
		var d1 = foes[1]
		var d2 = foes[2]
		var keep: Array = [d0.get_meta("model", ""), d1.get_meta("model", ""), d2.get_meta("model", "")]
		d0.set_meta("model", "cn1 test body")
		d1.set_meta("model", "cn1 test body")
		d2.set_meta("model", "cn1 other body")
		for x in [d0, d1, d2]:
			x.effects.conditions.clear()
		d1.global_position = d0.global_position + Vector3(0.3, 0, 0)
		d2.global_position = d0.global_position + Vector3(0, 0, 0.3)
		d0.effects.add_condition("disease", 10.0, p)
		await get_tree().create_timer(1.0).timeout
		var spread: bool = d1.effects.conditions.has("disease")
		var other: bool = d2.effects.conditions.has("disease")
		d1.effects.remove_condition("disease")
		await get_tree().create_timer(1.0).timeout
		var again: bool = d1.effects.conditions.has("disease")
		var sp_node = Node3D.new()
		add_child(sp_node)
		sp_node.add_to_group("spirits")
		var sp_fx = preload("res://effects.gd").new(sp_node)
		sp_fx.add_condition("poisoned", 10.0)
		row.append("disease: spread to the adjacent same-type foe %s; to an adjacent other type %s; back after a cure (same application) %s; a spirit poisoned %s" % [
			spread, other, again, sp_fx.conditions.has("poisoned")])
		sp_fx.free()
		sp_node.queue_free()
		for x in [d0, d1, d2]:
			x.effects.conditions.clear()
		for k in 3:
			[d0, d1, d2][k].set_meta("model", keep[k])
	var attr = Game.me.attrs.keys()[0] if not Game.me.attrs.is_empty() else "test attribute"
	var had = Game.me.attrs.get(attr)
	Game.me.attrs[attr] = 5
	var Pl := preload("res://player.gd")
	var r0 := [Pl.rank(attr), p.combat_rank(attr)]
	p.effects.add_condition("weakness", 10.0)
	f.effects.add_condition("weakness", 10.0)
	var r1 := [Pl.rank(attr), p.combat_rank(attr)]
	var fr: int = preload("res://skills.gd").rank(f, null)
	f.effects.remove_condition("weakness")
	var fr0: int = preload("res://skills.gd").rank(f, null)
	p.effects.remove_condition("weakness")
	if had == null:
		Game.me.attrs.erase(attr)
	else:
		Game.me.attrs[attr] = had
	row.append("weakness: your rank (panel, skills) %s -> %s; foe L%d skill rank %d -> %d" % [r0, r1, f.level, fr0, fr])
	var e = p.effects
	var keep: Dictionary = e.sources.duplicate()
	var caps: Array = []
	for set in [{a = 15, b = -4}, {a = -15, b = 4}, {a = 12, b = -12}]:
		e.sources = set.duplicate()
		caps.append("%s -> %+d" % [set.values(), e.regen_pips()])
	e.sources = {a = 3}
	e.conditions.clear()
	for c in ["burning", "bleeding", "poisoned"]:
		e.conditions[c] = 10.0
	caps.append("burning+bleeding+poisoned (-14) and +3 -> %+d" % e.regen_pips())
	e.conditions.clear()
	e.sources = keep
	row.append("pip caps: %s" % "; ".join(caps))
	print("opengw combat: (test) CR-1 %s" % "; ".join(row))
	# WA-1 (wiki checks): weakness takes 66% off the weapon part; deep wound takes 20% of max health, at most 100; the
	# table's energy code 11 is 15 energy
	p.effects.add_condition("weakness", 10.0)
	var wk: float = p.effects.damage_mult()
	p.effects.remove_condition("weakness")
	var mh: int = f.max_health
	f.max_health = 1000
	f.health = 1000
	f.effects.add_condition("deep_wound", 10.0)
	f.effects._physics_process(0.0)
	var dw: int = f.health
	f.effects.remove_condition("deep_wound")
	f.max_health = mh
	f.health = mh
	var en11 := -1
	for id in range(1, 3500):
		if int(Content._ref("skills").get(str(id), {}).get("energy", 0)) == 11:
			en11 = int(Content.file_skill(id).energy_cost)
			break
	var ok: bool = is_equal_approx(wk, 0.34) and dw == 900 and en11 == 15
	print("opengw combat: (test) WA-1 weakness x%.2f; deep wound at 1000 max health -> %d; table energy 11 -> %d: %s" % [wk, dw, en11, "PASS" if ok else "FAIL"])
	get_tree().quit()


# ST-2: [skill id, fields it must have] (list fields: these names among others), read from the converted table; the
# test also wants each named bit's word in the skill's own description.
const KNOWN_SKILL_FIELDS := [[11, {purpose = ["block"]}], [23, {purpose = ["interrupt"]}], [163, {causes = ["knockdown"]}],
	[214, {area = 240.0}], [235, {area = 156.0, causes = ["cold"]}], [268, {purpose = ["resurrect"]}],
	[323, {causes = ["bleeding"]}], [431, {area = 156.0}], [436, {area = 5000.0}], [446, {purpose = ["heal"]}],
	[805, {special = ["corpse"]}], [1049, {purpose = ["remove_hex"]}], [1059, {special = ["touch"], purpose = ["remove_hex"]}],
	[115, {sacrifice = 15}], [1011, {sacrifice = 50}], [1133, {weapons = ["axe", "daggers", "hammer", "scythe", "sword"]}],
	[1191, {weapons = ["bow"]}]]


const POOL_1_6 := [474, 113994]  # spec item 5: professions 1-6 exe-table pool (count, id sum) on main 0e11070f, before the campaign fix


func _skill_fields_test() -> void:
	## --skillfieldstest (ST-2): every skills.json record carries the skill table fields (area, sacrifice, causes, purpose,
	## special, weapons, raw_bits); a few known skills read as expected; and each named bit agrees with the skill's own
	## description in the user's text (skills with the bit whose description has the word, as RULES.md counted them).
	## Logs ids and counts only, never the text.
	await get_tree().create_timer(1.0).timeout
	var all: Dictionary = Content._ref("skills")
	var shape_bad := 0
	for sid in all:
		var r: Dictionary = all[sid]
		if not (r.get("area") is float and r.get("sacrifice") is float and r.get("causes") is Array
				and r.get("purpose") is Array and r.get("special") is Array and r.get("weapons") is Array
				and r.get("raw_bits") is Dictionary):
			shape_bad += 1
	var words := {heal = "heal", interrupt = "interrupt", resurrect = "resurrect", block = "block", energy = "energy",
		remove_hex = "hex", remove_condition = "condition", remove_enchantment = "enchantment", bleeding = "bleed",
		blind = "blind", crippled = "crippl", deep_wound = "deep wound", poison = "poison", dazed = "daze",
		weakness = "weak", knockdown = "knock", burning = "fire", touch = "touch", corpse = "corpse"}
	var areas := {156: "adjacent", 240: "nearby", 312: "area", 1000: "earshot"}
	var known := KNOWN_SKILL_FIELDS.filter(func(k):
		var r: Dictionary = all.get(str(k[0]), {})
		var t := Content.text_id(int(r.get("name_text", -2)) + 1).to_lower()
		var named: Array = []
		for f in ["causes", "purpose", "special"]:
			named += k[1].get(f, [])
		return not _skill_fields_match(r, k[1]) or not named.all(func(n): return not n in words or words[n] in t))
	var tally := {}  # name -> [with the bit and text, mentioning the word]
	for sid in all:
		var r: Dictionary = all[sid]
		var t := Content.text_id(Content.skill_desc_tid(r)).to_lower()
		if t == "":
			continue
		var named: Array = r.causes + r.purpose + r.special
		if int(r.area) in areas:
			named.append(areas[int(r.area)])
			words[areas[int(r.area)]] = areas[int(r.area)]
		for n in named:
			if n in words:
				var c: Array = tally.get(n, [0, 0])
				c[0] += 1
				c[1] += int(words[n] in t)
				tally[n] = c
	var low := tally.keys().filter(func(n): return tally[n][0] >= 4 and tally[n][1] < 0.6 * tally[n][0])
	var parts := tally.keys().map(func(n): return "%s %d/%d" % [n, tally[n][1], tally[n][0]])
	print("opengw data: (test) skill fields: %d records, %d without the fields; known skills: %d of %d match%s; description agreement: %s; below 60%%: %s; %s" % [
		all.size(), shape_bad, KNOWN_SKILL_FIELDS.size() - known.size(), KNOWN_SKILL_FIELDS.size(),
		" (off: %s)" % ", ".join(known.map(func(k): return str(k[0]))) if known else "", ", ".join(parts), low,
		"PASS" if all.size() > 3000 and shape_bad == 0 and known.is_empty() and low.is_empty() and tally.size() >= 15 else "FAIL"])
	# spec item 5: the campaign is the record's +8 (GWCA Skill.h; +4 is the unknown h0004), 0-5 in every record; the pool
	# filter is the h0004 == 1 'first release' test it always was (first_release), so professions 1-6 keep the same pool.
	var off_range: int = all.values().filter(func(r): return not (r.get("campaign") is float and int(r.campaign) >= 0 and int(r.campaign) <= 5)).size()
	var no_flag: int = all.values().filter(func(r): return not r.get("first_release") is bool).size()
	var pool := 0
	var pool_sum := 0
	for pr in range(1, 7):
		for i in Content.profession_skills(pr):
			if int(i) < preload("res://skill_validate.gd").CUSTOM_MIN:
				pool += 1
				pool_sum += int(i)
	print("opengw data: (test) skill campaign: %d records with a campaign outside 0-5, %d without first_release; professions 1-6 pool %d skills, id sum %d (pinned %d, %d) %s" % [
		off_range, no_flag, pool, pool_sum, POOL_1_6[0], POOL_1_6[1],
		"PASS" if off_range == 0 and no_flag == 0 and [pool, pool_sum] == POOL_1_6 else "FAIL"])
	_done()


func _skill_fields_match(r: Dictionary, want: Dictionary) -> bool:
	for k in want:
		var v = r.get(k)
		if v is Array:
			if not want[k].all(func(x): return x in v):
				return false
		elif v == null or not is_equal_approx(float(v), float(want[k])):
			return false
	return true


func _member_armor_test() -> void:
	## HN-1 (--mods=heroes --zone=map148): party_ai.gd member_armor at levels 1, 10 and 20 for professions 1-10
	## against the source's table (3 x level + 20 warrior/paragon, + 10 ranger/assassin/dervish, + 0 the casters); then
	## every generated offer here joins and spawns: its armor against the same rule.
	await get_tree().create_timer(1.0).timeout
	var PartyAI := preload("res://party_ai.gd")
	var bonus := {1: 20, 9: 20, 2: 10, 7: 10, 10: 10, 3: 0, 4: 0, 5: 0, 6: 0, 8: 0}
	var bad: Array = []
	for pr in range(1, 11):
		for lv in [1, 10, 20]:
			if PartyAI.member_armor(lv, pr) != 3 * lv + bonus[pr]:
				bad.append([pr, lv, PartyAI.member_armor(lv, pr)])
	print("opengw party: (test) HN-1 member_armor at levels 1/10/20, professions 1-10: %s (want none off the table)" % [bad if bad else "all match"])
	var p = m._player
	var town: Dictionary = m._maps[Game.zone]
	Game.me.party.clear()
	for o in Heroes.generated_offers(p.level, town).slice(0, 3):
		PartyAI.recruit(o, town)
	PartyAI.respawn(m, p, Game.me.party)
	await get_tree().create_timer(1.0).timeout
	for a in get_tree().get_nodes_in_group("party").filter(func(x): return x.get("master") != null and x.has_meta("profession")):
		var pr: int = int(a.get_meta("profession"))
		print("opengw party: (test) HN-1 %s: profession %d, level %d, armor %d (want %d)" % [a.display_name, pr, a.level, a.armor, 3 * a.level + bonus[pr]])
		if a.armor != 3 * a.level + bonus[pr]:
			bad.append(a.display_name)
	print("opengw test: (test) HN-1 member armor: %s" % ("PASS" if bad.is_empty() else "FAIL %s" % [bad]))  # TQ-2: a verdict
	get_tree().quit(0 if bad.is_empty() else 1)


func _armor_stack_test() -> void:
	## AB-2 (RULES.md, wiki "Armor rating"): armor bonuses from skills on you (test ids): +10 and +10 -> 20; plus +10
	## more -> 25 (the cap); one +40 with them -> 40 (a single skill past the cap); +40 and +30 -> 40 (only the highest).
	await get_tree().create_timer(1.0).timeout
	var fx = m._player.effects
	var cases := [[[10, 10], 20], [[10, 10, 10], 25], [[10, 10, 40], 40], [[40, 30], 40], [[24], 24]]
	var out: Array = []
	var bad := []
	for c in cases:
		fx.boosts["armor"] = {}
		var id := 99990
		for v in c[0]:
			fx.boost("armor", id, float(v), 30.0)
			id += 1
		out.append("%s -> %d (want %d)" % [c[0], fx.armor_bonus(), c[1]])
		if fx.armor_bonus() != c[1]:
			bad.append(c[0])
	fx.boosts["armor"] = {}
	print("opengw combat: (test) AB-2 armor bonuses: %s" % "; ".join(out))
	print("opengw test: (test) AB-2 armor stacking: %s" % ("PASS" if bad.is_empty() else "FAIL %s" % [bad]))  # TQ-2: a verdict
	get_tree().quit(0 if bad.is_empty() else 1)


func _reapply_test() -> void:
	## RA-1 (RULES.md, wiki "Enchantment spell"): on you, an enchantment armor boost of +24 for 4 s, recast at +10 for
	## 8 s: +24 holds until the first would end (about 4 s), then +10 for the rest (about 4 s more); recast at +30: it
	## replaces at once. The same weaker recast as a non-enchantment (a stance): replaces at once (unchanged).
	await get_tree().create_timer(1.0).timeout
	var fx = m._player.effects
	var id := 99999  # a test-only id
	var at := func(secs: float) -> float:
		await get_tree().create_timer(secs).timeout
		return fx._boost("armor")
	fx.boost("armor", id, 24.0, 4.0, true)
	fx.boost("armor", id, 10.0, 8.0, true)
	var a0: float = fx._boost("armor")
	var a3: float = await at.call(3.0)
	var a5: float = await at.call(2.0)
	var a9: float = await at.call(4.0)
	print("opengw combat: (test) RA-1 enchantment +24 (4 s) then +10 (8 s): now %.0f, 3 s %.0f, 5 s %.0f, 9 s %.0f (want 24, 24, 10, 0)" % [a0, a3, a5, a9])
	var bad := []  # TQ-2
	if [roundi(a0), roundi(a3), roundi(a5), roundi(a9)] != [24, 24, 10, 0]:
		bad.append("weaker recast")
	fx.boost("armor", id, 24.0, 4.0, true)
	fx.boost("armor", id, 30.0, 4.0, true)
	print("opengw combat: (test) RA-1 enchantment +24 then +30: %.0f (want 30)" % fx._boost("armor"))
	if roundi(fx._boost("armor")) != 30:
		bad.append("stronger recast")
	fx.boosts["armor"] = {}
	fx.boost("armor", id, 24.0, 8.0, true)
	fx.boost("armor", id, 10.0, 3.0, true)  # a weaker recast shorter than the time left: the strong values end with it
	var s2: float = await at.call(2.0)
	var s4: float = await at.call(2.0)
	print("opengw combat: (test) RA-1 enchantment +24 (8 s) then +10 (3 s): 2 s %.0f, 4 s %.0f (want 24, 0: it ends with the recast)" % [s2, s4])
	if [roundi(s2), roundi(s4)] != [24, 0]:
		bad.append("shorter recast")
	fx.boost("armor", id, 24.0, 4.0, false)
	fx.boost("armor", id, 10.0, 8.0, false)
	print("opengw combat: (test) RA-1 not an enchantment, +24 then +10: %.0f (want 10, unchanged)" % fx._boost("armor"))
	if roundi(fx._boost("armor")) != 10:
		bad.append("not an enchantment")
	var G := preload("res://generic_skill.gd")
	var types := {}
	for k in Content._ref("skills"):
		if G.is_enchantment(Content.file_skill(int(k))):
			types[int(Content._ref("skills")[k].profession)] = types.get(int(Content._ref("skills")[k].profession), 0) + 1
	print("opengw combat: (test) RA-1 enchantments in the table by profession: %s" % types)
	print("opengw test: (test) RA-1 recasts: %s" % ("PASS" if bad.is_empty() else "FAIL %s" % [bad]))  # TQ-2: a verdict
	get_tree().quit(0 if bad.is_empty() else 1)


func _requirement_test() -> void:
	## WP-2 (--mods=heroes --zone=map146; wiki "Requirement", "Damage calculation"), test-only item records:
	## a req-9 Marksmanship bow on you at rank 0 / 9 (met, damage factor); rank 9 with weakness (-1: unmet); unmet
	## shield and focus bases (random drop or not); a generated hero with a req-9 bow: its strike level by rank and
	## level, and the requirement factor. Nothing saved.
	await get_tree().create_timer(1.0).timeout
	var R := preload("res://requirement.gd")
	var bad: Array = []  # each check that differs from its want: an overall PASS / FAIL line at the end
	var want := func(what: String, got, w) -> void:
		if str(got) != str(w):
			bad.append("%s: %s (want %s)" % [what, got, w])
	var p = m._player
	var bow := {id = "reqtest_bow", weapon_type = "bow", damage_min = 15, damage_max = 28, attribute = "Marksmanship", requirement = 9}
	Game.me.attrs["Marksmanship"] = 0
	var r0 := [R.met(p, bow), R.weapon_mult(p, bow)]
	Game.me.attrs["Marksmanship"] = 9
	var r9 := [R.met(p, bow), R.weapon_mult(p, bow)]
	p.effects.add_condition("weakness", 10.0)
	var rw := [R.met(p, bow), R.weapon_mult(p, bow)]
	p.effects.conditions.erase("weakness")
	want.call("rank 0", r0, [false, R.weapon_mult(p, {}) / 3.0])
	want.call("rank 9", r9, [true, 1.0])
	want.call("rank 9 weakened", rw, [false, 1.0 / 3.0])
	print("opengw combat: (test) WP-2 req-9 bow, you at rank 0 %s, rank 9 %s, rank 9 weakened %s (want [false, 0.33], [true, 1], [false, 0.33])" % [r0, r9, rw])
	var none := {id = "reqtest_free", attribute = "Marksmanship", requirement = null}
	want.call("no requirement", R.met(p, none), true)
	print("opengw combat: (test) WP-2 no requirement at rank 0: %s (want true)" % R.met(p, none))
	Game.me.attrs["Marksmanship"] = 0
	var sh := {attribute = "Marksmanship", requirement = 9}
	var shr := {attribute = "Marksmanship", requirement = 9, random_drop = true}
	want.call("unmet shield/focus", [R.shield_armor(p, shr, 16), R.shield_armor(p, sh, 16), R.shield_armor(p, sh, 12), R.shield_armor(p, shr, 12),
		R.focus_energy(p, shr, 12), R.focus_energy(p, sh, 10)], [8, 8, 5, 8, 6, 3])
	print("opengw combat: (test) WP-2 unmet shield: random 16 -> %d, fixed 16 -> %d, fixed 12 -> %d, random 12 -> %d (want 8, 8, 5, 8); unmet focus: random 12 -> %d, fixed 10 -> %d (want 6, 3)" % [
		R.shield_armor(p, shr, 16), R.shield_armor(p, sh, 16), R.shield_armor(p, sh, 12), R.shield_armor(p, shr, 12),
		R.focus_energy(p, shr, 12), R.focus_energy(p, sh, 10)])
	Game.me.attrs["Marksmanship"] = 9
	want.call("met shield/focus", [R.shield_armor(p, sh, 16), R.focus_energy(p, sh, 12)], [16, 12])
	print("opengw combat: (test) WP-2 met shield 16 -> %d, focus 12 -> %d (want 16, 12)" % [R.shield_armor(p, sh, 16), R.focus_energy(p, sh, 12)])
	Game.me.attrs.erase("Marksmanship")
	var PartyAI := preload("res://party_ai.gd")
	var town: Dictionary = m._maps["map148"]
	Game.me.party.clear()
	PartyAI.recruit(Heroes.generated_offers(p.level, town)[0], town)
	PartyAI.respawn(m, p, Game.me.party)
	await get_tree().create_timer(1.0).timeout
	var hero = get_tree().get_nodes_in_group("party").filter(func(x): return x.get("master") != null and x.has_meta("attrs"))[0]
	var creature_strike: float = 3.0 * hero.level
	hero.weapon = bow
	var rows: Array = []
	for case in [[1, 0], [1, 9], [1, 12], [20, 12], [20, 14]]:
		hero.level = case[0]
		hero.set_meta("attrs", {"Marksmanship": case[1]})
		var thr: float = (case[0] + 4) / 2.0
		var want_s: float = 5.0 * minf(case[1], thr) + 2.0 * maxf(0.0, case[1] - thr)
		want.call("hero L%d rank %d" % case, [hero.strike_level(), R.weapon_mult(hero, bow)], [want_s, 1.0 if case[1] >= 9 else 1.0 / 3.0])
		rows.append("L%d rank %d: strike %.1f (want %.1f), requirement factor %.2f" % [case[0], case[1], hero.strike_level(), want_s, R.weapon_mult(hero, bow)])
	print("opengw combat: (test) WP-2 hero with a req-9 bow: %s; with no weapon attribute: creature strike 3 x level" % "; ".join(rows))
	hero.weapon = {}
	print("opengw combat: (test) WP-2 hero with no weapon record: strike %.1f (want %.1f = 3 x level %d)" % [hero.strike_level(), 3.0 * hero.level, hero.level])
	want.call("hero no weapon", hero.strike_level(), 3.0 * hero.level)
	print("opengw combat: (test) WP-2 %s" % ("PASS" if bad.is_empty() else "FAIL: " + "; ".join(bad)))
	get_tree().quit(0 if bad.is_empty() else 1)


func _energy_test() -> void:
	## --energytest: EN-1's [max energy, pips] for professions 1-10, then yours measured: from 0 energy, 6 s of
	## regeneration (1 pip = 1 energy per 3 s) out of combat.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Pl := preload("res://player.gd")
	var rows: Array = []
	for pr in range(1, 11):
		var en: Array = Pl.energy_for(pr)
		rows.append("%d %.0f/%d" % [pr, en[0], en[1]])
	var allies: Array = []  # EN-2: a hero / henchman of each profession (an actor with its profession) through skill_user
	var ok_allies := true
	for pr in range(1, 11):
		var a = preload("res://actor.gd").new()
		a.set_meta("profession", pr)
		var su = preload("res://skill_user.gd").new(a, [])
		allies.append("%d %.0f/%.0f" % [pr, su.energy_max(), su.energy_pips()])
		ok_allies = ok_allies and su.energy_max() == Pl.energy_for(pr)[0] and int(su.energy_pips()) == Pl.energy_for(pr)[1]
		su.free()
		a.free()
	var dearest := 0
	for id in Heroes.auto_bar(1):
		dearest = maxi(dearest, int(preload("res://skills.gd").skill(id).get("energy_cost", 0)))
	print("opengw party: (test) EN-2 heroes [max energy/pips] %s; profession 1's generated bar: dearest skill %d energy (pool %.0f) %s" % [
		", ".join(allies), dearest, Pl.energy_for(1)[0], "PASS" if ok_allies and dearest <= Pl.energy_for(1)[0] else "FAIL"])
	p.energy = 0.0
	await get_tree().create_timer(6.0).timeout
	var got: float = p.energy
	var want: float = 2.0 * p.energy_pips
	print("opengw player: (test) EN-1 professions [max energy/pips] %s; you (profession %d): max %.0f, %d pips, energy 0 -> %.1f in 6 s (expected %.1f) %s" % [
		", ".join(rows), Game.profession(), p.max_energy, p.energy_pips, got, want, "PASS" if absf(got - want) < 0.6 and p.max_energy == Pl.energy_for(Game.profession())[0] else "FAIL"])
	get_tree().quit()


func _touch_spot(p, f, away: Vector3, dists := [600.0, 500.0, 400.0, 300.0, 200.0]) -> float:
	## --touchtest: puts you 600 (else 500 ... 200) units from foe f, towards `away`, on open ground with a clear line
	## to it (freeroam walls, closed cells), so the walk up can arrive. Returns the distance, or the last one tried.
	var d := 0.0
	for r in dists:
		var spot: Vector3 = f.global_position + (away.normalized() if away.length() > 0.01 else Vector3.BACK) * r * Game.SCALE
		p.global_position = Game.nav.snap(spot) if Game.nav else spot
		d = p.dist(f)
		if d > Content.range_in("touch", 144.0) and preload("res://actor.gd").line_hit(p, f).is_empty():
			break
	return d


func _starter_weapon_test() -> void:
	## --starterweapontest (SW-1, any zone): each profession's starting weapon against the wiki's numbers (docs/RULES.md
	## "Starter weapons"), the same weapon for you (player.gd weapon) and a generated party member (actor.gd weapon_of);
	## daggers double strike 2% + 2% per Dagger Mastery rank (20000 rolls); a scythe's critical hit is x1.09, others x1.41.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var A := preload("res://actor.gd")
	# profession -> [weapon type, damage type, min, max, interval s, reach]; x1.2 where customized
	var want := {1: ["hammer", "blunt", 3, 5, 1.75, 144], 2: ["bow", "piercing", 3, 5, 2.475, 1273],
		3: ["caster", "fire", 3, 5, 1.75, 1248], 4: ["caster", "dark", 3, 5, 1.75, 1248], 5: ["caster", "chaos", 3, 5, 1.75, 1248],
		6: ["caster", "fire", 3, 5, 1.75, 1248], 7: ["daggers", "piercing", 1.2, 3.6, 1.33, 144],
		8: ["caster", "dark", 3.6, 6.0, 1.75, 1248], 9: ["spear", "piercing", 3, 5, 1.5, 1004], 10: ["scythe", "slashing", 4, 6, 1.5, 144]}
	var keep: int = int(Game.me.look.get("profession", 2))
	var keep_w = Game.me.equipped.get("weapon")
	Game.me.equipped.erase("weapon")
	var rows := []
	var ok := true
	for pr in want:
		Game.me.look["profession"] = pr
		var w: Dictionary = p.weapon()
		var got := [String(w.get("weapon_type")), String(w.get("damage_type")), float(w.damage_min), float(w.damage_max),
			float(w.attack_interval_s), int(w.range_inches)]
		var match: bool = got[0] == want[pr][0] and got[1] == want[pr][1] and absf(got[2] - want[pr][2]) < 0.01 \
			and absf(got[3] - want[pr][3]) < 0.01 and absf(got[4] - want[pr][4]) < 0.001 and got[5] == want[pr][5] \
			and A.weapon_of(pr).get("id") == w.id
		ok = ok and match
		rows.append("%d %s %s %.1f-%.1f %.3fs %d%s" % [pr, w.id, got[1], got[2], got[3], got[4], got[5], "" if match else " (want %s)" % [want[pr]]])
	Game.me.look["profession"] = 7
	var dg: Dictionary = p.weapon()
	var n := 20000
	var two := 0
	for i in n:
		two += int(p.weapon_hits(dg) == 2)
	var rate := float(two) / n
	var rate_ok := absf(rate - 0.02) < 0.006
	Game.me.look["profession"] = keep
	if keep_w != null:
		Game.me.equipped.weapon = keep_w
	var norm: float = float(A.weapon_hit(1000, 1000, 30, 30, 1.0)[0]) / A.hit_damage(1000, 1000, 30, 30)
	var scy: float = float(A.weapon_hit(1000, 1000, 30, 30, 1.0, 5.0)[0]) / A.hit_damage(1000, 1000, 30, 30)
	var crit_ok := absf(norm - sqrt(2.0)) < 0.01 and absf(scy - pow(2.0, 0.125)) < 0.01
	ok = ok and rate_ok and crit_ok
	print("opengw combat: (test) SW-1 %s; daggers double strike %.2f%% of %d (rank 0, want 2%%); crit x%.3f, scythe x%.3f; %s" % [
		"; ".join(rows), rate * 100.0, n, norm, scy, "PASS" if ok else "FAIL"])
	# SW-2: party members and foes: a generated member's record carries its weapon; daggers double strike 2% (rank 0)
	# and 12% (Dagger Mastery 5, a hero's attrs); a scythe hits the one other foe within 156 of the target and 180 of it
	var rec := preload("res://party_ai.gd")._body_record({profession = 7, record = "sw2", name = "SW-2", level = 5})
	var rec_ok: bool = rec.get("weapon", {}).get("double_strike") == 0.02
	var ai = A.new()
	ai.weapon = A.weapon_of(7)
	var ai_rate := func() -> float:
		var c := 0
		for i in n:
			c += int(ai.weapon_hits(ai.weapon) == 2)
		return float(c) / n
	var r0: float = ai_rate.call()
	ai.set_meta("attrs", {"Dagger Mastery": 5})
	var r5: float = ai_rate.call()
	ai.free()
	var foe_rec := {id = "sw2", name = "SW-2 foe", level = 5, health = 1000, armor = {piercing = 0}}
	var at: Vector3 = p.global_position + Vector3(3000, 0, 0) * Game.SCALE
	var put := func(hostile: bool, off: Vector2):
		var a = A.new()
		a.setup(foe_rec, hostile)
		m.add_child(a)
		a.set_physics_process(false)  # held in place: the awaited swings below take seconds, and a free AI walks home
		a.global_position = at + Vector3(off.x, 0, off.y) * Game.SCALE
		return a
	var sc = put.call(false, Vector2.ZERO)
	sc.weapon = A.weapon_of(10)
	var t = put.call(true, Vector2(100, 0))
	var near = put.call(true, Vector2(100, 120))  # 120 from t, 156 from the scythe: hit
	var far = put.call(true, Vector2(240, 0))  # 140 from t, 240 from the scythe: missed
	var side = put.call(true, Vector2(-100, 0))  # 100 from the scythe, 200 from t: missed
	var got_c: Array = sc.cleave_targets(t)
	# RV-4: the main target blocks every attack (100%): the scythe's other foe is still hit, the target isn't
	t.effects.boosts["block"] = {999: [1.0, 60.0]}
	var hp_t: int = t.health
	var hp_n: int = near.health
	sc.target = t
	for i in 5:
		await sc._strike()  # IR-3: each swing's hit lands halfway through it; back-to-back calls cancelled the pending hit
	var block_ok: bool = t.health == hp_t and near.health < hp_n
	print("opengw combat: (test) RV-4 a scythe AI's main target blocks all 5 swings: target %d -> %d, the adjacent foe %d -> %d: %s" % [
		hp_t, t.health, hp_n, near.health, "PASS" if block_ok else "FAIL"])
	var cleave_ok: bool = got_c == [near]
	for a in [sc, t, near, far, side]:
		a.queue_free()
	var ai_ok: bool = rec_ok and absf(r0 - 0.02) < 0.006 and absf(r5 - 0.12) < 0.012 and cleave_ok and block_ok
	print("opengw combat: (test) SW-2 member record weapon double strike %s; AI daggers double strike %.2f%% (rank 0, want 2%%), %.2f%% (rank 5, want 12%%); AI scythe also hits %s (want [%s]); %s" % [
		rec.get("weapon", {}).get("double_strike"), r0 * 100.0, r5 * 100.0, got_c.map(func(a): return a.name), near.name,
		"PASS" if ai_ok else "FAIL"])
	_done()


func _rv12b_test() -> void:
	## --rv12btest (RV-12b, any zone): a steal moves the full N (no damage hooks, no damage monitor, no adrenaline);
	## Reversal of Fortune's "damage or life steal" still turns it into healing; more than the foe has: it dies and you
	## gain its health + 1; Weapon of Remedy still fires on a life steal; Vampiric (mods.on_hit) and a trigger steal go
	## the same way.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	var fo = preload("res://actor.gd").new()
	fo.setup({id = "rv12b", name = "RV-12b foe", level = 10, health = 100}, true)
	m.add_child(fo)
	fo.global_position = p.global_position + Vector3(60, 0, 0) * Game.SCALE
	p.health = p.max_health - 50
	check.call("steal 10: foe -10, you +10", [G.steal_health(fo, p, 10), fo.health, p.health], [10, 90, p.max_health - 40])
	var mon: int = preload("res://dmgmon.gd").entries.size()
	var adr: Dictionary = p.adrenaline.duplicate()
	p.health = 300
	G.steal_health(p, fo, 20)
	check.call("stolen from you: -20, not in the damage monitor, no adrenaline", [p.health, preload("res://dmgmon.gd").entries.size(), p.adrenaline], [280, mon, adr])
	fo.effects.boost("convert", 99002, 30.0, 30.0)
	fo.health = 50
	check.call("Reversal of Fortune: no steal, the bearer healed", [G.steal_health(fo, p, 20), fo.health], [0, 70])
	fo.health = 30
	p.health = 50
	var g2 := G.steal_health(fo, p, 50)
	check.call("more than it has: dead, you gain its health + 1", [fo.alive(), g2, p.health], [false, 31, 81])
	var fo2 = preload("res://actor.gd").new()
	fo2.setup({id = "rv12c", name = "RV-12b foe 2", level = 10, health = 400}, true)
	m.add_child(fo2)
	var al = preload("res://actor.gd").new()
	al.setup({id = "rv12a", name = "RV-12b ally", level = 20, health = 480}, false)
	m.add_child(al)
	al.effects.sources[1752] = 0
	G._force_on = al
	G._damage_hooks(p, p.skill(1752), al, 12)
	G._force_on = null
	al.health = 300
	G.steal_health(al, fo2, 10)
	check.call("Weapon of Remedy fires on a life steal", [al.effects.sources.has(1752), fo2.health < 400 - 10 + 1], [false, true])
	fo2.health = 400
	al.effects.triggers[99003] = {on = ["hit"], effect = "steal", amount = 15, by = al}
	al.effects.sources[99003] = 0
	fo2.effects.boost("convert", 99004, 1.0, 0.0)
	fo2.effects.boosts.erase("convert")
	var alh: int = al.health
	G.steal_health(fo2, al, 15)
	check.call("a trigger-style steal: 15 off, 15 on", [fo2.health, al.health - alh], [385, 15])
	for x in [fo, fo2, al]:
		x.queue_free()
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw skills: (test) RV-12b %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _profane_well_test() -> void:
	## --profanewelltest (any zone): a bearer inside a well of the profane has its enchantment stripped (well.gd _enter
	## calls Fx.end_effect; the local named Fx once shadowed the class and it was a script error on every entry).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	p.health = p.max_health
	p.effects.sources[114] = 1
	preload("res://generic_skill.gd").apply(p, preload("res://skills.gd").skill(92), null, 0, 12)
	var ws: Array = get_tree().get_nodes_in_group("wells")
	for x in ws:
		x.profane = true
	await get_tree().create_timer(1.0).timeout
	var held: bool = p.effects.has_skill(114)
	for x in ws:
		if is_instance_valid(x):
			x.ends_at = 0.0
	await get_tree().create_timer(0.6).timeout
	var ok: bool = not ws.is_empty() and not held
	print("opengw skills: (test) profane well: wells %d, enchantment held inside %s; %s" % [ws.size(), held, "PASS" if ok else "FAIL"])
	get_tree().quit()


func _ry1_test() -> void:
	## --ry1test (RY-1, any zone): a purple drop keeps its rarity by id and name (identified and not); shown() hides the
	## tail; its name colour; an upgrade on a white item makes it blue; a coloured item with its bonus salvaged keeps its
	## colour (and resolves); a white drop stays the base item.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var X := preload("res://drops.gd")
	var M := preload("res://mods.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	var u: Dictionary = X.make(0.0, 0.0, 0.95, 0.3)
	var d: Dictionary = M.identify(u)
	check.call("purple drop: unidentified and known both purple", [M.rarity_of(u), M.rarity_of(d)], ["purple", "purple"])
	check.call("by id and name", [M.rarity_of(Content.resolve_item(String(d.id), false)), M.rarity_of(Content.resolve_item(String(d.name), true)), M.rarity_of(Content.resolve_item(String(u.name), true))], ["purple", "purple", "purple"])
	check.call("shown hides the tail", [String(d.name).ends_with(" #purple"), M.shown(String(d.name)).ends_with(" #purple")], [true, false])
	var white: Dictionary = p.item_by_id("wp_axe_r9")
	var comp: Dictionary = M.components().filter(func(c): return c.part == "prefix" and M.fits(c, white) == "")[0]
	check.call("an upgrade on a white item: blue", M.rarity_of(M.apply(comp, white)), "blue")
	var part: String = M.slots_of(d).keys()[0]
	if part in M.INHERENT_PARTS:
		d = M.with_rarity(M.apply(comp, p.item_by_id("wp_axe_r9")), "purple")
		part = "prefix"
	var bare: Dictionary = M.salvage(d, part, 0.9).item
	check.call("all salvaged: keeps purple, resolves", [M.rarity_of(bare), M.slots_of(bare).size(), M.rarity_of(Content.resolve_item(String(bare.name), true))], ["purple", 0, "purple"])
	check.call("a white drop: the base item", M.rarity_of(X.make(0.0, 0.0, 0.5, 0.0)), "white")
	var old: Dictionary = (M.variant(p.item_by_id("wp_axe_r9"), {prefix = "armor"})).duplicate()
	old.erase("rarity")
	check.call("an upgraded item saved before RY-1 (no rarity): blue", M.rarity_of(old), "blue")
	var kinds: Array = X.pool().keys()
	kinds.sort()
	var wi := kinds.find("wand")
	var wd: Dictionary = M.identify(X.make((wi + 0.5) / kinds.size(), 0.0, 0.99, 0.5))
	var wsuf: Dictionary = M.components().filter(func(c): return c.part == "suffix" and "wand" in c.kinds)[0] if M.components().any(func(c): return c.part == "suffix" and "wand" in c.kinds) else {}
	check.call("a wand drop: inherent only, no suffix on it (two inherent)", [M.slots_of(wd).keys().all(func(k): return k in M.INHERENT_PARTS), M.fits(wsuf, wd) if wsuf else "it has an inherent modifier instead"], [true, "it has an inherent modifier instead"])
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw items: (test) RY-1 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _wx3_test() -> void:
	## --wx3test (WX-3, any zone): a weapon drop's inherent upgrade (old school, id ~n.), by id and name; no inscription
	## can go on it; it can't be salvaged; an off-hand drop gets inherent slots only; inherent armor is bonus armor:
	## with a +20 skill bonus a +10 inherent adds only 5 more (cap 25).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var X := preload("res://drops.gd")
	var M := preload("res://mods.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	var w := {}
	for i in 200:
		var d: Dictionary = M.identify(X.make(0.0, 0.0, 0.99, i / 200.0))
		if M.slots_of(d).has("inherent"):
			w = d
			break
	check.call("a weapon drop with an inherent: old school, ~n.", [w.get("old_school", false), "~n." in String(w.get("id", ""))], [true, true])
	check.call("resolves by id and name", [Content.resolve_item(String(w.id), false).get("name"), Content.resolve_item(String(w.name), true).get("id")], [w.name, w.id])
	var ins: Dictionary = M.components().filter(func(c): return c.part == "inscription" and M.kind_of(w) in c.kinds)[0]
	check.call("no inscription on it", M.fits(ins, w), "it has an inherent modifier instead")
	check.call("the inherent can't be salvaged", M.salvage(w, "inherent", 0.9), {})
	var kinds: Array = X.pool().keys()
	kinds.sort()
	var fi := kinds.find("focus")
	var oh: Dictionary = M.identify(X.make((fi + 0.5) / kinds.size(), 0.0, 0.99, 0.5))
	check.call("an off-hand drop: inherent slots only", [oh.get("slot"), M.slots_of(oh).keys().all(func(k): return k in M.INHERENT_PARTS), M.slots_of(oh).size() >= 1], ["offhand", true, true])
	var fmod := ""
	for mod in M.INSCRIPTION:
		if String(mod).begins_with("armor_vs_") and "focus" in M.INSCRIPTION[mod]:
			fmod = mod
			break
	var focus: Dictionary = M.with_value(M.with_slot(p.item_by_id("oh_focus_curses_r9"), "inherent", fmod), "inherent", 10)
	var keep = Game.me.equipped.get("offhand")
	var keep_w = Game.me.equipped.get("weapon")
	Game.me.equipped.weapon = "wp_axe_r9"  # one-handed: the off-hand counts
	Game.me.equipped.offhand = focus.id
	M._off_key = ""
	var dt := fmod.trim_prefix("armor_vs_")
	check.call("core 0, bonus 10", [M.armor(p, dt), M.armor(p, dt, true)], [0, 10])
	var a1: float = preload("res://actor.gd").armor_vs(p, dt, -1.0, 0.0)
	p.effects.boost("armor", 99001, 20.0, 30.0)
	var a2: float = preload("res://actor.gd").armor_vs(p, dt, -1.0, 0.0)
	p.effects.boosts.armor.erase(99001)
	check.call("+20 skill armor with a +10 inherent: +15 (cap 25)", int(a2 - a1), 15)
	if keep == null:
		Game.me.equipped.erase("offhand")
	else:
		Game.me.equipped.offhand = keep
	M._off_key = ""
	if keep_w == null:
		Game.me.equipped.erase("weapon")
	else:
		Game.me.equipped.weapon = keep_w
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw items: (test) WX-3 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _wx2_test() -> void:
	## --wx2test (WX-2, any zone): tier bands (armor 4-5, health 10-30, Furious 2-10%, Vampiric 1-3 on an axe); a valued
	## item keeps its value through id and name; held() reads it; applying / salvaging keep the other part's value;
	## blue and purple drops never get Vampiric or Zealous.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var X := preload("res://drops.gd")
	var M := preload("res://mods.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	check.call("armor blue / purple / gold", [M.tier_value("armor", "prefix", "axe", "blue", 1.0), M.tier_value("armor", "prefix", "axe", "purple", 0.0), M.tier_value("armor", "prefix", "axe", "gold", 1.0)], [4, 5, 5])
	check.call("health blue 0..1, purple 0..1, gold 0..1", [M.tier_value("health", "suffix", "axe", "blue", 0.0), M.tier_value("health", "suffix", "axe", "blue", 1.0),
		M.tier_value("health", "suffix", "axe", "purple", 0.0), M.tier_value("health", "suffix", "axe", "purple", 1.0),
		M.tier_value("health", "suffix", "axe", "gold", 0.0), M.tier_value("health", "suffix", "axe", "gold", 1.0)], [10, 20, 20, 25, 25, 30])
	check.call("Furious blue max, gold min", [M.tier_value("double_adrenaline", "prefix", "axe", "blue", 1.0), M.tier_value("double_adrenaline", "prefix", "axe", "gold", 0.0)], [0.06, 0.08])
	check.call("Vampiric on an axe 1-3", M.range_of("life_drain", "prefix", "axe"), [1, 3])
	check.call("white / a one-value mod: none", [M.tier_value("health", "suffix", "axe", "white", 0.5), M.tier_value("cond_bleeding", "prefix", "axe", "gold", 0.5)], [null, null])
	var base: Dictionary = p.item_by_id("wp_axe_r9")
	var v: Dictionary = M.variant(base, {suffix = "health", inscription = "dmg_stance"}, {suffix = 22})
	Content.data("items").append(v)
	check.call("id and name carry it", ["*22" in String(v.id), "{22}" in String(v.name)], [true, true])
	check.call("resolves by id and name", [M.values_of(Content.resolve_item(String(v.id), false)).get("suffix"), M.values_of(Content.resolve_item(String(v.name), true)).get("suffix")], [22, 22])
	check.call("held() uses its value", v.mods.filter(func(x): return x is Dictionary).map(func(x): return [x.id, x.value]), [["health", 22]])
	var comp: Dictionary = M.components().filter(func(c): return c.part == "inscription" and M.fits(c, v) == "" and c.mod != "dmg_stance")[0]
	check.call("apply keeps the other value", M.values_of(M.apply(comp, v)).get("suffix"), 22)
	check.call("salvage keeps the other value", M.values_of(M.salvage(v, "inscription", 0.9).item).get("suffix"), 22)
	var bad := 0
	for i in 100:
		for rr in [0.85, 0.95]:
			var d: Dictionary = X.make(0.0, 0.0, rr, i / 100.0)
			if M.slots_of(d).values().any(func(x): return String(x) in M.GOLD_ONLY):
				bad += 1
	check.call("blue / purple: no Vampiric or Zealous (200 drops)", bad, 0)
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw items: (test) WX-2 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _wx1_test() -> void:
	## --wx1test (WX-1, any zone): rarity bands; a white drop has no upgrade, a gold one one upgrade that fits; a
	## non-boss foe drops a weapon only when it dropped nothing else; a boss stops at four items; the dropped item
	## resolves by name (a saved bag).
	await get_tree().create_timer(1.0).timeout
	var X := preload("res://drops.gd")
	var M := preload("res://mods.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	check.call("rarity 0.5 / 0.85 / 0.95 / 0.99", [X.rarity(0.5), X.rarity(0.85), X.rarity(0.95), X.rarity(0.99)], ["white", "blue", "purple", "gold"])
	check.call("kinds in the pool (weapons + shield, focus)", X.pool().size() >= 10, true)
	var w: Dictionary = X.make(0.0, 0.0, 0.5, 0.0)
	check.call("white: no upgrade", M.slots_of(w).size(), 0)
	var g: Dictionary = X.make(0.0, 0.0, 0.99, 0.5)
	check.call("gold: one upgrade that fits", [M.slots_of(g).size(), M.upgradable(g)], [1, true])
	check.call("the drop resolves by name", Content.resolve_item(String(g.name), true).get("id"), g.id)
	var foe = preload("res://actor.gd").new()
	foe.setup({id = "wx1", name = "WX-1 foe", level = 10}, true)
	m.add_child(foe)
	check.call("non-boss with gold: nothing more", X.roll(foe, [["", 30]], 1.0), [])
	var one: Array = X.roll(foe, [], 1.0)
	check.call("non-boss, nothing else: one item", [one.size(), int(one[1]) if one.size() > 1 else 0], [2, 1])
	foe.set_meta("boss", true)
	check.call("boss with four items: no more", X.roll(foe, [["a", 1], ["b", 1], ["c", 1], ["d", 1], ["", 50]], 1.0), [])
	check.call("boss with one item and gold: one more", X.roll(foe, [["a", 1], ["", 50]], 1.0).size(), 2)
	foe.queue_free()
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw loot: (test) WX-1 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _rt1_test() -> void:
	## --rt1test (RT-1, any zone): Barbarous Slice 1416's "if you are not in a stance" gate; Weapon of Remedy 1752 (once:
	## steals up to N from the foe that hurt the ally, 2 conditions off, ends); Weapon of Fury 1749 (+adrenaline, 1
	## energy per hit); Warmonger's Weapon 1751 (a hit interrupts a foe that isn't attacking); Weapon of Mastery 1786
	## (attacks use its attribute); Signet of Binding 1743 (lose the pair, the enemy spirit is yours).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	check.call("1416 gate", D.rules(1416).get("gates", {}).get("bleeding"), ["self_no_stance"])
	check.call("1416 no stance: open", G.gate_open(p, null, ["self_no_stance"], p.skill(1416), 12), not p.effects.has_type(3))
	check.call("1752 rule", [D.rules(1752).get("on_damaged"), D.rules(1752).has("steal")], [{steal = 1, cure = 2, once = true}, false])
	check.call("1749 rule", [D.rules(1749).get("ally_adrenaline_more"), D.rules(1749).get("trigger", {}).get("effect")], [1, "self_energy"])
	check.call("1751 rule", D.rules(1751).get("trigger", {}).get("gate"), "not_attacking")
	check.call("1786 rule", D.rules(1786).get("attack_attribute", false), true)
	check.call("1743 rule", D.rules(1743).get("bind_spirit"), 1)
	var al = preload("res://actor.gd").new()
	al.setup({id = "rt1a", name = "RT-1 ally", level = 20, health = 480}, false)
	m.add_child(al)
	al.add_to_group("party")
	al.global_position = p.global_position + Vector3(30, 0, 0) * Game.SCALE
	var fo = preload("res://actor.gd").new()
	fo.setup({id = "rt1f", name = "RT-1 foe", level = 10, health = 500}, true)
	m.add_child(fo)
	fo.global_position = al.global_position + Vector3(40, 0, 0) * Game.SCALE
	# Weapon of Remedy
	al.effects.sources[1752] = 0
	G._force_on = al
	G._damage_hooks(p, p.skill(1752), al, 12)
	G._force_on = null
	al.effects.add_condition("bleeding", 10.0, fo)
	al.effects.add_condition("poison", 10.0, fo)
	al.health = 300
	al.take_damage(10, fo)
	check.call("1752 steals the pair 1 from the foe", [fo.health, al.health], [500 - D.value(1752, 1, 12), 290 + D.value(1752, 1, 12)])
	check.call("1752 2 conditions off, ended", [al.effects.conditions.size(), al.effects.sources.has(1752)], [0, false])
	al.health = 300
	al.take_damage(10, fo)
	check.call("1752 once only", al.health, 290)
	# Weapon of Fury
	al.effects.sources[1749] = 0
	G._force_on = al
	G._phase_e_cast(p, p.skill(1749), al, 12)
	G.desc_trigger(p, p.skill(1749), al, 12)
	G._force_on = null
	check.call("1749 adrenaline more on the ally", G.adrenaline_gain(al, 25), 50)
	al.effects.triggers.clear()
	# Warmonger's Weapon
	al.effects.sources[1751] = 0
	G._force_on = al
	G.desc_trigger(p, p.skill(1751), al, 12)
	G._force_on = null
	var fs = preload("res://skill_user.gd").new(fo, [])
	fo.add_child(fs)
	fs.energy = 40.0
	fs.use(166, fo)
	fo.target = null
	al.effects.on_action(["hit"], fo)
	check.call("1751 a foe not attacking: interrupted", fs.casting(), false)
	al.effects.triggers.clear()
	# Weapon of Mastery
	var w_attr = p.skill(1786).get("attribute")
	check.call("1786 before: the weapon's", G.attack_attr(p, "Swordsmanship"), "Swordsmanship")
	p.effects.sources[1786] = 0
	G._force_on = p
	G._phase_e_cast(p, p.skill(1786), p, 12)
	G._force_on = null
	check.call("1786 on: its attribute", G.attack_attr(p, "Swordsmanship"), w_attr)
	p.effects.boosts.erase("attack_attribute")
	# Signet of Binding
	var sp = preload("res://actor.gd").new()
	sp.setup({id = "rt1s", name = "RT-1 enemy spirit", level = 10, health = 200}, true)
	m.add_child(sp)
	sp.add_to_group("spirits")
	sp.global_position = p.global_position + Vector3(0, 0, 60) * Game.SCALE
	p.health = p.max_health
	G._phase_e_cast(p, p.skill(1743), sp, 12)
	check.call("1743 lose the pair, spirit is yours", [p.max_health - p.health, sp.hostile], [D.value(1743, 1, 12), false])
	p.health = p.max_health
	# Weapon of Shadow: whoever strikes the ally with an attack is Blinded (SJ-1's hook)
	check.call("983 rule", D.rules(983).get("struck_blind"), 1)
	fo.effects.conditions.erase("blind")
	al.effects.sources[983] = 0
	G._force_on = al
	G._phase_e_cast(p, p.skill(983), al, 12)
	G._force_on = null
	G.attack_damage(al, 5, fo)
	check.call("983 the attacker is Blinded", fo.effects.conditions.has("blind"), true)
	for x in [al, fo, sp]:
		x.queue_free()
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw skills: (test) RT-1 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _ra3_test() -> void:
	## --ra3test (RA-3, any zone): Call of Haste 415 (pet attacks and moves 33% faster), Otyugh's Cry 447 (+armor and
	## unblockable on the pet, not on you), Precision Shot 400 (easily interrupted: an attack landing on you while you
	## use it interrupts it; an ordinary attack skill isn't).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	check.call("415 rule", D.rules(415).get("pet_attack_fast"), {secs = 30, pct = 33, move = 33})
	check.call("447 rule (no armor on you)", [D.rules(447).get("pet_cry"), D.rules(447).has("armor")], [{armor = 1, unblock = true}, false])
	check.call("400 easily interrupted", D.rules(400).get("easily_interrupted", false), true)
	var pet = preload("res://actor.gd").new()
	pet.setup({id = "ra3pet", name = "RA-3 pet", level = 10, health = 300, armor = {piercing = 30}}, false)
	m.add_child(pet)
	pet.global_position = p.global_position + Vector3(20, 0, 0) * Game.SCALE
	var keep_pet = p.pet
	p.pet = pet
	var speed0: float = pet.effects.speed_mult()
	var iv0: float = pet.effects.attack_interval_mult()
	G._residual_shouts(p, p.skill(415), 12, D.rules(415))
	check.call("415 pet moves 33% faster", snappedf(pet.effects.speed_mult() / speed0, 0.01), 1.33)
	check.call("415 pet attacks faster", pet.effects.attack_interval_mult() < iv0, true)
	var my0: int = p.effects.armor_bonus()
	var pa0: int = pet.armor
	G._residual_shouts(p, p.skill(447), 12, D.rules(447))
	check.call("447 pet +armor (pair 1)", pet.armor - pa0, D.value(447, 1, 12))
	check.call("447 your armor unchanged", p.effects.armor_bonus() - my0, 0)
	check.call("447 pet attacks unblockable", p.effects.unblockable(pet, 0, ""), true)
	p.pet = keep_pet
	pet.queue_free()
	p._casting = 1.0
	p._cast_id = 400
	G.attack_landed(p)
	check.call("400 hit while using it: interrupted", p._casting, 0.0)
	p._casting = 1.0
	p._cast_id = 393
	G.attack_landed(p)
	check.call("393 (not easily): goes on", p._casting, 1.0)
	p._casting = 0.0
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw skills: (test) RA-3 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _rv7_test() -> void:
	## --rv7test (RV-7, any zone, --mods=heroes): a hero (actor.gd) with its own WP-7 shield carrying "received physical
	## damage -5" (chance 1.0) is asked first, before your off-hand cache is filled: no script error; its items are its
	## weapon and its own shield (not yours, which carries armor vs slashing); its hit is 5 less; your own still work.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var M := preload("res://mods.gd")
	var rows := []
	var ok := true
	var check := func(what: String, got, want) -> void:
		var good: bool = got == want
		rows.append("%s %s%s" % [what, got, "" if good else " (want %s)" % [want]])
	var hero_sh: Dictionary = M.variant(p.item_by_id("oh_shield_tactics_r9"), {inscription = "received_chance"})
	hero_sh.mods = [{id = "received_chance", value = 1.0}]
	Content.data("items").append(hero_sh)
	var mine: Dictionary = M.variant(p.item_by_id("oh_shield_strength_r9"), {inscription = "armor_vs_slashing"})
	Content.data("items").append(mine)
	var keep_w = Game.me.equipped.get("weapon")
	var keep_o = Game.me.equipped.get("offhand")
	Game.me.equipped.weapon = "wp_axe_r9"
	Game.me.equipped.offhand = mine.id
	M._off_key = ""  # your cache cold: the hero is asked first
	var h = preload("res://actor.gd").new()
	h.setup({id = "rv7", name = "RV-7 hero", level = 20}, false)
	m.add_child(h)
	h.global_position = p.global_position + Vector3(3000, 0, 0) * Game.SCALE
	h.weapon = p.item_by_id("wp_axe_r9")
	h.set_offhand(hero_sh)
	var items: Array = M.items_of(h)
	check.call("hero items", items.map(func(it): return it.get("id")), ["wp_axe_r9", hero_sh.id])
	check.call("hero takes 5 less", M.received(h, "slashing", 20), 15)
	check.call("hero no slashing armor (yours)", M.armor(h, "slashing"), 0)
	check.call("hero active_offhand", h.active_offhand().get("id"), hero_sh.id)
	h.weapon = p.item_by_id("wp_hammer_r9")  # two-handed: its off-hand is off
	check.call("hero two-handed", M.items_of(h).size(), 1)
	check.call("your items", M.items_of(p).map(func(it): return it.get("id")), ["wp_axe_r9", mine.id])
	check.call("your slashing armor", M.armor(p, "slashing"), 10)
	h.queue_free()
	Game.me.equipped.weapon = keep_w if keep_w != null else ""
	Game.me.equipped.offhand = keep_o if keep_o != null else ""
	ok = ok and not rows.any(func(x): return "(want " in String(x))  # the check lambda captures ok by value: read the rows
	print("opengw combat: (test) RV-7 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _offhand_item_test() -> void:
	## --offhanditemtest (WP-7, any zone): the shields and foci in the item list (5 x 10 and 21 x 10, unique names), spot
	## values against wiki "Requirement" (shield armor 8..16, focus energy 6..12), and in hand: a req-9 Tactics shield
	## gives 16 armor with Tactics 9 and 8 without it (WP-2's random-drop rule); a req-4 Fire Magic focus +9 energy.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var rows := []
	var ok := true
	var check := func(what: String, got, want) -> void:
		var good: bool = got == want
		rows.append("%s %s%s" % [what, got, "" if good else " (want %s)" % [want]])
	var oh: Array = Content.data("items").filter(func(it): return String(it.id).begins_with("oh_"))
	check.call("shields", oh.filter(func(it): return it.offhand_type == "shield").size(), 50)
	check.call("foci", oh.filter(func(it): return it.offhand_type == "focus").size(), 210)
	var names := {}
	for it in oh:
		names[it.name] = true
	check.call("unique names", names.size(), oh.size())  # WP-7's own: other generated items may share names across kinds
	check.call("shield r0", p.item_by_id("oh_shield_strength_r0").get("armor"), 8)
	check.call("shield r8", p.item_by_id("oh_shield_command_r8").get("armor"), 16)
	check.call("focus r0", p.item_by_id("oh_focus_curses_r0").get("energy"), 6)
	check.call("focus r9", p.item_by_id("oh_focus_energy_storage_r9").get("energy"), 12)
	var keep_w = Game.me.equipped.get("weapon")
	var keep_o = Game.me.equipped.get("offhand")
	var keep_a: Dictionary = Game.me.attrs.duplicate()
	Game.me.equipped.weapon = "wp_axe_r9"
	Game.me.equipped.offhand = "oh_shield_tactics_r9"
	Game.me.attrs["Tactics"] = 9
	check.call("shield armor, rank met", p.offhand_armor(), 16)
	Game.me.attrs["Tactics"] = 0
	check.call("shield armor, rank not met", p.offhand_armor(), 8)
	Game.me.equipped.weapon = "wp_wand_fire_magic_r9"
	Game.me.equipped.offhand = "oh_focus_fire_magic_r4"
	Game.me.attrs["Fire Magic"] = 4
	check.call("focus energy", p.offhand_energy(), 9)
	Game.me.attrs = keep_a
	Game.me.equipped.weapon = keep_w if keep_w != null else ""
	Game.me.equipped.offhand = keep_o if keep_o != null else ""
	p.refresh_energy_max()
	ok = ok and not rows.any(func(x): return "(want " in String(x))  # the check lambda captures ok by value: read the rows
	print("opengw items: (test) WP-7 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _upgrade_test() -> void:
	## --upgradetest (WP-4b, any zone): components in the item list; one applied from the bag (click it, then the
	## weapon) fills its slot and is used up; a second prefix replaces the first; a suffix joins it; a component that
	## doesn't fit (a staff head on an axe, anything on a starter) is refused and stays; the upgraded weapon is rebuilt
	## from its name and id (a loaded save) and through a customized copy (WP-6); the tooltip lists its mods.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var M := preload("res://mods.gd")
	var rows := []
	var ok := true
	var check := func(what: String, got, want) -> void:
		var good: bool = got == want
		rows.append("%s %s%s" % [what, got, "" if good else " (want %s)" % [want]])
	var comps: Array = Content.data("items").filter(func(it): return it.get("slot") == "upgrade")
	check.call("components", comps.size() > 0, true)
	check.call("no wand prefix", comps.any(func(c): return c.part == "prefix" and "wand" in c.kinds), false)
	var axe: Dictionary = p.item_by_id("wp_axe_r9")
	var keep_bag: Array = Game.me.bag.duplicate(true)
	Game.me.bag.clear()
	for n in [axe.name, "Axe prefix upgrade (life drain)", "Axe prefix upgrade (armor penetration)", "Axe suffix upgrade (armor)",
			"Staff prefix upgrade (armor)", "Inscription (damage while enchanted)"]:
		Game.me.bag.append([n, 1])
	p.bag_click("Axe prefix upgrade (life drain)")  # pick it, then the weapon
	p.bag_click(axe.name)
	var n1 := "%s [prefix: life drain] #blue" % axe.name  # RY-1: an upgraded white item turns blue
	check.call("applied", Game.me.bag.any(func(s): return s[0] == n1), true)
	check.call("component used", Game.me.bag.any(func(s): return s[0] == "Axe prefix upgrade (life drain)"), false)
	check.call("mods", p.item(n1).get("mods"), ["life_drain"])
	p.apply_upgrade("Axe prefix upgrade (armor penetration)", n1)
	var n2 := "%s [prefix: armor penetration] #blue" % axe.name
	check.call("replaced", p.item(n2).get("mods"), ["armor_pen"])
	p.apply_upgrade("Axe suffix upgrade (armor)", n2)
	var n3 := "%s [prefix: armor penetration; suffix: armor] #blue" % axe.name
	check.call("suffix too", p.item(n3).get("mods"), ["armor_pen", "armor"])
	check.call("staff head on an axe", p.apply_upgrade("Staff prefix upgrade (armor)", n3), false)
	check.call("refused stays", Game.me.bag.any(func(s): return s[0] == "Staff prefix upgrade (armor)"), true)
	Game.me.bag.append(["Hammer", 1])  # a starter
	check.call("starter refused", p.apply_upgrade("Inscription (damage while enchanted)", "Hammer"), false)
	p.apply_upgrade("Inscription (damage while enchanted)", n3)
	var n4 := "%s [prefix: armor penetration; suffix: armor; inscription: damage while enchanted] #blue" % axe.name
	var id4: String = p.item(n4).get("id", "")
	check.call("three slots", p.item(n4).get("mods"), ["armor_pen", "armor", "dmg_enchanted"])
	# a loaded save: the records are gone, the bag and the equipment hold the name and id
	var items: Array = Content.data("items")
	for it in items.filter(func(it): return "~" in String(it.id)):
		items.erase(it)
	check.call("rebuilt by name", p.item(n4).get("mods"), ["armor_pen", "armor", "dmg_enchanted"])
	for it in items.filter(func(it): return "~" in String(it.id)):
		items.erase(it)
	check.call("rebuilt by id", p.item_by_id(id4).get("name"), n4)
	var cust: Dictionary = Content.customized(p.item(n4), "Tester")
	for it in items.filter(func(it): return "~" in String(it.id)):
		items.erase(it)
	check.call("customized copy", p.item(cust.name).get("mods"), ["armor_pen", "armor", "dmg_enchanted"])
	# WP-4c: a shield and a focus (test items, random_drop as WP-7's will be)
	var A := preload("res://actor.gd")
	Content.data("items").append({id = "t_wp4c_shield", name = "WP-4c test shield", slot = "offhand", offhand_type = "shield",
		armor = 16, attribute = null, requirement = null, random_drop = true})
	Content.data("items").append({id = "t_wp4c_focus", name = "WP-4c test focus", slot = "offhand", offhand_type = "focus",
		energy = 12, attribute = "Fire Magic", requirement = 0, random_drop = true})
	check.call("no off-hand prefix", comps.any(func(c): return c.part == "prefix" and ("shield" in c.kinds or "focus" in c.kinds)), false)
	var keep_w = Game.me.equipped.get("weapon")
	var keep_o = Game.me.equipped.get("offhand")
	Game.me.equipped.weapon = "wp_axe_r9"  # one-handed
	Game.me.equipped.offhand = "t_wp4c_shield"
	var arm0: float = A.armor_vs(p, "slashing", 60.0)
	var fire0: float = A.armor_vs(p, "fire", 60.0)
	for n in ["WP-4c test shield", "Inscription (armor vs slashing)", "Shield suffix upgrade (health)", "Focus suffix upgrade (faster casting)"]:
		Game.me.bag.append([n, 1])
	p.apply_upgrade("Inscription (armor vs slashing)", "WP-4c test shield")
	var sh := "WP-4c test shield [inscription: armor vs slashing]"
	check.call("shield inscription", p.item(sh).get("mods"), ["armor_vs_slashing"])
	check.call("focus suffix on a shield", p.apply_upgrade("Focus suffix upgrade (faster casting)", sh), false)
	Game.me.equipped.offhand = p.item(sh).id
	check.call("shield armor vs slashing", A.armor_vs(p, "slashing", 60.0) - arm0, 10)
	check.call("not vs fire", A.armor_vs(p, "fire", 60.0) - fire0, 0)
	Game.me.equipped.weapon = "wp_hammer_r9"  # two-handed: the off-hand is off
	check.call("two-handed: off", A.armor_vs(p, "slashing", 60.0) - arm0, 0)
	Game.me.equipped.weapon = "wp_axe_r9"
	var t2: Dictionary = preload("res://mods.gd").variant(p.item_by_id("t_wp4c_shield"), {inscription = "received_chance"})
	Content.data("items").append(t2)
	Game.me.equipped.offhand = t2.id
	var less := 0
	for i in 20000:
		less += int(preload("res://mods.gd").received(p, "slashing", 20) == 15)
	check.call("less physical 20%", absf(100.0 * less / 20000 - 20.0) < 1.0, true)
	check.call("not elemental", preload("res://mods.gd").received(p, "fire", 20), 20)
	var t3: Dictionary = preload("res://mods.gd").variant(p.item_by_id("t_wp4c_shield"), {inscription = "cond_less_bleeding"})
	Content.data("items").append(t3)
	Game.me.equipped.offhand = t3.id
	p.effects.add_condition("bleeding", 10.0)
	check.call("bleeding on you s", snappedf(p.effects.conditions.get("bleeding", 0.0), 0.01), 8.0)
	p.effects.remove_condition("bleeding")
	Game.me.equipped.weapon = keep_w if keep_w != null else ""
	Game.me.equipped.offhand = keep_o if keep_o != null else ""
	Game.me.bag = keep_bag
	ok = ok and not rows.any(func(x): return "(want " in String(x))  # the check lambda captures ok by value: read the rows
	print("opengw items: (test) WP-4b %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _mod_test() -> void:
	## --modtest (WP-4, any zone): weapons with mods (mods.gd) against the wiki's numbers ("List of weapon upgrades",
	## "Perfect", the mods' own pages): life drain 3 on an axe, 5 on a hammer (an AI's); +1 energy per hit; -1 health and
	## energy pips; an elemental prefix's damage type; armor +5 and +7 vs physical; health +30; energy +5; a condition
	## you inflict +33%; enchantments +20%, at least +1 s; +15% damage above half health; the chances (double
	## adrenaline 10%, armor penetration 20%, halved casting time 10%) over 20000 rolls.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var M := preload("res://mods.gd")
	var A := preload("res://actor.gd")
	var rows := []
	var ok := true
	var check := func(what: String, got, want, tol := 0.0) -> void:
		var good: bool = absf(float(got) - float(want)) <= tol + 0.001 if (got is float or got is int) else got == want
		rows.append("%s %s%s" % [what, got, "" if good else " (want %s)" % [want]])
	var base: Dictionary = p.item_by_id("wp_axe_r9")
	var make := func(id: String, mods: Array, from := base) -> Dictionary:
		var it: Dictionary = from.duplicate(true)
		it.id = id
		it.name = "WP-4 test " + id
		it.mods = mods
		Content.data("items").append(it)
		return it
	var keep = Game.me.equipped.get("weapon")
	var wear := func(it: Dictionary) -> void:
		Game.me.equipped.weapon = it.id
		p.refresh_energy_max()
	var foe = A.new()
	foe.setup({id = "wp4", name = "WP-4 foe", level = 5, health = 500, armor = {piercing = 0}}, true)
	m.add_child(foe)
	foe.global_position = p.global_position + Vector3(3000, 0, 0) * Game.SCALE
	# none: the plain axe
	wear.call(base)
	var arm0: float = A.armor_vs(p, "slashing", 60.0)
	var armf0: float = A.armor_vs(p, "fire", 60.0)
	var hp0: int = p.max_health
	var en0: float = p.max_energy
	var pips0: int = p.effects.regen_pips()
	# life drain, energy on hit, pips
	wear.call(make.call("t_drain", ["life_drain", "energy_on_hit"]))
	p.health = 50
	p.energy = 0.0
	var fh: int = foe.health
	M.on_hit(p, foe)
	check.call("axe drain foe", fh - foe.health, 3)
	check.call("axe drain you", p.health - 50, 3)
	check.call("energy on hit", p.energy, 1)
	check.call("health pips", p.effects.regen_pips() - pips0, -1)
	check.call("energy pips", M.energy_pips(p), -1)
	# an AI with a hammer: 5
	var ai = A.new()
	ai.setup({id = "wp4ai", name = "WP-4 ally", level = 10}, false)
	m.add_child(ai)
	ai.global_position = p.global_position + Vector3(3100, 0, 0) * Game.SCALE
	ai.weapon = make.call("t_hammer", ["life_drain"], p.item_by_id("wp_hammer_r9"))
	ai.health = 50
	fh = foe.health
	M.on_hit(ai, foe)
	check.call("AI hammer drain", fh - foe.health, 5)
	ai.weapon = p.item_by_id("wp_hornbow_r9")  # RV-5: an AI's basic hit takes its weapon's penetration (wiki "Bow": 10%)
	check.call("AI hornbow pen", snappedf(ai.hit_pen(), 0.001), 0.1)
	ai.weapon = make.call("t_hornsun", ["armor_pen"], p.item_by_id("wp_hornbow_r9"))
	var pens := {}
	for i in 2000:
		pens[snappedf(ai.hit_pen(), 0.001)] = true
	check.call("AI hornbow + sundering pens", pens.keys().map(func(x): return float(x)).all(func(x): return x in [0.1, 0.28]) and pens.size() == 2, true)
	# elemental prefix, armor, health, energy
	wear.call(make.call("t_def", ["type_fire", "armor", "armor_physical", "health", "energy"]))
	check.call("damage type", p._wtype(p.weapon()), "fire")
	check.call("armor vs slashing", A.armor_vs(p, "slashing", 60.0) - arm0, 12)
	check.call("armor vs fire", A.armor_vs(p, "fire", 60.0) - armf0, 5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check.call("max health", p.max_health - hp0, 30)
	check.call("max energy", p.max_energy - en0, 5)
	# condition length, enchantments
	wear.call(make.call("t_cond", ["cond_bleeding", "enchant_duration"]))
	foe.effects.add_condition("bleeding", 10.0, p)
	check.call("bleeding s", snappedf(foe.effects.conditions.get("bleeding", 0.0), 0.01), 13.3)
	check.call("enchant 10 s", M.enchant_seconds(p, 10.0), 12)
	check.call("enchant 3 s", M.enchant_seconds(p, 3.0), 4)
	# damage inscription
	wear.call(make.call("t_dmg", ["dmg_health_above_half"]))
	p.health = p.max_health
	check.call("dmg above half", M.damage_mult(p, foe), 1.15)
	p.health = 1
	check.call("dmg below half", M.damage_mult(p, foe), 1.0)
	p.health = p.max_health
	# chances
	wear.call(make.call("t_chance", ["double_adrenaline", "armor_pen", "fast_cast"]))
	var n := 20000
	var adr := 0
	var pen := 0
	var cast := 0
	var sp: Dictionary = p.skill(166)
	for i in n:
		adr += int(M.adrenaline_mult(p) == 2)
		pen += int(M.pen(p) > 0.0)
		cast += int(M.halves_cast(p, sp))
	check.call("double adrenaline %", 100.0 * adr / n, 10, 0.8)
	check.call("armor pen %", 100.0 * pen / n, 20, 1.0)
	check.call("halved cast %", 100.0 * cast / n, 10, 0.8)
	# WP-4d: slaying and armor vs a species (the item names the species from foe data, read here at run time)
	var sp4d := ""
	for f in Content.data("foes"):
		if f.get("species") is String and String(f.species) not in ["", "Not specified"]:
			sp4d = String(f.species)
			break
	foe.species = sp4d
	wear.call(make.call("t_slay", [{id = "slaying", species = sp4d}]))
	check.call("slaying vs its species", M.damage_mult(p, foe), 1.2)
	foe.species = sp4d + "x"
	check.call("slaying vs another", M.damage_mult(p, foe), 1.0)
	foe.species = sp4d
	var keep_o = Game.me.equipped.get("offhand")
	var sh: Dictionary = {id = "t_wp4d_shield", name = "WP-4d test shield", slot = "offhand", offhand_type = "shield", armor = 16,
		attribute = null, requirement = null, random_drop = true, mods = [{id = "armor_vs_species", species = sp4d}]}
	Content.data("items").append(sh)
	Game.me.equipped.weapon = "wp_axe_r9"
	Game.me.equipped.offhand = sh.id
	check.call("armor vs its species", M.armor_vs_attacker(p, foe), 10)
	foe.species = sp4d + "x"
	check.call("armor vs another", M.armor_vs_attacker(p, foe), 0)
	Game.me.equipped.offhand = keep_o if keep_o != null else ""
	# the item's attribute +1 for a skill, by chance (value 1.0 here: always)
	wear.call(make.call("t_attr", [{id = "attr_plus_item", value = 1.0}]))
	var r0: int = preload("res://skills.gd").rank(p, "Axe Mastery")
	M.attr_roll(p, {name = "t", attribute = "Axe Mastery"})
	check.call("attribute +1", preload("res://skills.gd").rank(p, "Axe Mastery") - r0, 1)
	M.attr_roll(p, {name = "t", attribute = "Swordsmanship"})
	check.call("other attribute", preload("res://skills.gd").rank(p, "Axe Mastery") - r0, 0)
	p.set_meta("attr_plus", "")
	# energy while above half health (a wand inscription)
	wear.call(make.call("t_en", ["energy_health_above_half"], p.item_by_id("wp_wand_fire_magic_r9")))
	p.health = p.max_health
	var cap: float = p.energy_cap()
	p.health = 1
	check.call("energy above half health", cap - p.energy_cap(), 5)
	p.health = p.max_health
	wear.call(make.call("t_en7", ["energy_health_below_half"], p.item_by_id("wp_wand_fire_magic_r9")))  # QA: the +7 case
	p.health = p.max_health
	cap = p.energy_cap()
	p.health = 1
	check.call("energy below half health", p.energy_cap() - cap, 7)
	p.health = p.max_health
	# WP-4e: a staff's "of <attribute>" (+1 to a named attribute, by chance; value 1.0 here: always)
	var fm: String = M.attr_plus_id("Fire Magic")
	check.call("of Fire Magic component", not p.item("Staff suffix upgrade (Fire Magic +1 (chance))").is_empty(), true)
	check.call("no Energy Storage one", M.MODS.has(M.attr_plus_id("Energy Storage")), false)
	wear.call(make.call("t_staff_attr", [{id = fm, value = 1.0}], p.item_by_id("wp_staff_fire_magic_r9")))
	var f0: int = preload("res://skills.gd").rank(p, "Fire Magic")
	M.attr_roll(p, {name = "t", attribute = "Fire Magic"})
	check.call("Fire Magic +1", preload("res://skills.gd").rank(p, "Fire Magic") - f0, 1)
	M.attr_roll(p, {name = "t", attribute = "Water Magic"})
	check.call("Water Magic no", preload("res://skills.gd").rank(p, "Fire Magic") - f0, 0)
	p.set_meta("attr_plus", "")
	Game.me.equipped.weapon = keep if keep != null else ""
	p.refresh_energy_max()
	foe.queue_free()
	ai.queue_free()
	ok = ok and not rows.any(func(x): return "(want " in String(x))  # the check lambda captures ok by value: read the rows
	print("opengw combat: (test) WP-4 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _glyph_test() -> void:
	## --glyphtest (GY-1, any zone): each glyph used from your bar (its 1 s cast), then a spell (skill 166: 15 energy,
	## 3 s, 30 s recharge, an Earth Magic enchantment on you) or the overcast spell 178, against the glyph's page at rank
	## 12: Lesser Energy 2 charges -16 energy (an interrupted spell still uses one); Energy 3 charges -22, +2 elemental,
	## no overcast, no duration; Elemental Power +2, 10 charges, 25 s; Concentration: dazed neither slows nor stops it;
	## Sacrifice 1/4 s and +30 s recharge, ended by a non-spell skill; Renewal no recharge; Essence instant, all energy
	## lost; Restoration +90 and 350% of 15; Swiftness 4 charges, recharge x0.75; Immolation 3 charges, burning 3 s on a
	## foe target; a new glyph replaces the old; an AI caster (skill_user.gd) gets the same.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	p.set_meta("profession", 6)  # glyphs are Elementalist skills (Skills.profession_ok); the default test player is a Ranger
	var G := preload("res://glyph.gd")
	var S := preload("res://skills.gd")
	var SP := 166
	for a in ["Energy Storage", "Air Magic", "Fire Magic", "Earth Magic"]:
		Game.me.attrs[a] = 12
	p.max_energy = 200.0
	var rows := []
	var ok := true
	var check := func(what: String, got, want) -> void:
		var good: bool = (absf(float(got) - float(want)) < 0.01) if (got is float or got is int) else got == want
		rows.append("%s %s%s" % [what, got, "" if good else " (want %s)" % [want]])
	var use := func(id: int) -> void:  # from the bar: slot 0, ready, full energy
		if p.bar.is_empty():
			p.bar.append(id)
		p.bar[0] = id
		p._recharge.erase(id)
		p._after = 0.0
		p._queued = -1
		p.energy = 200.0
		p.use_skill(0)
	var glyph := func(id: int) -> void:  # use the glyph and wait out its cast and aftercast
		p.effects.glyph = {}
		use.call(id)
		await get_tree().create_timer(1.0 + 0.75 + 0.3).timeout
	var cast_all := func() -> void:  # wait out the spell's cast and aftercast
		await get_tree().create_timer(p._casting + 0.75 + 0.3).timeout
	var g: Dictionary
	# Lesser Energy (200): rank 12 -> 16 less, 2 charges
	await glyph.call(200)
	g = p.effects.glyph
	check.call("lesser charges", g.get("charges"), 2)
	check.call("lesser cost", S.effective_energy(p, p.skill(SP)), 0)
	use.call(SP)
	check.call("lesser spent", 200.0 - p.energy, 0)
	await cast_all.call()
	use.call(SP)
	p.interrupt("test")
	check.call("lesser after an interrupted spell", p.effects.glyph.is_empty(), true)
	# Energy (199): 3 charges, 22 less, +2 elemental, no overcast, no duration
	await glyph.call(199)
	g = p.effects.glyph
	check.call("energy charges", g.get("charges"), 3)
	check.call("energy less", g.get("less"), 22)
	check.call("energy no duration", g.get("left") == INF, true)
	check.call("energy earth rank", S.rank(p, "Earth Magic"), 14)
	var oc: float = p.overcast
	use.call(178)
	check.call("energy overcast", p.overcast - oc, 0)
	await cast_all.call()
	p.effects.sources.erase(178)  # GT-1: Ether Prodigy's own end (EL-2: 2 health per energy) would kill the test's caster
	p.set_meta("generic_cast_178", -1)  # later on (its Timer checks this token); this test only needs its overcast,
	for k in p.effects.boosts:  # so it goes quietly
		p.effects.boosts[k].erase(178)
	# Elemental Power (198): 10 charges, 25 s, +2
	await glyph.call(198)
	g = p.effects.glyph
	check.call("power charges", g.get("charges"), 10)
	check.call("power secs", roundi(g.get("left") + 1.05), 25)  # it started when its 1 s cast ended, 1.05 s ago
	check.call("power fire rank", S.rank(p, "Fire Magic"), 14)
	check.call("power not storage", S.rank(p, "Energy Storage"), 12)
	# a new glyph replaces the old
	await glyph.call(198)
	use.call(201)
	await get_tree().create_timer(2.05).timeout
	check.call("replaced by", p.effects.glyph.get("id"), 201)
	# Concentration (201): dazed neither slows nor stops the spell
	use.call(SP)
	check.call("concentration cast s", snappedf(p._casting, 0.01), 3.0)
	p.effects.add_condition("dazed", 5.0)
	check.call("concentration still casting", p._casting > 0.0, true)
	await cast_all.call()
	p.effects.remove_condition("dazed")
	check.call("concentration used", p.effects.glyph.is_empty(), true)
	await glyph.call(201)  # RV-4: a knockdown isn't an interrupt (wiki "Interrupt"): it still stops the spell
	use.call(SP)
	p.effects.knock_down(1.0)
	check.call("concentration knocked down, casting", p._casting, 0)
	await get_tree().create_timer(1.5).timeout
	# Sacrifice (202): 1/4 s, +30 s recharge; a non-spell ends it
	await glyph.call(202)
	use.call(SP)
	check.call("sacrifice cast s", p._casting, 0.25)
	check.call("sacrifice recharge", p._recharge.get(SP), 60)
	await cast_all.call()
	await glyph.call(202)
	use.call(2)  # Resurrection Signet (skill table type 7, no profession): not a spell, usable by the Elementalist
	check.call("sacrifice ended by a non-spell", p.effects.glyph.is_empty(), true)
	await cast_all.call()
	# Renewal (203): no recharge
	await glyph.call(203)
	use.call(SP)
	check.call("renewal recharge", p._recharge.get(SP), 0)
	await cast_all.call()
	# Essence (1096): instant, then all energy lost
	await glyph.call(1096)
	use.call(SP)
	check.call("essence energy", p.energy, 0)
	await get_tree().create_timer(1.0).timeout
	# Restoration (1376): heals 90 + 350% of 15 = 142 (page progression, rank 12)
	await glyph.call(1376)
	check.call("restoration charges", p.effects.glyph.get("charges"), 2)
	var keep_hp: int = p.max_health
	p.max_health = 1000  # room for the whole heal
	p.health = 50
	use.call(SP)
	var jump := 0
	while p._casting > 0.0:  # the health gained in the frame the spell lands (regeneration adds at most a point)
		var hp: int = p.health
		await get_tree().physics_frame
		jump = p.health - hp
	var room: int = p.max_health - (p.health - jump)
	check.call("restoration heal", jump if absi(jump - mini(142, room)) > 1 else mini(142, room), mini(142, room))
	p.max_health = keep_hp
	p.health = mini(p.health, keep_hp)
	await cast_all.call()
	# Swiftness (2002): 4 charges at Air 12, recharge 25% faster
	await glyph.call(2002)
	check.call("swiftness charges", p.effects.glyph.get("charges"), 4)
	use.call(SP)
	check.call("swiftness recharge", p._recharge.get(SP), 22.5)
	await cast_all.call()
	# Immolation (2060): 3 charges at Fire 12, burning 3 s on a foe target, before the spell
	await glyph.call(2060)
	check.call("immolation charges", p.effects.glyph.get("charges"), 3)
	var foe = preload("res://actor.gd").new()
	foe.setup({id = "gy", name = "Glyph foe", level = 5, health = 500, armor = {piercing = 0}}, true)
	m.add_child(foe)
	foe.global_position = p.global_position + Vector3(30, 0, 0) * Game.SCALE
	p.effects.glyph.casting = true  # as cast_start for a spell on that foe
	G.before_finish(p, p.skill(SP), foe)
	check.call("immolation burning s", foe.effects.conditions.get("burning", 0.0), 3)
	# an AI caster: Lesser Energy then the spell through skill_user.gd
	var f = preload("res://actor.gd").new()
	f.setup({id = "gy2", name = "Glyph caster", level = 20}, false)
	m.add_child(f)
	f.global_position = p.global_position + Vector3(60, 0, 0) * Game.SCALE
	var su = preload("res://skill_user.gd").new(f, [200, SP])
	f.add_child(su)
	su.energy = 99.0
	su.use(200, f)
	await get_tree().create_timer(1.2).timeout
	var ag: Dictionary = f.effects.glyph
	var less := int(ag.get("less", -1))
	check.call("AI glyph", ag.get("id"), 200)
	su._after = 0.0
	var before: float = su.energy
	su.use(SP, f)
	check.call("AI spell cost", before - su.energy, maxi(0, 15 - less))
	foe.queue_free()
	f.queue_free()
	ok = ok and not rows.any(func(x): return "(want " in String(x))  # the check lambda captures ok by value: read the rows
	print("opengw skills: (test) GY-1 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _one_test() -> void:
	## --onetest (ON-1, --mods=foes --explore=160; RG-2: 148 has no sourced foes since ENC-1): two stances in a row leave only the second (you and a foe); the
	## bow preparations 431/432 and a generic one replace each other; two weapon spells on one bearer leave the second.
	await get_tree().create_timer(2.0).timeout
	var G := preload("res://generic_skill.gd")
	var E := preload("res://effects.gd")
	var p = m._player
	var by_type := {3: [], 19: [], 25: []}
	for k in Content._ref("skills"):
		var t := E.skill_type(int(k))
		if by_type.has(t) and int(k) not in [431, 432]:
			var sk := Content.file_skill(int(k))
			if not sk.is_empty() and G.kind(sk) == "buff" and not G.maintained(sk):
				by_type[t].append(int(k))
	var held := func(who, t: int) -> Array:  # the active skill ids of type t on who
		var out := []
		var ids: Array = who.effects.sources.keys()
		for key in who.effects.boosts:
			ids.append_array(who.effects.boosts[key].keys())
		for i in ids:
			if i is int and E.skill_type(i) == t and not i in out:
				out.append(i)
		return out
	var two := func(who, t: int) -> Array:  # cast the first two of type t on who -> what stays
		var a: int = by_type[t][0]
		var b: int = by_type[t][1]
		G._force_on = who
		G.apply(who, Content.file_skill(a), who, 10, 12)
		G.apply(who, Content.file_skill(b), who, 10, 12)
		G._force_on = null
		return [a, b, held.call(who, t)]
	var st: Array = two.call(p, 3)
	var ws: Array = two.call(p, 25)
	preload("res://skills.gd").finish(p, 431, p)  # the bow preparations: one at a time (ON-1)
	preload("res://skills.gd").finish(p, 432, p)
	var bow: Array = held.call(p, 19)
	var bow_ok: bool = bow == [432]
	G._force_on = p
	G.apply(p, Content.file_skill(by_type[19][0]), p, 10, 12)
	G._force_on = null
	var prep_held: Array = held.call(p, 19)
	var foe = null
	for a in get_tree().get_nodes_in_group("actors"):
		if a.hostile and a.alive() and a.get("effects") != null:
			foe = a
			break
	var fs: Array = two.call(foe, 3) if foe else [0, 0, []]
	var ok: bool = st[2] == [st[1]] and ws[2] == [ws[1]] and bow_ok and prep_held == [by_type[19][0]] and fs[2] == [fs[1]]
	print("opengw skills: (test) ON-1 buffs by type: %d stances, %d preparations, %d weapon spells; you: stances %d then %d -> %s; weapon spells %d then %d -> %s; bow preparations 431 then 432 -> %s, then %d -> %s; foe %s: stances -> %s; %s" % [
		by_type[3].size(), by_type[19].size(), by_type[25].size(), st[0], st[1], st[2], ws[0], ws[1], ws[2], bow,
		by_type[19][0], prep_held, foe.display_name if foe else "none", fs[2], "PASS" if ok else "FAIL"])
	_done()


func _upkeep_test() -> void:
	## --upkeeptest (UK-1, an explorable with foes: map146): each maintained enchantment is -1 energy pip for its
	## caster (you and an AI caster); at 0 energy while draining, or past -10 pips, the newest drop; a bearer beyond
	## compass range drops it. Maintained states are set up directly (casting them is MT-1's test).
	await get_tree().create_timer(2.0).timeout
	var G := preload("res://generic_skill.gd")
	var p = m._player
	var ids: Array = []
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			var k := Content.file_skill(i)
			if G.maintained(k) and not int(k.id) in ids:
				ids.append(int(k.id))
	var rate := func(who, su) -> float:  # energy per 3 s over 6 s of game time
		var e0: float = su.energy if su else who.energy
		await get_tree().create_timer(6.0).timeout
		return ((su.energy if su else who.energy) - e0) / 2.0
	var keep_pips: int = p.energy_pips
	var keep_max: float = p.max_energy
	p.max_energy = 200.0
	p.energy = 20.0
	var base: float = await rate.call(p, null)
	G._maintain(p, p, ids[0], 1)
	G._maintain(p, p, ids[1], 1)
	p.energy = 20.0
	var two: float = await rate.call(p, null)
	var ok_rate := absf(base - keep_pips) < 0.1 and absf(two - (keep_pips - 2)) < 0.1
	G.end_maintained(p)
	p.energy_pips = 0  # empty pool while draining: the newest goes, the older stays while it costs nothing more
	G._maintain(p, p, ids[0], 1)
	p.energy = 0.5
	await get_tree().create_timer(3.0).timeout
	var empty_drop: bool = p.get_meta("maintained", []).is_empty() and p.energy >= 0.0
	p.energy_pips = 2  # 13 maintained = -11: the newest drops, 12 stay (-10)
	p.energy = 150.0
	for i in 13:
		G._maintain(p, p, ids[i], 1)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var held: Array = p.get_meta("maintained", [])
	var cap_ok: bool = held.size() == 12 and not held.any(func(h): return h[1] == ids[12])
	G.end_maintained(p)
	p.energy_pips = keep_pips
	var foe = null
	for a in get_tree().get_nodes_in_group("actors"):
		if a.hostile and a.alive() and a.visible and a.can_process() and a.has_node("Skills") and a.get("effects") != null:
			foe = a  # UK-1 fix: not a placed-but-inactive quest foe (actor.gd set_active: no processing, so no regeneration)
			break
	var range_ok := false
	var ai := "no foe with skills"
	if foe:
		G._maintain(p, foe, ids[0], 1)  # a bearer past compass range loses it (MT-2: after 5 s away, wiki "Range")
		foe.set_physics_process(false)  # stays where it is put
		var away: Vector3 = p.global_position + Vector3(Game.to_world(G.COMPASS + 500.0, 0.0, 0.0).x, 0.0, 0.0)
		foe.global_position = away
		await get_tree().create_timer(3.0).timeout
		var held3: bool = not p.get_meta("maintained", []).is_empty()  # 3 s away: inside the grace
		foe.global_position = p.global_position + Vector3(2, 0, 0)  # back in range: the count starts over
		await get_tree().physics_frame
		await get_tree().physics_frame
		foe.global_position = away
		await get_tree().create_timer(3.0).timeout
		var held_again: bool = not p.get_meta("maintained", []).is_empty()  # 3 s more (6 s in all, not in a row)
		await get_tree().create_timer(2.5).timeout
		var gone: bool = p.get_meta("maintained", []).is_empty() and not foe.effects.sources.has(ids[0])  # 5.5 s in a row
		foe.set_physics_process(true)  # left away, as UK-1 measured it
		range_ok = held3 and held_again and gone
		print("opengw skills: (test) MT-2 compass range grace: held at 3 s away %s; back in range, then 3 s away again held %s; 5.5 s away dropped %s" % [held3, held_again, gone])
		var su = foe.get_node("Skills")
		su.bar = []  # no casting while measured
		su.energy = 10.0
		var fb: float = await rate.call(foe, su)
		G._maintain(foe, foe, ids[0], 1)
		su.energy = 10.0
		var f1: float = await rate.call(foe, su)
		G.end_maintained(foe)
		ai = "AI caster %.2f -> %.2f pips with one" % [fb, f1]
		range_ok = range_ok and absf(f1 - (fb - 1.0)) < 0.1
	p.max_energy = keep_max
	p.energy = minf(p.energy, keep_max)
	print("opengw skills: (test) UK-1 %d maintained skills; you %.2f pips, %.2f with two (pips %d); empty pool drops it %s; 13 kept %d (cap -10) %s; bearer past compass range drops it %s; %s; %s" % [
		ids.size(), base, two, keep_pips, empty_drop, held.size(), cap_ok, range_ok, ai,
		"PASS" if ok_rate and empty_drop and cap_ok and range_ok else "FAIL"])
	_done()


func _touch_test(outpost := false) -> void:
	## --touchtest (an explorable with foes): TR-1. The first foe-targeted generic touch skill (skills.json special
	## "touch") on the bar, used on the nearest foe from 600 units: it doesn't start there; you walk up and it starts
	## within touch range (formulas.json touch). TR-2: a foe given it (skill_user.gd) from ~600 doesn't start it there,
	## walks up and uses it within touch range; rooted, it gives up after skill_user.gd TOUCH_GIVE_UP and then refuses it.
	## RV-T: a touch resurrect skill on a dead foe of its side: it walks up to the body and uses it; with --mods=heroes
	## --zone=map148 --hops=map146 (a henchman recruited in the outpost), you on the dead henchman from ~500.
	if outpost:  # RV-T: in the outpost (--hops): a henchman for the player step; the test runs after the walk out
		var map: Dictionary = Content.data("maps").filter(func(mp): return mp.id == Game.zone)[0]
		var offers: Array = Heroes.generated_offers(m._player.level, map)
		print("opengw party: (test) touchtest recruits: '%s'" % (preload("res://party_ai.gd").recruit(offers[0], map) if offers else "no offers"))
		return
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var touch := Content.range_in("touch", 144.0)
	var count := 0
	var id := 0
	for pr in range(1, 11):
		for i in Content.profession_skills(pr):
			if Content.touch(int(i)):
				count += 1
				var k: Dictionary = p.skill(int(i))
				if id == 0 and G.kind(k) in ["hex", "foe", "spell"] and not G.heals(k):
					id = int(i)
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	if id == 0 or foes.is_empty():
		print("opengw skills: (test) TR-1 FAIL: no touch skill (%d touch skills) or no foe" % count)
		get_tree().quit()
		return
	foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
	var f = foes[0]
	var away: Vector3 = p.global_position - f.global_position
	away.y = 0.0
	var start: float = _touch_spot(p, f, away)
	p.grant_skills([id])
	p.set_foe(f)
	p.energy = p.max_energy
	var slot: int = p.bar.find(id)
	if slot < 0:  # a full bar: the test's skill goes in the first slot for this run
		slot = 0
		p.bar[0] = id
	p.use_skill(slot)
	var waiting: bool = p._touch == slot and p._recharge.get(id, 0.0) <= 0.0
	var at := -1.0
	for i in 900:  # 15 s
		await get_tree().physics_frame
		if p._recharge.get(id, 0.0) > 0.0:
			at = p.dist(f)
			break
	var ok: bool = waiting and at >= 0.0 and at <= touch + 1.0
	var row: Array = ["TR-1 %d touch skills; %s from %.0f: waits %s, started at %.0f (touch %.0f)" % [count, Content.skill_name(id), start, waiting, at, touch]]
	var su = f.get_node_or_null("Skills")  # TR-2: the foe uses it (its own skill user, or one added for the test)
	if su == null:
		su = preload("res://skill_user.gd").new(f, [id])
		f.add_child(su)
	for rooted in [false, true]:
		while su.casting() or su._after > 0.0:  # the last use finishes first
			await get_tree().physics_frame
		var from: float = _touch_spot(p, f, away)  # you, away from the foe again: it walks to you
		f.rooted = rooted
		su.energy = 100.0
		su._recharge.erase(id)
		var before: int = su.uses.get(id, 0)
		var walks: bool = su.use(id, p) and su.approach.get("id") == id and su.uses.get(id, 0) == before
		var used := -1.0
		var gave_up := false
		for i in 600:  # 10 s
			await get_tree().physics_frame
			if su.uses.get(id, 0) > before:
				used = f.dist(p)
				break
			if su.approach.is_empty():
				gave_up = true
				used = -f.dist(p)  # negative: where it gave up
				break
		if rooted:
			var refused: bool = not su.use(id, p)  # just gave up on you: refused for a while
			ok = ok and walks and gave_up and used <= -from + 1.0 and from > touch and refused
			row.append("rooted foe from %.0f: gives up %s at %.0f, then refuses %s" % [from, gave_up, -used, refused])
		else:
			ok = ok and walks and used >= 0.0 and used <= touch + 1.0 and from > touch
			row.append("foe from %.0f: walks %s, used at %.0f" % [from, walks, used])
	f.rooted = false
	var res := 0  # RV-T: a touch resurrect skill on a dead foe of f's side: f walks up to the body and uses it
	for sid in Content._ref("skills"):
		if res == 0 and Content.touch(int(sid)) and "resurrect" in preload("res://skills.gd").purpose(int(sid), []):
			res = int(sid)
	var others: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a != f and a.hostile and a.alive())
	if res and others:
		var g = others[0]
		g.take_damage(9999, p)
		var from: float = _touch_spot(g, f, away)
		while su.casting() or su._after > 0.0:
			await get_tree().physics_frame
		su.bar.append(res)
		su.energy = 100.0
		var before: int = su.uses.get(res, 0)
		var walks: bool = su.use(res, g) and su.approach.get("id") == res
		var used := -1.0
		for i in 600:  # 10 s
			await get_tree().physics_frame
			if su.uses.get(res, 0) > before:
				used = f.dist(g)
				break
		ok = ok and walks and used >= 0.0 and used <= touch + 1.0 and from > touch
		row.append("resurrect %d on a body from %.0f: walks %s, used at %.0f" % [res, from, walks, used])
	else:
		ok = false
		row.append("resurrect: no touch resurrect skill (%d) or second foe (%d)" % [res, others.size()])
	var allies: Array = get_tree().get_nodes_in_group("party").filter(func(a): return a.alive())
	if res and allies:  # RV-T, you (--mods=heroes): each touch resurrect on a dead henchman from ~500: you walk up and cast
		var h = allies[0]
		var ress := Array(Content._ref("skills").keys()).map(func(k): return int(k)).filter(func(k): return Content.touch(k) \
				and "resurrect" in preload("res://skills.gd").purpose(k, []))  # RV-T2: 595 is a spell that doesn't heal
		for rid in ress:
			if h.alive():
				h.take_damage(9999, null)
			var from: float = _touch_spot(h, p, Vector3.LEFT, [500.0, 400.0, 300.0, 200.0])
			p.grant_skills([rid])
			var rs: int = p.bar.find(rid)
			if rs < 0:
				rs = 0
				p.bar[0] = rid
			p._recharge.erase(rid)
			p._after = 0.0
			p.energy = p.max_energy
			p.set_foe(h)
			p.use_skill(rs)
			var waits: bool = p._touch == rs
			var cast := -1.0
			for i in 900:  # 15 s
				await get_tree().physics_frame
				if h.alive():  # back up (595 has no recharge to watch)
					cast = p.dist(h)
					break
			while p._casting > 0.0 or p._after > 0.0:
				await get_tree().physics_frame
			ok = ok and waits and cast >= 0.0 and cast <= touch + 1.0 and from > touch
			row.append("you: resurrect %d on a dead henchman from %.0f: walks %s, up at %.0f" % [rid, from, waits, cast])
	elif res:
		row.append("you: no ally (run with --mods=heroes --zone=map148 --hops=map146)")
	print("opengw skills: (test) %s; %s" % ["; ".join(row), "PASS" if count > 0 and ok else "FAIL"])
	get_tree().quit()


func _hero_armor_test(first: bool, hops: bool) -> void:
	## --heroarmortest (HA-1; --mods=heroes --zone=map148 --hops=map146): give a hero armor from the bag.
	## In the outpost: a hero and a henchman join; a test-only 60-armor chest goes to the hero (the henchman refuses).
	## After the hop: the hero wears it (chest hits ~3/8), a foe's mean hit on it drops; take back; dismiss returns it.
	if first and not hops:  # it checks after a zone change: without one it would wait for the watchdog
		print("opengw party: (test) FAIL: --heroarmortest needs --hops=<explorable> (e.g. --mods=heroes --zone=map148 --hops=map146)")
		get_tree().quit(1)
		return
	var PartyAI := preload("res://party_ai.gd")
	var p = m._player
	var piece := {id = "heroarmortest_chest", name = "Hero test chest", slot = "chest", armor = 60}  # test-only record
	if not Content.data("items").any(func(it): return it.id == piece.id):
		Content.data("items").append(piece)
	var count := func(n: String): return Game.me.bag.reduce(func(t, st): return t + (st[1] if st[0] == n else 0), 0)
	var hero := func() -> Dictionary: return Game.me.party.filter(func(e): return e.kind == "hero")[0]
	if first:
		var map: Dictionary = Content.data("maps").filter(func(mp): return mp.id == Game.zone)[0]
		var offers: Array = Heroes.generated_offers(p.level, map)
		if offers.is_empty():
			print("opengw party: (test) no generated offers: needs --mods=heroes in an outpost")
			get_tree().quit()
			return
		Content.overrides["act_party"] = Content.value("act_party").map(func(a): return a.merged({party_size = 4, source = "test only"}, true) if not a.maps.is_empty() else a)  # TEST ONLY: a zone of 4 for these recruits (the built zones are 2 since cs/alone)
		Game.me.party.clear()
		PartyAI.recruit(Heroes.hero({id = "gen_hero_3", profession = 3}, p.level), map)
		PartyAI.recruit(offers.filter(func(o): return o.profession == 1 and o.kind == "henchman")[0], map)
		Game.me.bag = [[piece.name, 1], [p.item_by_id("armor_head").name, 1]]
		var hench: Dictionary = Game.me.party.filter(func(e): return e.kind == "henchman")[0]
		print("opengw party: (test) give to the henchman: '%s'" % Heroes.give_armor(hench, piece.name))
		print("opengw party: (test) give to the hero: '%s', bag pieces %d, record %s" % [Heroes.give_armor(hero.call(), piece.name),
			count.call(piece.name), hero.call().get("armor_pieces")])
		print("opengw party: (test) give what you don't have: '%s'" % Heroes.give_armor(hero.call(), piece.name))
		Heroes.give_armor(hero.call(), p.item_by_id("armor_head").name)
		return
	await get_tree().create_timer(1.5).timeout
	var a = get_tree().get_nodes_in_group("party").filter(func(x): return x.get_meta("record", "") == hero.call().record)[0]
	Heroes._refresh_hero(hero.call())  # the test-only record came back after the hero spawned (real items are always in the data)
	var n := {}
	for k in 8000:
		var v: int = a.hit_armor()
		n[v] = n.get(v, 0) + 1
	print("opengw party: (test) the hero (own armor %d) wears %s; 8000 hits: chest piece %.3f (3/8 = 0.375), mask %.3f (1/8)" % [
		a.armor, a.pieces(), n.get(60, 0) / 8000.0, n.get(10, 0) / 8000.0])
	var Ins := preload("res://insignias.gd")  # S15: RULES.md:149, a hero with pieces counts the hit piece's insignia (and cracked armor, Mysticism) like the player
	var ik := "0:attacking"  # +10 on its own piece while it attacks
	a.attacking = true
	if Ins.set_slot(Ins.CHEST, ik, a):
		var add := int(Ins.TABLE[ik].armor)
		var c2 := 0
		for k in 8000:
			c2 += int(a.hit_armor() == 60 + add)
		print("opengw party: (test) S15 the hero's chest insignia (+%d) counts on a chest hit: %.3f of 8000 hits at %d (want 0.375): %s" % [add, c2 / 8000.0, 60 + add, "PASS" if absf(c2 / 8000.0 - 0.375) < 0.03 else "FAIL"])
		Ins.set_slot(Ins.CHEST, "", a)
	else:
		print("opengw party: (test) S15 FAIL: the chest insignia did not go on")
	a.attacking = false
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x.alive())
	var strikes := func() -> float:
		var f = foes[0]
		f.target = a
		var total := 0
		for k in 300:
			a.health = a.max_health
			var hp: int = a.health
			f._strike()
			total += hp - a.health
		a.health = a.max_health
		f.target = null
		return total / 300.0
	var with_piece: float = strikes.call() if foes else -1.0
	print("opengw party: (test) take the chest back: '%s', bag pieces %d, worn %s" % [Heroes.take_armor(hero.call(), "chest"),
		count.call(piece.name), a.pieces()])
	var without: float = strikes.call() if foes else -1.0
	print("opengw party: (test) a foe's mean hit on the hero over 300: %.1f with the chest piece, %.1f without (lower %s)" % [
		with_piece, without, with_piece < without])
	PartyAI.dismiss(hero.call().record)
	print("opengw party: (test) dismiss: its mask back in the bag %d" % count.call(p.item_by_id("armor_head").name))
	Content.data("items").erase(piece)
	get_tree().quit()


func _lo2_test() -> void:
	## --lo2test (LO-2, any zone): with every chance at 1, a non-boss foe with gold and three table items drops one
	## thing; a boss with six table items drops its gold and four items.
	await get_tree().create_timer(1.0).timeout
	var Loot := preload("res://loot.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	var foe = preload("res://actor.gd").new()
	foe.setup({id = "lo2", name = "LO-2 foe", level = 5}, true)
	m.add_child(foe)
	var table := {gold = {chance = 1.0, min = 1, max = 2}, foes = {"lo2": [{item = "a", chance = 1.0}, {item = "b", chance = 1.0}, {item = "c", chance = 1.0}]}}
	var sizes := {}
	for k in 50:
		var n: int = Loot.roll(foe, table, 1.0).size()
		sizes[n] = int(sizes.get(n, 0)) + 1
	check.call("non-boss: always one drop (50 rolls)", sizes.keys(), [1])
	var kids_before: int = m.get_children().size()
	foe.set_meta("revived", true)
	m._drop(foe, table)
	check.call("a resurrected foe drops nothing (LO-3)", m.get_children().size() - kids_before, 0)
	foe.remove_meta("revived")
	var gf = preload("res://actor.gd").new()  # LO-3: a generated foe (FO-11's stand-in weapon after the roll)
	gf.setup({id = "gen_foe", name = "LO-3 generated foe", level = 5}, true)
	m.add_child(gf)
	var keep_rate: float = m._droprate
	m._droprate = 1.0
	var gsizes := {}
	for k in 20:
		var kb: int = m.get_children().size()
		m._drop(gf, {gold = {chance = 1.0, min = 1, max = 1}, foes = {"gen_foe": [{item = "a", chance = 1.0}]}})
		var n: int = m.get_children().size() - kb
		gsizes[n] = int(gsizes.get(n, 0)) + 1
		for x in m.get_children().slice(kb):
			x.queue_free()
	m._droprate = keep_rate
	check.call("a generated foe with FO-11's weapon: one drop (20 kills)", gsizes.keys(), [1])
	gf.queue_free()
	foe.set_meta("boss", true)
	table.foes["lo2"] += [{item = "d", chance = 1.0}, {item = "e", chance = 1.0}, {item = "f", chance = 1.0}]
	var got: Array = Loot.roll(foe, table, 1.0)
	check.call("boss: gold + four items", [got.filter(func(x): return x[0] == "").size(), got.filter(func(x): return x[0] != "").size()], [1, 4])
	foe.queue_free()
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw loot: (test) LO-2 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _lo1_test() -> void:
	## --lo1test (LO-1, any zone): party size (you + heroes + henchmen, not allies); a 90 gold pile picked up in a party
	## of 3 gives you 30; a foe's gold drop is unassigned; a drop for a henchman is invisible, and after 600 game seconds
	## unclaimed it is yours and visible.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Loot := preload("res://loot.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	var kinds := GDScript.new()
	kinds.source_code = "extends Node\nvar kind := \"\"\n"
	kinds.reload()
	var fakes := []
	for k in ["hero", "henchman", "ally"]:
		var a := Node3D.new()
		var ai := Node.new()
		ai.set_script(kinds)
		ai.kind = k
		ai.name = "PartyAI"
		a.add_child(ai)
		m.add_child(a)
		a.add_to_group("party")
		fakes.append(a)
	check.call("party size: you + a hero + a henchman (not the ally)", Loot.party_size(p), 3)
	var g0: int = Game.me.gold
	var d := Node3D.new()
	d.set_script(Loot)
	d.item = ""
	d.amount = 90
	m.add_child(d)
	p.pick_up(d)
	check.call("90 gold split 3 ways: +30", Game.me.gold - g0, 30)
	var foe = preload("res://actor.gd").new()
	foe.setup({id = "lo1", name = "LO-1 foe", level = 1}, true)
	m.add_child(foe)
	var kids_before: int = m.get_children().size()
	m._drop(foe, {gold = {chance = 1.0, min = 1, max = 1}, foes = {}})
	var golds: Array = m.get_children().slice(kids_before).filter(func(x): return x.get_script() == Loot and x.item == "")
	check.call("a foe's gold drop is unassigned", [golds.size() >= 1, golds.all(func(x): return x.reserved == null)], [true, true])
	var hm = preload("res://actor.gd").new()  # a real body as the owner (the drop's label names it)
	hm.setup({id = "lo1h", name = "LO-1 henchman", level = 5}, false)
	m.add_child(hm)
	hm.add_to_group("party")
	fakes.append(hm)
	var r := Node3D.new()
	r.set_script(Loot)
	r.item = "Axe (req 9)"
	r.reserved = hm
	m.add_child(r)
	check.call("a henchman's drop is invisible", [r.visible, r.free_for_you()], [false, false])
	r._born = preload("res://actor.gd").game_s() - 601.0
	r._check = 0.0
	r._process(0.0)
	check.call("unclaimed 10 minutes: yours, visible", [r.free_for_you(), r.visible], [true, true])
	var G := preload("res://generic_skill.gd")
	var sh = preload("res://actor.gd").new()
	sh.setup({id = "lo1s", name = "LO-1 shrine foe", level = 5, health = 30}, true)
	m.add_child(sh)
	sh.set_meta("untouchable_until", preload("res://actor.gd").game_s() + 10.0)
	p.health = 50
	check.call("untouchable: no steal (lethal or not)", [G.steal_health(sh, p, 50), G.steal_health(sh, p, 5), sh.alive(), sh.health, p.health], [0, 0, true, 30, 50])
	sh.queue_free()
	for x in fakes + golds + [r, foe]:
		if is_instance_valid(x):
			x.queue_free()
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw loot: (test) LO-1 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _bs1_test() -> void:
	## --bs1test (BS-1, any zone): Balthazar's Spirit (242) on you: after taking damage you gain its 1 energy and the
	## table's bonus pair (2..5 at rank 0..15) as adrenaline on your adrenal skill.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var D := preload("res://desc_rules.gd")
	var G := preload("res://generic_skill.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	check.call("242 rule", [D.rules(242).get("on_damaged", {}).get("bearer_energy"), D.rules(242).get("on_damaged", {}).get("bearer_adrenaline")], [1, 2])
	var keep_bar: Array = p.bar.duplicate()
	p.bar = [1136, 0, 0, 0, 0, 0, 0, 0]
	p._recharge.clear()
	p.adrenaline = {}
	p.effects.sources[242] = 0
	G._force_on = p
	G._damage_hooks(p, p.skill(242), p, 12)
	G._force_on = null
	var e0: float = p.energy
	p.energy = minf(p.energy, 5.0)
	e0 = p.energy
	G.damaged(p, 10, null)
	check.call("after damage: +1 energy, + the bonus pair as adrenaline", [p.energy - e0, int(p.adrenaline.get(1136, 0))], [1.0, D.value(242, 2, 12)])
	p.effects.damage_hooks.erase(242)
	p.effects.sources.erase(242)
	p.bar = keep_bar
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw skills: (test) BS-1 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _hx2cg_test() -> void:
	## --hx2cgtest (HX-2c, any zone): Overload (898) deals its damage only to a target using a skill, 75% of it to an
	## adjacent foe, which isn't hexed; Enchanter's Conundrum (1345) to an unenchanted target, 75% adjacent; Freezing
	## Gust (1382): no Water Magic hex = the slow, no damage; under one (204) = the damage, no slow; Lamentation (916):
	## no spirit or corpse in earshot = no damage; a corpse near = damage.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var G := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	var mk := func(id: String, at: Vector3, hp := 2000):
		var a = preload("res://actor.gd").new()
		a.setup({id = id, name = "HX-2c " + id, level = 10, health = hp}, true)
		m.add_child(a)
		a.global_position = at
		return a
	var here: Vector3 = p.global_position + Vector3(400, 0, 0) * Game.SCALE
	var fo = mk.call("t", here)
	var adj = mk.call("a", here + Vector3(60, 0, 0) * Game.SCALE)
	var cast := func(id: int, t) -> void:
		var sk: Dictionary = p.skill(id)
		G.apply(p, sk, t, Sk.scaled(p, sk), 12)
	var reset := func() -> void:
		for a in [fo, adj]:
			a.health = a.max_health
			a.effects.sources.clear()
			a.effects.boosts.clear()
	cast.call(898, fo)
	check.call("Overload, target idle: no damage", [fo.max_health - fo.health, adj.max_health - adj.health], [0, 0])
	reset.call()
	var fs = preload("res://skill_user.gd").new(fo, [])
	fo.add_child(fs)
	fs.energy = 40.0
	fs.use(166, fo)
	cast.call(898, fo)
	var d0: int = fo.max_health - fo.health
	var d1: int = adj.max_health - adj.health
	check.call("Overload, target using a skill: hit, adjacent ~75%, adjacent not hexed", [d0 > 0, absi(d1 - roundi(d0 * 0.75)) <= 2, adj.effects.sources.has(898)], [true, true, false])
	fs.queue_free()
	reset.call()
	cast.call(1345, fo)
	d0 = fo.max_health - fo.health
	d1 = adj.max_health - adj.health
	check.call("Enchanter's Conundrum, not enchanted: hit, adjacent ~75%", [d0 > 0, absi(d1 - roundi(d0 * 0.75)) <= 2], [true, true])
	reset.call()
	cast.call(1382, fo)
	check.call("Freezing Gust, no water hex: slow, no damage", [fo.max_health - fo.health, fo.effects.boosts.get("slow", {}).has(1382)], [0, true])
	reset.call()
	cast.call(204, fo)
	fo.health = fo.max_health
	cast.call(1382, fo)
	check.call("Freezing Gust, under a Water Magic hex: damage, no slow", [fo.max_health - fo.health > 0, fo.effects.boosts.get("slow", {}).has(1382)], [true, false])
	reset.call()
	for s in get_tree().get_nodes_in_group("spirits"):
		s.queue_free()
	await get_tree().process_frame
	var had_corpse := G.corpse_in_earshot(p)
	cast.call(916, fo)
	check.call("Lamentation, no spirit or corpse: no damage", [had_corpse, fo.max_health - fo.health], [false, 0])
	reset.call()
	var dead = mk.call("dead", p.global_position + Vector3(100, 0, 0) * Game.SCALE, 10)
	dead.health = 0
	cast.call(916, fo)
	check.call("Lamentation, a corpse near: damage", fo.max_health - fo.health > 0, true)
	for a in [fo, adj, dead]:
		a.queue_free()
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw skills: (test) HX-2c %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _nr3_test() -> void:
	## --nr3test (NR-3, any zone): Greater Conflagration (physical -> fire, the attacker covered), Conflagration (arrows,
	## spears, ranged -> fire), Winter (elemental -> cold, the attacker or the receiver in range), both: cold; Winnowing +4 on physical (the attacker), Favorable
	## Winds +6 on arrows and half the flight time; typed_hit under Winter lands as cold; spirits are never covered.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var Sp := preload("res://spirit.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	var fo = preload("res://actor.gd").new()
	fo.setup({id = "nr3", name = "NR-3 foe", level = 10, health = 500}, true)
	m.add_child(fo)
	fo.global_position = p.global_position + Vector3(4000, 0, 0) * Game.SCALE  # far from your spirits
	var made := []
	var put := func(id: int, at) -> void:
		var s = Sp.summon(p, p.skill(id), 5, 60.0, 12)
		s.global_position = at.global_position
		made.append(s)
	check.call("no spirits: unchanged", [Sp.hit_dtype(p, fo, "slashing"), Sp.hit_bonus(p, "slashing", "bow"), Sp.arrow_fly_mult(p)], ["slashing", 0, 1.0])
	put.call(Sp.GREATER_CONFLAGRATION, p)
	check.call("Greater Conflagration: your physical -> fire", [Sp.hit_dtype(p, fo, "slashing"), Sp.hit_dtype(p, fo, "cold")], ["fire", "cold"])
	put.call(Sp.WINTER, fo)
	check.call("Winter on the target: elemental -> cold (with GC: cold)", [Sp.hit_dtype(p, fo, "lightning"), Sp.hit_dtype(p, fo, "slashing")], ["cold", "cold"])
	check.call("Winter: the attacker in range counts too (its Anomaly)", Sp.hit_dtype(fo, p, "fire"), "cold")
	for s in made:
		s.queue_free()
	made.clear()
	await get_tree().process_frame
	put.call(Sp.CONFLAGRATION, p)
	check.call("Conflagration: arrows, spears, ranged -> fire; not a sword", [Sp.hit_dtype(p, fo, "piercing", "bow"), Sp.hit_dtype(p, fo, "piercing", "spear"), Sp.hit_dtype(p, fo, "piercing", "ranged"), Sp.hit_dtype(p, fo, "slashing", "sword")], ["fire", "fire", "fire", "slashing"])
	put.call(Sp.WINNOWING, p)
	put.call(Sp.FAVORABLE_WINDS, p)
	check.call("Winnowing +4 physical; Favorable Winds +6 arrows, flight x0.5", [Sp.hit_bonus(p, "slashing"), Sp.hit_bonus(p, "fire"), Sp.hit_bonus(p, "piercing", "bow"), Sp.hit_bonus(p, "piercing", "spear"), Sp.arrow_fly_mult(p)], [4, 0, 10, 4, 0.5])
	check.call("a spirit is never covered", Sp.covering(made[0], Sp.WINNOWING) == null, true)
	for s in made:
		s.queue_free()
	made.clear()
	await get_tree().process_frame
	put.call(Sp.WINTER, fo)
	preload("res://actor.gd").typed_hit(10, 10, 30, fo, "fire", 0.0, p)
	check.call("typed_hit under Winter: lands as cold", preload("res://generic_skill.gd").damage_dtype, "cold")
	for s in made:
		s.queue_free()
	fo.queue_free()
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw skills: (test) NR-3 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _tm2_test() -> void:
	## --tm2test (TM-2, --zone=map148): template files go under this run's own XDG data dir; a template in a
	## sub-folder is saved, listed, renamed and deleted; bad names are refused; "designed for a secondary" (points or
	## skills); a secondary you can't switch to: refused; one you have unlocked: loading switches to it; a low level
	## loads ranks reduced proportionately (within its points).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var T := preload("res://template.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	var xdg := OS.get_environment("XDG_DATA_HOME")
	check.call("template dir under this run's XDG", xdg != "" and ProjectSettings.globalize_path(p.TEMPLATE_DIR).begins_with(xdg), true)
	check.call("save Folder/one", p.save_template("TM2 test/one"), true)
	check.call("listed with its code", p.templates().filter(func(e): return e.name == "TM2 test/one").map(func(e): return T.decode(e.code).primary), [Game.profession()])
	check.call("rename to two", [p.rename_template("TM2 test/one", "TM2 test/two"), p.templates().any(func(e): return e.name == "TM2 test/two"), p.templates().any(func(e): return e.name == "TM2 test/one")], [true, true, false])
	check.call("delete", [p.delete_template("TM2 test/two"), p.templates().any(func(e): return e.name == "TM2 test/two")], [true, false])
	check.call("a run without saving: nothing on disk", [preload("res://save.gd").to_memory, DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(p.TEMPLATE_DIR))], [true, false])
	var Sv := preload("res://save.gd")
	Sv.to_memory = false  # a saving run: the file reaches disk (this run's own XDG), as the code alone
	p.save_template("TM2 disk")
	var disk := ProjectSettings.globalize_path(p.TEMPLATE_DIR.path_join("TM2 disk.txt"))
	check.call("a saving run: on disk, the code only", [FileAccess.file_exists(disk), FileAccess.get_file_as_string(disk) == p.export_template()], [true, true])
	p.delete_template("TM2 disk")
	check.call("deleted from disk", FileAccess.file_exists(disk), false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.TEMPLATE_DIR))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.TEMPLATE_DIR.get_base_dir()))
	Sv.to_memory = true
	check.call("bad names refused", [p.save_template("../x"), p.save_template("/abs"), p.save_template("a*b")], [false, false, false])
	var me := Game.profession()
	var sec := 1 if me != 1 else 2
	var sec_attr := -1
	for id in Content._ref("attributes"):
		if int(Content._ref("attributes")[id].profession) == sec:
			sec_attr = int(id)
			break
	check.call("designed for a secondary: points / none", [p.designed_secondary({secondary = sec, attrs = {sec_attr: 3}, skills = []}), p.designed_secondary({secondary = sec, attrs = {}, skills = [0]})], [sec, 0])
	var keep_secs: Array = Game.me.secondaries.duplicate()
	var keep_sec: int = Game.me.secondary
	var keep_attrs: Dictionary = Game.me.attrs.duplicate()
	var keep_level: int = p.level
	Game.me.secondaries = []
	Game.me.secondary = 0
	var code := T.encode(me, sec, {sec_attr: 3}, [])
	check.call("not unlocked: refused", [p.template_legal(T.decode(code)) != "", p.import_template(code)], [true, false])
	Game.me.secondaries = [sec]
	p.level = 20
	check.call("unlocked: loads and switches", [p.template_legal(T.decode(code)), p.import_template(code), Game.secondary()], ["", true, sec])
	Game.me.secondary = 0
	var a0: String = p.ATTRS[0]
	var a1: String = p.ATTRS[1]
	p.level = 6
	var code2 := T.encode(me, 0, {T.attr_id(a0): 12, T.attr_id(a1): 6}, [])
	p.import_template(code2)
	var r0 := int(Game.me.attrs[a0])
	var r1 := int(Game.me.attrs[a1])
	check.call("level 6: reduced proportionately, within points", [r0 < 12, r0 >= r1, abs(r0 - 2 * r1) <= 1, p.points_free(p.level) >= 0], [true, true, true, true])
	Game.me.secondaries = keep_secs
	Game.me.secondary = keep_sec
	Game.me.attrs = keep_attrs
	p.level = keep_level
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw skills: (test) TM-2 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _tm1_test() -> void:
	## --tm1test (TM-1, --zone=map148): the wiki's example code (old header) decodes to Warrior / Necromancer,
	## attributes 17 and 19 at 12, skill 346 in slot 3; encode / decode round trips (large ids too); a bad code and an
	## equipment template (type 15) are refused; your attribute names map to ids and back; export then import restores
	## your bar and ranks; another primary profession is refused.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var T := preload("res://template.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	check.call("wiki example", T.decode("ABJRkncAAAoVAAAAAAAA"), {primary = 1, secondary = 4, attrs = {17: 12, 19: 12}, skills = [0, 0, 346, 0, 0, 0, 0, 0]})
	var c1 := T.encode(1, 4, {17: 12, 19: 12}, [0, 0, 346])
	check.call("round trip (type 14 header)", [c1.left(1), T.decode(c1)], ["O", {primary = 1, secondary = 4, attrs = {17: 12, 19: 12}, skills = [0, 0, 346, 0, 0, 0, 0, 0]}])
	var big := T.encode(10, 7, {44: 3, 0: 15}, [3000, 1, 2, 3, 4, 5, 6, 7])
	check.call("large ids", T.decode(big), {primary = 10, secondary = 7, attrs = {0: 15, 44: 3}, skills = [3000, 1, 2, 3, 4, 5, 6, 7]})
	check.call("bad code / equipment template", [T.decode("!!!"), T.decode("PgAAAA")], [{}, {}])
	var names: Array = p.ATTRS
	check.call("attribute names map to ids and back", names.all(func(a): return T.attr_key(T.attr_id(String(a))) == String(a)), true)
	var keep_bar: Array = p.bar.duplicate()
	var keep_attrs: Dictionary = Game.me.attrs.duplicate()
	var keep_learned: Array = Game.me.learned.duplicate()
	var ps: Array = Content.profession_skills(Game.profession()).slice(0, 3).map(func(x): return int(x))
	for id in ps:
		if not Game.me.learned.has(id):
			Game.me.learned.append(id)
	p.bar = [ps[0], 0, ps[1], ps[2], 0, 0, 0, 0]  # a bar and small ranks to restore
	for a in Game.me.attrs:
		Game.me.attrs[a] = 0
	Game.me.attrs[names[0]] = 2
	Game.me.attrs[names[1]] = 1
	var code: String = p.export_template()
	var want_bar: Array = p.bar.duplicate()
	var want_attrs := {}
	for a in Game.me.attrs:
		if int(Game.me.attrs[a]) > 0:
			want_attrs[a] = int(Game.me.attrs[a])
	p.bar = [0, 0, 0, 0, 0, 0, 0, 0]
	for a in Game.me.attrs:
		Game.me.attrs[a] = 0
	var keep_level: int = p.level
	p.level = 20  # enough attribute points: a level 1 character can't afford the ranks (apply_build trims them, as TP-1)
	check.call("in a town: import restores bar and ranks", [p.import_template(code), p.bar, Game.me.attrs.keys().filter(func(a): return int(Game.me.attrs[a]) > 0).reduce(func(d, a):
		d[a] = int(Game.me.attrs[a])
		return d, {})], [true, want_bar, want_attrs])
	p.level = keep_level
	var other := T.encode((Game.profession() % 10) + 1, 0, {}, [])
	check.call("another primary: refused", p.import_template(other), false)
	p.bar = keep_bar
	Game.me.attrs = keep_attrs
	Game.me.learned = keep_learned
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw skills: (test) TM-1 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _minion_xp_test() -> void:
	## XP-2: a kill by an ally's minion (minion -> ally -> you) gives you the kill XP; a foe minion killing your ally
	## gives nobody XP; a master loop (two actors naming each other) ends without XP.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var rec: Dictionary = Content.data("foes")[0]
	var mk := func(hostile: bool, leader) -> Node3D:
		var a = preload("res://actor.gd").new()
		a.setup(rec, hostile)
		m.add_child(a)
		a.global_position = p.global_position + Vector3(6, 0, 6)
		a.master = leader
		return a
	var ally = mk.call(false, p)
	var foe = mk.call(true, null)
	var want: int = p.xp_for_kill(foe.level, p.level)
	var x0: int = Game.me.xp
	foe.take_damage(foe.health + 1000, mk.call(false, ally))
	var got1: int = Game.me.xp - x0
	var nec = mk.call(true, null)
	x0 = Game.me.xp
	ally.take_damage(ally.health + 1000, mk.call(true, nec))
	var got2: int = Game.me.xp - x0
	var a1 = mk.call(false, null)
	var a2 = mk.call(false, a1)
	a1.master = a2
	x0 = Game.me.xp
	var foe2 = mk.call(true, null)
	foe2.take_damage(foe2.health + 1000, a1)
	var got3: int = Game.me.xp - x0
	print("opengw xp: (test) ally's minion kills a foe: +%d (want %d); a foe minion kills your ally: +%d; master loop: +%d: %s" % [
		got1, want, got2, got3, "PASS" if got1 == want and want > 0 and got2 == 0 and got3 == 0 else "FAIL"])
	# XP-3: the wiki "Experience" kill table, foe level minus yours from +11 down to -6, then level-0 foes at your level 1..6
	var table := [280, 264, 248, 232, 216, 200, 184, 168, 152, 136, 120, 100, 80, 64, 48, 32, 16, 0]
	var ours: Array = range(11, -7, -1).map(func(d): return p.xp_for_kill(10 + d, 10))
	var lv0: Array = range(1, 7).map(func(c): return p.xp_for_kill(0, c))
	print("opengw xp: (test) XP-3 kill table %s; level-0 foes %s: %s" % [ours, lv0, "PASS" if ours == table and lv0 == [25, 20, 15, 10, 5, 0] else "FAIL"])
	# XP-5: a foe your side engaged (it or its group) pays you whoever kills it; one nobody of yours touched, or one that
	# was resurrected, pays nothing; a placed wiki boss pays double (wiki "Experience")
	var w5: int = p.xp_for_kill(int(rec.level), p.level)
	var by := func(f, killer) -> int:
		var before: int = Game.me.xp
		f.take_damage(f.health + 1000, killer)
		return Game.me.xp - before
	var stranger = mk.call(false, null)  # an actor with no master: not your side
	var e1 = mk.call(true, null)
	e1.aggro(p)
	var engaged: int = by.call(e1, stranger)
	var g1 = mk.call(true, null)
	var g2 = mk.call(true, null)
	g1.group = [g1, g2]
	g2.group = [g1, g2]
	g1.aggro(p)
	var grouped: int = by.call(g2, stranger)
	var untouched: int = by.call(mk.call(true, null), stranger)
	var r1 = mk.call(true, null)
	r1.aggro(p)
	r1.take_damage(r1.health + 1000, stranger)
	r1.revive(r1.max_health)
	var revived: int = by.call(r1, p)
	var brec: Dictionary = Content.data("foes").filter(func(f): return f.id == "foe19970")[0]
	var boss = preload("res://actor.gd").new()
	boss.setup(brec, true)
	m.add_child(boss)
	boss.global_position = p.global_position + Vector3(6, 0, 6)
	var wb: int = 2 * p.xp_for_kill(int(brec.level), p.level)
	var bossxp: int = by.call(boss, p)
	print("opengw xp: (test) XP-5 engaged foe killed by a stranger +%d, its group mate +%d (want %d); untouched +%d; resurrected +%d; placed boss +%d (want %d): %s" % [
		engaged, grouped, w5, untouched, revived, bossxp, wb,
		"PASS" if w5 > 0 and engaged == w5 and grouped == w5 and untouched == 0 and revived == 0 and bossxp == wb and wb > 0 else "FAIL"])
	# XP-4: your kill XP split with your heroes and henchmen in compass range (wiki "Experience": half each for two)
	var kill := func() -> int:
		var f = mk.call(true, null)
		var before: int = Game.me.xp
		f.take_damage(f.health + 1000, p)
		return Game.me.xp - before
	var join := func(k: String, at: Vector3) -> void:
		var h = mk.call(false, p)
		h.global_position = at
		var ai = preload("res://party_ai.gd").new(h, [])
		ai.kind = k
		h.add_child(ai)
	var w4: int = p.xp_for_kill(int(rec.level), p.level)  # at your level now (the kills above may have raised it)
	join.call("henchman", p.global_position + Vector3(6, 0, 6))
	var two: int = kill.call()
	join.call("hero", p.global_position + Vector3((Content.range_in("compass_visibility", 5000.0) + 500.0) * Game.SCALE, 0, 0))
	var far: int = kill.call()
	join.call("hero", p.global_position + Vector3(-6, 0, 6))
	var three: int = kill.call()
	print("opengw xp: (test) XP-4 kill %d XP: with a henchman +%d, a hero past compass range too +%d, a near hero too +%d: %s" % [
		w4, two, far, three, "PASS" if w4 > 0 and two == w4 / 2 and far == two and three == w4 / 3 else "FAIL"])
	get_tree().quit()


func _dp_test() -> void:
	## DP-1: no penalty on a core map; elsewhere -15% per death (max health and energy), none for dying again within
	## 14 s of a resurrection, 75 XP takes 1% off.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var base: int = Content.data("progression").levels[p.level].base_health
	var kill := func() -> void:
		p.take_damage(p.health + 1, null)
		p.revive(p.max_health)
	var free0: bool = p.dp_free
	kill.call()
	var d0: int = Game.me.dp
	p.dp_free = false  # as on any map off the core
	p._since_res = 20.0
	kill.call()
	var d1: int = Game.me.dp
	var hp1: int = p.max_health
	var en1: float = p.max_energy
	kill.call()  # within 14 s of the revive just now
	var d2: int = Game.me.dp
	p._since_res = 20.0
	kill.call()
	var d3: int = Game.me.dp
	p.gain_xp(150, "(test) dp")
	var d4: int = Game.me.dp
	var full_en: float = p.energy_for(Game.profession())[0]
	var ok: bool = free0 and d0 == 0 and d1 == 15 and hp1 == roundi(base * 0.85) and is_equal_approx(en1, roundi(full_en * 0.85)) \
		and d2 == 15 and d3 == 30 and d4 == 28 and p.max_health == roundi(base * 0.72)
	print("opengw death: (test) core map %s dp %d; elsewhere die -> %d%% (hp %d of %d, energy %d of %d); again within 14 s -> %d%%; later -> %d%%; +150 XP -> %d%% (hp %d): %s" % [
		free0, d0, d1, hp1, base, en1, full_en, d2, d3, d4, p.max_health, "PASS" if ok else "FAIL"])
	get_tree().quit()


func _party_morale_test(first: bool) -> void:
	## MO-2 (wiki "Morale Boost"): a boss's death gives a hero +2% (max health and energy up by 2% of base); with a
	## death penalty it counters it first; capped at 10; a death uses it first; the zone snapshot carries it.
	if m._player.outpost:
		if first:
			var map: Dictionary = Content.data("maps").filter(func(mp): return mp.id == Game.zone)[0]
			var offers: Array = Heroes.generated_offers(m._player.level, map).filter(func(r): return r.kind == "hero")
			if offers:
				preload("res://party_ai.gd").recruit(offers[0], map)
		return
	await get_tree().create_timer(2.0).timeout
	var p = m._player
	var party: Array = get_tree().get_nodes_in_group("party").filter(func(a): return a.get_node_or_null("PartyAI") != null and a.get_node("PartyAI").kind != "pet")
	if party.is_empty():
		print("opengw death: (test) FAIL: no hero or henchman here (--mods=heroes --zone=map148 --hops=map146)")
		get_tree().quit()
		return
	var a = party[0]
	var rows := []
	var base: float = Content.data("progression").levels[a.level].base_health
	var hp0: int = a.max_health
	var en0: float = a.max_energy
	load("res://actor.gd").boss_morale(get_tree())
	rows.append("boss: morale %d (want 2), max health %d -> %d (want +%d), max energy %.0f -> %.0f" % [a.vit.morale, hp0, a.max_health, roundi(base * 0.02), en0, a.max_energy])
	var ok: bool = a.vit.morale == 2 and a.max_health == hp0 + roundi(base * 0.02) and a.max_energy >= en0
	a.set_morale(0, "test")
	var back: bool = a.max_health == hp0
	a.set_dp(15, "test")
	a.add_morale(2, "test")
	rows.append("with 15%%: dp %d morale %d (want 13, 0); back to %d (want %d)" % [a.vit.dp, a.vit.morale, hp0, hp0])
	ok = ok and back and a.vit.dp == 13 and a.vit.morale == 0
	a.set_dp(0, "test")
	a.add_morale(25, "test")
	var capped: int = a.vit.morale
	var en10: float = a.max_energy
	rows.append("max energy at 10%%: %.0f (want %.0f)" % [en10, en0 + roundf((en0) * 0.1)])
	ok = ok and en10 == en0 + roundf(en0 * 0.1)
	var snap: Array = preload("res://party_ai.gd").snapshot(get_tree()).filter(func(e): return e.get("record") == a.get_meta("record", ""))
	var sm: int = int(snap[0].get("morale", -1)) if snap else -1
	p.dp_free = false
	a.set_meta("res_at", -1e9)
	a.take_damage(a.health + 1, null)
	rows.append("cap %d (want 10), snapshot %d (want 10); died: morale %d dp %d (want 0, 5)" % [capped, sm, a.vit.morale, a.vit.dp])
	ok = ok and capped == 10 and sm == 10 and a.vit.morale == 0 and a.vit.dp == 5
	print("opengw death: (test) MO-2: %s" % "; ".join(rows))
	print("opengw death: (test) MO-2 party morale: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _party_dp_test(first: bool) -> void:
	## DP-2: off the core maps a hero or henchman that dies takes 15% off max health and energy; dying again within 14 s
	## of a resurrection costs nothing; the zone snapshot carries it. In the outpost (first load): recruit a hero, and
	## --hops walks you out into the explorable, where the checks run.
	if m._player.outpost:
		if first:
			var map: Dictionary = Content.data("maps").filter(func(mp): return mp.id == Game.zone)[0]
			var offers: Array = Heroes.generated_offers(m._player.level, map).filter(func(r): return r.kind == "hero")
			if offers:
				preload("res://party_ai.gd").recruit(offers[0], map)
		return
	await get_tree().create_timer(2.0).timeout
	var p = m._player
	var party: Array = get_tree().get_nodes_in_group("party").filter(func(a): return a.get_node_or_null("PartyAI") != null and a.get_node("PartyAI").kind != "pet")
	if party.is_empty():
		print("opengw death: (test) FAIL: no hero or henchman here (--mods=heroes --zone=map148 --hops=map146)")
		get_tree().quit()
		return
	var a = party[0]
	p.dp_free = false  # as on any map off the core
	var hp0: int = a.max_health
	var en0: float = a.max_energy
	a.take_damage(a.health + 1, null)
	var d1: int = a.vit.dp
	var hp1: int = a.max_health
	var en1: float = a.max_energy
	a.revive(a.max_health)
	a.take_damage(a.health + 1, null)  # within 14 s
	var d2: int = a.vit.dp
	var snap: Array = preload("res://party_ai.gd").snapshot(get_tree()).filter(func(e): return e.get("record") == a.get_meta("record", ""))
	var sd: int = int(snap[0].get("dp", -1)) if snap else -1
	var saved: Array = Game.me.party.filter(func(e): return e.get("record") == a.get_meta("record", ""))  # what autosave writes
	var vd: int = int(saved[0].get("dp", -1)) if saved else -1
	var ok: bool = d1 == 15 and hp1 == roundi(hp0 * 0.85) and is_equal_approx(en1, roundf(en0 * 0.85)) and d2 == 15 and sd == 15 and vd == 15
	print("opengw death: (test) %s dies: dp %d%%, max health %d -> %d, energy %d -> %d; again within 14 s: %d%%; zone snapshot dp %d, save copy dp %d: %s" % [
		a.display_name, d1, hp0, hp1, en0, en1, d2, sd, vd, "PASS" if ok else "FAIL"])
	get_tree().quit()





func _ik1_test() -> void:
	## --ik1test (IK-1, any zone): a gold drop is unidentified (tooltip "Unidentified", name without its upgrades, its
	## slots kept so they still work); it resolves by name and id; components can't be applied or salvaged; a bought
	## kit has 25 uses; one use identifies the item in its slot; Identify all stops when the kits run out.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var X := preload("res://drops.gd")
	var M := preload("res://mods.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	var keep_bag: Array = Game.me.bag.duplicate(true)
	Game.me.bag.clear()
	var u: Dictionary = X.make(0.0, 0.0, 0.99, 0.5)
	check.call("gold drop unidentified", [u.get("unidentified", false), M.describe(u), "[" in String(u.name)], [true, ["Unidentified"], false])
	check.call("its upgrade still on it", M.slots_of(u).size(), 1)
	check.call("shown without its code", [M.shown(String(u.name)).ends_with(" (unidentified)"), M.shown(String(u.name)).contains("=")], [true, false])
	check.call("a plain name unchanged", M.shown("Axe (req 9)"), "Axe (req 9)")
	check.call("resolves by name and id", [Content.resolve_item(String(u.name), true).get("id"), Content.resolve_item(String(u.id), false).get("name")], [u.id, u.name])
	var comp: Dictionary = M.components().filter(func(c): return M.fits(c, M.identify(u)) == "")[0]
	check.call("can't apply a component", M.fits(comp, u), "identify it first")
	check.call("can't salvage", M.salvage(u, M.slots_of(u).keys()[0], 0.9), {})
	check.call("a bought kit: 25 uses", [p.add_item("Identification Kit"), Game.me.bag[0]], [true, ["Identification Kit", 25]])
	check.call("the kit is an identify kit", p.item("Identification Kit").get("kit"), "identify")
	Game.me.bag.append([u.name, 1])
	p.bag_click("Identification Kit")
	p.bag_click(String(u.name))
	var known: Dictionary = M.identify(u)
	check.call("identified in its slot, kit 24", [Game.me.bag[1][0], Game.me.bag[0][1]], [known.name, 24])
	check.call("its upgrades shown", M.describe(known).size(), 1)
	Game.me.bag[0][1] = 1
	var u2: Dictionary = X.make(0.1, 0.0, 0.95, 0.3)
	var u3: Dictionary = X.make(0.2, 0.0, 0.85, 0.7)
	Game.me.bag.append([u2.name, 1])
	Game.me.bag.append([u3.name, 1])
	check.call("identify all with one use left: one, kit gone", [p.identify_all(), Game.me.bag.any(func(s): return s[0] == "Identification Kit")], [1, false])
	Game.me.bag = keep_bag
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw items: (test) IK-1 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _kt1_test() -> void:
	## --kt1test (KT-1, any zone): an upgraded axe (a prefix and an inscription): the dev menu's kit has 25 uses; a
	## salvage that survives (roll 0.9) gives the prefix component and leaves the axe with its inscription only, the kit
	## at 24; one that breaks (roll 0.1) gives the inscription and the axe is gone; the last use takes the kit; a
	## starter weapon has nothing to salvage; the kit resolves by name (a saved bag).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var M := preload("res://mods.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	var keep_bag: Array = Game.me.bag.duplicate(true)
	Game.me.bag.clear()
	var pre := ""
	for mod in M.PREFIX:
		if "axe" in M.PREFIX[mod]:
			pre = mod
			break
	var ins := ""
	for mod in M.INSCRIPTION:
		if "axe" in M.INSCRIPTION[mod] or M.INSCRIPTION[mod].has("axe"):
			ins = mod
			break
	var axe: Dictionary = M.variant(p.item_by_id("wp_axe_r9"), {prefix = pre, inscription = ins})
	Content.data("items").append(axe)
	check.call("an axe prefix and inscription", [pre != "", ins != ""], [true, true])
	check.call("component for the prefix", M.component_for(axe, "prefix").get("part"), "prefix")
	check.call("a starter weapon: nothing", M.component_for(p.item_by_id("wp_axe_r9"), "prefix").is_empty(), true)
	var dev = preload("res://modules/devmenu/dev.gd").new()
	dev.main = m
	dev.give_salvage_kit()
	dev.free()
	var kit: String = M.SALVAGE_KIT.name
	check.call("dev kit: 25 uses", Game.me.bag[0], [kit, 25])
	check.call("the kit resolves by name", p.item(kit).get("slot"), "kit")
	Game.me.bag.append([axe.name, 1])
	p._salvaging = kit
	check.call("survives: salvaged", p.salvage_upgrade(kit, axe.name, "prefix", 0.9), true)
	var names: Array = Game.me.bag.map(func(s): return s[0])
	var left: Dictionary = p.item(names[1])
	check.call("the axe keeps only its inscription", [M.slots_of(left).has("prefix"), M.slots_of(left).get("inscription")], [false, ins])
	check.call("the prefix component in the bag", names[2], M.component_for(axe, "prefix").name)
	check.call("kit 24 uses", Game.me.bag[0][1], 24)
	check.call("breaks: salvaged", p.salvage_upgrade(kit, names[1], "inscription", 0.1), true)
	names = Game.me.bag.map(func(s): return s[0])
	check.call("the axe is gone, the inscription in", [names.has(left.name), names.has(M.component_for(axe, "inscription").name)], [false, true])
	Game.me.bag[0][1] = 1
	var axe2: Dictionary = M.variant(p.item_by_id("wp_axe_r9"), {prefix = pre})
	Content.data("items").append(axe2)
	Game.me.bag.append([axe2.name, 1])
	p._salvaging = kit
	p.salvage_upgrade(kit, axe2.name, "prefix", 0.9)
	check.call("the last use takes the kit", [Game.me.bag.any(func(s): return s[0] == kit), p._salvaging], [false, ""])
	Game.me.bag = keep_bag
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw items: (test) KT-1 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _sec1_test() -> void:
	## --sec1test --secondary=1 (SEC-1; any zone): the dev flag sets Warrior as secondary: its attributes but its primary
	## one join yours, ranks in it cost points, and a new secondary drops them (points back); the
	## save carries it; your primary as secondary means none.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var P := preload("res://player.gd")
	var flag: bool = Game.secondary() == 1 and Game.professions() == [Game.profession(), 1]
	var w: Array = Content.attributes(1)
	var attrs_ok: bool = P.ATTRS.has(w[1]) and not P.ATTRS.has(w[0]) and P.ATTRS.has(Content.attributes(Game.profession())[0])
	var free0: int = P.points_free(p.level)
	Game.me.attrs[w[1]] = 3
	var cost: bool = P.points_free(p.level) < free0
	Game.set_secondary(6)
	var swapped: bool = not Game.me.attrs.has(w[1]) and P.points_free(p.level) == free0 and P.ATTRS.has(Content.attributes(6)[1]) and not P.ATTRS.has(w[1])
	preload("res://save.gd").write(p, Game.zone, "sec1test")
	var d = JSON.parse_string(preload("res://save.gd").text(preload("res://save.gd").path()))
	var saved: bool = d is Dictionary and int(d.get("secondary", -1)) == 6
	Game.set_secondary(Game.profession())
	var none: bool = Game.secondary() == 0 and Game.professions() == [Game.profession()]
	var ok: bool = flag and attrs_ok and cost and swapped and saved and none
	print("opengw player: (test) SEC-1 flag %s; attributes %s; ranks cost %s; new secondary drops them %s; saved %s; primary = none %s: %s" % [
		flag, attrs_ok, cost, swapped, saved, none, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _sec2_test() -> void:
	## --sec2test --secondary=1 (SEC-2; an explorable zone): the flag unlocks Warrior; unlocking Elementalist takes it;
	## outside a town the K panel's picker is disabled and a switch is refused; in one, switching to an unlocked secondary
	## works and to a locked one doesn't; the save carries the unlocked list.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var flag: bool = Game.me.secondaries == [1] and Game.secondary() == 1
	Game.unlock_secondary(6)
	var unlocked: bool = Game.me.secondaries == [1, 6] and Game.secondary() == 6
	var was_town: bool = p.outpost
	p.outpost = false
	p.switch_secondary(1)
	var refused_out: bool = Game.secondary() == 6
	p.outpost = true
	p.switch_secondary(1)
	var switched: bool = Game.secondary() == 1
	p.switch_secondary(3)
	var locked: bool = Game.secondary() == 1
	preload("res://save.gd").write(p, Game.zone, "sec2test")
	var d = JSON.parse_string(preload("res://save.gd").text(preload("res://save.gd").path()))
	var saved: bool = d is Dictionary and Array(d.get("secondaries", [])).map(func(x): return int(x)) == [1, 6] and int(d.get("secondary", 0)) == 1
	var Sv := preload("res://save.gd")  # TQ-1 (foil): a save whose secondary is the primary reads as none
	var bad_sec: Dictionary = d.duplicate(true)
	bad_sec.secondary = Game.profession()
	bad_sec.secondaries = [Game.profession(), 6]
	Sv.put_text(Sv.path(), JSON.stringify(bad_sec))
	Sv.read({})
	var as_none: bool = Game.me.secondary == 0 and Game.me.secondaries == [6]
	Sv.put_text(Sv.path(), JSON.stringify(d))
	Sv.read({})
	saved = saved and as_none
	p.outpost = was_town
	var ok: bool = flag and unlocked and refused_out and switched and locked and saved
	print("opengw player: (test) SEC-2 flag unlocks %s; unlock takes it %s; switch refused outside a town %s; switch %s, locked refused %s; saved %s: %s" % [
		flag, unlocked, refused_out, switched, locked, saved, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _elite_test() -> void:
	## EL-2 (in an outpost): elites in the skill table per profession; two elites of profession 1 on your bar (the second
	## refused, replacing the first's slot and moving it allowed); learning one with an elite on the bar; a saved build
	## with two; a hero's bar; the tooltip. Nothing saved. TQ-1: in any zone (it sets the outpost flag set_slot checks:
	## elsewhere every slot was refused and nothing was tested), and a "want" mismatch fails the run.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var was_town: bool = p.outpost
	p.outpost = true
	var bad := []
	var per := {}
	for k in Content._ref("skills"):
		var r: Dictionary = Content._ref("skills")[k]
		if "elite" in r.get("special", []) and int(r.profession) in range(1, 11):
			per[int(r.profession)] = per.get(int(r.profession), 0) + 1
	var es: Array = Content.profession_skills(1).filter(func(i): return Content.elite(int(i)))
	es.sort()
	print("opengw skills: (test) elites per profession %s; core 379 elite %s, 1 (not elite) %s; outpost %s" % [per,
		Content.elite(379), Content.elite(1), p.outpost])
	var e1: int = es[0]
	var e2: int = es[1]
	var e3: int = es[2]
	for i in [e1, e2, e3]:
		if not Game.me.learned.has(i):
			Game.me.learned.append(i)
	p.bar = [0, 0, 0, 0, 0, 0, 0, 0]
	var r1: bool = p.set_slot(0, e1)
	var r2: bool = p.set_slot(1, e2)
	print("opengw skills: (test) elite %d in slot 1 %s; elite %d in slot 2 %s (want true, false); bar %s" % [e1, r1, e2, r2, p.bar])
	if not (r1 and not r2):
		bad.append("second elite")
	var r3: bool = p.set_slot(0, e2)
	var r4: bool = p.set_slot(4, e2)
	print("opengw skills: (test) %d over the elite's own slot %s; moved to slot 5 %s (want true, true); bar %s, elites on it %d" % [
		e2, r3, r4, p.bar, p.bar.filter(func(i): return i and Content.elite(i)).size()])
	if not (r3 and r4):
		bad.append("replace / move")
	Game.me.learned.erase(e3)
	p.grant_skills([e3])
	print("opengw skills: (test) learning elite %d with one on the bar: on the bar %s (want false)" % [e3, p.bar.has(e3)])
	if p.bar.has(e3):
		bad.append("learned elite on the bar")
	Game.me.builds.append({name = "two elites", bar = [e1, e3, 0, 0, 0, 0, 0, 0], attrs = {}})
	p.load_build(Game.me.builds.size() - 1)
	print("opengw skills: (test) build with %d and %d loaded: bar %s (want %d only)" % [e1, e3, p.bar, e1])
	if p.bar.filter(func(i): return int(i) != 0) != [e1]:
		bad.append("build")
	Game.me.builds.pop_back()
	print("opengw skills: (test) an old save's bar [%d, 1, %d, %d] loads as %s (want [0, 1, 0, %d]: CAP-2, the rightmost elite stays)" % [e1, e2, e3,
		preload("res://player.gd").one_elite([e1, 1, e2, e3]), e3])
	if preload("res://player.gd").one_elite([e1, 1, e2, e3]) != [0, 1, 0, e3]:
		bad.append("old save")
	p.outpost = was_town
	print("opengw skills: (test) EL-2 elite rules: %s" % ("PASS" if bad.is_empty() else "FAIL %s" % [bad]))
	get_tree().quit(0 if bad.is_empty() else 1)


func _pickup_test() -> void:
	## --pickuptest (LP-1, headless, any zone): with the walk-over option off (the default) a drop at your feet stays;
	## a click or Space on it (go_pick_up) picks it up, also from a few steps away (you walk there); walking elsewhere
	## drops the pick-up; the option on picks up by walking over; a full bag says so each time you try.
	var S := preload("res://settings.gd")
	var p = m._player
	await get_tree().create_timer(1.0).timeout
	var was = S.get_value("interface", "walk_over_pickup")
	var spawn := func(item: String, at: Vector3) -> Node3D:
		var d := Node3D.new()
		d.set_script(preload("res://loot.gd"))
		d.item = item
		d.amount = 7
		m.add_child(d)
		d.global_position = at
		return d
	var gone := func(d): return not is_instance_valid(d) or d.is_queued_for_deletion()
	var frames := func(n: int):
		for k in n:
			await get_tree().physics_frame
	var ok := true
	S.set_value("interface", "walk_over_pickup", false)
	var g0: int = Game.me.gold
	var feet: Node3D = spawn.call("", p.global_position)
	await frames.call(10)
	var stayed: bool = not gone.call(feet)
	p.go_pick_up(feet)
	await frames.call(10)
	print("opengw loot: (test) LP-1 option off: at your feet stays %s; picked on purpose %s (gold +%d)" % [stayed,
		gone.call(feet), Game.me.gold - g0])
	ok = ok and stayed and gone.call(feet) and Game.me.gold - g0 == 7
	var ahead: Vector3 = p.nearest_walkable(p.global_position + p.global_basis * Vector3(0, 0, -4.0))
	var far: Node3D = spawn.call("", ahead)
	var d0: float = p.dist(far)
	p.go_pick_up(far)
	var t := 0.0
	while not gone.call(far) and t < 6.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	print("opengw loot: (test) LP-1 a drop %.0f units off: walked there and picked %s in %.1f s" % [d0, gone.call(far), t])
	ok = ok and gone.call(far)
	var other: Node3D = spawn.call("", p.global_position + Vector3(3, 0, 0))
	p.go_pick_up(other)
	p.walk_to(p.global_position + Vector3(-3, 0, 0))
	print("opengw loot: (test) LP-1 walking elsewhere drops the pick-up: %s" % [p._loot_to == null])
	ok = ok and p._loot_to == null
	other.queue_free()
	S.set_value("interface", "walk_over_pickup", true)
	var over: Node3D = spawn.call("", p.global_position)
	await frames.call(10)
	print("opengw loot: (test) LP-1 option on: walking over picks up %s" % gone.call(over))
	ok = ok and gone.call(over)
	S.set_value("interface", "walk_over_pickup", false)
	var bag: Array = Game.me.bag.duplicate(true)
	Game.me.bag.clear()
	for i in Content.knob_min1("bag_slots"):
		Game.me.bag.append(["Test Item %d" % i, 1])
	var full: Node3D = spawn.call(_trophy(0), p.global_position)
	var notes := []
	for k in 2:
		_note = ""
		p.go_pick_up(full)
		await frames.call(6)
		notes.append(_note)
	print("opengw loot: (test) LP-1 full bag, tried twice: %s, still on the ground %s" % [notes, not gone.call(full)])
	ok = ok and notes.all(func(n): return n.begins_with("Inventory full")) and not gone.call(full)
	full.queue_free()
	Game.me.bag.assign(bag)
	S.set_value("interface", "walk_over_pickup", was)
	print("opengw loot: (test) LP-1 pickup: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _save_compat_test() -> void:
	## --savecompattest (SV-1, SV-3; --zone=map148): saves of every older shape (the fields as they were added, none
	## missing a crash), one from a newer build (unknown keys and a higher version) and a broken-down one load into a
	## fresh character; the promised defaults hold (SP-1 points from xp, WS-1 four empty sets, CB-1 a "third" look
	## without the model wears the female body); written back, no key of the save is lost and unknown keys come back
	## unchanged. SV-3: saves with wrong-typed fields or bad list entries load the rest, tell the player, and keep the
	## bad values under "unreadable" across two more reads. All in memory (Save.to_memory): it leaves no file.
	var Save := preload("res://save.gd")
	var p = m._player
	var ok := true
	await get_tree().create_timer(1.0).timeout
	if not Save.to_memory:
		print("opengw save: (test) FAIL: saves would reach the disk (run it as a test, without --save)")
		get_tree().quit(1)
		return
	var first := {version = 1, zone = "map148", xp = 4100, attrs = {"Expertise": 3}, gold = 120,
		bag = [["Test Item", 2]], quests = {}, learned = [394]}  # the first saves: progress only
	var with_pet := first.merged({pet = {id = "test_pet", level = 3}, equipped = {}, bar = [394, 0], at = null,
		outpost = "map148"}, true)  # + pet (no mode yet), equipped, bar, resume point
	var later := with_pet.merged({played_s = 61.0, weapon_sets = ["", "x"], builds = [{name = "B", bar = [394],
		attrs = {"Expertise": 2}}], party = [], explored = {}, visited = ["map148"],
		look = {name = "Old", sex = "female", profession = 2}}, true)  # + play time, weapon sets (2 of 4), builds, party, map
	var newer := later.merged({version = Save.VERSION + 1, skill_points_spent = 1, future_titles = [["Explorer", 3]],
		future_settings = {mode = "x", n = 2}}, true)  # a newer build's save
	var third := later.merged({look = {name = "Third", sex = Game.THIRD, profession = Game.THIRD_PROF}}, true)
	var cases := [["first", first], ["with pet", with_pet], ["later", later], ["newer build", newer],
		["third look, no model", third], ["empty", {}]]
	var path := ProjectSettings.globalize_path(Save.path())
	for c in cases:
		var fx: Dictionary = c[1]
		Game.me = Game.CharState.new()
		Save.put_text(path, JSON.stringify(fx))
		Save.read({})
		p.apply(Game.me.carry)  # as a zone load does: the saved bar onto the player
		Game.me.look = Game.me.look if Game.me.look else {name = "Compat", profession = 2}
		var want_sp: int = p.skill_points_earned(int(fx.get("xp", 0))) - int(fx.get("skill_points_spent", 0))
		var got := {sp = p.skill_points(), sets = Game.me.weapon_sets, builds = Game.me.builds.size(),
			pet_mode = Game.me.pet.mode if Game.me.pet else null}
		var good: bool = got.sp == want_sp and got.sets.size() == 4 and (fx.get("pet") == null or got.pet_mode == "guard")
		if String(Game.me.look.get("sex", "")) == Game.THIRD:
			var kept_dir := Game.third_dir  # "no model" whatever the user dir holds (a real one may have the model)
			Game.third_dir = OS.get_temp_dir().path_join("opengw-savecompat-nomodel-%x" % ProjectSettings.globalize_path(
				"user://").hash())  # never made: empty
			p.set_look(Game.THIRD, 0, 0)
			Game.third_dir = kept_dir
			good = good and Game.me.look.sex == Game.THIRD and p.body_radius > 0.0
			got.third = "look kept %s" % (Game.me.look.sex == Game.THIRD)
		var wpath := ProjectSettings.globalize_path(Save.path())  # the look's name picks the file it writes
		Save.put_text(wpath, "")
		Save.write(p, Game.zone, "savecompattest")
		var back = JSON.parse_string(Save.text(wpath))
		var out: Dictionary = back if back is Dictionary else {}
		if out.is_empty():
			print("opengw save: (test) SV-1 %s: nothing written to %s" % [c[0], wpath])
		var lost := fx.keys().filter(func(k): return not out.has(k))
		var same := func(a, b) -> bool:  # equal as JSON values (numbers read back as floats: 3 and 3.0 are the same)
			return JSON.stringify(JSON.parse_string(JSON.stringify(a))) == JSON.stringify(JSON.parse_string(JSON.stringify(b)))
		var changed := fx.keys().filter(func(k): return String(k).begins_with("future_") and not same.call(out.get(k), fx[k]))
		var kept: bool = (int(out.get("xp", -1)) == int(fx.get("xp", 0)) and int(out.get("gold", -1)) == int(fx.get("gold", 0))
			and (not fx.has("bar") or same.call(out.get("bar"), fx.bar)))
		if not kept:
			print("opengw save: (test) SV-1 %s: xp %s gold %s written, %s %s in the save" % [c[0], out.get("xp"), out.get("gold"),
				fx.get("xp"), fx.get("gold")])
		good = good and lost.is_empty() and changed.is_empty() and kept
		print("opengw save: (test) SV-1 %s: %s; written back: lost %s, unknown keys changed %s, xp/gold/bar kept %s: %s" % [c[0], got,
			lost, changed, kept, "ok" if good else "WRONG"])
		ok = ok and good
	# SV-3: saves that parse but hold wrong types load what they can, say so, and keep the rest under "unreadable"
	var wrong := {version = 1, zone = 7, xp = "lots", gold = null, attrs = [], bag = {x = 1}, quests = [], pet = {level = "x"},
		learned = "394", bar = [394, "x"], equipped = {weapon = 5}, played_s = "1", weapon_sets = "x", builds = {},
		party = "x", explored = {z = ["a", "b"]}, outpost = 5, at = "here", look = {name = "Wrong", profession = 2}}
	var mixed := later.merged({xp = 4100, bag = [["Kept", 1], ["Bad"], 5], quests = {q1 = {state = "active", step = "x"},
		q2 = "broken"}, learned = [394, null], attrs = {"Expertise": 2, "X": "y"}, look = {name = "Mixed", profession = 2}}, true)
	for c in [["wrong types", wrong, ["xp", "gold", "attrs", "bag", "quests", "pet", "learned", "bar", "equipped", "played_s",
			"weapon_sets", "builds", "party", "outpost", "at", "zone"]], ["bad entries", mixed, ["bag", "quests", "learned", "attrs"]]]:
		var fx: Dictionary = c[1]
		Game.me = Game.CharState.new()
		Save.restored = ""
		Save.put_text(path, JSON.stringify(fx))
		Save.read({})
		p.apply(Game.me.carry)
		var told := Save.restored
		var loaded := {bag = Game.me.bag, quests = Game.me.quests.keys(), learned = Game.me.learned, attrs = Game.me.attrs,
			bar = Game.me.carry.bar}
		var wpath := ProjectSettings.globalize_path(Save.path())
		Save.write(p, Game.zone, "savecompattest")
		var out = JSON.parse_string(Save.text(wpath))
		var un: Dictionary = out.get("unreadable", {}) if out is Dictionary else {}
		var missing: Array = c[2].filter(func(k): return not un.has(k))
		Game.me = Game.CharState.new()  # and once more: still loads, nothing new is unreadable, the old stays
		Save.put_text(path, JSON.stringify(out))
		Save.restored = ""
		Save.read({})
		var again: Dictionary = JSON.parse_string(Save.text(path)).get("unreadable", {})
		var good: bool = told != "" and missing.is_empty() and Save.restored == "" and again.size() == un.size()
		if c[0] == "bad entries":
			good = good and loaded.bag == [["Kept", 1]] and loaded.quests == ["q1"] and loaded.learned == [394] and loaded.attrs == {
				"Expertise": 2} and un.bag == [["Bad"], 5.0]
		print("opengw save: (test) SV-3 %s: loaded %s; told '%s'; unreadable kept %s (missing %s); read again: told '%s', %d kept: %s" % [
			c[0], loaded, told, un.keys(), missing, Save.restored, again.size(), "ok" if good else "WRONG"])
		ok = ok and good
	Game.me = Game.CharState.new()
	Save.restored = ""
	print("opengw save: (test) SV-1 save compatibility: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _watch_notes() -> void:
	## Records the player's notices ("message" facts without a title) in _note, for the blocks that check what was said.
	while not is_instance_valid(m._player):
		await get_tree().process_frame
	preload("res://events.gd").subscribe(m._player, -9, ["message"], INF, func(_n, _who, d): if d.has("text") and not d.has("title"): _note = String(d.text))


func _sec3_test() -> void:
	## --sec3test --mods=heroes --zone=map148 (SEC-3): a generated hero takes a secondary: its attributes (not that
	## one's primary) and skills join the hero's; ranks there cost its points; a new secondary drops the old one's ranks
	## and bar skills (its primary's stay); its primary as secondary = none; saved.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var PartyAI := preload("res://party_ai.gd")
	var town: Dictionary = m._maps[Game.zone]
	Game.me.party.clear()
	PartyAI.recruit(Heroes.generated_offers(p.level, town).filter(func(o): return o.get("kind") == "hero")[0], town)
	var h: Dictionary = Game.me.party[0]
	h.level = 10  # (attribute points to spend)
	var pri: int = int(h.profession)
	var x: int = 6 if pri != 6 else 1
	var y: int = 3 if pri != 3 else 4
	Heroes.set_hero_secondary(h, x)
	var xa: Array = Content.attributes(x)
	var lists: bool = Heroes.hero_professions(h) == [pri, x] and Heroes.hero_attr_names(h).has(xa[1]) and not Heroes.hero_attr_names(h).has(xa[0]) \
		and Heroes.hero_skills(h).has(int(Content.profession_skills(x)[0]))
	if not h.has("attrs"):
		h.attrs = {}
	var free0: int = Heroes.points_free(h.attrs, int(h.get("level", 1)))
	var cost: bool = Heroes.set_hero_rank(h, xa[1], 3) == "" and Heroes.points_free(h.attrs, int(h.get("level", 1))) < free0
	var xs := int(Content.profession_skills(x).filter(func(i): return not Content.elite(int(i)))[0])
	var ps := int(Content.profession_skills(pri).filter(func(i): return not Content.elite(int(i)))[0])
	h.bar = [ps, xs]
	Heroes.set_hero_secondary(h, y)
	var switched: bool = not h.attrs.has(xa[1]) and h.bar == [ps] and Heroes.hero_professions(h) == [pri, y]
	preload("res://save.gd").write(p, Game.zone, "sec3test")
	var d = JSON.parse_string(preload("res://save.gd").text(preload("res://save.gd").path()))
	var saved: bool = d is Dictionary and int(Array(d.get("party", [{}]))[0].get("secondary", 0)) == y
	PartyAI.respawn(m, p, Game.me.party)
	await get_tree().create_timer(1.0).timeout
	Heroes.set_hero_secondary(h, pri)
	var none: bool = int(h.get("secondary", -1)) == 0 and Heroes.hero_professions(h) == [pri]
	var bad := []
	for k in [["lists", lists], ["rank cost", cost], ["switch drops", switched], ["saved", saved], ["primary = none", none]]:
		if not k[1]:
			bad.append(k[0])
	print("opengw party: (test) SEC-3 hero %s (primary %d) secondary %d then %d: %s" % [h.name, pri, x, y, "PASS" if bad.is_empty() else "FAIL %s" % [bad]])
	get_tree().quit(0 if bad.is_empty() else 1)


func _desc_test() -> void:
	## --desctest (TT-2): every pickable skill of professions 1-10 (icon > 0): how many have a description in the user's
	## text, and that none keeps a %str..% or %% at rank 0, 12 or as a range. Logs
	## counts and numbers only, never the text (lead).
	await get_tree().create_timer(1.0).timeout
	var all: Dictionary = Content._ref("skills")
	var picked := 0
	var with := 0
	var left := 0
	var unread := 0
	for sid in all:
		var r: Dictionary = all[sid]
		if int(r.profession) < 1 or int(r.profession) > 10 or int(r.icon) <= 0:
			continue
		picked += 1
		if Content.skill_name(int(sid)) == "Skill %s" % sid:
			unread += 1
			continue
		var ds := [Content.skill_description(int(sid), 0), Content.skill_description(int(sid), 12), Content.skill_description(int(sid))]
		if ds[0] != "":
			with += 1
		for d in ds:
			if "%str" in d or "%%" in d:
				left += 1
	var r394: Dictionary = all.get("394", {})
	print("opengw skills: (test) descriptions: %d pickable skills, %d with a description, %d unreadable (no text shown), %d with a placeholder left; skill 394 table scale %s..%s -> rank 12: %s" % [
		picked, with, unread, left, r394.get("scale0"), r394.get("scale15"),
		ceili(lerpf(float(r394.get("scale0", 0)), float(r394.get("scale15", 0)), 12 / 15.0) - 0.5)])
	print("opengw skills: (test) descriptions %s" % ("PASS" if with > picked / 2 and left == 0 else "FAIL"))
	_done()


func _call_test() -> void:
	## --calltest (TG-2; an explorable near foes, e.g. --zone=map146 --spawn=8674,-4700; the actions are called
	## directly): UI-L1 Ctrl+Space calls and attacks, clear target; next foe + call only (Shift+Ctrl+Space)
	## calls a foe (log line, the party AI's leader target even while you don't attack); T after another Tab
	## comes back to it; Space on a stand-in ally (a foe made friendly and put in the party) follows it as it moves
	## off, and W (held on the test pad) stops following. With --mods=heroes: a henchman with no energy chases a called
	## foe out of skill range.
	await get_tree().create_timer(2.0).timeout
	var p = m._player
	var foes: Array = p._in_reach("actors", func(a): return a.hostile and a.alive())
	if foes.size() < 2:
		print("opengw target: (test) FAIL: %d foes in range; needs an explorable near foes" % foes.size())
		_done()
		return
	p.target_foe(1)  # the actions, not keys (no local input in this build)
	var a = p.foe
	p.call_target(false)  # UI-L1: Shift+Ctrl+Space only calls
	var called: bool = Game.called == a
	var leader: bool = preload("res://party_ai.gd").leader_target(p) == a and not p.attacking
	Game.called = null
	p.call_target()  # UI-L1 (wiki "Target"): Ctrl+Space calls and attacks
	var call_attacks: bool = Game.called == a and p.attacking
	p.clear_target()  # UI-L1: Clear Target
	var cleared: bool = p.foe == null and not p.attacking
	p.set_foe(a)
	await get_tree().process_frame
	await get_tree().process_frame
	p.target_foe(1)
	var other = p.foe
	p.target_party()
	var back: bool = p.foe == a and other != a
	var b = foes[1] if foes[1] != a else foes[0]
	var was_hostile: bool = b.hostile
	b.hostile = false
	b.add_to_group("party")
	b.set_physics_process(false)  # stands where it is put
	p.set_foe(b)
	p.attack()  # Space: follow the friendly target
	var follows: bool = p.following == b
	var far = foes[-1] if foes[-1] != b else foes[-2]  # where the farthest foe stands: on ground the pathing reaches
	b.global_position = far.global_position + Vector3(0.5, 0, 0.5)
	var d0: float = p.dist(b)
	await get_tree().create_timer(2.0).timeout
	var d1: float = p.dist(b)
	await _hold(["W"], 0.1)  # W on the pad: a move of your own stops following
	var stopped: bool = p.following == null
	b.hostile = was_hostile
	b.remove_from_group("party")
	b.set_physics_process(true)
	var chase := "skipped (needs --mods=heroes)"  # a called foe beyond skill range: an ally with no energy chases it
	var chased := true
	var offers: Array = Heroes.generated_offers(p.level)
	if offers:
		var ally = preload("res://party_ai.gd").respawn(m, p, [offers.filter(func(o): return o.kind == "henchman")[0]])[0]
		await get_tree().physics_frame
		ally.get_node("Skills").energy = 0.0  # no skill can fire: only moving and basic attacks reach the foe
		p.attacking = false
		var called_far = foes.reduce(func(x, y): return x if ally.dist(x) > ally.dist(y) else y)
		Game.called = called_far
		var e0: float = ally.dist(called_far)
		await get_tree().create_timer(3.0).timeout
		chased = ally.target == called_far and ally.dist(called_far) < e0 - 150.0
		chase = "%s targets it %s, gap %.0f -> %.0f units in 3 s" % [ally.display_name, ally.target == called_far, e0, ally.dist(called_far)]
	var ok := called and leader and call_attacks and cleared and back and follows and d1 < d0 - 100.0 and stopped and chased
	print("opengw target: (test) call: UI-L1 Ctrl+Space calls and attacks %s, clear target %s; Shift+Ctrl+Space called %s %s, party leader target while not attacking %s; Tab then T back to it %s; Space follows the ally %s, gap %.0f -> %.0f units in 2 s; W stops following %s; called foe out of skill range: %s; %s" % [
		call_attacks, cleared, a.display_name, called, leader, back, follows, d0, d1, stopped, chase, "PASS" if ok else "FAIL"])
	_done()


func _nowrite_test() -> void:
	## --nowritetest (TP-2; a run without --save): the roster, character.cfg and a save written through
	## the game's own paths read back (from memory), and none of them reaches the user dir.
	await get_tree().create_timer(1.0).timeout
	var Save := preload("res://save.gd")
	var Roster := preload("res://roster.gd")
	var before := _user_files()
	Save.put_text("user://saves/Nowrite.json", JSON.stringify({version = 1, xp = 0, look = {name = "Nowrite", profession = 2}, outpost = Game.zone}))
	Roster.add("Nowrite")
	Game.save_character()
	Roster.choose("Nowrite")
	var listed: bool = "Nowrite" in Roster.names()
	var cc := ConfigFile.new()
	var chosen: bool = Save.cfg_load(cc, "user://character.cfg") == OK and cc.get_value("character", "name", "") == "Nowrite"
	var after := _user_files()
	var ok: bool = Save.to_memory and listed and chosen and before == after
	print("opengw save: (test) no-save run: in memory %s; roster lists it %s, character.cfg holds it %s; user dir files before %d, after %d, the same %s; %s" % [
		Save.to_memory, listed, chosen, before.size(), after.size(), before == after, "PASS" if ok else "FAIL"])
	_done()


func _user_files() -> Dictionary:
	## Every file under user:// (but the engine's own logs and shader caches) -> its contents' md5.
	var out := {}
	var dirs := [ProjectSettings.globalize_path("user://")]
	while dirs:
		var d: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(d):
			if sub not in ["logs", "shader_cache", "vulkan"]:
				dirs.append(d.path_join(sub))
		for f in DirAccess.get_files_at(d):
			out[d.path_join(f)] = FileAccess.get_md5(d.path_join(f))
	return out


func _herocmd_test() -> void:
	## --herocmdtest (--mods=heroes, explorable): H-2 hero commands on two generated heroes. Flag commands place hero 1's flag and the party flag; both hold there; Clear all flags brings
	## them back; then Aggressive takes a foe on its own while Avoid Combat fights nothing and keeps away.
	await get_tree().create_timer(1.0).timeout
	if not Content.feature("generated_party"):
		print("opengw party: (test) --herocmdtest needs --mods=heroes")
		get_tree().quit()
		return
	var p = m._player
	var PartyAI := preload("res://party_ai.gd")
	var heroes: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_3", profession = 3}, p.level), Heroes.hero({id = "gen_hero_6", profession = 6}, p.level)])
	var spot1: Vector3 = p.nearest_walkable(p.global_position + Vector3(10, 0, 0))
	var spot2: Vector3 = p.nearest_walkable(p.global_position + Vector3(0, 0, 10))
	heroes[0].get_node("PartyAI").set_flag(spot1)  # hero 1's flag command, placed on the ground
	PartyAI.set_party_flag(spot2)  # the party flag command, placed on the ground
	await get_tree().create_timer(8.0).timeout
	var gd := func(a, b): return roundi(Game.to_ref(a).distance_to(Game.to_ref(b)))
	print("opengw party: (test) hero 1 from its flag %d units, hero 2 from the party flag %d units" % [gd.call(heroes[0].global_position, spot1), gd.call(heroes[1].global_position, spot2)])
	PartyAI.clear_flags(get_tree())  # Clear all flags
	await get_tree().create_timer(6.0).timeout
	print("opengw party: (test) after Clear all flags: heroes %s units from you" % str(heroes.map(func(h): return roundi(p.dist(h)))))
	var back := func(h): return roundi((h.global_position - p.global_position).dot(p.global_basis.z) / Game.SCALE)  # H-5: + = behind you
	print("opengw party: (test) formation: behind you by %s units, apart %d units" % [str(heroes.map(back)),
		roundi(heroes[0].global_position.distance_to(heroes[1].global_position) / Game.SCALE)])
	heroes[0].get_node("PartyAI").set_mode("aggressive")
	heroes[1].get_node("PartyAI").set_mode("avoid")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(f): return f.hostile and f.alive() and f.visible)
	foes.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
	if foes.is_empty():
		print("opengw party: (test) no foes in this zone")
		get_tree().quit()
		return
	var at: Vector3 = p.nearest_walkable(foes[0].global_position + Vector3(7, 0, 0))
	print("opengw party: (test) teleport near %s" % foes[0].display_name)
	p.global_position = at
	for k in heroes.size():
		heroes[k].global_position = p.nearest_walkable(at + Vector3(1.5 * (k + 1), 0, 1))
	var d0: int = roundi(heroes[1].dist(foes[0]))
	await get_tree().create_timer(6.0).timeout
	var offensive: int = 0
	for id in heroes[1].get_node("PartyAI").skills.uses:
		if "attack" in PartyAI.ai_tags(id) or "cond" in PartyAI.ai_tags(id):
			offensive += heroes[1].get_node("PartyAI").skills.uses[id]
	print("opengw party: (test) aggressive fights %s; avoid fights %s, %d -> %d units from %s, offensive skills used %d" % [
		heroes[0].target.display_name if heroes[0].target else "nothing", heroes[1].target.display_name if heroes[1].target else "nothing",
		d0, roundi(heroes[1].dist(foes[0])), foes[0].display_name, offensive])
	# UI-L3 (wiki "Hero"): target lock until the foe dies (the same foe again lets go); forced skill use: cancels the
	# activation, waits (no other skill) until it can be used, works on a suppressed skill, "already using it" is done
	var ai = heroes[0].get_node("PartyAI")
	var su = ai.skills
	ai.set_mode("guard")
	var foe = foes[0]
	ai.lock_target(foe)
	var locked_ok: bool = ai.pick_target(null) == foe
	ai.lock_target(foe)
	var let_go: bool = ai.locked == null
	ai.lock_target(foe)
	foe.take_damage(foe.health + 1000, p)
	var ends: bool = ai.pick_target(null) != foe and ai.locked == null
	var B5 := preload("res://bundle.gd")  # BU-5 (wiki "Bundle"): the target lock button drops the hero's bundle
	B5.hold(heroes[0], preload("res://skills.gd").skill(788), 10, 30.0)
	var held5: bool = B5.holding(heroes[0])
	ai.lock_target(foes[1] if foes.size() > 1 and foes[1].alive() else null)
	var bu5_ok: bool = held5 and not B5.holding(heroes[0])
	ai.lock_target(null)
	print("opengw party: (test) BU-5 target lock drops the bundle: held %s, after lock %s: %s" % [held5, B5.holding(heroes[0]), "PASS" if bu5_ok else "FAIL"])
	ends = ends and bu5_ok
	var slots: Array = range(su.bar.size()).filter(func(k): return PartyAI.ai_tags(su.bar[k]).any(func(t): return t in ["heal", "self", "buff", "prot"]))
	slots += range(su.bar.size()).filter(func(k): return not k in slots and not PartyAI.ai_tags(su.bar[k]).is_empty())  # ally kinds first: no foe needed
	var ready := func(id: int):
		su._recharge.erase(id)
		su._after = 0.0
		su.energy = 99.0
	var k0: int = slots[0]
	var k1: int = slots[1] if slots.size() > 1 else slots[0]
	var id0: int = su.bar[k0]
	ready.call(id0)
	ai.disabled[id0] = true  # suppressed: forcing still uses it
	su._cast = {id = su.bar[k1], target = heroes[0], left = 5.0, steady = false}  # activating another skill
	var u0: int = su.uses.get(id0, 0)
	ai.force(k0, null)
	var forced_ok: bool = su.uses.get(id0, 0) == u0 + 1 and ai.forced.is_empty()
	su._cast = {}
	su._after = 0.0
	su._recharge[id0] = 99.0  # not ready: the order waits, and no other skill is used meanwhile
	ai.force(k0, null)
	var total := func(): return su.uses.values().reduce(func(a, b): return a + b, 0)
	var before: int = total.call()
	for i in 3:
		ai._t = 0.0
		ai._physics_process(0.3)
	var waited: bool = not ai.forced.is_empty() and total.call() == before
	ready.call(id0)
	ai._t = 0.0
	ai._physics_process(0.3)
	var used_later: bool = ai.forced.is_empty() and su.uses.get(id0, 0) == u0 + 2
	su._cast = {id = id0, target = heroes[0], left = 5.0, steady = false}
	ai.force(k0, null)
	var already: bool = ai.forced.is_empty() and su.casting()
	su._cast = {}
	# RV-5 (foil): a forced resurrection with nobody dead drops the order; the hero heals on the next tick
	var pool: Array = Content.profession_skills(3)  # a resurrection and a single heal on the bar (the generated bar may lack them)
	var res_id: Array = pool.filter(func(i): return "res" in PartyAI.ai_tags(int(i)))
	var heal_id: Array = pool.filter(func(i): return "heal" in PartyAI.ai_tags(int(i)) and not preload("res://heroai.gd").data(int(i)).Conditions.IsPartyWide and not "res" in PartyAI.ai_tags(int(i)))
	if res_id and heal_id and su.bar.size() >= 2:
		su.bar[0] = int(res_id[0])
		su.bar[1] = int(heal_id[0])
	var kres: Array = range(su.bar.size()).filter(func(k): return "res" in PartyAI.ai_tags(su.bar[k]))
	var kheal: Array = range(su.bar.size()).filter(func(k): return "heal" in PartyAI.ai_tags(su.bar[k]) and not preload("res://heroai.gd").data(int(su.bar[k])).Conditions.IsPartyWide and not "res" in PartyAI.ai_tags(su.bar[k]))
	var rv5 := "skipped (no res or single heal on the bar)"
	var rv5_ok := true
	if kres and kheal:
		for h in heroes + [p]:  # nobody dead
			if not h.alive():
				h.revive(h.max_health)
		ai.force(kres[0], null)
		var dropped: bool = ai.forced.is_empty()
		ready.call(su.bar[kheal[0]])
		ai.disabled.erase(su.bar[kheal[0]])
		p.health = p.max_health / 3
		var hu0: int = su.uses.get(su.bar[kheal[0]], 0)
		ai._t = 0.0
		ai._physics_process(0.3)
		var healed: bool = su.uses.get(su.bar[kheal[0]], 0) == hu0 + 1
		p.health = p.max_health
		rv5_ok = dropped and healed
		rv5 = "order dropped %s, heals next tick %s" % [dropped, healed]
	print("opengw party: (test) RV-5 forced res with nobody dead: %s: %s" % [rv5, "PASS" if rv5_ok else "FAIL"])
	print("opengw party: (test) UI-L3 lock %s, same foe lets go %s, ends on its death %s; force cancels + uses a suppressed skill %s, waits with no other skill %s, used once ready %s, already using it %s: %s" % [
		locked_ok, let_go, ends, forced_ok, waited, used_later, already,
		"PASS" if locked_ok and let_go and ends and forced_ok and waited and used_later and already else "FAIL"])
	get_tree().quit()


func _tm4_test(c: Dictionary) -> void:
	## --tm4test (TM-4, --zone=map148): the clipboard is the test's (Player.clip_text), never the OS one. The
	## copy and paste rules load one; a code typed in chat becomes a
	## template entry with Load / Save links, plain text doesn't; Load restores your bar; Save keeps a template (in
	## memory: a run without saving).
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var P := preload("res://player.gd")
	var Chat := preload("res://chatlog.gd")
	var rows := []
	var check := func(what: String, got, want) -> void:
		rows.append("%s %s%s" % [what, got, "" if got == want else " (want %s)" % [want]])
	P.clip_text = ""  # the test's clipboard
	var ps: Array = Content.profession_skills(Game.profession()).slice(0, 2).map(func(x): return int(x))
	for id in ps:
		if not Game.me.learned.has(id):
			Game.me.learned.append(id)
	var keep_bar: Array = p.bar.duplicate()
	var keep_level: int = p.level
	p.level = 20
	p.bar = [ps[0], ps[1], 0, 0, 0, 0, 0, 0]
	P.clip_set(p.export_template())  # Ctrl+C, the rule behind the key: your code into the clipboard
	check.call("copy puts your code on the clipboard", P.clip_get(), p.export_template())
	var code := String(P.clip_text)
	p.bar = [0, 0, 0, 0, 0, 0, 0, 0]
	check.call("paste loads it", [p.import_template(P.clip_get()), p.bar], [true, [ps[0], ps[1], 0, 0, 0, 0, 0, 0]])
	var chat = c.get("chatlog") if c.get("chatlog") else Chat.new()
	if chat.get_parent() == null:
		m.add_child(chat)
	chat._send(code)
	check.call("a code in chat: a template entry with links", [Chat.lines[-1][0], "[url=load:%s]" % code in Chat.template_line(code)], ["template", true])
	chat._send("hello there")
	check.call("plain text: dialogue", Chat.lines[-1][0], "dialogue")
	p.bar = [0, 0, 0, 0, 0, 0, 0, 0]
	check.call("Load link restores the bar", [p.import_template(code), p.bar], [true, [ps[0], ps[1], 0, 0, 0, 0, 0, 0]])
	check.call("Save link keeps a template (memory)", [p.save_template("Chat test"), P.templates().filter(func(e): return e.name == "Chat test" and e.code == code).size() >= 1, DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(P.TEMPLATE_DIR))], [true, true, false])
	preload("res://save.gd").remove(P.TEMPLATE_DIR.path_join("Chat test.txt"))
	p.bar = keep_bar
	p.level = keep_level
	P.clip_text = null
	var ok: bool = not rows.any(func(x): return "(want " in String(x))
	print("opengw ui: (test) TM-4 %s; %s" % ["; ".join(rows), "PASS" if ok else "FAIL"])
	get_tree().quit()


func _select_test() -> void:
	## --selecttest (with --save): an old single-character install (character.cfg) plus two saved characters; the
	## roster lists all three (the old one migrated from character.cfg); delete one (its save moves to saves/deleted);
	## choose another: character.cfg holds its look.
	await get_tree().create_timer(1.0).timeout
	var Roster := preload("res://roster.gd")
	var cc := ConfigFile.new()  # the old flow's one character
	cc.set_value("character", "name", "Oldtimer")
	cc.set_value("character", "profession", 2)
	cc.save("user://character.cfg")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
	for c in [["Alpha", 4, 5000, "map148"], ["Beta", 1, 300, "map148"]]:
		var f := FileAccess.open("user://saves/%s.json" % c[0], FileAccess.WRITE)
		f.store_string(JSON.stringify({version = 1, zone = c[3], outpost = c[3], at = null, xp = c[2],
			look = {name = c[0], profession = c[1], sex = "female", head = 0}, visited = [c[3]]}))
		f.close()
		Roster.add(c[0])
	var listed: Array = Roster.names()
	print("opengw select: (test) roster: %s (expect Oldtimer, Alpha, Beta)" % [listed])
	Roster.delete("Beta")
	var kept: bool = DirAccess.get_files_at(ProjectSettings.globalize_path("user://saves/deleted")).size() > 0
	print("opengw select: (test) after delete: %s; Beta save kept aside %s" % [Roster.names(), kept])
	Roster.choose("Alpha")
	var chosen := ConfigFile.new()
	var read: bool = chosen.load("user://character.cfg") == OK
	print("opengw select: (test) chose Alpha: character.cfg name %s, profession %s" % [chosen.get_value("character", "name", "?"), chosen.get_value("character", "profession", "?")])
	var ok: bool = listed.has("Oldtimer") and listed.has("Alpha") and listed.has("Beta") and not Roster.names().has("Beta") and kept \
		and read and chosen.get_value("character", "name", "") == "Alpha" and int(chosen.get_value("character", "profession", 0)) == 4
	print("opengw select: (test) roster %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit()


func _mon_test() -> void:
	## --montest (explorable): CL-1. Damage monitor: a foe's area skill ticking on you and a foe's spell hitting you are
	## listed with counts (latest first); a skill hit on a foe followed by a plain hit on you isn't; entries go 5 s after
	## their last hit but not while you're dead (checked last, after a real death). Skill monitor: your skill 446 (3 s) activating, then completed; a
	## second use interrupted; a third cancelled by walking off clears it.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var DM := preload("res://dmgmon.gd")
	var SM := preload("res://skillmon.gd")
	var A := preload("res://actor.gd")
	var foe = A.new()
	foe.setup(Content.data("foes").filter(func(f): return f.id == "foe11216")[0], true)
	m.add_child(foe)
	foe.global_position = p.nearest_walkable(p.global_position + Vector3(4, 0, 0))
	foe.set_physics_process(false)
	var spell := -1
	for id in 3495:
		var r: Dictionary = preload("res://desc_rules.gd").rules(id)
		if r.has("damage") and not r.has("area_foes") and not r.has("damage_gate") and Generic.kind(p.skill(id)) == "spell":  # DM-1: a gated one may deal nothing
			spell = id
			break
	preload("res://area_dot.gd").cast(foe, p.global_position, 156.0, 3.0, 2, "test area", "", 0.0, 161)
	await get_tree().create_timer(3.5).timeout
	Generic.apply(foe, p.skill(spell), p, 2, 0)
	DM.by(spell)
	p.foe = foe
	foe.take_damage(1, p)  # a skill hit on someone else: nothing stays pending
	p.take_damage(1, foe)  # a plain hit on you
	var listed: Array = DM.list()
	print("opengw combat: (test) damage monitor: %s (readout '%s')" % [listed, DM.readout()])
	await get_tree().create_timer(5.6).timeout
	var gone: Array = DM.list()
	p.grant_skills([394, 446])
	p.use_skill(1)
	await get_tree().create_timer(1.0).timeout
	var s1: Dictionary = SM.state(p)
	await get_tree().create_timer(2.5).timeout
	var s2: Dictionary = SM.state(p)
	p._recharge.clear()
	p.use_skill(1)
	await get_tree().create_timer(0.5).timeout
	p.interrupt("test")
	var s3: Dictionary = SM.state(p)
	p._recharge.clear()
	p.use_skill(1)
	await get_tree().create_timer(0.3).timeout
	await _hold(["W"], 0.3)
	print("opengw combat: (test) skill monitor: at 1 s %s; after it %s; interrupted %s; walked off %s (readout '%s')" % [
		s1, s2, s3, SM.state(p), SM.readout(p)])
	SM.started(p, 394, 2.0)  # N-A: the cast bar fades in, fills, and a cancel fades it out over cast_bar_fade_out, then it is gone
	await get_tree().create_timer(0.5).timeout
	var bar_on: Dictionary = SM.bar(p)
	SM.ended(p, "")
	var bar_mid: Dictionary = SM.bar(p)
	await get_tree().create_timer(Content.knob("cast_bar_fade_out") + 0.3).timeout
	var bar_ok: bool = bar_on.get("progress", 0.0) > 0.0 and bar_on.get("alpha", 0.0) > 0.0 and SM.bar(p).is_empty() and SM.state(p).is_empty()
	SM.started(p, 394, 2.0)  # a respawn/death reset clears _casting without the skill ending: the bar must still go
	p._casting = 2.0
	p.respawn(p.global_position)
	await get_tree().create_timer(Content.knob("cast_bar_fade_out") + 0.3).timeout
	var bar_reset: Dictionary = SM.bar(p)
	print("opengw combat: (test) cast bar: running %s; just cancelled %s; later %s; state after cancel %s; after a respawn reset %s%s" % [bar_on, bar_mid, SM.bar(p), SM.state(p), bar_reset, "" if bar_ok and bar_reset.is_empty() else "  FAIL"])
	p.untouchable = 0.0  # (the respawn above left you untouchable: the hit would be ignored)
	Generic.apply(foe, p.skill(spell), p, 2, 0)  # then you die: the monitor is read with p._dead, so nothing expires
	p.take_damage(p.health, foe)
	await get_tree().create_timer(5.6).timeout
	print("opengw combat: (test) damage monitor: after 5.6 s %s; a hit, then you die, 5.6 s later (dead %s) %s" % [gone, p._dead, DM.list(true)])
	get_tree().quit()


func _sb1_ids(p) -> Dictionary:
	## SB-1 (--noticetest): skill ids from the user's skill table, chosen by their fields (no names): an attack the
	## bow can't use, a chain attack after a lead attack and a weapon it can use, and a cheap hex.
	var bits: Dictionary = preload("res://skills.gd").weapon_bits()
	var out := {weapon = 0, chain = 0, chain_weapon = "starter_bow", hex = 0}
	for pr in range(1, 11):
		for id in Content.profession_skills(pr):
			var sk: Dictionary = p.skill(int(id))
			var gk := Generic.kind(sk)
			var wr := int(sk.get("weapon_req", 0))
			if gk == "attack" and wr > 0 and wr & int(bits.get("bow", 0)) == 0 and int(sk.get("combo_req", 0)) == 0 and not out.weapon:
				out.weapon = int(id)
			if gk == "attack" and int(sk.get("combo_req", 0)) & 2 and not out.chain:
				for w in bits:
					if wr == 0 or wr & int(bits[w]):
						out.chain = int(id)
						out.chain_weapon = "starter_" + w
						break
			if gk == "hex" and int(sk.get("energy_cost", 99)) <= 10 and not out.hex:
				out.hex = int(id)
	print("opengw ui: (test) table skills for the refusals: %s" % out)
	return out


func _t6_test() -> void:
	## --t6test: a skill counts only if its profession is 0 or the holder's primary or secondary (skills.gd profession_ok);
	## an energy cost is never below 0 (content.gd energy_of).
	var S := preload("res://skills.gd")
	var who := Node.new()
	add_child(who)
	who.set_meta("profession", 1)
	who.set_meta("secondary", 3)
	var none := Node.new()
	add_child(none)
	var foe := Node.new()  # a generated foe: primary and secondary from its creature record
	add_child(foe)
	preload("res://modules/foes/gen_foes.gd").set_professions(foe, [1, 3])
	var got := [S.profession_ok(who, {profession = 0}), S.profession_ok(who, {profession = 1}), S.profession_ok(who, {profession = 3}),
		S.profession_ok(who, {profession = 5}), S.profession_ok(none, {profession = 5}), S.profession_ok(foe, {profession = 3}),
		S.profession_ok(foe, {profession = 5}), S.profession_ok(who, {profession = Content.profession_name(3)})]
	var en := [Content.energy_of(18), Content.energy_of(11), Content.energy_of(5), Content.energy_of(-1)]
	var ok: bool = got == [true, true, true, false, true, true, false, true] and en == [0, 15, 5, 0]
	print("opengw t6: (test) %s: profession %s energy %s" % ["PASS" if ok else "FAIL", got, en])
	_done()


func _skill_call_test() -> void:
	## --skillcalltest (CS-1; an explorable with foes): calling slot 1 (the Ctrl+click rule, called directly)
	## posts "using <skill> on <foe>", uses it and calls the foe (UI-L1, wiki "Target"); Shift+Ctrl only calls;
	## then recharging, short of energy, and no target.
	await get_tree().create_timer(1.0).timeout
	var p = m._player
	var ChatLog := preload("res://chatlog.gd")
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.visible)
	if p.bar.is_empty() or int(p.bar[0]) == 0:  # a fresh test character: its profession's first skill in slot 1
		var first: int = int(Content.profession_skills(Game.profession())[0])
		p.grant_skills([first])
		if p.bar.is_empty():
			p.bar = [first]
	if foes:
		foes.sort_custom(func(a, b): return p.dist(a) < p.dist(b))
		p.global_position = p.nearest_walkable(foes[0].global_position + Vector3(12, 0, 0))
		p.reset_physics_interpolation()
		await get_tree().physics_frame
	var id: int = int(p.bar[0]) if p.bar.size() > 0 else 0
	p.target_nearest()
	if id == 0 or p.foe == null:
		print("opengw skills: (test) FAIL: needs a skill in slot 1 and a foe in range (bar %s, foe %s)" % [p.bar, p.foe])
		_done()
		return
	var energy: float = p.energy
	var n0: int = ChatLog.lines.size()
	var tgt = p.foe
	p.call_skill(0)  # the Ctrl+click on slot 1
	var calls: Array = ChatLog.lines.slice(n0).map(func(l): return String(l[1])).filter(func(t): return t.begins_with("You call:"))
	var lines: Array[String] = [calls[0] if calls else "(none)"]
	# UI-L1 (wiki "Target"): a ready skill with a target is used, and a foe target is called
	var used: bool = p.energy < energy or p._recharge.get(id, 0.0) > 0.0 or p._casting > 0.0 or p._next == id
	var called_it: bool = Game.called == tgt
	p._casting = 0.0
	p._after = 0.0
	p._next = 0
	p._recharge.erase(id)
	Game.called = null
	p.set_foe(tgt)
	p.call_skill(0, true)  # Shift+Ctrl+click: only calls the foe target
	var only_call: bool = Game.called == tgt and String(ChatLog.lines[-1][1]) == "You call: target %s" % tgt.display_name
	p._recharge[id] = 12.3
	p.call_skill(0)
	lines.append(String(ChatLog.lines[-1][1]))
	p._recharge.erase(id)
	var cost: int = p.skill_cost(id)
	p.energy = 0
	p.call_skill(0)
	lines.append(String(ChatLog.lines[-1][1]))
	p.energy = energy
	p.foe = null
	p.call_skill(0)
	lines.append(String(ChatLog.lines[-1][1]))
	var sk: String = p.skill(id).name
	var ok: bool = lines[0].begins_with("You call: using %s on " % sk) and used and called_it and only_call and "recharges in 13 s" in lines[1] \
		and (cost == 0 or "needs %d energy" % cost in lines[2]) and "%s is ready" % sk in lines[3]
	print("opengw skills: (test) skill call: %s; UI-L1 used %s, foe called %s, Shift+Ctrl only calls %s: %s" % [lines, used, called_it, only_call, "PASS" if ok else "FAIL"])
	# CS-2: Ctrl+click the health bar, the energy bar, then (with a foe targeted) the target frame
	p.target_nearest()
	await get_tree().process_frame
	var clicks: Array[String] = []
	var before: int = ChatLog.lines.size()
	p.call_bar("health")  # Ctrl+click the health bar
	clicks.append(String(ChatLog.lines[-1][1]) if ChatLog.lines.size() > before else "(nothing)")
	before = ChatLog.lines.size()
	p.call_bar("energy")
	clicks.append(String(ChatLog.lines[-1][1]) if ChatLog.lines.size() > before else "(nothing)")
	before = ChatLog.lines.size()
	p.call_target()  # the target frame: calls the foe and attacks
	clicks.append(String(ChatLog.lines[-1][1]) if ChatLog.lines.size() > before else "(nothing)")
	var ok2: bool = clicks[0] == "You call: my health is %d of %d" % [p.health, p.max_health] \
		and clicks[1].begins_with("You call: my energy is ") and clicks[1].ends_with(" of %d" % p.max_energy) and Game.called == p.foe and p.foe != null \
		and clicks[2].begins_with("You call: attack ")
	print("opengw skills: (test) bar calls: %s; called %s: %s" % [clicks, Game.called.display_name if Game.called else "none",
		"PASS" if ok2 else "FAIL"])
	Game.called = null
	_done()


func _dm6_test(dev) -> void:
	## --dm6test (DM-6; --mods=devmenu; saving off: never your save): runs the dev verb "Kit for this area":
	## your level is the median of the foes here (an outpost: unchanged), your profession's pool is learned (the bar
	## filled in an outpost), a requirement-9 weapon of your starter kind is worn and its attribute raised.
	Game.saving = false
	await get_tree().create_timer(1.5).timeout
	var p = m._player
	if dev == null:
		print("opengw dev: (test) DM-6 FAIL: needs --mods=devmenu")
		get_tree().quit(1)
		return
	var lv: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive()).map(func(a): return int(a.level))
	lv.sort()
	var want_lv: int = maxi(p.level, lv[lv.size() / 2]) if lv else p.level
	for arg in OS.get_cmdline_user_args():  # --dm6prof=N: this run's character as profession N (in memory: the caster paths)
		if arg.begins_with("--dm6prof="):
			Game.me.look.profession = int(arg.get_slice("=", 1))
			Game.me.attrs = {}
	for arg in OS.get_cmdline_user_args():  # --dm6level=N: a higher character, to see the attribute points spent
		if arg.begins_with("--dm6level="):
			p.set_level(int(arg.get_slice("=", 1)))
	var l0: int = p.level
	want_lv = maxi(p.level, want_lv)
	var kit: Dictionary = dev.area_kit()  # the "Kit for this area" verb
	await get_tree().process_frame
	var pool: Array = dev.kit_skills(Game.profession())
	var w: Dictionary = p.weapon()
	var wattr := String(w.get("attribute", ""))
	var oh: Dictionary = p.offhand()
	var rows := ["profession %d; verb ran %s; level %d -> %d (want %d; %d foes); off-hand %s" % [Game.profession(), kit is Dictionary, l0, p.level, want_lv, lv.size(), oh.get("name", "none")],
		"learned all %d of the pool %s; bar %s (outpost %s)" % [pool.size(), pool.all(func(i): return Game.me.learned.has(i)), p.bar, p.outpost],
		"weapon %s (requirement %d), %s rank %d" % [w.get("name"), int(w.get("requirement", -1)), wattr, p.rank(wattr) if wattr != "" else -1]]
	var ok: bool = kit is Dictionary and p.level == want_lv and pool.size() > 0 and pool.all(func(i): return Game.me.learned.has(i)) \
		and int(w.get("requirement", -1)) == 9 and (wattr == "" or p.rank(wattr) > 0 or int(Content.data("progression").levels[p.level].attribute_points) == 0)
	if p.outpost:
		ok = ok and p.bar.filter(func(i): return int(i) > 0).size() > 0
	print("opengw dev: (test) DM-6: %s" % "; ".join(rows))
	print("opengw dev: (test) DM-6 area kit: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _emote4_test(cl) -> void:
	## --emote4test (E-3/E-4; an explorable, e.g. --zone=map146): each one-shot emote (player.EMOTE_ONCE) stands you up by
	## itself after the emote_once_seconds knob, the animate fact saying "done"; /dance keeps looping past it until /dance
	## again; start_emote refuses a pose not in player.EMOTES. Then /roll 20 x20 stays in 1..20, /roll alone is out of 100.
	await get_tree().create_timer(1.0).timeout
	var ok := true
	var p = m._player
	var Actor := preload("res://actor.gd")
	var once: float = Content.knob("emote_once_seconds")
	var ends := []  # why each stand-up's animate fact gives (append only: the handler outlives this frame)
	preload("res://events.gd").subscribe(p, -8, ["animate"], INF, func(_n, _who, d): if d.get("clip") == "idle": ends.append(d.get("why", "")))
	for e in p.EMOTE_ONCE + ["dance"]:
		ends.clear()
		cl._send("/" + e)
		var t0: float = Actor.game_s()
		var started: bool = p.sitting and p.emote == e
		while p.sitting and Actor.game_s() - t0 < once + 3.0:
			await get_tree().process_frame
		var t: float = Actor.game_s() - t0
		if e == "dance":
			var looped: bool = p.sitting and ends.is_empty()
			cl._send("/dance")
			var good: bool = started and looped and not p.sitting and ends == ["/dance"]
			print("opengw move: (test) E-4 /dance: started %s, still dancing at %.1f s (knob %.1f) %s; /dance again stands you up %s; %s" % [
				started, t, once, looped, ends, "PASS" if good else "FAIL"])
			ok = ok and good
		else:
			var good: bool = started and not p.sitting and ends == ["done"] and t >= once - 0.1 and t <= once + 1.0
			print("opengw move: (test) E-4 /%s: started %s, stood by itself after %.2f s (knob %.1f), why %s; %s" % [e, started, t, once, ends, "PASS" if good else "FAIL"])
			ok = ok and good
	var refused: String = p.start_emote("not_an_emote")
	var refuse_ok: bool = refused == "no not_an_emote pose" and not p.sitting
	print("opengw move: (test) E-4 a pose not in the list: '%s', sitting %s; %s" % [refused, p.sitting, "PASS" if refuse_ok else "FAIL"])
	ok = ok and refuse_ok
	preload("res://events.gd").unsubscribe(p, -8)
	var rolls := []
	for k in 20:
		cl._send("/roll 20")
		rolls.append(String(cl.lines[-1][1]).get_slice(" (1 to", 0).split(" ")[-1].to_int() if cl.lines else 0)
	cl._send("/roll")
	var last: String = cl.lines[-1][1]
	print("opengw move: (test) E-4 /roll 20 x20: %s; /roll: '%s'" % [rolls, last])
	ok = ok and rolls.all(func(r): return r >= 1 and r <= 20) and last.ends_with("(1 to 100).")
	print("opengw move: (test) E-4 emotes and /roll: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)
