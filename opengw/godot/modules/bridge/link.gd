extends RefCounted
## Bridge link: one player on the relay link (coop-wire.plan.md). The socket is one (the relay); each OpenTyria player in it is a Link: the entry it
## drives (players.gd), where its own sends go (to(): OT's player id, 0 the world until its 0x90), and what the bridge keeps for that client.

var e  # the Players.Entry this connection drives
var ready_at := -1.0  # game seconds the settle ends; < 0: no 0x90 yet
var is_ready := false
var in_map := false  # true once any post-ready client frame has arrived (client is past its load screen)
var pending_tp := false  # a dev tp / placed ran before in_map: replay 0x2C if the client's first move still reports spawn
var note_at := 0.0  # game s of the next note to the relay (its load's max health, max energy and morale)
var sent_xp := -1
var sent_level := -1
var bar_of := 0  # spec: whose xp the client's xp bar holds (0: the player's, else the driven hero's instance id), and that record's xp and level
var bar_xp := -1
var bar_level := -1
var sent_hp := -1  # the max health the client was last told (a morale boost from the boss kill moves it without a level)
var sent_gold := -1  # the gold the client last heard (0x140)
var sent_max_energy := -1  # the max energy the client last heard (0x9F 41), and its regen (0xA2 43): what _progress compares the engine's with
var sent_regen := -1.0
var sent_party := -1  # the party size the client last heard (0xB0); < 0: none yet, its 0xB1 is owed with the first
var sent_bar := []  # the bar the client last heard, slot by slot (0xD9); [] before the first look: _progress sends any other change of the engine's bar (a dev set_bar, any direct write)
var made := true  # the client has this agent's skillbar (OT's 0xDA at the load); an Ally's is made by the bridge's sync_bar
var based := false  # sent_bar and sent_learned hold what the client has (bar_base)
var sent_learned := []  # the skills the client has heard of (0xDC) or started with: a bar change onto another is sent with its 0xDC first
var lowered := false  # _kit lowered the level: the next poll tells the client (an act hop's new node, whose load had the old one)
var fell := -1.0  # game s the player fell; < 0: standing
var counted := false  # the death countdown (0x180) went out for this fall; the restart sends its stop
var wipe := -1.0  # game s the party was found down (death_mode run); < 0: not
var left := false  # the wipe has sent the run away: once
var walk_from := Vector2.ZERO  # run-walk2: the last 0x3D (client units), its game s and its direction while a key walk is open
var walk_dir := Vector2.ZERO
var walk_t := -1.0
var walk_seen := 0.0  # survives the press that spends walk_t: the next report still has a step to measure
var walk_speed := 288.0
var walk_plane := 0
var walk_stood := []  # F-7d: [actor, where, fighting him] for every live agent at the last 0x3D (the catch-up's agent stop tests these)
var pat := Vector2.ZERO  # where the client last saw the player (game units)
var atk_dest := Vector2.INF  # last attack walk-in destination sent via 0x29 (INF when not walking in)
var orders := {}  # milestone: the pause held orders, by "agent:slot" (order.gd): the client message, replayed at the resume
var pause_box_ms := 0  # milestone: the real time (ms) the Paused box was last sent to this player
var drive = null  # the Ally the client controls, her body (milestone: a load's 0x22 named her; PC-2: /drive's mid-map 0x22); null: its own player. Its moves, clicks and attacks are hers and the player's body follows her (_follow)
var dwalk := {}  # walk_due's clock for the player's body while it follows
var dat := Vector2.ZERO  # where the client last saw that body
var box := -1  # the agent whose dialog box is open; < 0: none
var inst := {}  # cast.gd: skill id -> the instance the client pressed with
var owed := {}  # cast.gd: skill id -> instance whose 0xE5, then 0xE6, is owed
var selfq := {}  # cast.gd: skill id -> true, a self-target instant whose 0xE5 .. 0xE3 wait for the next poll
var timed := {}  # cast.gd: skill id -> true once its 0xE5 went out
var adr := {}  # cast.gd: the adrenaline (skill id -> points) the client last heard of
var casting := {}  # cast.gd: skill id -> instance, a spell whose cast bar is open
var overlay := false  # the fork's overlay said it draws cues (/knob overlay 1): _cue sends them, else holds the last few in cues
var cues := []
var sent_state := ""  # last #kit|s|v=1|... standing state line sent to this overlay client
var autorun := {}  # click-to-target autorun: {kind = "npc"|"interact", id, at, h?} while walking to a clicked NPC/loot/chest
var done := []  # quest ids whose done box was sent to this player


func ctrl_body():
	return drive.actor if drive != null and is_instance_valid(drive.actor) else e.agent


func pressed(id: int) -> bool:
	return inst.has(id)  # a press of this skill is open (cast.gd)


func adrenaline() -> Dictionary:
	return e.agent.adrenaline


func _init(entry) -> void:
	e = entry


func ctl_id() -> int:
	return int(drive.id) if drive != null and is_instance_valid(drive.actor) else int(e.wire_agent)


func agent_id() -> int:
	## A bar subject (bridge sync_bar, tell_energy): the wire agent whose bar the client is told, the engine body that has it, and what the client has at the load
	return int(e.wire_agent)


func body():
	return e.agent


func bar_body():
	## PC-3: the body whose bar the client's main bar shows (sync_bar): hers while the drive holds her body (test CX: 0xD9 into the player's own entry, keys 1-8 send her ids), else his.
	return drive.actor if drive != null and is_instance_valid(drive.actor) else e.agent


func client_bar() -> Array:
	return (e.agent.kit_bar if e.agent.kit_bar != null else e.agent.bar).duplicate()  # OT's character row, the run-start bar demo.sh wrote


func client_learned():
	return (e.agent.kit_learned if e.agent.kit_learned != null else e.state.learned).duplicate()


func to() -> int:
	return int(e.wire_player)
