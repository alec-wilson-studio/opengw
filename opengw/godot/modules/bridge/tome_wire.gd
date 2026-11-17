extends RefCounted
## Bridge tome wire (B13, spec "Bundle 13: tomes as designed", author 12 Nov): a tome has a profession, one of the opener's own (spec amendment, coordinator 11-12), and offers three distinct ledger skills, each from a
## random attribute of that profession (fewer when the ledger is short: never padded from outside it). A boss's elite tome offers three ledger elites the same way.
## The seam (spec: the cards open in the client's capture dialog, tome_page.gd): offer(lk) -> {skills, profession, elite}, the same until taken; take(lk, skill, now) learns one of them by the base game's learn tick
## (protocol notes and 7's quest reward, report #6: 0xDC [skill, count], 0xD9 [agent, slot, skill, 0], 0x1C [skill, notice]), each to that player alone.

const Skills := preload("res://skills.gd")
const Defs := preload("res://skill_defs.gd")
const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Ledger := preload("res://modules/bridge/ledger.gd")
const BAR := 8
const CARDS := 3

var n  # the bridge node


var empty_said := 0  # how many times "nothing to learn" was said (the row reads it)


func _init(node) -> void:
	n = node


func _pool(lk, profs := []) -> Array:
	## The regular tome's skills: every non-elite ledger skill of an attribute of profs (default lk's own professions; a tome's draw passes the party's), from the client's skill table;
	## not a PvP copy (the row's pvp bit), not on the bar, not learned this run; pool "built": only what the engine builds itself (milestone).
	var pl = lk.e.agent
	var pv: Array = n.cfg.tome.pvp
	if profs.is_empty():
		profs = [int(lk.e.state.look.profession), int(lk.e.state.secondary)].filter(func(p): return p > 0)
	var tab: Dictionary = Content._ref("skills")
	var ids := []
	var only_built := String(n.cfg.tome.get("pool", "all")) == "built"
	for k in tab:
		var s: Dictionary = tab[k]
		if only_built and not built(int(k)):
			continue
		if int(s.profession) in profs and _attr(int(k)) >= 0 and not "elite" in s.get("special", []) and int(s.get("raw_bits", {}).get(str(int(pv[0])), 0)) & int(pv[1]) == 0:
			ids.append(int(k))
	var from_ledger: bool = bool(n.cfg.tome.get("from_ledger", false))  # L1: only what the account has unlocked (modules/bridge/ledger.gd)
	return ids.filter(func(i): return not pl.bar.has(i) and not lk.e.state.learned.has(i) and (not from_ledger or Ledger.has(i)))  # fix: no weapon filter on tome draws


func built(id: int) -> bool:
	## The engine builds this skill itself, not from its description: a skill record that runs (skills/records.json run effects or script) or opengw-core's own skills.json
	## (generic_skill.gd's "approximate" is every other skill). Measured from the data, so it follows what the engine gains.
	return Defs.has(id) or Content.data("skills").any(func(s): return int(s.id) == id)


func _attr(id: int) -> int:
	## The client's attribute id of a skill when it is one of its profession's attributes, else -1.
	var s = Content._ref("skills").get(str(id))
	var a = Content._ref("attributes").get(str(int(s.attribute))) if s else null
	return int(s.attribute) if a and int(a.profession) == int(s.profession) else -1


func slot(lk) -> int:
	## The next empty slot of lk's bar (it grows to 8), -1 when full.
	var bar: Array = lk.e.agent.bar
	return bar.find(0) if bar.has(0) else bar.size() if bar.size() < BAR else -1


func give(lk, now: float) -> void:
	## A tome reward: one more box owed to lk, and its box.
	lk.e.state.tomes_owed += 1  # notes 17:27Z: a pick spends one, so a double click or a replay learns nothing
	box(lk, now)


func draw(lk, elite: bool) -> Dictionary:
	## A tome's offer, drawn from the run seed and the skills learned so far alone (the same on every run): a profession of the party with a skill left in the pool, then up to
	## three distinct skills of it, each from a random attribute of that profession that has one left. {skills = [], profession = 0} when the pool is empty.
	var tab: Dictionary = Content._ref("skills")
	var of: Array = elite_pool(lk) if elite else _pool(lk, professions(lk))
	of.sort()  # the pool's order is the table's hash order
	var by := {}  # profession -> attribute -> ids
	for i in of:
		var s: Dictionary = tab[str(i)]
		var at: Dictionary = by.get(int(s.profession), {})
		at[int(s.attribute)] = at.get(int(s.attribute), []) + [i]
		by[int(s.profession)] = at
	if by.is_empty():
		return {skills = [], profession = 0, elite = elite}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Game.rng.seed, lk.e.state.learned.size(), "elite tome" if elite else "tome"])
	var profs: Array = by.keys()
	profs.sort()
	var pr: int = profs[rng.randi_range(0, profs.size() - 1)]
	var at: Dictionary = by[pr]
	var out := []
	while out.size() < CARDS and not at.is_empty():
		var attrs: Array = at.keys()
		attrs.sort()
		var a: int = attrs[rng.randi_range(0, attrs.size() - 1)]
		out.append(int(at[a].pop_at(rng.randi_range(0, at[a].size() - 1))))
		if at[a].is_empty():
			at.erase(a)
	return {skills = out, profession = pr, elite = elite}


func offer(lk) -> Dictionary:
	## The seam (spec): the offer of lk's next owed tome, a regular one before an elite one: {skills: up to three ids, profession, elite}. Kept in her state, so a closed dialog
	## shows the same cards again until take() spends it. {} when none is owed or nothing can be offered (a regular tome also wants a free slot).
	var st = lk.e.state
	_stale(st, lk)
	if not st.tome_cards.is_empty():
		return {skills = st.tome_cards.duplicate(), profession = int(st.tome_profession), elite = bool(st.tome_elite)}
	var o := _next(lk)
	if o.is_empty():
		return {}
	var elite: bool = o.elite
	st.tome_cards = o.skills.duplicate()
	st.tome_profession = o.profession
	st.tome_elite = elite
	print("opengw bridge: tome for player %d: %s profession %d, %d card(s) %s" % [int(lk.e.wire_player), "elite" if elite else "regular", int(o.profession), o.skills.size(), str(o.skills)])
	return o


func _next(lk) -> Dictionary:
	## The next owed tome that can show: a regular one (owed, a card to draw), else an elite one (owed, a card). {} when neither. A full bar holds neither back
	## (spec: the pick waits in the run's skills menu; coordinator's review 1 of 787aec94: the hub box waited on "nothing to learn" for ever).
	var st = lk.e.state
	if int(st.tomes_owed) > 0:
		var o := draw(lk, false)
		if not o.skills.is_empty():
			return o
	if int(st.elite_owed) > 0:
		var o := draw(lk, true)
		if not o.skills.is_empty():
			return o
	return {}


func _known(lk, sk: int) -> bool:
	## sk is on lk's bar or learned this run (by another route since its offer was kept: a capture).
	return lk.e.agent.bar.has(sk) or lk.e.state.learned.has(sk)


func _stale(st, lk = null) -> void:
	## A kept offer whose tome is no longer owed (a run's start, a reset of the count) is dropped: the next offer is drawn anew. So is one whose cards are all known
	## since (review 1, 4); a known card leaves the kept offer. A full bar drops nothing (spec: the pick waits in the run's skills menu).
	if lk != null and not st.tome_cards.is_empty():
		st.tome_cards = st.tome_cards.filter(func(i): return not _known(lk, int(i)))
	if not st.tome_cards.is_empty() and int(st.elite_owed if st.tome_elite else st.tomes_owed) <= 0:
		st.tome_cards = []
		st.tome_profession = 0
		st.tome_elite = false


func take(lk, sk: int, now: float) -> bool:
	## The seam (spec): the pick of the open offer. One of its cards is learned (learn_pick: the bar's next empty slot in the field, else the run's skills menu), the tome
	## spent, the next owed tome's dialog shown. False, nothing learned: no offer open, sk not one of its cards, or none owed.
	var st = lk.e.state
	var elite := bool(st.tome_elite)
	if st.tome_cards.is_empty() or not sk in st.tome_cards or _known(lk, sk) or int(st.elite_owed if elite else st.tomes_owed) <= 0:
		print("opengw bridge: tome for player %d: card %d refused (offered %s)" % [int(lk.e.wire_player), sk, str(st.tome_cards)])
		return false
	if elite:
		st.elite_owed -= 1
	else:
		st.tomes_owed -= 1
	st.tome_cards = []
	st.tome_profession = 0
	st.tome_elite = false
	learn_pick(lk, sk, now)
	box(lk, now)  # another tome owed: its dialog next
	return true


func reopen(lk, now: float) -> bool:
	## The client closed an owed tome's dialog without a pick (Cancel, Esc, another box in its place), and the player asks the Reaper again (0x39): the same offer again, not a new draw.
	## False: no tome offer is open to bring back, nor one that can show.
	if not pending(lk):
		return false
	_open(lk, offer(lk), now)
	return true


func pending(lk) -> bool:
	## A tome of lk's is owed AND its dialog can show (a card to offer): the hub box waits for it. An owed tome with nothing to learn does not hold the hub back.
	var st = lk.e.state
	_stale(st, lk)
	if not st.tome_cards.is_empty():
		return true
	return not _next(lk).is_empty()


func box(lk, now: float) -> void:
	## The owed tome's offer on show: its capture dialog. Nothing with none owed or an empty pool.
	if (int(lk.e.state.tomes_owed) <= 0 and int(lk.e.state.elite_owed) <= 0) or n.quests.owing(lk):  # none owed: no box (ready and the loop ask every time); a REWARD owed: its box first, its pick opens this one (coordinator 17:29Z)
		return
	var o := offer(lk)
	if o.is_empty():
		empty_said += 1  # fix: once per ask; pending() keeps the poll from asking again
		print("opengw bridge: tome for player %d: nothing to learn (pool or bar)" % int(lk.e.wire_player))
		return
	_open(lk, o, now)


func _open(lk, o: Dictionary, now: float) -> void:
	## The offer on show: the client's capture dialog with its cards (spec, tome_page.gd).
	n.tome_page.open_cards(lk, o.skills, now)


func professions(lk) -> Array:
	## The professions a tome may have: the opener's own primary and secondary (coordinator's spec amendment 11-12: the client's capture dialog greys OK for a skill outside the
	## player's own professions, DlgSkillCapture 0050ebe0, notes). A hero-profession tome is a question to author, not built.
	return [int(lk.e.state.look.profession), int(lk.e.state.secondary)].filter(func(p): return p > 0)


func elite_pool(lk) -> Array:
	## L1b (author 11-11 "tomes and ledger"): the elites the account's ledger holds (modules/bridge/ledger.gd), of the opener's own professions (professions; spec amendment, was the party's), not on the bar, not learned this run.
	## Sorted: a draw names the same skill on every run. Not filtered by weapon or by what the engine builds: a pick that does not run is reported (the list is the), not swapped.
	var pl = lk.e.agent
	var ids := []
	Ledger.ensure()
	for i in Ledger.skills:
		if Content.elite(int(i)) and int(Content._ref("skills")[str(int(i))].profession) in professions(lk) and not pl.bar.has(int(i)) and not lk.e.state.learned.has(int(i)):
			ids.append(int(i))
	ids.sort()
	return ids


func boss_elite(lk, now: float) -> void:
	## A dead boss ends the stage: its reward is a regular tome (stage_end), and the boss owes lk exactly one elite tome (boss_elite) on top; their dialogs come with the next load.
	lk.e.state.tomes_owed += int(n.cfg.tome.get("stage_end", 0))
	if not elite_pool(lk).is_empty():  # none left to learn: owe none, or a later elite would bring a backlog of boxes
		lk.e.state.elite_owed += int(n.cfg.tome.get("boss_elite", 0))


func learn_pick(lk, skill: int, now: float) -> void:
	## A tome's pick (L1b; spec for a regular one too): into an empty slot in a combat zone, else to the run's learned skills alone, the run-wide skills menu (the client's
	## Skills window lists it by its 0xDC): an outpost or a full bar. The player puts it on the bar at an outpost (the build is made there, G4; bridge_node.gd _bar_edit).
	if slot(lk) >= 0 and not lk.e.agent.outpost:
		learn(lk, skill, now)
		return
	if not lk.e.state.learned.has(skill):
		lk.e.state.learned.append(skill)
	n.wire.send(lk.to(), 0xDC, [skill, int(n.cfg.tome.count)], now)
	n.wire.send(lk.to(), 0x1C, [skill, int(n.cfg.tome.notice)], now)
	n._cue("skill_learned", {skill = String(n.Cast.SkillUser.skill(skill).name)}, now, lk)
	print("opengw bridge: tome: player %d learned %d into the run's skills menu (no slot: %s)" % [int(lk.e.wire_player), skill, "outpost" if lk.e.agent.outpost else "bar full"])


func learn(lk, skill: int, now: float) -> bool:
	## protocol notes's learn tick for one skill, into the next empty slot. False, nothing learned or sent, on a full bar (rev's review of 1d7cd299: no write past slot 8).
	var c: Dictionary = n.cfg.tome
	var at := slot(lk)
	if at < 0:
		print("opengw bridge: tome: player %d: skill %d not learned (bar full)" % [int(lk.e.wire_player), skill])
		return false
	if not lk.e.state.learned.has(skill):
		lk.e.state.learned.append(skill)  # notes 17:27Z: learned, so an outpost's set_slot takes it; _kit resets learned at the next run
	n.wire.send(lk.to(), 0xDC, [skill, int(c.count)], now)
	n.set_skill(lk, at, skill, now)
	n.wire.send(lk.to(), 0x1C, [skill, int(c.notice)], now)
	n._cue("skill_learned", {skill = String(n.Cast.SkillUser.skill(skill).name)}, now, lk)
	print("opengw bridge: tome: player %d learned skill %d into slot %d" % [int(lk.e.wire_player), skill, at])
	return true
