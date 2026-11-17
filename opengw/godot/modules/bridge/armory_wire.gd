extends "res://modules/bridge/merchant_wire.gd"
## Outpost Armory NPC (g18 gamify): stands beside the merchant in outposts (map148, map163-165), offering a full wall
## of seeded weapons across every weapon archetype plus chest keys and dopamine consumables. Uses the proven MerchantWire
## 0x84/0xF9/0xC4/0xCA/0x85 + 0x4D/0x4A protocol, gated by knob armory_wire (default 1).

const Drops := preload("res://drops.gd")

const ARCHETYPES := ["sword", "axe", "hammer", "bow", "daggers", "scythe", "spear", "staff", "wand", "shield", "focus"]
const CONSUMABLE_IDS := ["consumable_22269", "consumable_28431", "consumable_31153"]  # Cupcake, Candy Apple, Red Rock Candy
const CONSUMABLE_PRICES := {"consumable_22269": 140, "consumable_28431": 100, "consumable_31153": 160}

var _shelf: Array = []  # [{item: String, price: int, wid: int}]
var _shelf_seed := -1
var _shelf_lvl := -1


func _init(node) -> void:
	super(node)
	key = "armory"


func talk(lk, agent: int, now: float) -> void:
	if id < 0 or agent != id:
		return
	if int(Content.knob("armory_wire")) != 1:
		print("opengw bridge: armory window off (knob armory_wire)")
		return
	wants[lk] = true
	poll(now)


func _build_shelf(lk, cn) -> Array:
	var lvl := clampi(int(lk.e.agent.level) if lk != null and lk.e != null and is_instance_valid(lk.e.agent) else 1, 1, 9)
	if not _shelf.is_empty() and _shelf_seed == Game.rng.seed and _shelf_lvl == lvl:
		return _shelf
	_shelf.clear()
	_shelf_seed = Game.rng.seed
	_shelf_lvl = lvl
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Game.rng.seed, String(n.get_parent()._zone_id), lvl, "armory_shelf"])

	# 1. Chest Key
	var key_id := String(cn.cfg.locked.key)
	var kwid: int = cn.stock_wid_custom(key_id, 120)
	if kwid > 0:
		_shelf.append({"item": key_id, "price": 120, "wid": kwid})

	# 2. Dopamine Consumables
	for cid in CONSUMABLE_IDS:
		if cn.wire.rows.has(cid):
			var cprice := int(CONSUMABLE_PRICES.get(cid, 120))
			var cwid: int = cn.stock_wid_custom(cid, cprice)
			if cwid > 0:
				_shelf.append({"item": cid, "price": cprice, "wid": cwid})

	# 3. Wall of 10 distinct weapons across every archetype (identified, Blue/Purple/Gold)
	var pool: Dictionary = Drops.pool()
	var req_target := clampi(lvl, 0, 9)
	var pr := int(lk.e.state.look.get("profession", 1)) if lk != null and lk.e != null else 1
	var pattrs: Array = Content.attributes(pr)
	var gold_slot := rng.randi_range(0, ARCHETYPES.size() - 1) if lvl >= 2 or int(n.loops) >= 1 else -1

	for idx in ARCHETYPES.size():
		if _shelf.size() >= 16:
			break
		var kind: String = ARCHETYPES[idx]
		var list: Array = pool.get(kind, [])
		if list.is_empty():
			continue
		var near: Array = list.filter(func(it): return int(it.get("requirement", 0)) <= clampi(req_target + 1, 1, 9) and int(it.get("requirement", 0)) >= maxi(0, req_target - 2))
		if near.is_empty():
			near = list
		if kind in ["staff", "wand"] and not pattrs.is_empty():
			var pfit: Array = near.filter(func(it): return String(it.get("attribute", "")) in pattrs)
			if not pfit.is_empty():
				near = pfit
		near.sort_custom(func(a, b): return String(a.id) < String(b.id))
		var base_it: Dictionary = near[rng.randi_range(0, near.size() - 1)]
		var rar := "gold" if idx == gold_slot else ("purple" if rng.randf() < 0.40 else "blue")
		var made: Dictionary = Drops.finish_multi(base_it, rar, rng, true)
		var item_id := String(Content.resolve_item(String(made.name), true).id)
		var price := 0
		match rar:
			"gold":
				price = 320 + int(base_it.get("requirement", 0)) * 30
			"purple":
				price = 180 + int(base_it.get("requirement", 0)) * 20
			_:
				price = 90 + int(base_it.get("requirement", 0)) * 10
		if price % 2 == 1:
			price += 1
		var wid: int = cn.stock_wid_custom(item_id, price)
		if wid > 0:
			_shelf.append({"item": item_id, "price": price, "wid": wid})
	return _shelf


func window(lk, now: float) -> void:
	var cn = _chests()
	if cn == null:
		return
	var stock: Array = _build_shelf(lk, cn)
	if stock.is_empty():
		return
	var pad := func(a: Array) -> Array: return [a.size()] + a + range(16 - a.size()).map(func(_i): return 0)
	var ids: Array = stock.map(func(s): return int(s.wid))
	n.wire.send(lk.to(), 0x84, pad.call(ids), now)
	n.wire.send(lk.to(), 0xF9, pad.call(stock.map(func(s): return int(s.price))), now)
	open_list_window(n.wire, lk.to(), BUY, id, now)
	n.wire.send(lk.to(), 0x85, [BUY], now)
	n.wire.send(lk.to(), 0xCA, [SELL, 1.0], now)


func owns_buy(wids: Array) -> bool:
	if _shelf.is_empty() or wids.is_empty():
		return false
	var ours: Array = _shelf.map(func(s): return int(s.wid))
	return wids.all(func(w): return int(w) in ours)


func _buy(lk, wids: Array) -> bool:
	var cn = _chests()
	if cn == null or wids.is_empty():
		return false
	var rows: Array = wids.map(func(w): return _shelf.filter(func(s): return int(s.wid) == int(w)))
	var price: int = rows.reduce(func(t, r): return t + (int(r[0].price) if r.size() == 1 else 0), 0)
	if rows.any(func(r): return r.size() != 1) or int(lk.e.state.gold) < price or cn.bag.size() + wids.size() > int(cn.cfg.bag_stop):
		return false
	lk.e.state.gold -= price
	for r in rows:
		cn.give_custom(String(r[0].item), 1, lk.e)
	return true
