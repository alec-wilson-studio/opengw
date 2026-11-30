extends RefCounted
## Bridge drive: /drive transitions, follow/unpredict, weapon swap, and stand-in AI for the player body while driving a party member.
## Sends exclusively through n.wire.send(...).

const Actor := preload("res://actor.gd")
const Game := preload("res://game.gd")
const Wire := preload("res://modules/bridge/wire.gd")
const WORLD := Wire.WORLD

var n  # BridgeNode
var drive_lines := []  # what /drive said (say)


func _init(node) -> void:
	n = node


func driving(lk) -> bool:
	## milestone: the next load names the hero in its 0x22: the Reaper's "Onward, leading" row or the drive verb set carry.drive; --drive starts a launch so. The hero is seat 0, whose agent id is known before the 0x90.
	return n.hero_pick.seat(lk) != "" and bool(lk.e.state.carry.get("drive", OS.get_cmdline_user_args().has("--drive")))  # cs/alone: no hero, nobody to name


func set_drive(on: bool) -> void:
	## The dev verb: every link's next load names the hero (or its player), as the Reaper's row does for the picker.
	for lk in n._links():
		lk.e.state.carry["drive"] = on


func say(s: String) -> void:
	drive_lines.append(s)  # the loud line (a take reads it in the log; the rows read it here)
	print(s)


func end(lk, now: float, tell := true) -> void:
	## The ONE place a drive ends (/drive alone, the driven member gone or dead, a map load): her flag is cleared (the +inf clear, the client's marker too), so she follows the player again, and the link
	## plays its own body. PC-2: mid-map the client gets its control back with the game's own 0x22 [player agent, 1] (tell); a map load's own 0x22 names the player, so none there.
	if lk.drive == null:
		return
	n._cancel_autorun(lk)
	if is_instance_valid(lk.drive.actor):
		lk.drive.clear_flag(now)
		lk.drive.actor.controller = null  # PC-4: her AI drives her again
	if tell:
		n.wire.send(lk.to(), 0x22, [int(lk.e.wire_agent), 1], now)
		weapon_swap(lk, player_weapon_spec(lk), now)
		lk.pat = n._ref(lk.e.agent)  # take PC-2: the client kept his pre-drive spot through the logic's 0x29s and OT placed him back there; run-walk4's 0x2C of the controlled agent, no hop back
		n.wire.send(WORLD, 0x2C, [int(lk.e.wire_agent), lk.pat.x, lk.pat.y, lk.e.agent.plane], now)
		if is_instance_valid(lk.drive.actor):
			lk.drive._at = unpredict(lk.drive.id, lk.drive.actor, now)  # F-4 A': she was the client's predicted agent; her walks after this animate
	lk.drive = null
	lk.e.agent.remove_meta("drives")


func unpredict(id, a, now: float) -> Vector2:
	## F-4 A' (gwca's client read 11-13): the agent the client controlled stays "predicted" after a 0x22 moves control away (0x22 never clears its
	## entry, 00819de0), so a 0x29 for it lands on its server layer only (00603770) and it stands, then jumps there (rev out-fs1/fs2: 352-487 u).
	## A 0x2C at its spot clears the entry (005fbbe0 -> 00604100) and places it: its next 0x29s walk it like a hero's. Sent right after that 0x22; the spot sent.
	var at: Vector2 = n._ref(a)
	n.wire.send(WORLD, 0x2C, [int(id), at.x, at.y, a.plane], now)
	return at


func command(lk, arg: String, now: float) -> void:
	## /drive <name> (PC-2, spec-gate-146.md): the client's control goes to that member mid-map with the game's own 0x22 [her agent, 1] (test CW: camera, W and clicks are hers, no reload);
	## her moves come through move(), the player's body follows her (follow()) and is the server's to walk, the portal body is hers (main.gd reads the "drives" meta).
	## /drive alone gives the control back (end()). ONE loud line each time, so a take shows it.
	say("drive: %s for player %d" % [arg if arg != "" else "(stop)", lk.to()])
	if arg == "":
		lk.e.state.carry["drive"] = false  # a load-time drive (Onward, leading) ends here too: the next load names the player
		end(lk, now)
	else:
		var m = n.party.filter(func(x): return x.owner == lk and x.up() and is_instance_valid(x.actor) and String(x.actor.display_name).to_lower() == arg.strip_edges().to_lower())
		if m.is_empty():
			# PC-7 a: the takes' "first /drive needs 4 tries" was her down (each refusal came after her death line): the player is told why, in chat
			var down: bool = n.party.any(func(x): return x.owner == lk and x.down and is_instance_valid(x.actor) and String(x.actor.display_name).to_lower() == arg.strip_edges().to_lower())
			var why := "%s is down: /drive needs a member who stands" % arg.strip_edges() if down else "no member named %s in your party" % arg.strip_edges()
			say("drive: %s (player %d)" % [why, lk.to()])
			n._say(why, now, lk.to())
		else:
			var left = lk.drive  # the agent the client controlled until this 0x22: null, his own
			if lk.drive != null and lk.drive != m[0] and is_instance_valid(lk.drive.actor):
				lk.drive.clear_flag(now)  # one member to another: the one left follows again
				lk.drive.actor.controller = null
			take(lk, m[0])
			if is_instance_valid(m[0].actor):
				m[0].actor.get_node("PartyAI").lock_target(null)  # driven hero starts under full manual control (no stale AI auto-attack target)
				m[0].actor.target = null
			lk.dwalk = {}
			lk.e.agent.foe = null  # the player's own attack ends: the body left is the server's now (follow)
			lk.e.agent.attacking = false
			n.wire.send(lk.to(), 0x22, [int(m[0].id), 1], now)
			if left == null:
				lk.pat = unpredict(int(lk.e.wire_agent), lk.e.agent, now)  # F-4 A': his follow 0x29s (follow) walk him from here
				lk.dat = lk.pat
			elif left != m[0] and is_instance_valid(left.actor):
				left._at = unpredict(left.id, left.actor, now)
	n.sync_bar(lk, now)  # PC-5: the bar now, not at the next poll (a pause runs no poll; keys 1-8 send what it shows)
	var cb = lk.ctrl_body()
	if cb != null and is_instance_valid(cb):
		lk.walk_speed = float(cb.run_speed) / Game.SCALE * n.speed_mult(cb)
	if n.paused:
		n._pause_box(lk, now)  # the box again, spoken by the body the client now controls


func switch(lk, id: int, now: float) -> bool:
	## spec: the client's own interact as the switch, beside /drive (the base game sends no message for a target change, so a single click only
	## targets): on a standing member of lk's party, the same as /drive <her name>; on lk's own body while a drive holds, the same as /drive alone.
	## false: not one of these (an npc, a foe, another player's member), and the interact goes on as before.
	if id == int(lk.e.wire_agent):
		if lk.drive == null:
			return false
		command(lk, "", now)
		return true
	var m = n.party.filter(func(x): return x.owner == lk and x.up() and is_instance_valid(x.actor) and int(x.id) == id)
	if m.is_empty():
		return false
	if lk.drive != m[0]:
		command(lk, String(m[0].actor.display_name), now)
	return true


func take(lk, m) -> void:
	## The client drives m (/drive, or a load's 0x22 that named her): her AI stands down (PC-4: party_ai.gd _ai_tick, only the presses, forced),
	## the portal body is hers (main.gd reads "drives") and she holds her spot (hold). The member already driven keeps her flag and her click-walk.
	n._cancel_autorun(lk)
	var switched: bool = lk.drive != m
	if switched:
		hold(m)
	lk.drive = m
	lk.e.agent.set_meta("drives", m.actor)
	m.actor.controller = lk
	if switched:
		var spec := hero_weapon_spec(m)
		if spec.size() >= 7:
			weapon_swap(lk, spec, Actor.game_s())


func weapon_spec_for_item(item_id: String) -> Array:
	## Build a slot-0 [slot, tint, dye, model, file, flags, item_type] spec from an equipped weapon id (loot or starter), or [] if unknown.
	if item_id == "":
		return []
	var Content := preload("res://content.gd")
	var Inventory := preload("res://inventory.gd")
	var ccfg: Dictionary = Content.value("chests", {})
	if not ccfg.is_empty():
		var rows: Dictionary = Inventory.build_wire_rows(ccfg)
		var wid_key := Inventory.wire_id(item_id, rows, ccfg, false)
		if wid_key != "" and rows.has(wid_key):
			var r: Dictionary = rows[wid_key]
			var fl := Inventory.item_flags(item_id, ccfg)
			if fl < 0:
				fl = int(r.get("flags", 0))
			return [0, int(r.get("tint", 0)), 0, int(r.model), int(r.file), fl, int(r.type)]
	var rec: Dictionary = Content.resolve_item(item_id, false)
	if rec.is_empty():
		return []
	var want_type := int({"bow": 5, "hammer": 15, "caster": 26 if String(rec.get("caster_type", "")) == "staff" else 22}.get(String(rec.get("weapon_type", "")), 0))
	if want_type > 0:
		for a in n.look.roster.get("appearances", []):
			for it in a.get("items", []):
				if int(it[0]) == 0 and int(it[6]) == want_type:
					return it
	return []


func hero_weapon_spec(m) -> Array:
	## Slot-0 weapon spec for hero m: her equipped party-record weapon (e.g. from /warp or give_weapon), else her appearance slot-0 spec.
	var spec := weapon_spec_for_item(String(m.record().get("weapon", "")))
	return spec if spec.size() >= 7 else m.weapon_spec


func player_weapon_spec(lk) -> Array:
	## Slot-0 weapon [slot, tint, dye, model, file, flags, item_type] for lk's own character (restores equipped bag slot 0 after /drive).
	var equipped := weapon_spec_for_item(String(lk.e.state.equipped.get("weapon", "")))
	if equipped.size() >= 7:
		return equipped
	var pr := int(lk.e.state.look.get("profession", 0))
	for r in n.look.roster.heroes:
		if r.id == n.look.pick or (r.get("default_unlocked", false) and int(r.get("profession", 0)) == pr and r.has("appearance")):
			for a in n.look.roster.appearances:
				if a.id == r.get("appearance"):
					for it in a.get("items", []):
						if int(it[0]) == 0:
							return it
	return []


func weapon_swap(lk, spec: Array, now: float) -> void:
	## Swap equipped bag (BagModelId_EquippedItems = 21) slot 0 to match the driven hero's (or restored player's) weapon type so client weapon-skill checks pass.
	## OpenTyria's relay routes bag_id == 21 on 0x13E into equipped_items[slot] (removing the prior slot item with 0x14D first).
	if spec.size() < 7:
		return
	var wid: int = n.hero_item_id()
	var z := range(64).map(func(_i): return 0)
	if n.wire.send(lk.to(), 0x161, [wid, int(spec[4]), int(spec[6]), int(spec[1]), int(spec[2]), 0, 0, int(spec[5]), 0, int(spec[3]), 1, 0] + z + [0] + z, now):
		n.wire.send(lk.to(), 0x13E, [1, wid, 21, 0], now)


func hold(m) -> void:
	## F-4: a driven member stands where the client has her until its moves say otherwise: her own flag at her spot (the engine's only; move() moves it).
	## Without it her body walked to her follow slot by the player while his body followed hers (actor.gd _home): both circled, the client's
	## view of each drifted, and the hand-back's snaps showed the gap (rev out-fs0b: 392 u him, 367 u her). end()'s clear_flag ends it.
	m.actor.get_node("PartyAI").set_flag(m.actor.global_position)


func move(lk, h: int, p: PackedByteArray) -> void:
	## milestone: a move of the client's controlled agent, the driven hero: a click walks her there as her flag does (party_ai.gd), the position of a key walk
	## or the stop puts her where the client stands (GW: the client moves its own agent, the server follows). The player's body is not touched.
	var a = lk.drive.actor
	if not is_instance_valid(a) or not a.alive():
		return
	var ai = a.get_node("PartyAI")
	var w := Game.to_world(p.decode_float(2), p.decode_float(6), 0.0)
	w.y = a.global_position.y
	w = lk.e.agent.nearest_walkable(w)
	if h == 0x3E:
		ai.set_flag(w)
	else:
		a.global_position = w
		a.plane = p.decode_u16(10)  # F-5: her floor too (the hand-back's 0x2C)
		ai.set_flag(w)
		lk.drive._at = n._ref(a)  # the client is already there: no 0x29 back


func follow(lk, now: float) -> void:
	## milestone: the player's body under party AI while the client drives the hero: it walks to her when farther than constants lead.follow, and the client hears it as it hears a hero (0x29).
	## PC-4: and it fights as a Guard hero does (the old control_party idle_intent): her target, else a foe near her that fights the party, and its bar (_stand_in_skill).
	var h = lk.drive.actor
	var p = lk.e.agent
	if not is_instance_valid(h) or p._dead:
		return
	var f = _stand_in_foe(h, p)
	if p._casting > 0.0:  # playtest 11-30 (rev out-ptd3): his own cast (a press held in the pause, started at the resume) is not walked out of: the fight and the walk to her wait for it
		pass
	elif f != null:
		if p.foe != f or not p.attacking:
			p.set_foe(f)
			p.attack()
		_stand_in_skill(lk, p)
	elif p.attacking:
		p.attacking = false
	if p._casting <= 0.0 and f == null and Vector2(p.global_position.x - h.global_position.x, p.global_position.z - h.global_position.z).length() / Game.SCALE > float(n.cfg.hub.reaper.lead.follow):
		p.walk_to(p.nearest_walkable(h.global_position + (p.global_position - h.global_position).normalized() * float(n.cfg.hub.reaper.lead.gap) * Game.SCALE))
	var at: Vector2 = n._ref(p)
	if n.walk_due(lk.dwalk, at, lk.dat, now) and n.wire.send(WORLD, 0x29, [int(lk.e.wire_agent), at.x, at.y, p.plane, 0], now):
		lk.dat = at
		lk.pat = at


func _stand_in_foe(h, p):
	## PC-4: the foe the player's body fights while she is driven: hers, else the nearest live foe within aggro range of her that targets her, him or another party member.
	if h.target != null and is_instance_valid(h.target) and h.target.alive() and h.target.get("hostile"):
		return h.target
	var best = null
	var near_hostile = null
	for e in n.agents.values():
		var a = e.actor
		if e.dead or not is_instance_valid(a) or not a.alive() or not a.get("hostile") or h.dist(a) > Actor.aggro_range():
			continue
		if (a.target == h or a.target == p or n.member_of(a.target) != null) and (best == null or p.dist(a) < p.dist(best)):
			best = a
		elif near_hostile == null or p.dist(a) < p.dist(near_hostile):
			near_hostile = a
	return best if best != null else near_hostile


class StandIn:
	## M1: the player's body as HeroAI's driver (heroai.gd), as party_ai.gd is a hero's: his bar, his own ready check, his own press. A skill goes on his foe or on himself.
	var who
	var lk
	var skills = self
	var disabled := {}
	var mode := "guard"
	var bar: Array:
		get:
			return who.bar

	func _init(l, p) -> void:
		lk = l
		who = p

	func foe_side() -> bool:
		return false

	func get_tree():
		return who.get_tree()

	func members() -> Array:
		return who.get_tree().get_nodes_in_group("players") + who.get_tree().get_nodes_in_group("party")

	func leader_target(_leader):
		return who.foe

	func pick_target(t):
		return t

	func ready_to(id: int) -> bool:
		var sk: Dictionary = who.skill(id)
		return who._recharge.get(id, 0.0) <= 0.0 and who.energy >= who.skill_cost(id) and who.adrenaline.get(id, 0) >= who.adrenaline_points(sk) and who.Generic.cannot_use(who, sk, who.foe) == ""

	func use(id: int, t) -> bool:
		if t != who and t != who.foe:
			return false
		lk.inst[id] = 0  # the use counts as a press (instance 0), so cast.gd answers it
		who.use_skill(who.bar.find(id))
		return true


func _stand_in_skill(lk, p) -> void:
	## PC-4: the player's body uses its bar while she is driven. M1: HeroAI chooses the skill (heroai.gd), as it does for a hero.
	if p._casting > 0.0 or p._after > 0.0 or p._queued >= 0 or p.outpost or p.effects.knocked_down():
		return
	preload("res://heroai.gd").step(StandIn.new(lk, p))
