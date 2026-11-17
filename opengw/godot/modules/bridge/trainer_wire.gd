extends RefCounted
## Bridge trainer wire (decision 13: the secondary profession is chosen early in the run, once, permanent for that run, from a trainer npc in
## stage 1): the trainer is a bridge-only npc beside the start (the Reaper's form: a roster row's body, a 0x20), the client's double click on it
## (0x39, GWCA GoNPC) opens a box of the professions but the player's own, and a pick goes through profession_wire.pick (milestone). The second talk
## says the choice is made. The row is cfg.trainer.

const Game := preload("res://game.gd")
const Content := preload("res://content.gd")

var n  # the bridge node
var id := -1  # the trainer's agent; < 0: none in this zone (level-5 trigger uses speaker(lk))
var at := Vector2.ZERO  # where it stands (game ground)
var wants := {}  # Link -> true: a 0x39 came and the client is still walking up to it
var offered := {}  # Link -> true: level-5 picker already popped in this zone
var key := "trainer"  # the bridge constants row of this npc (hero_pick.gd: "hero_pick")


func _init(node) -> void:
	n = node


func spawn(lk, now: float) -> void:
	## The npc, to the world, once, when the zone is one of the row's: its body, then its 0x20 beside the start.
	var t: Dictionary = n.cfg[key]
	if id >= 0 or not String(n.get_parent()._zone_id) in t.zones:
		return
	var row: Array = Content.value("roster", {}).get("heroes", []).filter(func(h): return h.id == t.body)
	var body: Array = n.look.body(row[0], int(t.npc), 0, t.name) if row else []
	if body.is_empty():
		return
	id = n.agent_id()
	for b in body.slice(1):
		n.wire.send(n.WORLD, b[0], b[1], now)
	at = preload("res://modules/bridge/npc_place.gd").spot(n.get_parent()._start, Vector2(float(t.at[0]), float(t.at[1])), float(t.range) - 50.0)  # fix: on ground the arrival walks to
	n.wire.send(n.WORLD, 0x20, n._npc_v(id, int(t.npc), at, lk.e.agent.plane, PI, 0.0, 1.0, int(t.team)), now)


func talk(lk, agent: int, now: float) -> void:
	## The client's 0x39 on the trainer: its box when the player stands by it, else when the client's walk gets there (poll).
	if id < 0 or agent != id:
		return
	wants[lk] = true
	poll(now)


func poll(now: float) -> void:
	for lk in wants.keys():
		if Game.to_ref(lk.ctrl_body().global_position).distance_to(at) <= float(n.cfg[key].range):
			wants.erase(lk)
			if lk.autorun.get("kind") == "npc" and int(lk.autorun.get("id", -1)) == id:
				n._stop_autorun(lk)
			box(lk, now)


func offer(lk, now: float) -> void:
	## g13: reaching level 5 triggers the secondary profession picker directly (no NPC needed).
	var st = lk.e.state
	if offered.has(lk) or st.trained or int(st.secondary) != 0:
		return
	offered[lk] = true
	box(lk, now)


func box(lk, now: float) -> void:
	## The professions other than the primary, or the note that the choice is made.
	var t: Dictionary = n.cfg.trainer
	var st = lk.e.state
	var spk: int = id if id >= 0 else n.speaker(lk)
	if st.trained:
		n.dialog(lk, spk, String(t.done), [n.cfg.hub.close], now)
		return
	var btns: Array = []
	for p in t.professions:
		if int(p) != int(st.look.profession):
			var nm := Content.profession_name(int(p))
			btns.append({id = int(t.base) + int(p), text = nm if nm != "" else "Profession %d" % int(p)})
	n.dialog(lk, spk, String(t.text), btns + [n.cfg.hub.close], now)


func picked(lk, button: int, now: float) -> bool:
	## A button of the box: the profession is taken (profession_wire.pick), once. False: not this box's id.
	var t: Dictionary = n.cfg.trainer
	if lk == null or button < int(t.base) or button >= int(t.base) + 0x10:
		return false
	var need_lvl: int = int(t.get("level", 5))
	if id < 0 and int(lk.e.agent.level) < need_lvl:
		return false
	var st = lk.e.state
	var p: int = button - int(t.base)
	if st.trained or not t.professions.any(func(x): return int(x) == p) or p == int(st.look.profession):
		print("opengw bridge: trainer for player %d: pick %d refused" % [int(lk.e.wire_player), button])
		return true
	if n.profession.pick(lk, p, now):
		st.trained = true
		var nm := Content.profession_name(p)
		var label := nm if nm != "" else str(p)
		n.notify("secondary", {name = label}, "Secondary profession: %s" % label, now, lk)
		print("opengw bridge: trainer: player %d took profession %d as the secondary" % [int(lk.e.wire_player), p])
	return true
