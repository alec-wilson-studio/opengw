extends RefCounted
## Bridge capture wire (milestone; decision 11, the "boss dies, elite captured"): Signet of Capture (skill 3), used near a dead boss, opens a box of the boss's skills
## of any profession (capture.gd choices; one she knows is left out); a pick joins the account ledger for good (L3, ledger.gd unlock), one signet copy is used up,
## an elite also pays 250 xp a level (capture.gd capture). spec (spec "Capture, corrected"): a skill of her professions (primary, secondary) is learned and replaces the
## signet on the bar; another's goes to the ledger only, the signet's slot left empty. A capture may put a second elite on the bar: two elites last that zone, then the
## next load's box (keep_box) asks which one stays; the other leaves the bar, still learned this run (the run's skills menu) and in the ledger. The client's side is the tome's
## learn tick (0xDC [skill, 1], 0xD9 [agent, slot, skill, 0], 0x1C [skill, 0]) with 0xDE [3] for the signet that went: GUESS, no protocol noteshas a capture (ledger row).

const Capture := preload("res://capture.gd")
const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Ledger := preload("res://modules/bridge/ledger.gd")

var n  # the bridge node
var keeping_at := []  # spec: the links whose keep box is up (keeping)


func _init(node) -> void:
	n = node


func offer(lk, data: Dictionary, now: float) -> void:
	## The signet's offer (capture.gd use): one button per skill she can take (a known one is not shown), then Close.
	var btns: Array = []
	for c in data.get("choices", []):
		if not c.get("disabled", false):
			btns.append({id = int(n.cfg.capture.base) + int(c.id), text = String(c.text)})
	n.dialog(lk, n.speaker(lk), String(data.get("text", "")), btns + [n.cfg.hub.close], now)


func picked(lk, id: int, now: float) -> bool:
	## A button of the offer or of the keep box: the skill is captured (or kept) and the client told. False: not this box's id.
	var base := int(n.cfg.capture.base)
	if lk != null and id >= int(n.cfg.capture.keep) and id < int(n.cfg.capture.keep) + 0x4000:
		_kept(lk, id - int(n.cfg.capture.keep), now)
		return true
	if lk == null or id < base or id >= base + 0x4000:
		return false
	var sid := id - base
	var p = lk.e.agent
	var slot: int = p.bar.find(Capture.SIGNET)
	if slot < 0 or not Capture.capture(p, sid, n.tomes.professions(lk)):
		print("opengw bridge: capture: pick %d refused (no signet on the bar, or not an offered skill)" % sid)
		return true
	Ledger.unlock(sid)  # L3: the account keeps it, for the tomes of later runs
	var w = n.wire
	n.bar_told(lk, slot, 0)
	w.send(lk.to(), 0xD9, [int(lk.e.wire_agent), slot, 0, 0], now)  # live clears the slot first, then 0xDE names the skill that left (protocol notes-221021, 20261107-114156; gwca's review of milestone)
	w.send(lk.to(), 0xDE, [Capture.SIGNET], now)
	if p.bar[slot] != sid:  # spec: not of her professions: the ledger only, the slot stays empty
		print("opengw bridge: capture: player %d sent skill %d to the ledger only (not her profession's)" % [int(lk.e.wire_player), sid])
		return true
	w.send(lk.to(), 0xDC, [sid, int(n.cfg.tome.count)], now)
	n.set_skill(lk, slot, sid, now)
	w.send(lk.to(), 0x1C, [sid, int(n.cfg.tome.notice)], now)
	print("opengw bridge: capture: player %d took skill %d into slot %d" % [int(lk.e.wire_player), sid, slot])
	return true


func elites(lk) -> Array:
	## The elites on lk's bar, in slot order.
	return lk.e.agent.bar.filter(func(i): return int(i) > 0 and Content.elite(int(i)))


func next_box(lk, now: float) -> void:
	## spec, one box at a time (coordinator 15:49Z): at a load and after a REWARD pick, the REWARD first (owed: its box is up, its pick calls this again), then the keep box, then the owed tome's.
	if n.quests.owing(lk) or keep_box(lk, now):
		return
	n.tomes.box(lk, now)


func keeping(lk) -> bool:
	## Whether lk's keep box is up (opened at a load, not picked yet): the poll opens no tome dialog and the hub box waits. A new run's kit bar (one elite or none) ends it.
	if keeping_at.has(lk) and elites(lk).size() < 2:
		keeping_at.erase(lk)
	return keeping_at.has(lk)


func keep_box(lk, now: float) -> bool:
	## spec: a load after a zone that ended with two elites on her bar (a capture's): a box, one button per elite, the one she keeps (the base game's one elite on a bar).
	## No Close: it comes again at each load until she picks. False: one elite or none, no box.
	var els := elites(lk)
	if els.size() < 2:
		return false
	var btns: Array = els.map(func(i): return {id = int(n.cfg.capture.keep) + int(i), text = "Keep %s" % Content.skill_name(int(i))})
	n.dialog(lk, n.speaker(lk), "One elite on your bar: choose the one you keep. The other stays learned, in your skills.", btns, now)
	if not keeping_at.has(lk):
		keeping_at.append(lk)
	return true


func _kept(lk, sid: int, now: float) -> void:
	## The keep box's pick: every other elite leaves the bar (still learned and in the ledger); then the owed tome's dialog, which the box held back.
	var p = lk.e.agent
	if not elites(lk).has(sid):
		print("opengw bridge: capture: keep %d refused (not an elite on her bar)" % sid)
		return
	keeping_at.erase(lk)
	for i in elites(lk):
		if int(i) != sid:
			n.set_skill(lk, p.bar.find(i), 0, now)
			print("opengw bridge: capture: player %d keeps elite %d, %d leaves the bar (still learned)" % [int(lk.e.wire_player), sid, int(i)])
	n.tomes.box(lk, now)
