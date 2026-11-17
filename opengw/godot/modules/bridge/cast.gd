extends RefCounted
## Bridge cast: the client's press of a bar slot (0x46, or 0x27 for an attack: one handler, [skill, instance, target agent, u8 flag], 15 bytes, no slot)
## calls the player's use_skill. The answer is the engine's own cast_start (an attack skill starts with its swing), in run-s1's form: 0xA0 [50, agent,
## target, skill], 0x9F [46, agent, skill], 0xE3 (the press is closed), then 0xE5 (the recharge) on the next poll, since the engine sets it just after cast_start. When the recharge ends, 0xE6: without it the client
## never sends that skill again. A press the engine refuses is closed with 0xE3 alone. A press with target 0 takes the nearest live foe (auto-target); the answer's 0xA0 [50] names it. A skill with an activation time (a spell) goes in run-s1's cast
## form instead: 0xA0 [60, agent, target, skill], 0xA2 [61, agent, activation], and at the engine's cast_finish 0x9F [58, agent, skill], 0xE3 and the same
## 0xE5 and 0xE6. One branch keyed by the activation, no per-skill code. A spell the engine drops before it finishes gets 0x9F [59] and 0xE3 from poll.

const SkillUser := preload("res://skill_user.gd")

var n  # the bridge node
var foe_casting := {}  # agent_id -> {actor, skill} for hostile foe cast bars (g12)
const WORLD := 0  # wire.gd's: every client. A press's answers (0xAC, 0xE3, 0xE5, 0xE6) go to the presser alone; the cast every client sees.


func _init(node) -> void:
	n = node


func inbound(lk, p: PackedByteArray, now: float) -> void:
	var skill := p.decode_u32(2)
	var pl = lk.e.agent
	var slot: int = pl.bar.find(skill)
	var was: float = pl._recharge.get(skill, 0.0)
	var best = null  # the pressed target if it is a live foe; with none (target 0, run-loop1) the nearest live foe in earshot
	var near: float = n.Actor.aggro_range() * n.Game.SCALE  # one past it ran her off the compass (run-g2)
	for e in n.agents.values():
		if e.dead or not is_instance_valid(e.actor) or not e.actor.alive():
			continue
		if e.id == p.decode_u32(10):
			best = e.actor
			break
		var d: float = pl.global_position.distance_to(e.actor.global_position)
		if d < near:
			near = d
			best = e.actor if p.decode_u32(10) == 0 else best
	for mem in n.party:  # B1-7: a press aimed at a party member's agent (alive or fallen) is an ally skill (a resurrection): the player's foe slot holds it, as a selected ally does
		if p.decode_u32(10) != 0 and mem.id == p.decode_u32(10) and is_instance_valid(mem.actor):
			best = null
			pl.foe = mem.actor
			break
	if best != null:
		pl.foe = best
		if p.decode_u32(10) == 0:  # the client's frame: the pair leaves the observed agent on her (ledger 0xAC)
			n.wire.send(lk.to(), 0xAC, [n._id(best), 1], now)
			n.wire.send(lk.to(), 0xAC, [lk.agent_id(), 0], now)
			if not pl.attacking and SkillUser.is_attack(SkillUser.skill(skill)):
				pl.attack()  # rh3: her presses all carried target 0 and no 0x26 came, so nothing swung: an attack skill's press (live's 0x27: Hammer Bash, not Frenzy's 0x46) attacks the foe it took
	if slot >= 0:
		lk.inst[skill] = p.decode_u32(6)
		pl.use_skill(slot)
	if slot < 0 or was > 0.0 or not (pl._next == skill or pl._recharge.get(skill, 0.0) > 0.0 or pl._casting > 0.0 or pl._queued == slot):
		refuse(lk, p, now)


func refuse(lk, p: PackedByteArray, now: float) -> void:
	n.wire.send(lk.to(), 0xE3, [lk.agent_id(), p.decode_u32(2), p.decode_u32(6)], now)


func started(who, data: Dictionary, now: float) -> void:
	var lk = n.caster_of(who)
	var id := int(data.skill_id)
	var me: int = n._id(who)
	if me < 0:
		return
	var w = n.wire
	var foe: int = n._id(data.target) if data.target != null and is_instance_valid(data.target) else -1
	var act = SkillUser.skill(id).get("activation_time")
	if lk == null:  # g12: hostile foe skill cast animation & cast bar on the client (no skillbar 0xE3-0xE6)
		if act != null and float(act) > 0.0:
			if foe > 0 and int(SkillUser.skill(id).get("target_type", 0)) != 0:
				w.send(WORLD, 0xA0, [60, me, foe, id], now)
			else:
				w.send(WORLD, 0x9F, [60, me, id], now)
			w.send(WORLD, 0xA2, [61, me, float(act)], now)
			foe_casting[me] = {actor = who, skill = id}
		elif int(SkillUser.skill(id).get("target_type", 0)) == 0:  # a foe's self-target instant: visual fx [21] only by default (start_sub 0 avoids a stuck cast bar; constants foe_instant)
			var fi: Dictionary = n.cfg.foe_instant
			if int(fi.get("start_sub", 0)) > 0:
				w.send(WORLD, 0x9F, [int(fi.start_sub), me, id], now)
			if int(fi.fx) > 0:
				w.send(WORLD, 0x9F, [int(n.cfg.self_cast.fx_sub), me, int(fi.fx)], now)
			if int(fi.end_sub) > 0:
				w.send(WORLD, 0x9F, [int(fi.end_sub), me, id], now)
		else:
			if foe > 0:
				w.send(WORLD, 0xA0, [50, me, foe, id], now)
			w.send(WORLD, 0x9F, [46, me, id], now)
		return
	if not lk.pressed(id):
		return
	if preload("res://skills.gd").adrenaline_points(SkillUser.skill(id)) > 0:  # live 08:00Z: 0xD2 just before the use's 0xA0 [50]; the engine spent it before cast_start. Before every shape (cast time, self-target instant): by analogy, live has neither
		w.send(lk.to(), int(n.cfg.adrenaline.spend), [me, id, 0], now)
		lk.adr = lk.adrenaline().duplicate()
	if act != null and float(act) > 0.0:
		if foe > 0 and int(SkillUser.skill(id).get("target_type", 0)) != 0:
			w.send(WORLD, 0xA0, [60, me, foe, id], now)
		else:
			w.send(WORLD, 0x9F, [60, me, id], now)
		w.send(WORLD, 0xA2, [61, me, float(act)], now)
		lk.casting[id] = lk.inst.get(id, 0)
		return
	if int(SkillUser.skill(id).get("target_type", 0)) == 0:  # a self-target instant, live's order (logs 1, 3: Frenzy): 0xE4, 0xA2 [62], here; 0xE5, 0x9F 48, 0x9F 21, 0x42, 0xE3 at the poll (_self_rest)
		var c: Dictionary = n.cfg.self_cast
		w.send(WORLD, 0xE4, [me, id, 0], now)
		w.send(WORLD, 0xA2, [int(c.a2_sub), me, float(c.a2_val)], now)
		lk.owed[id] = lk.inst.get(id, 0)
		lk.timed.erase(id)
		lk.selfq[id] = true
		return
	if foe > 0 and int(SkillUser.skill(id).get("target_type", 0)) != 0:  # milestone: a self-target skill (Frenzy) has no 0xA0 [50] in protocol notes and 3 (8 uses)
		w.send(WORLD, 0xA0, [50, me, foe, id], now)
	w.send(WORLD, 0x9F, [46, me, id], now)
	w.send(WORLD, 0xE4, [me, id, 0], now)  # live: the skill activates as it starts (E4 before its hit)
	w.send(lk.to(), 0xE3, [me, id, lk.inst.get(id, 0)], now)
	lk.owed[id] = lk.inst.get(id, 0)
	lk.timed.erase(id)


func finished(who, data: Dictionary, now: float) -> void:
	var id := int(data.skill_id)
	var lk = n.caster_of(who)
	if lk == null:
		var me: int = n._id(who)
		if me >= 0 and foe_casting.erase(me):
			n.wire.send(WORLD, 0x9F, [58, me, id], now)
			_spell_fx(who, me, id, data.get("target"), now)
		return
	if not lk.casting.has(id):
		return
	n.wire.send(WORLD, 0xE4, [lk.agent_id(), id, 0], now)
	n.wire.send(WORLD, 0x9F, [58, lk.agent_id(), id], now)  # the agent's cast ends for every client, as its 0x9F 46 began it
	_spell_fx(who, lk.agent_id(), id, data.get("target"), now)
	_close(lk, id, now)


func _spell_fx(who, me: int, id: int, target, now: float) -> void:
	## Live-mined skill FX (skill_wire_fx.json): self 0x9F [21], target 0xA0 [20], and exact 0xA4 projectile row (falling back to skill_fx.json caster row).
	if me < 0 or not n.wire.live.has(me):
		return
	var sid := str(id)
	var wfx: Dictionary = n.Content.data("skill_wire_fx")
	var t = target if target != null and is_instance_valid(target) else who.get("foe")
	var tid: int = n._id(t) if t != null and is_instance_valid(t) else -1
	var sfx := int(wfx.get("self_fx", {}).get(sid, 0))
	if sfx > 0:
		n.wire.send(WORLD, 0x9F, [21, me, sfx], now)
	var tfx := int(wfx.get("target_fx", {}).get(sid, 0))
	if tfx > 0 and tid > 0 and n.wire.live.has(tid):
		n.wire.send(WORLD, 0xA0, [20, tid, me, tfx], now)
	var gfx := int(wfx.get("ground_fx", {}).get(sid, 0))
	if gfx > 0:
		var gto: Vector2 = n._ref(t) if t != null and is_instance_valid(t) else n._ref(who)
		n.wire.send(WORLD, 0xA1, [gto.x, gto.y, 0, me, gfx, 0, 0], now)
	var prow: Array = wfx.get("proj", {}).get(sid, [])
	var row := int(prow[0]) if not prow.is_empty() else 0
	var is_atk := int(prow[1]) if prow.size() > 1 else 1
	if row <= 0:
		var fx: Dictionary = n.Content.data("skill_fx").get(sid, {})
		var deliv := String(fx.get("delivery", ""))
		if deliv != "projectile" and deliv != "bolt":
			return
		row = int(n.cfg.shot_rows.get("caster", 0))
		is_atk = 1
	if row <= 0 or t == null or not is_instance_valid(t) or t == who:
		return
	var to: Vector2 = n._ref(t)
	var d: float = n._ref(who).distance_to(to)
	if d < float(n.cfg.shot_min) or d > float(n.cfg.shot_max):
		return
	var fly := float(n.Content.data("projectiles").get(sid, 0.0))
	if fly <= 0.0:
		fly = 0.45  # F5: flight time > 0
	n._shot_key += 1
	if n.wire.send(WORLD, 0xA4, [me, to.x, to.y, 0, fly, row, n._shot_key, is_atk], now):
		n.spell_impacts.append([now + fly, me, n._shot_key])


func interrupted(who, data: Dictionary, now: float) -> void:
	## Immediate interrupt feedback (0x9F [59] + 0xE2) instead of waiting for the 10 Hz cast poll.
	var lk = n.caster_of(who)
	var me: int = n._id(who)
	if me < 0 or not n.wire.live.has(me):
		return
	if lk == null:
		if foe_casting.has(me):
			var fc: Dictionary = foe_casting[me]
			foe_casting.erase(me)
			n.wire.send(WORLD, 0x9F, [59, me, int(fc.skill)], now)
		return
	var sid := int(data.get("skill_id", 0))
	var ids: Array = [sid] if sid > 0 and lk.casting.has(sid) else lk.casting.keys()
	for id in ids:
		n.wire.send(WORLD, 0x9F, [59, lk.agent_id(), int(id)], now)
		n.wire.send(WORLD, 0xE2, [lk.agent_id(), int(id), 0], now)
		_close(lk, int(id), now)


func _close(lk, id: int, now: float) -> void:
	n.wire.send(lk.to(), 0xE3, [lk.agent_id(), id, lk.casting[id]], now)
	lk.owed[id] = lk.casting[id]
	lk.casting.erase(id)
	lk.timed.erase(id)


func poll(now: float) -> void:
	for me in foe_casting.keys():
		var fc: Dictionary = foe_casting[me]
		var a = fc.actor
		if not is_instance_valid(a) or not a.alive() or a._casting <= 0.0:
			n.wire.send(WORLD, 0x9F, [59, int(me), int(fc.skill)], now)
			foe_casting.erase(me)
	for lk in n.links.values() + n.party.filter(func(m): return m.owner != null and is_instance_valid(m.actor)):
		var pl = lk.body()
		if not lk.casting.is_empty() and pl._casting <= 0.0:
			for id in lk.casting.keys():
				n.wire.send(WORLD, 0x9F, [59, lk.agent_id(), id], now)
				n.wire.send(WORLD, 0xE2, [lk.agent_id(), id, 0], now)
				_close(lk, id, now)
		for id in lk.owed.keys():
			var left: float = pl._recharge.get(id, 0.0)
			if left > 0.0 and not lk.timed.has(id):
				lk.timed[id] = true
				n.wire.send(lk.to(), 0xE5, [lk.agent_id(), id, lk.owed[id], ceili(left)], now)
				_self_rest(lk, id, now)
			elif left <= 0.0 and lk.timed.has(id):
				n.wire.send(lk.to(), 0xE6, [lk.agent_id(), id, lk.owed[id]], now)
				lk.owed.erase(id)
		for id in lk.selfq.keys():
			_self_rest(lk, id, now)  # no recharge, so no 0xE5 before them
		_adrenaline(lk, pl, now)


func _adrenaline(lk, pl, now: float) -> void:
	## Her bar's adrenaline as live's 08:00Z log (constants.json "adrenaline"): 0xCF [agent, n] with the largest gain since
	## the last poll (the client adds n to each adrenal skill, up to its cost), 0xD0 [agent] when it all went to 0 alive with no use
	## (the 25 s drain). A use's 0xD2 goes in started(); the other falls (a recharge, the strike every other skill loses) are the client's own.
	var gain := 0
	for id in lk.adrenaline():
		gain = maxi(gain, int(lk.adrenaline()[id]) - int(lk.adr.get(id, 0)))
	var had: bool = lk.adr.values().any(func(v): return v > 0)
	var none: bool = not lk.adrenaline().values().any(func(v): return v > 0)
	if gain > 0:
		n.wire.send(lk.to(), int(n.cfg.adrenaline.gain), [lk.agent_id(), gain], now)
	elif had and none and pl.health > 0:
		n.wire.send(lk.to(), int(n.cfg.adrenaline.drain), [lk.agent_id()], now)
	lk.adr = lk.adrenaline().duplicate()


func _self_rest(lk, id: int, now: float) -> void:
	## The rest of a self-target instant after its 0xE5: 0x9F [48], 0x9F [21, fx], the stance's 0x42 if it has one, the press's 0xE3 (protocol notes, 3).
	if not lk.selfq.erase(id):
		return
	var c: Dictionary = n.cfg.self_cast
	var wfx: Dictionary = n.Content.data("skill_wire_fx")
	var fx_id := int(wfx.get("self_fx", {}).get(str(id), int(c.fx)))
	n.wire.send(WORLD, 0x9F, [int(c.start_sub), lk.agent_id(), id], now)
	n.wire.send(WORLD, 0x9F, [int(c.fx_sub), lk.agent_id(), fx_id], now)
	n.effects_poll(now)
	n.wire.send(lk.to(), 0xE3, [lk.agent_id(), id, lk.inst.get(id, 0)], now)
