extends RefCounted
## One character's own state: what is saved with it (save.gd) and what travels with it through a zone change.
## The local player's is Game.me; party members and co-op peers get their own (docs/COOP.md C-0). Session state
## (zone, loads, mods, nav, tests) stays in game.gd.

var look := {}  # name, sex, head (user://character.cfg, create.gd)
var look_bad := {}  # SV-5: character.cfg values of the wrong type: left out of look, kept in the file ([unreadable])
var xp := 0
var attrs := {}  # attribute name -> rank (player.gd ATTRS)
var gold := 0
var run_bag: Array = []  # B10: the client's bag of the run (the chests node's {item, wid, uses}), beside gold: it goes with a hop; a run start empties it (bridge _kit)
var run_wid := 0  # B10: the last client item id the run gave out (the chests' counter): a new zone's ids never repeat a carried one
var bag := []  # [item name, count] stacks; 20 slots (game starting backpack)
var quests := {}  # quest id -> {state, step, count, left}
var pet = null  # {id, level} of the animal companion, carried across zones
var learned: Array = []  # skill ids learned (the bar takes up to 8 of them)
var tomes_owed := 0  # bridge tomes: attribute boxes owed (tome_wire give adds, a pick spends); travels with a hop, a loop and a death (notes 17:27Z)
var elite_owed := 0  # bridge boss elite tomes owed (milestone: a dead boss adds, the tome dialog's OK spends); travels like tomes_owed
var acts_won: Array = []  # decision 14: the acts whose boss she rested at (the bridge's Rest); saved; the unlock of the next checkpoint or act will read it
var shrine_uses := 0  # bridge shrine of chance (G5): times paid this run, its price rises with each; the run start clears it
var tome_cards: Array = []  # spec: the cards the open tome dialog offers (tome_wire offer); [] when none
var tome_profession := 0  # B13: the open offer's profession
var tome_elite := false  # B13: the open offer is a boss's elite tome (take spends elite_owed)
var trained := false  # bridge trainer: this run's secondary is chosen (trainer_wire); the loop clears it
var extra := {}  # SV-1: the save as read; keys this build doesn't write (a newer build's) go back out unchanged
var vit := {dp = 0, morale = 0}  # the player body's store (body.gd): the death penalty and the morale boost in percent
var dp: int:  # DP-1: death penalty in percent (0..cap), off max health and energy; saved
	get: return vit.dp
	set(v): vit.dp = v
var dp_xp := 0  # DP-1: XP toward the next 1% off
var morale: int:  # MO-1: morale boost in percent (0..10, wiki "Morale Boost"); saved; an outpost clears it
	get: return vit.morale
	set(v): vit.morale = v
var morale_spent: Array = []  # MO-4: your skills waiting for a morale boost (runtime only; a morale boost clears it, an outpost does not: wiki, see generic_skill.gd morale_lock)
var secondary := 0  # SEC-1: secondary profession (0 none; the client exe numbering); saved
var secondaries: Array = []  # SEC-2: the secondary professions unlocked (switchable in towns); saved
var runes: Array = ["", "", "", "", ""]  # RN-1: the armor suit's five rune slots (runes.gd keys); saved
var insignias: Array = ["", "", "", "", ""]  # RN-2: one per armor piece (player.gd ARMOR_SLOTS order; insignias.gd keys); saved
var skill_points_spent := 0  # SP-1: spent at trainers; the points earned follow from xp (player.gd skill_points_earned)
var equipped := {}  # slot -> items.json id ({weapon = "<id>"}); a new character gets its profession's starter weapon (create.gd); no entry: player.gd weapon() still answers the starter, but WA-1 animates it as unarmed
var played_s := 0.0  # CI-2: seconds played on this character (saved; /age)
var weapon_sets := ["", "", "", ""]  # WS-1: items.json weapon id per set (F1-F4); "" = empty
var weapon_set_offhands := ["", "", "", ""]  # WS-4 (wiki "Weapon set": a weapon and an off-hand): items.json off-hand id per set; "" = none
var builds: Array = []  # TP-1: saved builds, [{name, bar: [8 skill ids], attrs: {attribute: rank}}], at most 8
var visited: Array = []  # outposts been to: map travel targets (user://character.cfg [progress])
var explored := {}  # MM-1: zone -> PackedByteArray bitset of explored cells (mission_map.gd), saved deflated
var last_outpost := ""  # maps.json id of the last outpost entered (save.gd: you resume there)
var quest_marker := ""  # quest id the compass marks (quest log "Show on compass"); "" = none
var carry := {}  # body state across a zone change (player.gd carry/apply)
var party: Array = []  # AI party members across a zone change (party_ai.gd snapshot/respawn)
