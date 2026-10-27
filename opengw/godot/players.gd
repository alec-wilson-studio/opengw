extends RefCounted
## The players registry (jobs/coop-engine.plan.md): a player is a connection driving an agent, found here by id. One entry today
## (id 1); Game.me and main._player are getters on it, so what reads them keeps working from this one definition. New code reads
## the registry (tools/coopgate.py).

const CharState := preload("res://char_state.gd")


class Entry:
	var id := 0
	var account := "local"  # whose saves and storage it plays on (save.gd dir())
	var agent: CharacterBody3D = null  # the avatar node (player.gd)
	var wire_agent := 0  # the client's agent id for the player (the bridge sets it from the 0x90)
	var wire_player := 0  # OpenTyria's player id for its connection (the relay's tag, coop-wire.plan.md); 0 until its 0x90
	var state := CharState.new()  # its character (char_state.gd)

static var _by_id := {}


static func get_entry(id: int) -> Entry:
	return _by_id.get(id)


static func ids() -> Array:
	return _by_id.keys()


static func of_agent(a) -> Entry:
	## The entry whose avatar is a (the node a kill or an open names); null for none.
	for e in _by_id.values():
		if a != null and e.agent == a:
			return e
	return null


static func of_wire_player(id: int) -> Entry:
	## The entry whose connection OpenTyria calls id (the relay's tag); null for none, and for 0 (the world, never a sender: notes)
	if id == 0:
		return null
	for e in _by_id.values():
		if e.wire_player == id:
			return e
	return null


## The one local entry, made on first use. For the old path only (Game.me, _player); the gate counts its callers.
static func local() -> Entry:
	if not _by_id.has(1):
		var e := Entry.new()
		e.id = 1
		_by_id[1] = e
	return _by_id[1]
