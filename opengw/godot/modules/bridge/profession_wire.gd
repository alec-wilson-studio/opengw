extends RefCounted
## Bridge profession wire (decision 13, protocol notes report #7): the secondary profession pick, as the client's own tick at 783 s of
## protocol notes (a Ranger takes Mesmer): each bar slot holding a skill of neither the primary nor the new secondary is emptied (0xD9 slot 0,
## 0xDE skill), then 0xB6 [agent, unlocked professions' bits], 0xB7 [agent, primary, secondary, 0], 0xA6 [agent, primary, secondary],
## 0xDB [the unlocked skills' bits], then each emptied slot whose skill the new secondary owns comes back (0xDC [skill, 1], 0xD9 [agent,
## slot, skill, 0]); all to that player alone. The pick path only: the trainer that offers it is a later lane.

const Game := preload("res://game.gd")
const Content := preload("res://content.gd")
const BAR := 8
const WORDS := 128  # 0xDB's buffer (OpenTyria's unlocked_skills_buf)

var n  # the bridge node


func _init(node) -> void:
	n = node


func _need(skill: int) -> int:
	## The client's profession of a skill, 0 = none (a skill of every profession).
	var s = Content._ref("skills").get(str(skill))
	return int(s.profession) if s else 0


func pick(lk, prof: int, now: float) -> bool:
	## lk's secondary profession becomes prof (0: none); false (nothing changes, nothing is sent) for the primary or a profession past 10.
	var st = lk.e.state
	var pl = lk.e.agent
	var primary := int(st.look.profession)
	if prof == primary or prof < 0 or prof > 10:
		return false
	Game.unlock_secondary(prof, st)  # the engine's, on lk's own state: the old secondary's attributes go, the new one is unlocked and taken
	var w = n.wire
	var to: int = lk.to()
	var pid := int(lk.e.wire_agent)
	var gone := []  # [slot, skill] the client empties
	for i in mini(pl.bar.size(), BAR):
		var s := int(pl.bar[i])
		if s != 0 and _need(s) != 0 and _need(s) != primary:
			gone.append([i, s])
			w.send(to, 0xD9, [pid, i, 0, 0], now)
			n.bar_told(lk, i, 0)
			w.send(to, 0xDE, [s], now)
	var mask := 0
	for p in st.secondaries:
		mask |= 1 << int(p)
	w.send(to, 0xB6, [pid, mask], now)
	w.send(to, 0xB7, [pid, primary, prof, 0], now)
	w.send(to, 0xA6, [pid, primary, prof], now)
	var words := []
	words.resize(WORDS)
	words.fill(0)
	var top := 0
	for id in st.learned:
		if int(id) / 32 < WORDS:
			words[int(id) / 32] |= 1 << (int(id) % 32)
			top = maxi(top, int(id) / 32 + 1)
	w.send(to, 0xDB, [top] + words, now)
	for g in gone:
		if prof != 0 and _need(int(g[1])) == prof:
			w.send(to, 0xDC, [int(g[1]), 1], now)
			w.send(to, 0xD9, [pid, int(g[0]), int(g[1]), 0], now)
			n.bar_told(lk, int(g[0]), int(g[1]))
		else:
			pl.bar[int(g[0])] = 0  # the client lost it: so does the engine's bar
	return true
