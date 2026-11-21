extends RefCounted
## SIM-1 (--stresstest=N, an explorable with foes, e.g. --zone=map146 --spawn=8674,-4700 --seed=7): N agents in two
## sides, foes against allies, fight in one zone; prints ms per physics tick by system, RSS per agent and the frames reached.
## Numbers: docs/PERF-BUDGET.md. Flags: --stressframes=F (frames to measure, 600), --stresswall=S (wall seconds cap, 120).

const Game := preload("res://game.gd")
const Content := preload("res://content.gd")
const Actor := preload("res://actor.gd")
const FOES := ["foex1", "foe45433", "foe18225", "foe19374", "foe49996", "foe49998"]


static func rss_mb() -> float:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	while f != null and not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmRSS:"):
			return float(l.trim_prefix("VmRSS:").strip_edges().split(" ")[0]) / 1024.0
	return 0.0


static func run(m: Node, n: int, frames: int, wall_s: float) -> void:
	var tree := m.get_tree()
	await tree.create_timer(1.5).timeout
	var p = m._player
	Game.god = true
	var by_id := {}
	for f in Content.data("foes"):
		by_id[f.id] = f
	var rss0 := rss_mb()
	var cols := int(ceil(sqrt(float(n) / 2.0)))
	var side_a: Array = []
	var side_b: Array = []
	for i in n:
		var foe: bool = i % 2 == 0
		var k: int = i / 2
		var rec: Dictionary = by_id[FOES[k % FOES.size()]]
		var a = Actor.new()
		a.setup(rec, foe)
		m.add_child(a)
		if foe and rec.get("skill_ids"):
			preload("res://modules/foes/foe_ai.gd").arm(a, rec.skill_ids)
		var at: Vector3 = p.global_position + Vector3((6.0 + 1.0 * (k / cols)) * (1 if foe else -1), 0, 1.0 * (k % cols - cols / 2))
		a.global_position = p.nearest_walkable(at)
		a.reset_physics_interpolation()
		a._home = a.global_position
		if foe:
			side_a.append(a)
		else:
			a.master = p
			a.set_party_ai([281, 194])
			side_b.append(a)
	for a in side_a:
		a.group = side_a
	var rss1 := rss_mb()
	print("opengw stress: (test) %d agents placed (%d foes, %d allies); RSS %.0f -> %.0f MB, %.3f MB per agent; %d nodes" % [
		n, side_a.size(), side_b.size(), rss0, rss1, (rss1 - rss0) / maxf(n, 1), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	if not side_a.is_empty():
		Game.called = side_a[0]  # the allies' leader target (party_ai.leader_target)
	Game.prof.clear()
	Game.prof_on = true
	Actor.tick_usec = 0
	var f0 := Engine.get_physics_frames()
	var w0 := Time.get_ticks_usec()
	var peak_nodes := 0
	while Engine.get_physics_frames() - f0 < frames and (Time.get_ticks_usec() - w0) / 1e6 < wall_s:
		await tree.physics_frame
		peak_nodes = maxi(peak_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	var reached := Engine.get_physics_frames() - f0
	var wall := (Time.get_ticks_usec() - w0) / 1e6
	Game.prof_on = false
	var alive_a := side_a.filter(func(a): return is_instance_valid(a) and a.alive()).size()
	var alive_b := side_b.filter(func(a): return is_instance_valid(a) and a.alive()).size()
	var per := func(k: String) -> String: return "%s %.3f" % [k, float(Game.prof.get(k, 0)) / 1000.0 / maxf(reached, 1)]
	print("opengw stress: (test) N=%d frames reached %d of %d in %.1f s wall (%.1f ms/frame wall)" % [
		n, reached, frames, wall, wall * 1000.0 / maxf(reached, 1)])
	print("opengw stress: (test) N=%d ms per tick: actor %.3f, %s, %s, %s, %s, %s" % [
		n, float(Actor.tick_usec) / 1000.0 / maxf(reached, 1), per.call("ai"), per.call("skills"), per.call("path"), per.call("effects"), per.call("combat")])
	var hp := 0  # a seeded run at small N repeats these two numbers: the parity check for a speed-up
	for a in side_a + side_b:
		hp += maxi(a.health, 0) if is_instance_valid(a) else 0
	print("opengw stress: (test) N=%d RSS %.0f MB (%.3f MB per agent over the empty zone), peak nodes %d, alive %d foes %d allies, total hp %d" % [
		n, rss_mb(), (rss_mb() - rss0) / maxf(n, 1), peak_nodes, alive_a, alive_b, hp])
