extends Node
## Quests from quests.json: a giver offers (accept/decline), objectives advance in order when the player talks to an
## NPC target or kills a foe target, and the last one completes the quest with its XP. State lives in Game.me.quests, so
## it survives zoning. Foe targets (the foe48828) only appear while their quest is active. Text is
## paraphrase only (quests.json dialogue_summary).

const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import
const TALK_CLEAR := 500.0  # game units: walking this far from the NPC closes the dialogue (design value)

var player
var hold := false  # the bridge sets it: a quest with a wire_id waits in "turn_in" for its REWARD pick (reward())
var quests: Array = []
var _offer = null  # quest being offered
var _npc = null  # NPC whose dialogue is open


const REACH_UNITS := 300.0  # QS-2: how near a reach / escort point counts as there (GUESSES)

func setup(p, all_quests: Array, actors: Array) -> void:
	player = p
	Game.mission_wipe = false  # (a new zone load: a past wipe's flag is spent)
	quests = all_quests.filter(func(q):  # a bad mission row is warned about and left out
		var bad := problems(q)
		for b in bad:
			push_warning("quest row skipped: " + b)
			print("opengw quest: row skipped: %s" % b)
		return bad.is_empty())
	add_to_group("quests")  # a module's event reaches it by group (chests: _on_open)
	player.talked.connect(_on_talk)
	player.charmed.connect(_on_charm)
	player.picked.connect(_on_pick)
	if player.has_signal("used_skill"):
		player.used_skill.connect(_on_skill)  # QS-2: use_skill objectives
	for q in quests:
		var st := state(q)
		for k in q.objectives.size():
			var o: Dictionary = q.objectives[k]
			for a in actors.filter(func(a): return a.hostile and matches(o.get("target"), a)):
				watch(a)
				if o.get("spawn_with_quest", false):  # e.g. the foe48828: only there while needed
					a.set_active(st.state == "active" and st.step <= k)
		for b in q.get("bonus", []):
			for a in actors.filter(func(a): return a.hostile and matches(b.get("target"), a)):
				watch(a)
		if st.state == "active" and q.has("scene") and Game.zone == q.get("enter") and not st.get("scened", false):
			st.scened = true  # a mission's opening scene plays once per attempt, when its instance loads
	for q in quests.filter(func(q): return q.get("auto", false) and state(q).state == "none"):
		_offer = q  # an "auto" row (a task) starts itself: no giver
		accept()
	var givers := actors.filter(func(a): return quests.any(func(q): return q.giver == a.id))
	print("opengw npc: quest givers here: %s" % ", ".join(givers.map(func(a): return a.display_name)))


static func creature_of(a) -> int:
	## QS-2: an actor's creature id (gw.db monster id): a generated foe's meta, else its foes.json id through the foes
	## module's creature_foe map; -1 if none.
	if a.has_meta("creature"):
		return int(a.get_meta("creature"))
	var cf: Dictionary = preload("res://content.gd").value("generated_foes", {}).get("creature_foe", {})
	for k in cf:
		if String(cf[k]) == String(a.get("id")):
			return int(k)
	return -1


static func matches(target, a) -> bool:
	## QS-2: an objective's target (an actor id, or a creature id number) is this actor. "trainer_of_primary" /
	## "trainer_of_chosen_secondary": an NPC with role trainer and that profession ("prof").
	if target == null or a == null:
		return false
	if str(target) in ["trainer_of_primary", "trainer_of_chosen_secondary"]:
		var want: int = Game.profession() if str(target) == "trainer_of_primary" else Game.secondary()
		var rec = preload("res://content.gd").data("npcs").filter(func(n): return n.get("id") == a.get("id"))
		return not rec.is_empty() and String(rec[0].get("role", "")) == "trainer" and int(rec[0].get("prof", -1)) == want
	if (target is float or target is int):
		return int(target) == creature_of(a)
	if target is Array:
		return false  # a place ([map, x, y]), not an actor
	if str(target) == "boss":
		return a.has_meta("boss")  # BS-1: the stage's boss, whichever creature the run drew (gen_foes)
	return str(target) == str(a.get("id"))


func spawned(a) -> void:
	## A foe born after setup (an event's boss and waves, a hunt's wave: gen_foes.member): watched as setup watches those at load (rev tb5: the shrine boss never credited slay_boss).
	if a.hostile and quests.any(func(q): return q.objectives.any(func(o): return matches(o.get("target"), a)) or q.get("bonus", []).any(func(b): return matches(b.get("target"), a))):
		watch(a)


func watch(a) -> void:
	## QS-2/QS-3: an actor's death counts for every objective it matches. One connection per actor (Godot sees
	## _on_kill.bind(q, k, a) for different quests as one callable, so a second quest on the same creature never counted).
	if a.hostile and not a.has_meta("quest_watched"):
		a.set_meta("quest_watched", true)
		a.died.connect(_on_died.bind(a))


func _on_died(a) -> void:
	for q in quests:
		for k in q.objectives.size():
			if matches(q.objectives[k].get("target"), a) and Game.zone == String(q.objectives[k].get("kill_map", Game.zone)):  # an objective's "kill_map": a kill counts only there (its "map" stays as it was)
				_on_kill(q, k, a)
		if state(q).state != "active":
			continue
		for i in q.get("bonus", []).size():  # a bonus kill counts while the mission is on
			var b: Dictionary = q.bonus[i]
			if String(b.get("type", "")) == "kill" and Game.zone == String(b.get("map", q.get("enter", Game.zone))) and not i in state(q).get("bonus", []) and matches(b.get("target"), a):
				var n: Dictionary = state(q).get_or_add("bn", {})  # (string keys: a save round-trips them)
				n[str(i)] = int(n.get(str(i), 0)) + 1
				if n[str(i)] >= int(b.get("count", 1)):
					_bonus_done(q, i)


func state(q: Dictionary) -> Dictionary:
	return Game.me.quests.get_or_add(q.id, {state = "none", step = 0, count = 0, left = 0.0})


static func title(q: Dictionary) -> String:
	## The quest's name from the data (a content pack), else its id.
	if q.get("label", ""):
		return String(q.label)  # QS-2: our own short label (no game text)
	return preload("res://content.gd").txt(q.get("name", "")) if q.get("name", "") else String(q.id)


static var _names = null


static func _creature_name(cid: int) -> String:
	## QS-2: user://creature_names.json (a local file, never in the repo: DM-2's tool), "" without it.
	if _names == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://creature_names.json")) if FileAccess.file_exists("user://creature_names.json") else null
		_names = d if d is Dictionary else {}
	return String(_names.get(str(cid), ""))


static func thing_name(t) -> String:
	## QS-2: what an objective names, from ids: a creature (the local names file, else "creature N"), an npc / item id.
	if t is float or t is int:
		var n: String = _creature_name(int(t))
		if n == "":  # the nameplate's: the foes.json record the foes module maps this creature to
			var fid := String(preload("res://content.gd").value("generated_foes", {}).get("creature_foe", {}).get(str(int(t)), ""))
			var rec = preload("res://content.gd").data("foes").filter(func(f): return f.id == fid) if fid else []
			n = String(rec[0].name) if rec else "Foe"
		return n
	var C := preload("res://content.gd")
	if str(t) == "trainer_of_primary":
		return "your profession's trainer"
	if str(t) == "trainer_of_chosen_secondary":
		return "your secondary profession's trainer"
	for n in C.data("npcs"):
		if n.get("id") == String(t) and n.has("role"):  # a quest NPC: its role and where (no names)
			return "the %s in %s" % [{"giver": "quest giver", "ally": "companion", "trainer": "trainer"}.get(String(n.role), "villager"),
				String(C.data("maps").filter(func(m): return m.id == n.get("map", ""))[0].get("id", "")).replace("_", " ") if C.data("maps").any(func(m): return m.id == n.get("map", "")) else "town"]
	for f in C.data("foes"):
		if f.id == str(t):
			return String(f.get("name", "a level %d foe" % int(f.get("level", 0))))  # (our own m-ids have no name)
	for it in C.data("items"):
		if it.id == String(t):
			return String(it.get("name", t))
	return String(t)


static func objective_line(o: Dictionary) -> String:
	## QS-2: the plain functional line built from ids ("Kill 3 [creature]", "Bring [item] to [npc]").
	var n := int(o.get("count", 1))
	match String(o.get("type", "")):
		"kill":
			return "Kill %s%s" % ["%d " % n if n > 1 else "", thing_name(o.target)]
		"talk":
			return "Talk to %s" % thing_name(o.target)
		"bring":
			return "Bring %s to %s" % [thing_name(o.item), thing_name(o.target)]
		"collect":
			return "Collect %s%s" % ["%d " % n if n > 1 else "", thing_name(o.item)]
		"charm":
			return "Charm %s" % thing_name(o.target)
		"open":
			return "Open %s%s" % ["%d " % n if n > 1 else "", String(o.get("target", "chest")) + ("s" if n > 1 else "")]
		"reach", "enter":
			return "Go to the marked place"
		"escort":
			return "Escort %s" % thing_name(o.target)
		"use_skill":
			return "Use %s" % preload("res://content.gd").skill_name(int(o.get("skill", 0)))
	return String(o.get("text_summary", "Objective"))


func objective_text(q: Dictionary, k: int) -> String:
	var o: Dictionary = q.objectives[k]
	var t: String = o.get("text_summary", "") if o.get("text_summary", "") else objective_line(o)  # QS-2
	var st := state(q)
	if k == st.step and o.get("count", 1) > 1:
		t += "  %d/%d" % [st.count, o.count]
	if k == st.step and st.get("left", 0.0) > 0.0:
		t += "  %d:%02d left" % [int(st.left) / 60, int(st.left) % 60]
	return t


func abandon(id: String) -> bool:
	## QA-1: an active quest back to not taken (the giver offers it again); its spawn-with-quest foes go away, the
	## compass mark clears. Items and skills it gave stay (as on a failed timed quest).
	var found := quests.filter(func(q): return q.id == id)
	if found.is_empty() or state(found[0]).state != "active":
		return false
	var q: Dictionary = found[0]
	var st := state(q)
	st.state = "none"
	st.step = 0
	st.count = 0
	st.left = 0.0
	for o in q.objectives:
		if o.get("spawn_with_quest", false):
			for a in get_tree().get_nodes_in_group("actors"):
				if a.hostile and a.id == o.target:
					a.set_active(false)
	if Game.me.quest_marker == id:
		Game.me.quest_marker = ""
	print("opengw quest: %s abandoned" % title(q))
	preload("res://chatlog.gd").post("quest", "Quest abandoned: %s" % title(q))
	return true


func _close() -> void:
	## End the open dialogue: an offer not taken goes back to "none" (talk to the giver again), buttons hide.
	if _offer != null and state(_offer).state == "offered":
		state(_offer).state = "none"
	_offer = null
	_npc = null


func _text(q: Dictionary, key: String) -> String:
	## dialogue_summary text, or a plain fallback from the objectives when the data has none.
	var d: Dictionary = q.get("dialogue_summary", {})
	if d.has(key):
		return d[key]
	match key:
		"offer":
			return "%s: %s" % [title(q), objective_text(q, 0)]
		"complete":
			return "%s complete." % title(q)
	return "%s: %s" % [title(q), objective_text(q, clampi(state(q).step, 0, q.objectives.size() - 1))]


func _say(text: String) -> void:
	preload("res://events.gd").emit("message", player, {text = text, slot = "dialogue"})


func _on_talk(npc) -> void:
	_close()  # a stale offer from another NPC can't be accepted here
	_npc = npc
	var said: Array[String] = []
	var moved := []
	for q in quests:  # talk objectives first (War Preparations ends at npc1, Ranger Test returns to her)
		var st := state(q)
		if st.state == "active" and String(q.objectives[st.step].get("target", "")) == "any_local" and String(q.objectives[st.step].get("map", Game.zone)) == Game.zone:
			var seen: Array = st.get_or_add("talked", [])  # QS-2: N different NPCs here
			if not npc.hostile and not seen.has(npc.id):
				seen.append(npc.id)
				st.count = seen.size()
				if seen.size() >= int(q.objectives[st.step].get("count", 1)):
					moved.append(q)
					said.append(_advance(q))
			continue
		if st.state == "active" and matches(q.objectives[st.step].get("target"), npc) and String(q.objectives[st.step].get("type", "")) != "escort":
			var o: Dictionary = q.objectives[st.step]
			if String(o.get("type", "")) == "bring":  # QS-2: the item must be in your bag; it is handed over
				var at: int = Game.me.bag.find_custom(func(b): return String(b[0]) == String(o.item))
				if at < 0:
					said.append("%s: %s" % [title(q), objective_line(o)])
					continue
				Game.me.bag[at][1] = int(Game.me.bag[at][1]) - 1
				if int(Game.me.bag[at][1]) <= 0:
					Game.me.bag.remove_at(at)
			moved.append(q)
			said.append(_advance(q))
	for q in quests.filter(func(q): return q.giver == npc.id and q not in moved and _unlocked(q)):
		var st := state(q)
		if st.state == "done" and String(q.get("requires", {}).get("repeatable", "")) != "":
			st.state = "none"  # QS-2: a repeatable quest (daily: every visit here, GUESSES) is offered again
		if st.state in ["none", "offered"] and _offer == null:
			st.state = "offered"
			_offer = q
			said.append(_text(q, "offer"))
			print("opengw npc: talked to %s, offered %s" % [npc.display_name, title(q)])
		elif st.state == "active":
			said.append(_text(q, "in_progress"))
		elif st.state == "done" and said.is_empty():
			said.append(_text(q, "complete"))
	if said.is_empty():
		print("opengw npc: talked to %s" % npc.display_name)
		if npc.greeting:
			said.append("%s: %s" % [npc.display_name, npc.greeting])
			print("opengw npc: %s says: %s" % [npc.display_name, npc.greeting])
	_say("\n\n".join(said))
	for line in said:
		preload("res://chatlog.gd").post("dialogue", line)


func _unlocked(q: Dictionary) -> bool:
	## "after_quest": another quest done first (the Academy mission after War Preparations).
	if q.get("disabled") or q.get("out_of_demo", false):  # quests.json "disabled"; QS-2: out of the demo's maps
		return false
	if q.has("after_quest") and not quests.any(func(r): return r.id == q.after_quest and state(r).state == "done"):
		return false
	var rq: Dictionary = q.get("requires", {}) if q.get("requires") is Dictionary else {}  # QS-2
	for a in rq.get("after", []):
		if not quests.any(func(r): return r.id == String(a) and state(r).state == "done"):
			return false
	var any: Array = rq.get("after_any", [])
	if not any.is_empty() and not any.any(func(a): return quests.any(func(r): return r.id == String(a) and state(r).state == "done")):
		return false
	if int(rq.get("level", 0)) > int(player.level):
		return false
	if rq.has("primary") and int(rq.primary) != Game.profession():
		return false
	if rq.has("prof_any"):
		var mine: Array = Game.professions() if rq.get("primary_or_secondary", false) else [Game.profession()]
		if not rq.prof_any.any(func(x): return int(x) in mine):
			return false
	return true


func accept() -> void:
	var q = _offer
	if q == null:
		return
	_offer = null
	var st := state(q)
	st.state = "active"
	st.step = -1
	_advance(q)  # into objective 0 (count, timer)
	player.grant_skills(q.get("on_accept", {}).get("grant_skills", []) + q.get("on_accept", {}).get("skills", []))  # QS-2: skills
	for it in q.get("on_accept", {}).get("items", []):
		player.add_item(String(it))
	for a in get_tree().get_nodes_in_group("actors"):
		if a.hostile and matches(q.objectives[0].get("target"), a) and q.objectives[0].get("spawn_with_quest", false):
			a.set_active(true)
			if not a.alive():  # retake after a fail: the quest's foes spawn again
				a.respawn_home()
			print("opengw foes: %s spawns for %s" % [a.display_name, title(q)])
	print("opengw npc: accepted %s" % title(q))
	preload("res://events.gd").emit("quest_active", player, {id = q.id})  # the bridge's quest log hears it (quest_wire.gd)
	print("opengw quest: %s active: %s" % [title(q), objective_text(q, 0)])
	if q.has("enter"):  # a mission: accepting enters its instance
		_zone(q.enter, null)


func _on_kill(q: Dictionary, k: int, a) -> void:
	## Kill objectives count up to "count"; "item" objectives instead drop the item with "chance" (picked up = done).
	var st := state(q)
	if st.state != "active" or st.step != k:
		return
	var o: Dictionary = q.objectives[k]
	if o.has("item"):
		if Game.roll() < float(o.get("chance", o.get("drop_chance", 1.0))):  # QS-2: drop_chance
			var d := Node3D.new()
			d.set_script(preload("res://loot.gd"))
			d.item = o.item
			d.position = a.global_position + Vector3(0, 0, 0.4)
			a.get_parent().add_child(d)
			print("opengw quest: %s drops %s" % [a.display_name, o.item])
		return
	st.count += 1
	var need: int = int(o.get("count", 1)) if int(o.get("count", 1)) > 0 else int(st.get("need", 1))  # QS-2: 0 = the whole group
	print("opengw quest: %s killed (%d/%d)" % [a.display_name, st.count, need])
	if st.count >= need:
		_say(_advance(q))


func _on_charm(animal) -> void:
	for q in quests:
		var st := state(q)
		if st.state == "active" and (q.objectives[st.step].get("charm", false) or String(q.objectives[st.step].get("type", "")) == "charm"):
			if q.objectives[st.step].target == animal.id:
				print("opengw quest: charmed %s" % animal.display_name)
				_say(_advance(q))
			else:  # The Ranger's Companion stalls with any other pet (release it in an outpost: K panel)
				print("opengw quest: %s is not a %s; the quest cannot finish with this pet" % [animal.display_name, q.objectives[st.step].target])


func _on_skill(id: int) -> void:
	for q in quests:
		var st := state(q)
		if st.state == "active" and String(q.objectives[st.step].get("type", "")) == "use_skill" and int(q.objectives[st.step].get("skill", 0)) == id:
			print("opengw quest: used %s" % preload("res://content.gd").skill_name(id))
			_say(_advance(q))


func _reached(o: Dictionary, who) -> bool:
	## QS-2: reach / escort: who stands within REACH_UNITS of the objective's [map, x, y] (map ref units).
	var to = o.get("to", o.get("target"))
	if who == null or not is_instance_valid(who):
		return false
	if to is String:  # QS-3: to an NPC (escort "to": its id): beside that NPC here
		var at = get_tree().get_nodes_in_group("actors").filter(func(a): return a != who and str(a.get("id")) == to)
		return not at.is_empty() and who.dist(at[0]) <= REACH_UNITS
	if not (to is Array) or to.size() < 3 or String(to[0]) != Game.zone:
		return false
	return Game.to_ref(who.global_position).distance_to(Vector2(float(to[1]), float(to[2]))) <= REACH_UNITS


func _on_open(what: String) -> void:
	## A task's "open" objective counts each thing opened (a chest) up to "count".
	for q in quests:
		var st := state(q)
		if st.state == "active" and st.step >= 0 and String(q.objectives[st.step].get("type", "")) == "open" and str(q.objectives[st.step].get("target")) == what:
			st.count += 1
			print("opengw quest: opened %s (%d/%d)" % [what, st.count, int(q.objectives[st.step].get("count", 1))])
			if st.count >= int(q.objectives[st.step].get("count", 1)):
				_say(_advance(q))


func _on_pick(item: String) -> void:
	for q in quests:
		var st := state(q)
		if st.state == "active" and q.objectives[st.step].get("item") == item:
			print("opengw quest: found %s" % item)
			_say(_advance(q))


func _process(dt: float) -> void:
	## Timed objectives (A Test of Marksmanship: 5 worms in 1:30). Time up = the quest fails; ask the giver again.
	if _npc != null and is_instance_valid(_npc) and player.dist(_npc) > TALK_CLEAR:
		print("opengw npc: walked away from %s, dialogue closed" % _npc.display_name)
		_close()
	for q in quests:  # QS-2: reach / escort objectives
		var st := state(q)
		if st.state != "active" or st.step < 0 or st.step >= q.objectives.size():
			continue
		var o: Dictionary = q.objectives[st.step]
		match String(o.get("type", "")):
			"use_item":  # QS-2: done once the bag holds that many (the use itself isn't modelled: GUESSES)
				var have: int = 0
				for b in Game.me.bag:
					if String(b[0]) == String(o.item):
						have += int(b[1])
				if have >= int(o.get("count", 1)):
					_say(_advance(q))
			"reach":
				if _reached(o, player):
					_say(_advance(q))
			"enter":
				if _inside(q, o):
					_spawn(o.get("spawns", []))
					_say(_advance(q))
			"escort":
				var e = get_tree().get_nodes_in_group("actors").filter(func(a): return matches(o.get("target"), a))
				if not e.is_empty():
					if e[0].get("master") == null:
						e[0].master = player  # it follows you (as a pet or ally)
					if _reached(o, e[0]):
						e[0].master = null
						_say(_advance(q))
	for q in quests:
		var st := state(q)
		if st.state != "active":
			continue
		for i in q.get("bonus", []).size():
			if String(q.bonus[i].get("type", "")) == "enter" and not i in st.get("bonus", []) and _inside(q, q.bonus[i]):
				_bonus_done(q, i)
		for f in q.get("fail", []):  # a mission's fail conditions (the timer is below)
			if (f == "party_wipe" and _wiped()) or (str(f).begins_with("npc_dead:") and _npc_dead(str(f).substr(9))):
				_fail(q, str(f).replace("_", " "))
				break
		if st.state == "active" and st.get("left", 0.0) > 0.0:
			st.left -= dt
			if st.left <= 0.0:
				_fail(q, "time is up")


func _advance(q: Dictionary) -> String:
	## Next objective, or completion with the XP reward. Returns what to show.
	var st := state(q)
	st.step += 1
	st.count = 0
	st.left = 0.0
	if st.step < q.objectives.size():
		st.left = float(q.objectives[st.step].get("time_limit", 0.0))
		_begin(q, q.objectives[st.step])
		print("opengw quest: %s: %s%s" % [title(q), objective_text(q, st.step),
			" (%d s)" % st.left if st.left else ""])
		if st.step > 0:  # a next objective (accept's first one is the 0x49's, quest_active)
			preload("res://events.gd").emit("quest_step", player, {id = q.id})  # the bridge's quest log hears it (quest_wire.gd)
		return _text(q, "in_progress")
	if hold and q.has("wire_id"):  # GW: a quest in the client's log pays at its giver's REWARD pick, not here (protocol notes, 6)
		st.state = "turn_in"
		return _text(q, "complete")
	reward(q)
	return _text(q, "complete")


func reward(q: Dictionary) -> void:
	## The quest's rewards: at its last objective, or (hold) at the REWARD pick, which the bridge calls.
	state(q).state = "done"
	var rw: Dictionary = q.get("rewards", q.get("reward", {}))  # QS-2: the true rewards (new records: "rewards")
	print("opengw quest: %s complete, +%d XP" % [title(q), int(rw.get("xp", 0))])
	preload("res://chatlog.gd").post("quest", "Quest complete: %s" % title(q))
	player.gain_xp(int(rw.get("xp", 0)), title(q))
	player.grant_skills(rw.get("grant_skills", []) + (rw.get("skills", []) if q.has("rewards") else []))  # QS-2: skills learned
	if not rw.get("gold_reforged_only", false):  # QS-2: that gold is Reforged-mode only (not modelled here)
		Game.me.gold += int(rw.get("gold", 0))
	for it in rw.get("items", []):
		player.add_item(String(it))
	Game.me.skill_points_spent -= int(rw.get("skill_points", 0))  # QS-2: skill points (earned points follow xp)
	if rw.get("ally_joins"):  # QS-2: that NPC follows you and fights beside you (here, while it lives)
		for a in get_tree().get_nodes_in_group("actors").filter(func(x): return x.id == String(rw.ally_joins)):
			a.master = player
	var co: Array = rw.get("choose_one", [])
	if not co.is_empty():
		_pick_item(co)
	var sc: Array = rw.get("secondary_choice", []).filter(func(x): return int(x) != Game.profession())
	if not sc.is_empty():  # QS-2: the profession quests: pick a secondary from those offered
		_pick_secondary(sc)
	var back: Dictionary = q.get("on_complete", {})
	if back:  # a mission: back to its outpost once the closing words have been read
		get_tree().create_timer(back.get("delay", 5.0)).timeout.connect(_zone.bind(back.zone, back.get("arrive")))


func _inside(q: Dictionary, o: Dictionary) -> bool:
	## An enter objective / bonus: the player is in its box [x0, y0, x1, y1] or within "r" of "at" [x, y] (map ref units),
	## in the mission's map (or the objective's "map").
	if Game.zone != String(o.get("map", q.get("enter", Game.zone))):
		return false
	var at := Game.to_ref(player.global_position)
	if o.has("box"):
		return at.x >= o.box[0] and at.y >= o.box[1] and at.x <= o.box[2] and at.y <= o.box[3]
	return at.distance_to(Vector2(o.at[0], o.at[1])) <= float(o.r)


func _spawn(ids: Array) -> void:
	## A trigger's foes: those actors wake (and stand again if they fell, as after a failed attempt).
	for a in get_tree().get_nodes_in_group("actors").filter(func(a): return str(a.get("id")) in ids):
		a.set_active(true)
		if not a.alive():
			a.respawn_home()
		print("opengw foes: %s spawns (trigger)" % a.display_name)


func _wiped() -> bool:
	return wiped(get_tree(), player)


static func wiped(tree: SceneTree, who) -> bool:
	## Every party member is down: `who`, and no henchman or hero standing (pets do not count). The bridge's death_mode run asks it too (B1-6).
	return who.get("_dead") == true and not tree.get_nodes_in_group("party").any(func(a):
		var ai = a.get_node_or_null("PartyAI")
		return a != who and a.alive() and (ai == null or ai.kind != "pet"))


func _npc_dead(id: String) -> bool:
	return get_tree().get_nodes_in_group("actors").any(func(a): return str(a.get("id")) == id and not a.alive())


func _bonus_done(q: Dictionary, i: int) -> void:
	var rw: Dictionary = q.bonus[i].get("reward", {})
	state(q).get_or_add("bonus", []).append(i)
	print("opengw quest: %s bonus %d done, +%d XP" % [title(q), i, int(rw.get("xp", 0))])
	preload("res://chatlog.gd").post("quest", "Bonus objective complete: %s" % title(q))
	player.gain_xp(int(rw.get("xp", 0)), title(q))
	Game.me.gold += int(rw.get("gold", 0))
	for it in rw.get("items", []):
		player.add_item(String(it))


func _fail(q: Dictionary, why: String) -> void:
	## Not taken again (the giver offers it anew); a mission also sends the party back to its outpost, as /resign does
	## (after the on_complete delay, so the words can be read).
	var st := state(q)
	st.state = "none"
	st.step = 0
	st.count = 0
	st.left = 0.0
	for k in ["bonus", "bn", "scened"]:
		st.erase(k)
	Game.mission_wipe = why == "party wipe" and q.has("enter")  # main.gd _on_death: no shrine respawn in the mission map
	print("opengw quest: %s failed, %s%s" % [title(q), why, "" if q.has("enter") else " (talk to the giver to try again)"])
	preload("res://chatlog.gd").post("quest", "%s failed: %s" % [title(q), why])
	_say("%s failed: %s." % [title(q), why])
	if q.has("enter"):
		var to: String = Game.me.last_outpost if Game.me.last_outpost else String(q.map)
		get_tree().create_timer(q.get("on_complete", {}).get("delay", 5.0)).timeout.connect(_zone.bind(to, null))


const FAILS := ["party_wipe"]  # a row's fail list: this, or "npc_dead:<id>" (an objective's time_limit always fails the quest)
const BONUS_TYPES := ["kill", "enter"]


static func problems(q: Dictionary) -> Array:
	## The mission fields of a quest row (fail, enter objectives, bonus, scene) checked; [] when valid.
	var out := []
	if not q.get("id") is String or not q.get("objectives") is Array:
		return ["quest row without id or objectives"]
	var nums := func(v, n: int) -> bool: return v is Array and v.size() == n and v.all(func(x): return x is float or x is int)
	for f in q.get("fail", []):
		if not (f in FAILS or (f is String and f.begins_with("npc_dead:") and f.length() > 9)):
			out.append("%s: unknown fail '%s'" % [q.id, f])
	for o in q.objectives + q.get("bonus", []):
		if String(o.get("type", "")) == "enter":
			if not (nums.call(o.get("box"), 4) or (nums.call(o.get("at"), 2) and float(o.get("r", 0)) > 0.0)):
				out.append("%s: enter needs box [x0, y0, x1, y1] or at [x, y] and r" % q.id)
			if not o.get("spawns", []) is Array:
				out.append("%s: enter spawns is not a list" % q.id)
	for b in q.get("bonus", []):
		if not String(b.get("type", "")) in BONUS_TYPES:
			out.append("%s: bonus type '%s' (want %s)" % [q.id, b.get("type", ""), BONUS_TYPES])
		if not b.get("reward") is Dictionary:
			out.append("%s: bonus has no reward" % q.id)
		if String(b.get("type", "")) == "kill" and not b.has("target"):
			out.append("%s: bonus kill has no target" % q.id)
	for fr in q.get("scene", []):
		if not (nums.call(fr.get("camera"), 4) and float(fr.get("secs", 0)) > 0.0 and q.get("dialogue_summary", {}).has(fr.get("text"))):
			out.append("%s: scene frame needs camera [x, y, z, yaw], secs > 0 and a text id in dialogue_summary" % q.id)
	return out


func _begin(q: Dictionary, o: Dictionary) -> void:
	## QS-2: a step starts: our own foes (m-ids) for it spawn near you, "count 0" becomes the group's live number, and a
	## trainer target with no such NPC here falls back to the giver (GUESSES).
	var st := state(q)
	var t = o.get("target")
	if t is String and String(t).begins_with("m") and String(o.get("type", "")) == "kill" and o.get("spawn_with_quest", false):
		var rec = preload("res://content.gd").data("foes").filter(func(f): return f.get("id") == t)
		var lvl: int = int(rec[0].get("level", 3)) if rec else 3
		var n: int = int(o.get("count", 0)) if int(o.get("count", 0)) > 0 else 3
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(String(q.id) + String(t))
		var at: Vector3 = player.global_position + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * 900.0 * Game.SCALE
		for i in n:
			var a = preload("res://content.gd").foe_source("foe", [lvl, ""])
			if a == null:
				break  # no foes module: nothing to spawn
			a.id = String(t)
			player.get_parent().add_child(a)
			a.global_position = player.nearest_walkable(at + Vector3(i * 1.5, 0, 0))
			a._home = a.global_position
			watch(a)
		print("opengw quest: %d of %s (L%d) spawn for %s" % [n, t, lvl, title(q)])
	if String(o.get("type", "")) == "kill" and int(o.get("count", 1)) == 0:
		st.need = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and matches(t, a)).size()
	if str(t) in ["trainer_of_primary", "trainer_of_chosen_secondary"] and not get_tree().get_nodes_in_group("actors").any(func(a): return matches(t, a)):
		o.target = q.giver  # (no trainer NPC here: the giver)


func _pick_item(choices: Array) -> void:
	## QS-2: "choose one" of the reward items: the client offers them; its pick is player.add_item(id).
	preload("res://events.gd").emit("message", player, {title = "Reward", text = "Choose one:", slot = "dialogue",
		choices = choices.map(func(it): return {id = String(it), text = thing_name(String(it))})})


func _pick_secondary(choices: Array) -> void:
	## QS-2: the client offers one per profession; its pick is Game.unlock_secondary(id) (SEC-2).
	preload("res://events.gd").emit("message", player, {title = "Secondary profession", text = "Choose your secondary profession:", slot = "dialogue",
		choices = choices.map(func(pr): return {id = int(pr), text = preload("res://content.gd").profession_name(int(pr))})})


func _zone(to: String, arrive) -> void:
	## Missions (quests.json "enter" / "on_complete"): reload the scene in another zone, like a portal.
	print("opengw zone: %s -> %s (mission)" % [Game.zone, to])
	Game.me.carry.merge(player.carry(), true)
	Game.me.party = preload("res://party_ai.gd").snapshot(get_tree())
	Game.arrive = arrive
	Game.zone = to
	get_tree().reload_current_scene.call_deferred()  # the loading screen left with the UI: the reload stays
