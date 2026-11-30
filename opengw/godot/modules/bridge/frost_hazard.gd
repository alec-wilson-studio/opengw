extends RefCounted
## Bridge frost hazard: pulsing environmental slow patches (skill 493, 75% slow -> 0.25x speed for 5 s, pulsed every 2 s)
## and proximity/combat scout barks modeled on the snow chasm protocol notes. Affects players, allies, pets, and foes alike.

const Game := preload("res://game.gd")
const Content := preload("res://content.gd")
const Events := preload("res://events.gd")
const ZoneTriggers := preload("res://zone_triggers.gd")

const SKILL_FROST := 493  # environmental icy-ground slow (0.25x move speed, 5.0 s duration, pulsed every 2.0 s)
const SLOW_FRAC := 0.75   # 1.0 - 0.75 = 0.25x speed (288 -> 72 u/s, pet 360 -> 90 u/s)
const DEFAULT_RADIUS := 650.0  # game units
const SCOUT_NPC := 918  # friendly snow-chasm scout NPC id (clear of hench_npc 910-917 and hero_pick 920+)

var n  # BridgeNode
var active := false
var patches := []  # [{xy: Vector2, r: float}] in game units
var zones := ZoneTriggers.new()
var _next_pulse := 0.0
var _barks_sent := {}  # bark key -> true
var _kills := 0
var scout_id := -1  # live scout NPC agent id on the wire (-1 until spawned)


func _init(node) -> void:
	n = node


func reset(now := -1.0) -> void:
	if scout_id > 0 and n != null and n.wire != null and n.wire.live.has(scout_id):
		n.wire.send(n.WORLD, 0x21, [scout_id], now if now >= 0.0 else preload("res://actor.gd").game_s())
	active = false
	patches.clear()
	zones.clear()
	_next_pulse = 0.0
	_barks_sent.clear()
	_kills = 0
	scout_id = -1


func enable(custom_patches := [], now := 0.0) -> void:
	## Turn on frost patches for the current zone (uses custom_patches if non-empty, else defaults along map161's snow path).
	reset()
	active = true
	if not custom_patches.is_empty():
		patches = custom_patches.duplicate(true)
	else:
		# Default snow-pass patches along map161 from entry (10679, 19828) toward the ridge and shrine (1785, 7933)
		patches = [
			{xy = Vector2(9800.0, 18900.0), r = DEFAULT_RADIUS},
			{xy = Vector2(7600.0, 15800.0), r = DEFAULT_RADIUS},
			{xy = Vector2(5100.0, 12400.0), r = DEFAULT_RADIUS},
			{xy = Vector2(2600.0, 9100.0), r = DEFAULT_RADIUS},
		]
	_sync_zones()
	_next_pulse = now


func maybe_activate(zone_id: String, now: float) -> void:
	if zone_id == "map161" and Content.knob("frost_hazards") >= 1:
		if not active:
			enable([], now)
	elif active and (zone_id != "map161" or Content.knob("frost_hazards") < 1):
		reset(now)


func on_foe_death(now: float) -> void:
	if not active:
		return
	_kills += 1
	if _kills >= 3 and not _barks_sent.has("clear1"):
		_barks_sent["clear1"] = true
		n.notify("scout", {title = "First pack down!", sub = "Keep moving through the frost."}, "Scout: First pack down! Keep moving through the frost.", now)


func tick(now: float) -> void:
	if not active:
		if Game.zone == "map161" and Content.knob("frost_hazards") >= 1:
			enable([], now)
		else:
			return
	var links: Array = n._links()
	if links.is_empty():
		return
	if not _barks_sent.has("entry"):
		for lk in links:
			if lk.is_ready and is_instance_valid(lk.e.agent):
				_barks_sent["entry"] = true
				_spawn_scout(lk.e.agent, now)
				n.notify("scout", {title = "Watch your step", sub = "Frost slows friend and foe alike."}, "Scout: Watch your step on the icy ground - the frost slows friend and foe alike.", now)
				break
	if not _barks_sent.has("engage"):
		for e in n.agents.values():
			if not e.dead and is_instance_valid(e.actor) and e.actor.target != null:
				_barks_sent["engage"] = true
				n.notify("scout", {title = "Ambush ahead!", sub = "Watch the chargers on the ridge!"}, "Scout: Ambush ahead! Watch the chargers on the ridge!", now)
				break
	if now < _next_pulse:
		return
	_next_pulse = now + maxf(0.2, Content.knob("frost_pulse_s"))
	_sync_zones()
	var dur: float = maxf(0.5, Content.knob("frost_slow_s"))
	for z in patches:
		n.wire.send(n.WORLD, 0xA1, [float(z.xy.x), float(z.xy.y), 0, 0, 769, 0, 0], now)  # live snowburst ground FX
	var bodies := []
	for lk in links:
		if lk.is_ready and is_instance_valid(lk.e.agent) and lk.e.agent.alive() and lk.e.agent.get("effects") != null:
			bodies.append(lk.e.agent)
	for m in n.party:
		if m.stage >= 2 and is_instance_valid(m.actor) and m.actor.alive() and m.actor.get("effects") != null:
			bodies.append(m.actor)
	for e in n.agents.values():
		if not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.get("effects") != null:
			bodies.append(e.actor)
	for pe in n.pets.values():
		if not pe.dead and is_instance_valid(pe.actor) and pe.actor.alive() and pe.actor.get("effects") != null:
			bodies.append(pe.actor)
	var hit := {}
	var apply := func(_vol: Dictionary, a) -> void:
		if not hit.has(a):
			hit[a] = true
			_apply_frost(a, dur, now)
	zones.poll(bodies, func(a): return n._ref(a), {on_enter = apply, on_stay = apply}, "frost")


func _spawn_scout(pl, now: float) -> void:
	## Spawn the friendly snow-chasm warrior scout NPC (protocol notes 313843 + 313875) beside the arrival.
	if scout_id > 0:
		return
	var at: Vector2 = n._ref(pl) + Vector2(180.0, 120.0)
	if not n.wire.box.has_point(at):
		at = n._ref(pl)
	if not n.wire.box.has_point(at):
		return
	if not n.wire.npcs.has(SCOUT_NPC):
		var words: Array = [0x108, 0x107, 0x53, 0x63, 0x6F, 0x75, 1]  # "Scou" (4-char 0x56 literal; full "Scout" via 0x9B)
		if not n.wire.send(n.WORLD, 0x56, [SCOUT_NPC, 313843, 0, 1677721600, 0, 4, 1, 20, words.size()] + words + [0], now):
			return
		n.wire.send(n.WORLD, 0x57, [SCOUT_NPC, 1, 313875, 0, 0, 0, 0, 0, 0, 0], now)
	var sid: int = n.agent_id()
	var v: Array = n._npc_v(sid, SCOUT_NPC, at, 0, 0.0, 288.0, 1.0, 0)
	if n.wire.send(n.WORLD, 0x20, v, now):
		scout_id = sid
		n.wire.send(n.WORLD, 0x9B, [sid] + n._literal("Scout", 32), now)
		n.wire.send(n.WORLD, 0x9F, [42, sid, 480], now)


func _sync_zones() -> void:
	## Keep zones aligned with patches[] (including direct mutations such as patches.clear() in tests).
	var same := zones.size() == patches.size()
	if same:
		for i in range(patches.size()):
			var v: Dictionary = zones.get_volume(i)
			var z = patches[i]
			if v.is_empty() or v.center != z.xy or not is_equal_approx(float(v.radius), maxf(0.0, float(z.r))):
				same = false
				break
	if same:
		return
	zones.clear()
	for i in range(patches.size()):
		var z = patches[i]
		zones.add_circle(i, z.xy, float(z.r), "frost", z)


func _in_patch(p: Vector2) -> bool:
	_sync_zones()
	return not zones.matching(p, "frost").is_empty()


func _apply_frost(who, dur: float, now: float) -> void:
	var fx = who.effects
	if not fx.boosts.has("slow"):
		fx.boosts["slow"] = {}
	var fresh: bool = not fx.started.has(SKILL_FROST)
	fx.boosts["slow"][SKILL_FROST] = [SLOW_FRAC, dur]
	if fresh:
		fx.started[SKILL_FROST] = 1
		Events.emit("effect_start", who, {skill_id = SKILL_FROST})
	else:
		n.effect_renewed(who, SKILL_FROST, dur, now)
