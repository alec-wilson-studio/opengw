extends RefCounted
## Module bridge (feature bridge, off by default, not authentic): tells a real client what the headless logic does. The hook
## zone_built adds one node (bridge_node.gd) that reads the client's 0x90 from the relay connection, and 25 s later sends every agent's
## npc_def, spawn and attack interval, then follows events.gd (attack, hit, hp, death) and polls moves, xp and level.
## Datagrams to the relay (relay_port) are wire.gd's, with its crash-rule checks first; constants.json holds every number.


func zone_built(main, c: Dictionary) -> void:
	var node = preload("res://modules/bridge/bridge_node.gd").new()
	node.name = "Bridge"
	node.box = Rect2(c.b.min_x, c.b.min_y, c.b.max_x - c.b.min_x, c.b.max_y - c.b.min_y)
	main.add_child(node)
