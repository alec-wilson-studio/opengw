extends RefCounted
## spec: the outpost skill trainer's shop, no wire of its own but a buy's learn messages: what this player can buy here now (stock) and a buy (buy).
## The window (the npc, its 0xC3/0xE0, the answer to a pick) is skill_trainer_wire.gd's (spec); it calls only these two (mail notes 11-12).
## Stock: the outpost's row of bridge constants trainer_stock (by zone: her primary's skills, then her secondary's), less those learned this run,
## then the Signet of Capture (it can be had again). A buy: one skill point and this buy's price (skill_trainer.price: the client's own table,
## indexed by the points spent this run, its last from there on: the client works the price out itself from stats 14 - 13, so ours must match);
## the skill unlocked in the ledger for good and learned for the run (the skills menu).

const Ledger := preload("res://modules/bridge/ledger.gd")
const Player := preload("res://player.gd")

var n  # the bridge node


func _init(node) -> void:
	n = node


func points(lk) -> int:
	## Skill points left this run (SP-1: one per level gained; spent here; a run start resets both).
	return Player.skill_points_earned(int(lk.e.state.xp)) - int(lk.e.state.skill_points_spent)


func price(lk) -> int:
	## This buy's gold: price[points spent this run], the last row past the end (notes 11-12: the client's trainer page reads its table
	## at min(stat 14 - stat 13, 20): earned less left, the 0xE9 fields 14 and 13).
	var p: Array = n.cfg.skill_trainer.price
	return int(p[clampi(int(lk.e.state.skill_points_spent), 0, p.size() - 1)])


func _sold(lk) -> Array:
	## The outpost's skill ids for her professions, in the window's order, then the signet.
	var st = lk.e.state
	var row: Dictionary = n.cfg.trainer_stock.get(String(n.get_parent()._zone_id), {})
	var ids := []
	for prof in [int(st.look.profession), int(st.secondary)]:
		for i in row.get(str(prof), []) if prof > 0 else []:
			if not ids.has(int(i)):
				ids.append(int(i))
	return ids + [int(n.cfg.skill_trainer.signet)]


func stock(lk) -> Array:
	## What lk can buy here now: [{skill, gold, points}], the signet last.
	var st = lk.e.state
	var signet := int(n.cfg.skill_trainer.signet)
	var gold := price(lk)
	return _sold(lk).filter(func(i): return i == signet or not st.learned.has(i)).map(func(i): return {skill = i, gold = gold, points = 1})


func buy(lk, sk: int, now: float) -> String:
	## "" = bought: the point and the gold taken, the ledger unlock, learned for the run; the client hears the point gone (0xEE [13, -1]: a GUESS),
	## the skill in its Skills window (0xDC [skill, copies]) and the notice (0x1C); the gold by the bridge's gold line (0x140). Else the reason.
	var st = lk.e.state
	var gold := price(lk)
	var why := ""
	if not stock(lk).any(func(r): return r.skill == sk):
		why = "not sold here"
	elif points(lk) < 1:
		why = "no skill point"
	elif int(st.gold) < gold:
		why = "not enough gold"
	if why != "":
		print("opengw bridge: skill shop: player %d can't buy %d: %s (%d point(s), %d gold of %d)" % [int(lk.e.wire_player), sk, why, points(lk), int(st.gold), gold])
		return why
	st.skill_points_spent += 1
	st.gold -= gold
	Ledger.unlock(sk)
	if sk == int(n.cfg.skill_trainer.signet) or not st.learned.has(sk):
		st.learned.append(sk)  # the signet: one more copy (the bar takes up to the copies learned)
	n.wire.send(lk.to(), 0xEE, [int(n.cfg.xp_0xEE.skill_points[1]), -1], now)
	n.wire.send(lk.to(), 0xDC, [sk, st.learned.count(sk)], now)
	n.wire.send(lk.to(), 0x1C, [sk, int(n.cfg.tome.notice)], now)
	print("opengw bridge: skill shop: player %d bought skill %d for %d gold (%d point(s), %d gold left)" % [int(lk.e.wire_player), sk, gold, points(lk), int(st.gold)])
	return ""
