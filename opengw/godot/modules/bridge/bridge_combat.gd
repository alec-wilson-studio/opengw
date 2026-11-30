extends RefCounted
## Bridge combat: melee swings (0xA0), ranged/spell projectiles (0xA4/0xA7), deferred non-attack damage (0xA3 [55]),
## attack speed sync (0x35), and floating combat numbers (0xA3).
## Sends exclusively through n.wire.send(...).

const Content := preload("res://content.gd")
const Wire := preload("res://modules/bridge/wire.gd")
const WORLD := Wire.WORLD

var n  # BridgeNode
var swung := {}  # attacker instance id -> when its hit is due: its melee swing's 0xA0 [4] went at swing start
var shots := {}  # shooter instance id -> game seconds its drawn shots should land (a landing near one is sent as 0xA3, 0x9F)
var primed := {}  # shot row -> true once its silent primer 0xA4 went out
var _shot_key := 0  # 0xA4 key, unique per shot
var spell_impacts := []  # [[land_at, caster_id, shot_key]] for 0xA7 spell projectile impact
var dmg_pending := {}  # target instance id -> [agent id, source agent id, summed delta, max health]: a non-attack health loss waiting for poll_impacts's 0xA3 [55]. The engine lowers health BEFORE its attack_hit event, so a weapon hit's own 0xA3 takes its entry away (one number a hit, not two)


func _init(node) -> void:
	n = node


func sync_attack_speed(who, now: float) -> void:
	## g20 weapon animations + live IAS/DAS parity: keep the client's 0x35 attack interval & modifier synced to equipped weapon + effects.
	var aid: int = n._id(who)
	if aid < 0 or not n.wire.live.has(aid):
		return
	var w: Dictionary = preload("res://mods.gd").weapon_of(who)
	var spd := maxf(0.25, float(w.get("attack_interval_s", n.cfg.attack_speed)))
	var mod: float = who.effects.attack_interval_mult() if who.get("effects") != null else float(n.cfg.weapon_modifier)
	n.wire.send(WORLD, 0x35, [aid, spd, mod], now)


func damage_cause(a: int, target := -1) -> int:
	## Remap 0xA3 cause so the client pops floating numbers: driven-hero swaps run first; when party_numbers is on
	## (default), non-self hits (target != pid) attribute cause to the local player agent so party/pet/ally/foe numbers pop.
	var show_all: bool = Content.knob("party_numbers") >= 1
	for lk in n._links():
		var pid := int(lk.e.wire_agent)
		if lk.drive != null and is_instance_valid(lk.drive.actor):
			var did := int(lk.drive.id)
			if a == did and n.wire.live.has(pid):
				return pid
			if not show_all and a == pid and n.wire.live.has(did):
				return did
		if show_all and n.wire.live.has(pid) and target != pid and (n.wire.live.has(a) or n.wire.live.has(target)):
			return pid
	return a


func poll_impacts(now: float) -> void:
	for d in dmg_pending.values():  # g12: the health losses no weapon hit claimed since the last poll, one number per target
		if n.wire.live.has(int(d[0])):
			var src := damage_cause(int(d[1]), int(d[0]))
			n.wire.send(WORLD, 0xA3, [55, int(d[0]), src if n.wire.live.has(src) else int(d[0]), float(d[2]) / maxf(1.0, float(d[3]))], now)
	dmg_pending.clear()
	if not spell_impacts.is_empty():
		var keep := []
		for si in spell_impacts:
			if now >= float(si[0]):
				if n.wire.live.has(int(si[1])):
					n.wire.send(WORLD, 0xA7, [int(si[1]), int(si[2]), 5], now)
			else:
				keep.append(si)
		spell_impacts = keep


func prime_shots(id: int, at: Vector2, now: float) -> void:
	for row in n.cfg.shot_rows.values():  # a row's first use draws nothing and only loads its model (run-a2): prime each once, at the first spawn
		if not primed.has(row):
			primed[row] = true
			_shot_key += 1
			n.wire.send(WORLD, 0xA4, [id, at.x, at.y, 0, Content.knob("bridge_prime_flight_s"), int(row), _shot_key, 1], now)


func clear_non_party_shots() -> void:
	for k in shots.keys():  # no landing is due for a shot swung before the restart (a respawned foe keeps its actor), but the hero keeps its id: its shot lands
		if not n.party.any(func(m): return is_instance_valid(m.actor) and k == m.actor.get_instance_id()):
			shots.erase(k)


func attack_blocked_or_miss(name: String, who, data: Dictionary, now: float) -> void:
	if data.attacker != who:
		return
	var ba: int = n._id(who)
	var bv: int = n._id(data.target) if data.get("target") != null and is_instance_valid(data.target) else -1
	if ba >= 0 and n.wire.live.has(ba):
		var bdue: Array = shots.get(who.get_instance_id(), []).filter(func(d): return float(d[0]) > now - Content.knob("bridge_shot_slack_s"))
		var bdrawn := bdue.find_custom(func(d): return absf(float(d[0]) - now) <= Content.knob("bridge_shot_slack_s"))
		if bdrawn >= 0:
			var bkey := int(bdue[bdrawn][1])
			bdue.remove_at(bdrawn)
			shots[who.get_instance_id()] = bdue
			if bkey > 0:
				n.wire.send(WORLD, 0xA7, [ba, bkey, 1], now)
		swung.erase(who.get_instance_id())
		n.wire.send(WORLD, 0x9F, [1, ba, 0], now)
		if name == "attack_blocked" and bv >= 0 and n.wire.live.has(bv):
			n.wire.send(WORLD, 0xA0, [19, bv, ba, 0], now)  # live shield-block spark/pose
		elif name == "attack_miss":
			n.wire.send(WORLD, 0x9F, [3, ba, 0], now)  # live attack miss/whiff


func attack_hit(who, data: Dictionary, now: float) -> void:
	if data.attacker != who or not is_instance_valid(data.target):
		return
	var a: int = n._id(who)
	var v: int = n._id(data.target)
	if a >= 0 and v >= 0:
		var amt := float(data.amount)
		var owed = dmg_pending.get(data.target.get_instance_id())
		if amt <= 0.0 and owed != null:  # an AI's attack skill says attack_hit with amount 0 (generic_skill.gd): its damage is the health loss just tapped
			amt = -float(owed[2])
		dmg_pending.erase(data.target.get_instance_id())  # this hit's number is the 0xA3 below
		var sub := 17 if bool(data.get("crit", false)) else int(n.cfg.hit_crit)
		var hurt := [sub, v, damage_cause(a, v), -amt / maxf(1.0, float(data.target.max_health))]
		var due: Array = shots.get(who.get_instance_id(), []).filter(func(d): return float(d[0]) > now - Content.knob("bridge_shot_slack_s"))  # a shot that never landed expires
		var drawn := due.find_custom(func(d): return absf(float(d[0]) - now) <= Content.knob("bridge_shot_slack_s"))
		var shot_key := 0
		if drawn >= 0:
			shot_key = int(due[drawn][1])
			due.remove_at(drawn)
		shots[who.get_instance_id()] = due
		if drawn >= 0:  # a drawn shot sent its 0xA0 and 0xA4 at swing start: the hit follows one flight later with 0xA7 impact
			if shot_key > 0:
				n.wire.send(WORLD, 0xA7, [a, shot_key, 1], now)
			if amt > 0.0:
				n.wire.send(WORLD, 0xA3, hurt, now)
			n.wire.send(WORLD, 0x9F, [1, a, 0], now)
			return
		var due_at: float = swung.get(who.get_instance_id(), -INF)
		swung.erase(who.get_instance_id())
		if absf(due_at - now) > Content.knob("bridge_shot_slack_s"):  # a hit with no melee swing start (a cleave's next target), or one left by an interrupted swing or a dead target: its own
			n.wire.send(WORLD, 0xA0, [4, a, v, 0], now)
		n.wire.send(WORLD, 0x9F, [1, a, 0], now)
		if amt > 0.0:  # no number for a hit that took nothing (the client draws a 0)
			n.wire.send(WORLD, 0xA3, hurt, now)


func swing_start(who, data: Dictionary, now: float) -> void:
	var a: int = n._id(who)
	var v: int = n._id(data.target) if is_instance_valid(data.target) else -1
	if float(data.fly) <= 0.0:  # protocol notes: a melee swing's 0xA0 [4] at its start, the hit about 0.44 of the interval later
		if a >= 0 and v >= 0 and n.wire.send(WORLD, 0xA0, [4, a, v, 0], now):
			swung[who.get_instance_id()] = now + float(data.hit_in)
		return
	var wt_s := String(data.wt)
	var row := int(n.cfg.shot_rows.get("bow" if wt_s == "spear" else wt_s, 0))
	if wt_s in ["caster", "wand", "staff"]:  # live elemental wand/staff orb rows by weapon damage_type
		var wdict: Dictionary = preload("res://mods.gd").weapon_of(who)
		var dt_s := String(preload("res://mods.gd").damage_type(wdict)).to_lower()
		row = int({"fire": 2, "cold": 1, "water": 1, "earth": 4, "lightning": 5, "air": 5, "chaos": 0, "holy": 0, "dark": 6, "shadow": 6}.get(dt_s, row))
	if a < 0 or v < 0 or (row == 0 and not (wt_s in ["caster", "wand", "staff"])) or float(data.fly) <= 0.0:
		return
	var to: Vector2 = n._ref(data.target)
	var d: float = n._ref(who).distance_to(to)
	if d < float(n.cfg.shot_min) or d > float(n.cfg.shot_max) or not n.wire.send(WORLD, 0xA0, [4, a, v, 0], now):
		return
	_shot_key += 1
	shots[who.get_instance_id()] = shots.get(who.get_instance_id(), []) + [[now + float(data.hit_in), _shot_key]]
	n.wire.send(WORLD, 0xA4, [a, to.x, to.y, 0, float(data.fly), row, _shot_key, 1], now)


func energy_gain(who, data: Dictionary, now: float) -> void:
	var eid: int = n._id(who)
	if eid >= 0 and int(data.get("delta", 0)) > 0 and n.wire.live.has(eid):
		var emx: float = maxf(1.0, float(who.get("max_energy") if who.get("max_energy") != null else 20.0))
		var esrc := damage_cause(eid, eid)
		n.wire.send(WORLD, 0xA3, [52, eid, esrc if n.wire.live.has(esrc) else eid, float(data.delta) / emx], now)


func energy_loss(who, data: Dictionary, now: float) -> void:
	var eid: int = n._id(who)
	var delta: float = float(data.get("delta", 0.0))
	if eid >= 0 and delta > 0.0 and n.wire.live.has(eid):
		var emx: float = maxf(1.0, float(who.get("max_energy") if who.get("max_energy") != null else 20.0))
		var esrc := damage_cause(eid, eid)
		n.wire.send(WORLD, 0xA3, [52, eid, esrc if n.wire.live.has(esrc) else eid, -delta / emx], now)


func hp_changed(who, data: Dictionary, now: float) -> void:
	var fallen = n.member_of(who)
	if fallen != null and fallen.down and who.alive():  # B1-7: a resurrection skill stood her up: the client is told as a raise tells it
		fallen.raise(now)
		return
	var id: int = n._id(who)
	if id >= 0 and int(data.delta) != 0:
		var mx: int = maxi(1, int(data.max))
		var iid: int = who.get_instance_id()
		if int(n.fx.hp_max_sent.get(iid, -1)) != mx:
			n.fx.hp_max_sent[iid] = mx
			if n.link_of(who) == null:  # a player's own: _progress, in the level's order
				n.wire.send(WORLD, 0x9F, [42, id, mx], now)
		if int(data.delta) < 0 and n.wire.live.has(id):  # g12: floating damage number for spell/hex/DoT hits, sent by poll_impacts unless an attack_hit claims it
			var src: int = n._id(data.by) if data.get("by") != null and is_instance_valid(data.by) else -1
			var pend: Array = dmg_pending.get(iid, [id, id, 0.0, mx])
			dmg_pending[iid] = [id, src if src > 0 and n.wire.live.has(src) else int(pend[1]), float(pend[2]) + float(data.delta), mx]
		elif int(data.delta) > 0 and (bool(data.get("heal", false)) or (data.get("by") != null and is_instance_valid(data.by))) and n.wire.live.has(id):  # live 0xA3 [61]: floating green heal popup
			var hsrc: int = n._id(data.by) if data.get("by") != null and is_instance_valid(data.by) else id
			var hc: int = damage_cause(hsrc if hsrc > 0 and n.wire.live.has(hsrc) else id, id)
			n.wire.send(WORLD, 0xA3, [61, id, hc if n.wire.live.has(hc) else id, float(data.delta) / float(mx)], now)
		n.wire.send(WORLD, 0xA2, [34, id, clampf(float(data.hp) / float(mx), 0.0, 1.0)], now)
		if int(data.hp) >= mx and int(data.delta) > 0 and who.get("effects") != null and who.effects.regen_pips() > 0:
			n.wire.send(WORLD, 0x9F, [32, id, 0], now)  # live GV_MAX_HP_REACHED: clear positive regen arrows at full health
