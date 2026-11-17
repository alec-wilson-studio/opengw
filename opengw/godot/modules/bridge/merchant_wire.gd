extends RefCounted
## Bridge merchant wire (B10 O2, decision G4: an outpost sells): a bridge-only npc in the row's outposts (the trainer's form); the client's
## double click on it (0x39) opens the client's merchant window: each shelf item's 0x161, 0x84 [their ids], 0xF9 [their prices], 0xC4 [the npc],
## 0xCA [type, 1.0], 0x85 [type], then 0xCA [11, 1.0] for the Sell tab (spec) (reference 0080fdc0, 008125b0, 00812950, 0080fe00: jobs/spec.report.md, spec). A buy or a sell is the
## client's 0x4D TRANSACT (0x4A its short form: spec); the answer is 0xCC [type] done, or 0xC6 [type, 0] refused, with the gold (bridge 0x140) and the bag (0x13E / 0x14D).
## Identify is the client's 0x6C [kit, item]. The shelf and its prices are the row's (cfg.merchant, GUESSES); a sale's value is mods.gd sell_value.

const Game := preload("res://game.gd")
const Content := preload("res://content.gd")
const Mods := preload("res://mods.gd")
const BUY := 1  # GWCA TransactionType MerchantBuy
const SELL := 11  # MerchantSell

var n  # the bridge node
var id := -1  # the merchant's agent; < 0: none in this zone
var at := Vector2.ZERO
var wants := {}  # Link -> true: a 0x39 came, the client is walking up
var key := "merchant"  # the bridge constants row of this npc (skill_trainer_wire.gd: "skill_trainer")


func _init(node) -> void:
	n = node


func _chests():
	return n.get_parent().get_node_or_null("Chests")


func spawn(lk, now: float) -> void:
	## The npc, to the world, once, in one of the row's zones: its body, then its 0x20 beside the start.
	var t: Dictionary = n.cfg[key]
	if id >= 0 or not String(n.get_parent()._zone_id) in t.zones:
		return
	var row: Array = Content.value("roster", {}).get("heroes", []).filter(func(h): return h.id == t.body)
	var body: Array = n.look.body(row[0], int(t.npc), 0, t.name) if row else []
	if body.is_empty():
		return
	id = n.agent_id()
	for b in body.slice(1):
		n.wire.send(n.WORLD, b[0], b[1], now)
	at = preload("res://modules/bridge/npc_place.gd").spot(n.get_parent()._start, Vector2(float(t.at[0]), float(t.at[1])), float(t.range) - 50.0)  # fix: on ground the arrival walks to
	n.wire.send(n.WORLD, 0x20, n._npc_v(id, int(t.npc), at, lk.e.agent.plane, PI, 0.0, 1.0, int(t.team)), now)


static func open_list_window(w, to: int, type: int, owner: int, now: float) -> void:
	## spec: a window whose page lists items (the merchant's, type 1) opens with 0xCA, not 0xC3. 0xC3's 008122c0 posts 4 fields and the
	## type-1 page (0058f310) reads the count and ids at [5] and [6], past them: the stack's saved ebp and return address 0x91dad1, whose
	## bytes are the asserted id 0xb808c483. 0xCA [u8 type, a dword the client reads as a float] (the fork msgdefs 0202); its 008125b0 posts [4] that float, [5] and [6] the list 0x84 filled (WorldContext +0x2c,
	## +0x24), then empties the list; so the 0x84 goes before every open.
	w.send(to, 0xC4, [owner], now)
	w.send(to, 0xCA, [type, 1.0], now)


func talk(lk, agent: int, now: float) -> void:
	## The client's 0x39 on the merchant: its window when the player stands by it, else when the client's walk gets there (poll).
	if id < 0 or agent != id:
		return
	if int(Content.knob("merchant_wire")) != 1:  # the fallback: no window at all (the skill trainer, its kind, too)
		print("opengw bridge: %s window off (knob merchant_wire)" % key)
		return
	wants[lk] = true
	poll(now)


func poll(now: float) -> void:
	for lk in wants.keys():
		if Game.to_ref(lk.ctrl_body().global_position).distance_to(at) <= float(n.cfg[key].range):
			wants.erase(lk)
			if lk.autorun.get("kind") == "npc" and int(lk.autorun.get("id", -1)) == id:
				n._stop_autorun(lk)
			window(lk, now)


func window(lk, now: float) -> void:
	## The shelf: each item's id (its 0x161 once), then the list and the prices, the open, and the end.
	var cn = _chests()
	if cn == null:
		return
	var stock: Array = n.cfg.merchant.stock
	var pad := func(a: Array) -> Array: return [a.size()] + a + range(16 - a.size()).map(func(_i): return 0)
	var ids: Array = stock.map(func(s): return cn.stock_wid(String(s.item)))
	n.wire.send(lk.to(), 0x84, pad.call(ids), now)
	n.wire.send(lk.to(), 0xF9, pad.call(stock.map(func(s): return int(s.price))), now)
	open_list_window(n.wire, lk.to(), BUY, id, now)
	n.wire.send(lk.to(), 0x85, [BUY], now)  # the list's kind is the window's type: 0059c540 takes a list only of its own kind (0xF there)
	n.wire.send(lk.to(), 0xCA, [SELL, 1.0], now)  # spec: the Sell tab. 004e60c0 adds one tab per open, its page the type (11: 00598b60, the bag); no 0xC4 first, which would rebuild the window


func transact(lk, p: PackedByteArray, now: float) -> void:
	## The client's 0x4D [u8 type, u32 gold given, u32 n + 16 ids given, u32 n + 16 counts, u32 gold received, u32 n + 16 ids received, ...].
	## Buy: the ids received are shelf items, paid for in full; sell: the ids given are bag items, each worth its sell_value.
	## spec: 0x4A is its short form, sent when every item goes whole (the Sell page; 0091f300): no count arrays, the ids received at 79.
	var type := p.decode_u8(2)
	var at := 79 if p.decode_u16(0) == 0x4A else 99
	var gave: Array = range(mini(p.decode_u32(7), 16)).map(func(i): return p.decode_u32(11 + 4 * i))
	var got: Array = range(mini(p.decode_u32(at), 16)).map(func(i): return p.decode_u32(at + 4 + 4 * i))
	var ok: bool = (type == BUY and _buy(lk, got)) or (type == SELL and _sell(lk, gave))
	if ok:
		n.wire.send(lk.to(), 0xCC, [type], now)
	else:
		n.wire.send(lk.to(), 0xC6, [type, 0], now)
	print("opengw bridge: merchant: player %d %s %s: %s" % [int(lk.e.wire_player), {BUY: "buys", SELL: "sells"}.get(type, "type %d" % type), str(gave if type == SELL else got), "done" if ok else "refused"])


func _buy(lk, wids: Array) -> bool:
	var cn = _chests()
	var rows: Array = wids.map(func(w): return n.cfg.merchant.stock.filter(func(s): return cn != null and cn.stock_wid(String(s.item)) == int(w)))
	var price: int = rows.reduce(func(t, r): return t + (int(r[0].price) if r.size() == 1 else 0), 0)
	if wids.is_empty() or rows.any(func(r): return r.size() != 1) or int(lk.e.state.gold) < price or cn.bag.size() + wids.size() > int(cn.cfg.bag_stop):
		return false
	lk.e.state.gold -= price  # the bridge's gold line tells the client (0x140)
	for r in rows:
		cn.give(String(r[0].item), int(Mods.KIT_USES.get(String(Content.resolve_item(String(r[0].item), false).get("name", "")), 1)), lk.e)
	return true


func _sell(lk, wids: Array) -> bool:
	var cn = _chests()
	if cn == null or wids.is_empty():
		return false
	var once := []  # O2-1 (rev): an id given twice in one 0x4D is sold, and paid, once
	for w in wids:
		if not int(w) in once:
			once.append(int(w))
	wids = once
	var ks: Array = wids.map(func(w): return cn.bag.map(func(b): return b.wid).find(int(w)))
	var vals: Array = ks.map(func(k): return Mods.sell_value(String(Content.resolve_item(String(cn.bag[k].item), false).get("name", "")), int(cn.bag[k].get("uses", 1))) if k >= 0 else -1)
	vals = range(vals.size()).map(func(i): return _row_value(cn, String(cn.bag[ks[i]].item)) if ks[i] >= 0 and vals[i] < 0 else vals[i])  # spec: a loot drop no rule prices sells for the row's default
	if vals.any(func(v): return v < 0):
		return false  # not in the bag
	for w in wids:
		cn.take(cn.bag.map(func(b): return b.wid).find(int(w)), lk.e)
	lk.e.state.gold += vals.reduce(func(t, v): return t + v, 0)
	return true


func _row_value(cn, item: String) -> int:
	## spec: a drop sells for its rarity-scaled item_value or wire row's value, the price the client shows on the Sell page (0x161 value, 00598ca0); else the row's default.
	var iv: int = cn.item_value(item)
	if iv > 0:
		return iv
	var v := int(cn.wire.rows.get(cn.wire_id(item, false), {}).get("value", 0))
	return v if v > 0 else int(n.cfg.merchant.sell_default)


func identify(lk, p: PackedByteArray) -> void:
	## The client's 0x6C [kit, item].
	var cn = _chests()
	if cn != null:
		cn.identify(p.decode_u32(2), p.decode_u32(6), lk.e)


func salvage(lk, h: int, p: PackedByteArray) -> void:
	## spec: the client's salvage session: 0x77 [u16 session, kit, item] opens, 0x7B [u8 which] salvages that upgrade, 0x78 / 0x79 / 0x7A end it.
	var cn = _chests()
	if cn == null:
		return
	if h == 0x77:
		cn.salvage_open(p.decode_u16(2), p.decode_u32(4), p.decode_u32(8), lk.e)
	elif h == 0x7B:
		cn.salvage_pick(p.decode_u8(2), lk.e)
	else:
		cn.salvage_end(h, lk.e)
