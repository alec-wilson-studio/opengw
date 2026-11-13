extends RefCounted
## CAP-1 (wiki "Signet of Capture"): the signet (skill 3), used near a dead boss, offers that boss's skills of ANY profession (L3, author 11-11 "tomes and ledger": it can cross
## professions; a monster-only skill is not offered; one you know can't be taken). Taking one replaces
## the signet on your bar with it, you learn it, and one signet copy is used up; an elite also gives 250 XP for every
## level you have earned. Keeping the signet (no pick) leaves it for later. "Nearby": within earshot (the page notes the
## real range is larger: GUESSES). The bridge adds a pick to the account ledger (modules/bridge/capture_wire.gd).

const Content := preload("res://content.gd")
const SIGNET := 3
const ELITE_XP_PER_LEVEL := 250  # the page: "gain 250 XP for every level you have earned"


static func dead_bosses(p) -> Array:
	## Dead bosses (FO-6 generated, XP-5 placed) within reach of p.
	var reach := Content.range_in("earshot", 1000.0)
	return p.get_tree().get_nodes_in_group("actors").filter(func(a): return is_instance_valid(a) and not a.alive() \
		and (a.has_meta("boss") or (a.has_method("_placed_boss") and a._placed_boss())) and p.dist(a) <= reach)


static func _boss_skills(b) -> Array:
	## Its bar (generated bosses carry their creature's skills), else its creatures.json record's skills.
	var bar: Array = b.get("bar") if b.get("bar") is Array else []
	if bar.filter(func(i): return int(i) > 0).is_empty() and b.has_meta("creature"):
		var c = preload("res://content.gd").foe_source("creatures", null, {}).get("monsters", {}).get(str(int(b.get_meta("creature"))))
		bar = c.get("skills", []) if c is Dictionary else []
	return bar.map(func(i): return int(i)).filter(func(i): return i > 0)


static func choices(p) -> Array:
	## [[skill id, can take, boss]] of every dead boss nearby: a skill of any of the ten professions (Content.profession_skills:
	## no monster-only skills), each once; can take = not already learned.
	var mine: Array = []  # L3: every profession's, not only her primary's and secondary's
	for pr in range(1, 11):
		mine += Content.profession_skills(pr).map(func(i): return int(i))
	var out := []
	var seen := {}
	for b in dead_bosses(p):
		for sid in _boss_skills(b):
			if sid in mine and not seen.has(sid):
				seen[sid] = true
				out.append([sid, not preload("res://game.gd").me.learned.has(sid), b])
	return out


static func usable(sid: int, profs: Array) -> bool:
	## spec (spec "Capture, corrected"): she can use sid when it is of one of her professions (profs: her primary and secondary).
	var s = Content._ref("skills").get(str(sid))
	return s is Dictionary and int(s.get("profession", 0)) in profs


static func capture(p, sid: int, profs := []) -> bool:
	## Take sid: one signet copy goes; an elite gives the XP. Of her professions (profs, default Game.professions()) the signet's bar slot becomes sid and sid is learned;
	## of another (spec) the slot empties and sid is not learned: the bridge puts it in the account ledger alone. A second elite on the bar is allowed for the rest of the zone (spec: the bridge asks at the next load which stays).
	var Game := preload("res://game.gd")
	if not choices(p).any(func(c): return c[0] == sid and c[1]):
		return false
	var slot: int = p.bar.find(SIGNET)
	if slot < 0:
		return false
	var can := usable(sid, profs if not profs.is_empty() else Game.professions())
	p.bar[slot] = sid if can else 0
	Game.me.learned.erase(SIGNET)  # one copy used up
	if can and not Game.me.learned.has(sid):
		Game.me.learned.append(sid)
	print("opengw skills: Signet of Capture: you capture %s (%s)" % [Content.skill_name(sid), "slot %d" % (slot + 1) if can else "not your profession's: the ledger only"])
	if Content.elite(sid):
		p.gain_xp(ELITE_XP_PER_LEVEL * int(p.level), "capture")
	return true


static func use(p) -> void:
	## The signet's activation finished: the pick comes through capture(), or a notice when there's nothing to take.
	var cs := choices(p)
	print("opengw skills: Signet of Capture: %d skill(s) from %d dead boss(es) nearby" % [cs.size(), dead_bosses(p).size()])
	if cs.is_empty():
		p._notice("No skill to capture here", -1)
		return
	var offer := []  # the client offers these; its pick calls capture(p, id)
	for c in cs:
		var sid: int = c[0]
		offer.append({id = sid, text = "Capture %s%s%s" % [Content.skill_name(sid), " (elite)" if Content.elite(sid) else "", "" if c[1] else " (known)"], disabled = not c[1]})
	preload("res://events.gd").emit("message", p, {title = "Signet of Capture", text = "Choose a skill to capture:", slot = "dialogue", choices = offer})
