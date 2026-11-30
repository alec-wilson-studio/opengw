extends RefCounted
## Bridge effects: uniform actor instance_id tracking for 0x42/0x43/0x44/0x9F/0xA2/0xF0/0x9C/0x27/0x35.
## Sends exclusively through n.wire.send(...).

const Actor := preload("res://actor.gd")
const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Wire := preload("res://modules/bridge/wire.gd")
const WORLD := Wire.WORLD

var n  # BridgeNode
var fx_ids := {}  # "instance:skill" -> the effect number its 0x42 carried (effect_started)
var fx_pending := {}  # "instance:skill" -> [bearer, agent, skill, number] until effects_poll sends its 0x42
var fx_next := {}  # agent id -> the last effect number given
var fx_renew := {}  # "instance:skill" -> [bearer, agent, skill] queued for 0x43 renew
var fx_auras := {}  # "instance:skill" -> [agent, [aura_id, ...]] attached via 0x9F [6], detached via 0x9F [7]
var kd_sent := {}  # actor instance id -> true while knocked down (0xA2 [63, agent, duration])
var hp_max_sent := {}  # actor instance id -> last max_health sent (0x9F [42])
var hp_regen_sent := {}  # actor instance id -> last health regen rate sent (0xA2 [44])
var fx_flags_sent := {}  # actor instance id -> last 0xF0 effect flags bitmask sent
var morale_sent := {}  # actor instance id -> last 0x9C morale (100 + morale - dp) sent
var spd_sent := {}  # player/ally/pet instance id -> last 0x27 movement speed (u/s) sent
var atk_mod_sent := {}  # actor instance id -> last 0x35 attack_interval_mult sent


func _init(node) -> void:
	n = node


func effect_started(who, skill: int, now: float) -> void:
	## The effect's writer runs after its emit, so the 0x42 (or 0x43 renew) waits for the next poll (effects_poll), when its time left is known.
	var a: int = n._id(who)
	if a < 0:
		return
	var key := "%d:%d" % [who.get_instance_id(), skill]
	if fx_ids.has(key):  # live 0x43: recast renews the existing effect id smoothly without 0x44/0x42 flicker
		fx_renew[key] = [who, a, skill]
		return
	fx_pending.erase(key)
	var num: int = int(fx_next.get(a, 2)) + 1  # protocol notes: an agent's first number was 3
	fx_next[a] = num
	fx_pending[key] = [who, a, skill, num]


func _effect_left(who, skill: int) -> float:
	var left := 0.0
	for kind in who.effects.boosts.values():
		if kind is Dictionary and kind.has(skill) and kind[skill] is Array and kind[skill].size() > 1:
			left = maxf(left, float(kind[skill][1]))
	return maxf(left, float(who.get_meta("fx_end_%d" % skill, 0.0)) - Actor.game_s())


func _hexed(a) -> bool:
	return a.effects.hexed()


func effects_poll(now: float) -> void:
	for key in fx_renew.keys():
		var r: Array = fx_renew[key]
		fx_renew.erase(key)
		if is_instance_valid(r[0]):
			effect_renewed(r[0], int(r[2]), _effect_left(r[0], int(r[2])), now)
	var aura_map: Dictionary = Content.data("skill_wire_fx").get("aura_fx", {})
	for key in fx_pending.keys():
		var e: Array = fx_pending[key]
		fx_pending.erase(key)
		if not is_instance_valid(e[0]):
			continue
		var left := _effect_left(e[0], int(e[2]))
		var bits := PackedByteArray([0, 0, 0, 0])
		bits.encode_float(0, left)  # live 0x42 f4: the seconds as a float's bits
		if not n.wire.send(WORLD, 0x42, [e[1], e[2], 0, e[3], bits.decode_u32(0)], now):
			continue
		fx_ids[key] = e[3]
		var auras: Array = aura_map.get(str(int(e[2])), [])
		if not auras.is_empty() and n.wire.live.has(int(e[1])):
			fx_auras[key] = [int(e[1]), auras]
			for aid_fx in auras:
				n.wire.send(WORLD, 0x9F, [6, int(e[1]), int(aid_fx)], now)
	# Knockdown animation (valueids 63: 0xA2 [63, agent, duration_s]) for players, heroes, and foes
	var bodies := []
	for lk in n.links.values():
		if lk.is_ready and is_instance_valid(lk.e.agent):
			bodies.append([lk.e.agent, int(lk.e.wire_agent)])
			var piid: int = lk.e.agent.get_instance_id()
			var mv: int = clampi(100 + int(lk.e.agent.vit.morale) - int(lk.e.agent.vit.dp), 40, 110)
			if int(morale_sent.get(piid, 100)) != mv:
				morale_sent[piid] = mv
				n.wire.send(lk.to(), 0x9C, [int(lk.e.wire_agent), mv], now)
			var pbase: float = float(lk.e.agent.run_speed) / Game.SCALE
			var pspd: float = pbase * n.speed_mult(lk.e.agent)
			if not spd_sent.has(piid):
				spd_sent[piid] = pbase
			if absf(float(spd_sent[piid]) - pspd) > 0.5 and n.wire.send(WORLD, 0x27, [int(lk.e.wire_agent), pspd], now):
				spd_sent[piid] = pspd
				if lk.drive == null:
					lk.walk_speed = pspd
	for m in n.party:
		if m.stage >= 2 and is_instance_valid(m.actor):
			bodies.append([m.actor, int(m.id)])
			var aiid: int = m.actor.get_instance_id()
			var abase: float = float(m.actor.run_speed) / Game.SCALE
			var aspd: float = abase * n.speed_mult(m.actor)
			if not spd_sent.has(aiid):
				spd_sent[aiid] = abase
			if absf(float(spd_sent[aiid]) - aspd) > 0.5 and n.wire.send(WORLD, 0x27, [int(m.id), aspd], now):
				spd_sent[aiid] = aspd
				if m.owner != null and m.owner.drive == m:
					m.owner.walk_speed = aspd
			if m.stage >= 3 and m.owner != null and m.actor.get("vit") != null:
				var miid: int = m.actor.get_instance_id()
				var mv: int = clampi(100 + int(m.actor.vit.morale) - int(m.actor.vit.dp), 40, 110)
				if int(morale_sent.get(miid, 100)) != mv:
					morale_sent[miid] = mv
					n.wire.send(m.owner.to(), 0x9C, [int(m.id), mv], now)
	for e in n.agents.values():
		if not e.dead and is_instance_valid(e.actor):
			bodies.append([e.actor, int(e.id)])
	for pe in n.pets.values():
		if not pe.dead and is_instance_valid(pe.actor):
			bodies.append([pe.actor, int(pe.id)])
			var peiid: int = pe.actor.get_instance_id()
			var pebase: float = float(pe.actor.run_speed) / Game.SCALE
			var pespd: float = pebase * n.speed_mult(pe.actor)
			if not spd_sent.has(peiid):
				spd_sent[peiid] = pebase
			if absf(float(spd_sent[peiid]) - pespd) > 0.5 and n.wire.send(WORLD, 0x27, [int(pe.id), pespd], now):
				spd_sent[peiid] = pespd
	for pair in bodies:
		var a = pair[0]
		var aid: int = int(pair[1])
		var iid: int = a.get_instance_id()
		var mx: int = maxi(1, int(a.max_health))
		if hp_max_sent.has(iid) and int(hp_max_sent[iid]) != mx:
			hp_max_sent[iid] = mx
			if n.link_of(a) == null:  # a player's own 0x9F [42] is _progress's (sent_hp): after the level's 0xEE, 0x39, 0x38, 0x9F [37], live's order
				n.wire.send(WORLD, 0x9F, [42, aid, mx], now)
			n.wire.send(WORLD, 0xA2, [34, aid, clampf(float(a.health) / float(mx), 0.0, 1.0)], now)
		elif not hp_max_sent.has(iid):
			hp_max_sent[iid] = mx
		if a.effects != null:
			if a.effects.knocked_down():
				if not kd_sent.has(iid):
					kd_sent[iid] = true
					n.wire.send(WORLD, 0xA2, [63, aid, float(a.effects.knock_left())], now)
			else:
				kd_sent.erase(iid)
			var pips: int = a.effects.regen_pips()
			var hrate: float = float(pips) * 2.0 / float(mx)
			if not hp_regen_sent.has(iid) or absf(float(hp_regen_sent[iid]) - hrate) > 0.0001:
				hp_regen_sent[iid] = hrate
				n.wire.send(WORLD, 0xA2, [44, aid, hrate], now)
			var amod: float = a.effects.attack_interval_mult()
			if not atk_mod_sent.has(iid):
				atk_mod_sent[iid] = 1.0
			if absf(float(atk_mod_sent[iid]) - amod) > 0.01:
				atk_mod_sent[iid] = amod
				n.sync_attack_speed(a, now)
			var fl := 0
			var cs: Dictionary = a.effects.conditions
			if not cs.is_empty():
				fl |= 0x0002  # conditioned
				if cs.has("bleeding"):
					fl |= 0x0001
				if cs.has("crippled"):
					fl |= 0x0008
				if cs.has("deep_wound"):
					fl |= 0x0020
				if cs.has("poisoned"):
					fl |= 0x0040
			if a.effects.enchanted():
				fl |= 0x0080
			if a.effects.started.keys().any(func(sid): return a.effects.skill_type(sid) == 25):
				fl |= 0x0100  # weapon spell
			if _hexed(a):
				fl |= 0x0800
				if pips < 0:
					fl |= 0x0400  # degen hex
			if int(fx_flags_sent.get(iid, 0)) != fl:
				fx_flags_sent[iid] = fl
				n.wire.send(WORLD, 0xF0, [aid, fl], now)


func effect_ended(who, skill: int, now: float) -> void:
	var key := "%d:%d" % [who.get_instance_id(), skill]
	fx_renew.erase(key)
	if fx_pending.erase(key):
		return  # ended before its 0x42 went: neither goes
	if fx_auras.has(key):
		var ar: Array = fx_auras[key]
		fx_auras.erase(key)
		if n.wire.live.has(int(ar[0])):
			for aid_fx in ar[1]:
				n.wire.send(WORLD, 0x9F, [7, int(ar[0]), int(aid_fx)], now)
	if fx_ids.has(key):
		var a: int = n._id(who)
		if a >= 0:
			n.wire.send(WORLD, 0x44, [a, fx_ids[key]], now)
		fx_ids.erase(key)


func effect_renewed(who, skill: int, left: float, now: float) -> void:
	## Live 0x43 (EFFECT_RENEW): smoothly refresh an active effect's countdown timer without 0x44/0x42 flicker.
	var key := "%d:%d" % [who.get_instance_id(), skill]
	if not fx_ids.has(key):
		return
	var a: int = n._id(who)
	if a < 0 or not n.wire.live.has(a):
		return
	var bits := PackedByteArray([0, 0, 0, 0])
	bits.encode_float(0, maxf(0.0, left))
	n.wire.send(WORLD, 0x43, [a, 0, fx_ids[key], bits.decode_u32(0)], now)
