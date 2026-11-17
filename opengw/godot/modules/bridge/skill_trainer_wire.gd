extends "res://modules/bridge/merchant_wire.gd"
## Bridge skill trainer (B10 L6, author 11-11 "yes trainers, mid-run at outposts. cap signets live there too"; spec: the base game's own trainer page): a bridge-only npc
## in the row's outposts (the merchant's form, its row "skill_trainer"); the client's 0x39 by it opens the client's trainer page (type 10, VnLearnSkill 005980f0):
## 0xC4 [the npc] (the owner first), 0xE0 [0, the skill ids] (00812b50 appends them to the world's list +0x24), 0xCB [10] (00812630 opens the page from that list and empties it).
## The page shows each skill's icon and text and works out the gold price itself (00597ff0: table[points earned - points left], 0091bf60); no faction.
## Its Accept sends 0x3B [0x0A000000 | skill] (005980f0:90, 0091ef00): the engine's one call (n.skill_shop, spec) buys or says why not (0xC6 [10, 0]).

const OPEN := 10  # the page's type (00598410 asserts it)
const LEARN := 0x0A000000  # the high byte of the page's 0x3B

var open := {}  # Link -> the skill ids its open page offers


func _init(node) -> void:
	super(node)
	key = "skill_trainer"


func spawn(lk, now: float) -> void:
	if int(Content.knob("skill_trainer_wire")) == 1:  # 1 (the default): it stands in its zones; 0: nowhere
		super(lk, now)


func talk(lk, agent: int, now: float) -> void:
	## Not the merchant's knob: the trainer's page is its own (type 10 via 0xCB, not the merchant's 0xC3).
	if id < 0 or agent != id:
		return
	wants[lk] = true
	poll(now)


func window(lk, now: float) -> void:
	var ids: Array = n.skill_shop.stock(lk).map(func(r): return int(r.skill))
	open[lk] = ids
	n.wire.send(lk.to(), 0xC4, [id], now)
	for i in range(0, maxi(ids.size(), 1), 16):  # 0xE0 list 0 (00812b50: the world's list, as 0x84's; the relay checks these as skills, 0x84 as items) holds 16; each one appends
		var part: Array = ids.slice(i, i + 16)
		n.wire.send(lk.to(), 0xE0, [0, part.size()] + part + range(16 - part.size()).map(func(_i): return 0), now)
	n.wire.send(lk.to(), 0xCB, [OPEN], now)


func picked(lk, v: int, now: float) -> bool:
	## The client's 0x3B: true when it is the page's Accept (LEARN | skill), bought or refused here.
	if v & 0xFF000000 != LEARN:
		return false
	var sk := v & 0xFFFFFF
	var why: String = n.skill_shop.buy(lk, sk, now) if open.has(lk) and sk in open[lk] else "not sold here"
	print("opengw bridge: skill trainer: player %d learns %d: %s" % [int(lk.e.wire_player), sk, "done" if why == "" else why])
	if why != "":
		n.wire.send(lk.to(), 0xC6, [OPEN, 0], now)  # the page's refusal (0x100000b6); its error field: a GUESS
	elif open.has(lk):
		window(lk, now)  # the page again from today's stock: the skill gone, the next price
	return true
