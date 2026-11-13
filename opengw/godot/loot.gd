extends Node3D
## A drop on the ground: gold coins or one item, a small box with a floating name. The player picks it up by
## walking over it (player.gd). Rates and gold amounts are authored (drops.json): game rolls loot server-side.

const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import

var item := ""  # "" = gold
var amount := 1
var reserved = null  # LT-1: the henchman this drop is for (you can't pick it up); null = yours


static func owner_for(player) -> Variant:
	## LT-1 party loot: each drop goes to one party member, evenly among you, your heroes and your henchmen (allies and
	## pets get none). A hero's share is yours; a henchman's is reserved for it. Returns null (yours) or the henchman.
	var shares: Array = [null]
	for a in player.get_tree().get_nodes_in_group("party"):
		var ai = a.get_node_or_null("PartyAI")
		var kind: String = ai.kind if ai else ""
		if kind == "hero":
			shares.append(null)
		elif kind == "henchman":
			shares.append(a)
	return shares[Game.roll_int(0, shares.size() - 1)]


const UNCLAIMED_S := 600.0  # LO-1 (wiki "Loot"): "Unclaimed drops become unassigned after ten minutes"
var _born := INF  # game seconds when it dropped (INF until _ready: never ten minutes old)


static func party_size(player) -> int:
	## LO-1: the members gold is divided among: you, your heroes and henchmen (allies and pets aren't party members:
	## LT-1's shares).
	var n := 1
	for a in player.get_tree().get_nodes_in_group("party"):
		var ai = a.get_node_or_null("PartyAI")
		if ai and ai.kind in ["hero", "henchman"]:
			n += 1
	return n


func free_for_you() -> bool:
	## LT-1: yours, or reserved for a henchman no longer in the party.
	return reserved == null or not is_instance_valid(reserved) or not reserved.is_in_group("party")


static func roll(foe, table: Dictionary, rate := -1.0) -> Array:
	## [[item or "", amount], ...] for one dead foe. rate >= 0 overrides every chance (--droprate test).
	var out := []
	var g: Dictionary = table.gold
	if Game.roll() < (g.chance if rate < 0 else rate):
		out.append(["", Game.roll_int(g.min, g.max) * maxi(1, foe.level)])
	for d in table.foes.get(foe.id, []):
		if Game.roll() < (d.chance if rate < 0 else rate):
			out.append([d.item, 1])
	return single_or_four(foe, out)


static func single_or_four(foe, out: Array) -> Array:
	## LO-2 (wiki "Loot": "Non-boss foes usually drop a single item or pile of gold, while bosses can drop up to four items
	## and a pile of gold"): a non-boss keeps one of what it rolled, a boss its gold and at most four items; which ones
	## when more rolled: each equally (GUESS).
	var boss: bool = foe.has_meta("boss") or (foe.has_method("_placed_boss") and foe._placed_boss())
	if not boss:
		return [out[Game.roll_int(0, out.size() - 1)]] if out.size() > 1 else out
	var gold := out.filter(func(x): return String(x[0]) == "")
	var items := out.filter(func(x): return String(x[0]) != "")
	while items.size() > 4:
		items.remove_at(Game.roll_int(0, items.size() - 1))
	return gold + items


func _ready() -> void:
	add_to_group("loot")
	_born = preload("res://actor.gd").game_s()
	visible = free_for_you()  # LO-1 (wiki "Loot"): "Drops assigned to heroes, henchmen, and other NPCs are invisible"


var _check := 0.0


func _process(dt: float) -> void:
	## LT-1: a henchman that left the party (dismissed, gone) frees its drops: it is anyone's.
	_check -= dt
	if _check > 0.0 or reserved == null:
		return
	_check = 0.5
	if preload("res://actor.gd").game_s() - _born >= UNCLAIMED_S:
		reserved = null  # LO-1: unclaimed for ten minutes: anyone's
	if free_for_you():
		visible = true  # LO-1
		reserved = null


func label() -> String:
	var base := "%d Gold" % amount if item == "" else preload("res://mods.gd").shown(item)  # IK-1b
	return base if free_for_you() else "%s (%s)" % [base, reserved.display_name]  # LT-1: reserved for a henchman
