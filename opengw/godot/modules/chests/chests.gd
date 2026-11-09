extends RefCounted
## Module chests (feature chests, off by default, not authentic): chests at seeded walkable spots, one node (chest_node.gd) that places them per loop seed.


var _node  # this zone's chest node


func zone_built(main, c: Dictionary) -> void:
	if not c.zone.get("type") in ["explorable", "outpost"]:
		return  # the run is seeded in explorable zones, as the foes'; an outpost has the node for its merchant's bag (B10 O2) and no chest (place)
	var node = preload("res://modules/chests/chest_node.gd").new()
	node.name = "Chests"
	node.setup(main, c)
	main.add_child(node)
	_node = node


func loot_roll(foe, drops: Array) -> Array:
	## Hook (main.gd _drop): a foe's weapon the wire has a row for goes to the client's ground as a chest drop does (the pick, the bag and the
	## equip are the chests'); gold and items with no row stay the engine's (the ledger holds no gold-pile or trophy item).
	if _node == null or not is_instance_valid(_node) or not _node.wire.up():
		return drops
	var owner = preload("res://players.gd").of_agent(foe.get_meta("earner") if foe.has_meta("earner") else null)  # the drop is the killer's (0x135)
	if float(_node.cfg.keys.foe) > 0.0 and preload("res://game.gd").roll() < float(_node.cfg.keys.foe):  # at 0 no roll: the shared gameplay RNG is not shifted (rev)  # gauntlet: a key, on top of what it dropped (cfg.keys.foe)
		_node.drop_key(foe.global_position, owner, int(foe.get("plane")) if foe.get("plane") != null else -1)
	return drops.filter(func(d): return not _node.drop_from_foe(String(d[0]), foe.global_position, owner, int(foe.get("plane")) if foe.get("plane") != null else -1))
