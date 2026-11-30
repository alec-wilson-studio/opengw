extends RefCounted
## Bridge pets: animal companion wire lifecycle (0x56, 0x20, 0x27, 0x9F, 0xF0, 0x35, 0x29, 0x25, 0xF1).
## Sends exclusively through n.wire.send(...).

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Wire := preload("res://modules/bridge/wire.gd")
const WORLD := Wire.WORLD
const PET_NPC := 919

var n  # BridgeNode
var pets := {}  # pet actor instance id -> {id, actor, at, born, dead, mult, boost, ty, yaw, turned}


func _init(node) -> void:
	n = node


func id_of(who) -> int:
	var pe: Dictionary = pets.get(who.get_instance_id(), {})
	return -1 if pe.is_empty() or pe.dead else int(pe.id)


func on_death(who, now: float) -> bool:
	var k: int = who.get_instance_id()
	if not pets.has(k):
		return false
	var pe: Dictionary = pets[k]
	if not pe.dead and n.wire.live.has(int(pe.id)):
		pe.dead = true
		n.wire.send(WORLD, 0xF1, [int(pe.id), 16], now)
		n._gone.append([int(pe.id), now + Content.knob("bridge_despawn_after_s")])
	pets.erase(k)
	return true


func actor_of(id: int):
	for pe in pets.values():
		if not pe.dead and int(pe.id) == id and is_instance_valid(pe.actor):
			return pe.actor
	return null


func poll(now: float) -> void:
	## Sync live animal companions (player.pet) onto the wire: 0x56 (npc 919), 0x20 ally, 0x27 (360 u/s), 0x35 (2.0 s), 0x29 walks.
	for lk in n._links():
		if not lk.is_ready or not is_instance_valid(lk.e.agent):
			continue
		var pet = lk.e.agent.get("pet")
		if pet != null and is_instance_valid(pet) and pet.alive() and not pets.has(pet.get_instance_id()):
			var at: Vector2 = n._ref(pet)
			if n.wire.box.has_point(at):
				if not n.wire.npcs.has(PET_NPC):
					var words: Array = [0x108, 0x107, 0x50, 0x65, 0x74, 1]  # "Pet"
					n.wire.send(WORLD, 0x56, [PET_NPC, 116476, 0, 1677721600, 0, 0, 0, maxi(1, int(pet.level)), words.size()] + words + [0, 0], now)
				var pid: int = n.agent_id()
				var yaw: float = pet.rotation.y
				var spd: float = float(pet.run_speed) / Game.SCALE
				var v: Array = n._npc_v(pid, PET_NPC, at, pet.plane, yaw, spd, minf(n.speed_mult(pet), 1.0), 0)
				if n.wire.send(WORLD, 0x20, v, now):
					n.wire.send(WORLD, 0x27, [pid, spd], now)
					n.wire.send(WORLD, 0x9F, [42, pid, int(pet.max_health)], now)
					n.wire.send(WORLD, 0xF0, [pid, 0], now)
					n.wire.send(WORLD, 0x35, [pid, 2.0, 1.0], now)
					pets[pet.get_instance_id()] = {id = pid, actor = pet, at = at, born = now, dead = false, mult = 1.0, boost = 1.0, ty = 1, yaw = yaw, turned = now}
	for k in pets.keys():
		var pe: Dictionary = pets[k]
		if not is_instance_valid(pe.actor) or not pe.actor.alive():
			if not pe.dead and n.wire.live.has(int(pe.id)):
				pe.dead = true
				n.wire.send(WORLD, 0xF1, [int(pe.id), 16], now)
				n._gone.append([int(pe.id), now + Content.knob("bridge_despawn_after_s")])
			pets.erase(k)
			continue
		var at: Vector2 = n._ref(pe.actor)
		if n.walk_due(pe, at, pe.at, now):
			var dir: Vector2 = (at - pe.at).normalized()
			if n.wire.send(WORLD, 0x29, [int(pe.id), at.x, at.y, pe.actor.plane, 0], now):
				pe.at = at
				if dir != Vector2.ZERO:
					n.wire.send(WORLD, 0x25, [int(pe.id), dir.x, dir.y, 1], now)
