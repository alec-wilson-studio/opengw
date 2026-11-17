extends RefCounted
## Bridge tome page (spec; spec bundle 13 "tomes as designed", coordinator 11-12 22:05Z): a tome's cards in the client's own capture dialog (DlgSkillCapture, GmSkCapture;
## proc 0050e3e0, contents 0050e6c0): 0xD7 [n, up to 8 skill ids] (0080fdc0 appends them to the world's skill list +0x24) then 0xD4 [] (00812900 opens dialog 0x2c from it
## and empties it; 0xD8 [n, up to 4 agents], 0091dd40 -> 00812950, its boss rows: 0xD4's create asserts createParam.bossCount on none, 0050e6c0, rev out-b13tb1); each row is the skill's own icon and text. Its OK sends 0x5B [skill] (0091f950), its Cancel 0x5A [] (0091f920); 0xD5 [] closes it (00812990).
## The OK is live only for a skill of the player's own professions (0050ebe0: the mask 0084c0b0, char +0x54 | +0x5c), else text 0x11688 and a grey OK: an id outside
## his primary and secondary is not offered (coordinator 22:05Z: the tome's profession is the opener's own). The draw and the learn are tome_wire's (spec).

const Content := preload("res://content.gd")
const MAX := 8  # 0xD7's array (msgdefs GAME_SMSG_0215: TYPE_ARRAY_32, 8)
const BOSSES := 4  # 0xD8's array (msgdefs GAME_SMSG_0216: TYPE_ARRAY_32, 4)

var n  # the bridge node
var open := {}  # Link -> the skill ids its open dialog offers
var boss := 0  # fix/loot: the agent of the last boss that fell in this zone (bridge_node.gd's death): the box's boss row while the client still has that agent


func boss_row(lk) -> int:
	## The dialog's one boss row (the client's own line "Bosses in Range: <that agent's name>"): the fallen boss while its body is on the client, else his own agent
	## (a chest's tome has no boss: the dialog asserts on no row).
	return boss if boss > 0 and n.wire.live.has(boss) else lk.agent_id()


func _init(node) -> void:
	n = node


func usable(lk, ids: Array) -> Array:
	## The ids the dialog's OK takes: those of lk's primary or secondary profession (0050ebe0's mask), in order.
	var profs := [int(lk.e.state.look.profession), int(lk.e.state.secondary)].filter(func(p): return p > 0)
	return ids.filter(func(i): return Content._ref("skills").has(str(int(i))) and int(Content._ref("skills")[str(int(i))].profession) in profs)


func open_cards(lk, ids: Array, now: float) -> bool:
	## The dialog with the offer's cards. False (no dialog): none the OK could take, or the wire refused the 0xD7. True with nothing sent: lk's dialog is up already
	## (rev: a second create while it is up asserts, 0050e3e0; the kept offer is the same cards).
	if open.has(lk):
		return true
	var cards := usable(lk, ids).slice(0, MAX)
	if cards.size() < ids.size():
		print("opengw bridge: tome page for player %d: %s not offered (not his professions: the dialog's OK is grey)" % [int(lk.e.wire_player), str(ids.filter(func(i): return not i in cards))])
	if cards.is_empty():
		return false
	if not n.wire.send(lk.to(), 0xD8, [1, boss_row(lk)] + range(BOSSES - 1).map(func(_i): return 0), now):  # its one boss row (boss_row): the fallen boss while its body is there, else, a tome having no boss, his own agent (gwca 16:33Z: 0080b530 names it, no check; GUESSES)
		return false  # no 0xD4 without a boss row: bossCount 0 asserts the client. First, so a refused one leaves no cards in the client's list (rev 16:50Z: the next open would add to them)
	if not n.wire.send(lk.to(), 0xD7, [cards.size()] + cards + range(MAX - cards.size()).map(func(_i): return 0), now):
		return false  # rev: no 0xD4 without its cards (an empty dialog)
	open[lk] = cards
	n.wire.send(lk.to(), 0xD4, [], now)
	return true


func picked(lk, sk: int, now: float) -> void:
	## The dialog's OK (0x5B [skill]): one of its cards is taken (tome_wire's take learns it), else refused.
	var cards: Array = open.get(lk, [])
	if sk in cards:
		open.erase(lk)  # the OK closed the client's frame (0062f3a0, rev); before take, whose next owed tome opens a new dialog
	if not sk in cards or not n.tomes.take(lk, sk, now):
		print("opengw bridge: tome page for player %d: pick %d refused (offered %s)" % [int(lk.e.wire_player), sk, str(cards)])


func closed(lk) -> void:
	## The dialog is gone with no pick: its Cancel (0x5A), or a load or the next loop (the client's frame goes with the map); the tome stays owed (the Reaper's 0x39 or the next load brings it back).
	open.erase(lk)
