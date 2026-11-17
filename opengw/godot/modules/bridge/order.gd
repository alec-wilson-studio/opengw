extends RefCounted
## Bridge orders (milestone): a pause takes orders (author 11-08: "queue them", pillars-of-eternity style). An order is the client's own message held, one per member, and at the resume it goes through
## `_message` again, so the very handlers an unpaused press takes (cast.inbound -> use_skill and its skill queue; ally.inbound -> the hero's forced skill, lock, flag) start it: no second executor.
## Which messages are orders, where the member's agent sits in them and which slot they fill is the constants.json row `pause_orders` (rule 1). A member holds one order per slot (act, mode, lock, flag, call):
## a newer one in the same slot replaces it, and a replaced press is closed with 0xE3 so its slot unlocks. The pressed slot stays pressed on the client until the engine answers, which is GW's own queued look: nothing new on the wire.

var n  # the bridge node
const PARTY := -1  # the key of the party-wide orders (a party flag, a called target)


func _init(node) -> void:
	n = node


func hold(lk, h: int, p: PackedByteArray, now: float) -> bool:
	## True when the pause keeps this message as the order of its member.
	var rule = n.cfg.pause_orders.get(str(h))
	if rule == null:
		return false
	var at = rule.agent  # a byte offset (the member's agent in the message), or "self" (the body the client controls), or "party"
	var key: String = "%d:%s" % [p.decode_u32(int(at)) if typeof(at) != TYPE_STRING else (lk.ctl_id() if at == "self" else PARTY), rule.slot]
	var old = lk.orders.get(key)
	if old != null and old.unlock:
		n.cast.refuse(old.drive if old.get("drive") != null else lk, old.p, now)
	if old != null:
		_mark(old, false, now)
	lk.orders[key] = {h = h, p = p, unlock = bool(rule.get("unlock", false)), mark = rule.get("mark")}
	if typeof(at) == TYPE_STRING and at == "self":  # PC-5: the body the client controls now; a switch later in the pause does not move this order to the next one
		lk.orders[key].drive = lk.drive
	_mark(lk.orders[key], true, now)
	return true


func skill_of(h: int, p: PackedByteArray) -> int:
	## The skill a held message presses (a bar press 0x46/0x27: at 2; a hero panel click, the row with "mark": at its offset), 0 for any other order.
	var rule = n.cfg.pause_orders.get(str(h))
	if rule == null or not (rule.get("unlock", false) or rule.get("mark") != null):
		return 0
	return p.decode_u32(int(rule.mark) if rule.get("mark") != null else 2)


func cancel(lk, now: float) -> bool:
	## g13: Esc (0x28) while paused cancels the controlled agent's queued action and unlocks its bar slot.
	var key := "%d:act" % lk.ctl_id()
	var old = lk.orders.get(key)
	if old == null:
		return false
	lk.orders.erase(key)
	if old.unlock:
		n.cast.refuse(old.drive if old.get("drive") != null else lk, old.p, now)
	_mark(old, false, now)
	return true


func _mark(o: Dictionary, on: bool, now: float) -> void:
	## milestone: the queued mark on a hero's skillbar is the pending entry only the server makes (0xE4 adds one, 0xE3 takes one away; copy 0 as the cast path's), so a held skill order
	## (a row with "mark": the skill's byte offset) is marked at the hold and unmarked when it is replaced or about to start, and the counts balance with the cast's own pair.
	if o.mark != null:
		var p: PackedByteArray = o.p
		n.wire.send(n.cast.WORLD, 0xE4 if on else 0xE3, [p.decode_u32(2), p.decode_u32(int(o.mark)), 0], now)


func replay(lk, now: float) -> void:
	## At the resume, in the order they were given: each member starts its order in this tick.
	var held: Array = lk.orders.values()
	lk.orders.clear()
	for o in held:
		_mark(o, false, now)
		if not o.has("drive"):
			n._message(lk, o.h, o.p, lk.to(), now)
			continue
		if o.drive != null and not (o.drive.up() and is_instance_valid(o.drive.actor)):  # the member it was given for is gone: closed if a press
			if o.unlock:
				n.cast.refuse(o.drive, o.p, now)
			continue
		var keep := [lk.drive, o.drive.actor.controller if o.drive != null else null]  # PC-5: it starts as the body it was given for, driven (a henchman's flag); the last switch stays the drive
		lk.drive = o.drive
		if o.drive != null:
			o.drive.actor.controller = lk
		n._message(lk, o.h, o.p, lk.to(), now)
		lk.drive = keep[0]
		if o.drive != null:
			o.drive.actor.controller = keep[1]
