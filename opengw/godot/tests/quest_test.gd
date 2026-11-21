extends SceneTree
## The task "open 3 chests" on the quest engine (the _quest core restored from pre-test-cut-2026-11-02, stubs from mission_test):
## the row passes the validator and starts itself, two opens leave it active, the third completes it once (XP, one chat line),
## a fourth adds nothing, and the count carries into a new zone's quest node. Scratch HOME:
##   godot --headless --audio-driver Dummy --path godot --script res://tests/quest_test.gd

const Game := preload("res://game.gd")
const QuestBase := preload("res://quest.gd")
const ChatLog := preload("res://chatlog.gd")

class Hero extends Node3D:
	signal talked(npc)
	signal charmed(animal)
	signal picked(item)
	var xp := 0
	func grant_skills(_s) -> void: pass
	func add_item(_i) -> void: pass
	func gain_xp(n: int, _why) -> void: xp += n

class Foe extends Node3D:
	var id := ""
	var display_name := "foe"
	var hostile := true

var _fails := 0


func _check(name: String, ok: bool) -> void:
	print("quest test: %s %s" % ["ok  " if ok else "FAIL", name])
	if not ok:
		_fails += 1


func _node(hero: Hero, q: Dictionary) -> Node:
	var qn := QuestBase.new()
	root.add_child(qn)
	qn.setup(hero, [q], [])
	return qn


func _open(n: int) -> void:
	for i in n:
		root.get_tree().call_group("quests", "_on_open", "chest")


func _done_lines() -> int:
	return ChatLog.lines.filter(func(l): return String(l[1]).begins_with("Quest complete: Open 3 chests")).size()


func _init() -> void:
	await process_frame
	var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/chests/quests.json"))[0]
	_check("the row passes the validator", QuestBase.problems(q).is_empty())
	var hero := Hero.new()
	root.add_child(hero)
	var qn := _node(hero, q)
	var st: Dictionary = qn.state(q)
	_check("it starts itself: active, first objective, no giver", st.state == "active" and st.step == 0 and q.giver == "")
	_check("the objective reads 'Open 3 chests'", QuestBase.objective_line(q.objectives[0]) == "Open 3 chests")
	_open(2)
	_check("two opens: 2 of 3, still active, no done line", st.state == "active" and st.count == 2 and _done_lines() == 0)
	qn.free()
	qn = _node(hero, q)  # the next zone: a new node on the same saved state
	_check("a new zone's node keeps it going (not restarted)", qn.state(q).state == "active" and qn.state(q).count == 2)
	_open(1)
	_check("the third open completes it: done, +100 XP, one chat line", st.state == "done" and hero.xp == 100 and _done_lines() == 1)
	_open(1)
	_check("a fourth open adds nothing", st.state == "done" and hero.xp == 100 and _done_lines() == 1)
	qn.free()
	qn = _node(hero, q)
	_check("a done task does not start again", qn.state(q).state == "done")
	# kill_map: the tasks' boss kills count only on their map; a presearing kill quest's own "map" stays inert (q059 in map148 counts)
	var tasks: Array = JSON.parse_string(FileAccess.get_file_as_string("res://modules/chests/quests.json"))
	var boss2: Dictionary = tasks.filter(func(r): return r.id == "slay_boss_2")[0]
	var h2 := Hero.new()
	root.add_child(h2)
	var bn := _node(h2, boss2)
	var plain := Foe.new()
	root.add_child(plain)
	plain.set_meta("creature", 3047)
	Game.zone = "map162"
	bn._on_died(plain)
	_check("a plain foe killed on map162 does not count for the boss task (BS-1: target boss)", bn.state(boss2).state == "active")
	plain.set_meta("boss", true)
	Game.zone = "map146"
	bn._on_died(plain)
	_check("a boss killed on map146 does not count for the second boss (kill_map map162)", bn.state(boss2).state == "active")
	Game.zone = "map162"
	bn._on_died(plain)
	_check("the same kill on map162 completes it", bn.state(boss2).state == "done")
	var pq: Dictionary = {}
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://modules/presearing_quests/quests.json")):
		if r.id == "q059":
			pq = r
	var h3 := Hero.new()
	root.add_child(h3)
	var pn := _node(h3, pq)
	pn.state(pq).state = "active"
	pn.state(pq).step = 0
	pn.state(pq).count = 0
	var patrol := Foe.new()
	root.add_child(patrol)
	patrol.id = String(pq.objectives[0].target)
	Game.zone = "map148"
	pn._on_died(patrol)
	_check("q059's kill on map148 (its objective's map is map162) still counts: %s" % str(pn.state(pq).get("count")), int(pn.state(pq).get("count", 0)) == 1)
	print("quest test: %s" % ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	quit(0 if _fails == 0 else 1)
