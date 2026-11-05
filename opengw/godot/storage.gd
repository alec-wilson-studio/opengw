extends Node
## ST-1: storage shared by every character on this install, open in towns and outposts. Put a bag
## item in (a stackable merges into a stored stack), take a stored one back; gold both ways. Kept in
## user://storage.json, written whole to a temp file and renamed over the old one; a file that can't be read is left
## alone and storage stays shut until it is fixed (never replaced by an empty one).

const Game := preload("res://game.gd")
const Save := preload("res://save.gd")
const Content := preload("res://content.gd")
const Inventory := preload("res://inventory.gd")
const SLOTS := 40  # engine default, not game data


static func path_of(account := "") -> String:  # the local account's stays where it always was; any other has its folder (save.gd dir())
	account = Save.account_of(account)
	return "user://storage.json" if account == "local" else "user://accounts/%s/storage.json" % account.validate_filename()

static var items: Array = []  # [item name, count]
static var gold := 0
static var loaded := false
static var broken := ""  # why the file couldn't be read: storage stays shut
static var unreadable := {}  # SV-5: entries of the wrong type, left out of storage and written back as they were
static var kill_between := false  # test (--storagekilltest): the process dies between the two writes

var player


static func load_file(path := "") -> bool:
	## Reads storage once per run (again with a test path). False, with `broken` set, if the file is unreadable.
	if path.is_empty():
		path = path_of()
	items = []
	gold = 0
	broken = ""
	unreadable = {}
	loaded = true
	var p := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(p):
		print("opengw storage: none yet at %s" % p)
		return true
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (d is Dictionary and d.get("items") is Array):
		broken = "storage.json can't be read; it is left as it is"
		var b := newest_backup(p)
		if b:  # SV-3: say which backup /restorestorage would load (never loaded on its own: a duplicate is worse)
			broken += ". /restorestorage loads the copy from %s (the last move may come back)" % _local_time(b)
		print("opengw storage: %s unreadable: storage shut, the file is not touched%s" % [p, "; newest backup %s" % b if b else ""])
		return false
	var bad := []
	for s in d.items:
		if Inventory.is_valid_entry(s, true):
			items.append(Inventory.to_legacy_pair(s))
		else:
			bad.append(s)
	if bad:
		unreadable.items = bad
	var g = d.get("gold", 0)
	if g is int or g is float:
		gold = int(g)
	else:
		unreadable.gold = g
	if d.get("unreadable") is Dictionary:  # kept from before
		unreadable = (d.unreadable as Dictionary).merged(unreadable, true)
	if bad or not (g is int or g is float):
		print("opengw storage: %s: entries that can't be read left out and kept in the file: %s" % [p, unreadable])
	print("opengw storage: loaded %d stacks, %d gold from %s" % [items.size(), gold, p])
	return true


static func newest_backup(p: String) -> String:
	## SV-3: the newest readable .bak1-.bak3 of storage.json (save_file rotates them, save.gd _rotate), or "".
	for k in range(1, preload("res://save.gd").BACKUPS + 1):
		var b := "%s.bak%d" % [p, k]
		var d = JSON.parse_string(FileAccess.get_file_as_string(b)) if FileAccess.file_exists(b) else null
		if d is Dictionary and d.get("items") is Array:
			return b
	return ""


static func _local_time(file: String) -> String:
	return Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(file) + int(Time.get_time_zone_from_system().bias) * 60, true)


static func restore_backup(path := "") -> String:
	## SV-3 (chat /restorestorage): the unreadable storage.json is kept as .bad and the newest backup put in its place,
	## then read. Only when storage is shut; returns what to tell the player.
	if path.is_empty():
		path = path_of()
	var p := ProjectSettings.globalize_path(path)
	if not broken:
		return "Storage reads fine: nothing to restore"
	var b := newest_backup(p)
	if b == "":
		return "No readable storage backup to restore"
	DirAccess.copy_absolute(p, p + ".bad")
	DirAccess.copy_absolute(b, p + ".tmp")
	DirAccess.rename_absolute(p + ".tmp", p)  # atomic, as every storage write
	var when := _local_time(b)
	if not load_file(path):
		return "The backup couldn't be read either"
	print("opengw storage: restored %s from %s (unreadable file kept as .bad)" % [p, b])
	return "Storage restored from the copy from %s; the last move may have come back" % when


static func save_file(path := "") -> bool:
	## Whole file to <path>.tmp, then renamed over the old one: a crash mid-write leaves the old file whole.
	if path.is_empty():
		path = path_of()
	if broken:
		return false
	var p := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null:
		print("opengw storage: can't write %s.tmp" % p)
		return false
	var out := {items = items, gold = gold}
	if unreadable:  # SV-5
		out.unreadable = unreadable
	f.store_string(JSON.stringify(out, "  "))
	f.close()
	preload("res://save.gd")._rotate(p)  # SV-3: the last good files as .bak1-.bak3 first
	var err := DirAccess.rename_absolute(p + ".tmp", p)
	if err != OK:
		print("opengw storage: rename to %s failed (%d)" % [p, err])
		return false
	return true


static func _test_kill() -> void:
	if kill_between:
		print("opengw storage: (test) killed between the two writes")
		OS.kill(OS.get_process_id())  # SIGKILL: no quit save, no cleanup


static func _stackable(item: String) -> bool:
	return item in Content.data("inventory").get("stackable", [])


func setup(p) -> void:
	player = p


func usable() -> String:
	## "" when storage can be used here, else why not.
	if not loaded:
		load_file()
	if broken:
		return broken
	if not player.outpost:
		return "Storage only opens in a town or outpost"
	return ""


func open() -> bool:
	## True when storage can be used here; otherwise the refusal is noticed (why: unreadable, or outside a town) and false.
	var why := usable()
	if why:
		player._notice(why)
		print("opengw storage: refused: %s" % why)
		return false
	return true


func deposit(i: int) -> bool:
	## Bag slot i into storage: a stackable fills stored stacks of it first, the rest takes a free storage slot.
	if usable() or i < 0 or i >= Game.me.bag.size():
		return false
	var s: Array = Game.me.bag[i]
	var max_stack := int(Content.data("inventory").get("stack_max", 250))
	var left := int(s[1])
	if _stackable(s[0]):
		for t in items:
			if t[0] == s[0] and t[1] < max_stack and left > 0:
				var n := mini(max_stack - int(t[1]), left)
				t[1] += n
				left -= n
	if left > 0:
		if items.size() >= SLOTS:
			if left == int(s[1]):
				player._notice("Storage is full")
				print("opengw storage: full (%d slots)" % SLOTS)
				return false
		else:
			items.append([s[0], left])
			left = 0
	if left > 0:
		s[1] = left
	else:
		Game.me.bag.remove_at(i)
	print("opengw storage: stored %s (%d stacks, %d/%d slots)" % [s[0], items.size(), items.size(), SLOTS])
	return _changed(true)


func withdraw(k: int) -> bool:
	## Stored stack k back into the bag, as much as the bag takes.
	if usable() or k < 0 or k >= items.size():
		return false
	var t: Array = items[k]
	var took := 0
	while t[1] > 0 and player.add_item(t[0]):
		t[1] -= 1
		took += 1
	if took == 0:
		player._notice("Inventory full")
		print("opengw storage: bag full, %s stays stored" % t[0])
		return false
	if t[1] <= 0:
		items.remove_at(k)
	print("opengw storage: took %d %s" % [took, t[0]])
	return _changed(false)


func move_gold(n: int) -> bool:
	## n > 0 stores that much gold, n < 0 takes it back; capped at what there is and at the two gold ceilings.
	if usable():
		return false
	var cap_c := Content.knob_min1("gold_cap_carried")
	var cap_s := Content.knob_min1("gold_cap_storage")
	n = mini(n, mini(Game.me.gold, maxi(cap_s - gold, 0))) if n > 0 else -mini(-n, mini(gold, maxi(cap_c - Game.me.gold, 0)))
	Game.me.gold -= n
	gold += n
	print("opengw storage: gold %+d (carried %d, stored %d)" % [n, Game.me.gold, gold])
	return _changed(n > 0)


func _changed(into_storage: bool) -> bool:
	## Every move writes both files at once (each atomic): the character save and storage.json. The side that gives
	## goes first, so a crash between the two writes can lose the move but never duplicate it: storing writes the
	## character (without it) first, taking out writes storage (without it) first. Scripted runs (--nosave) keep it all
	## in memory.
	var ok := true
	if Game.saving:
		var Save := preload("res://save.gd")
		if into_storage:
			Save.write(player, Game.zone, "storage")
			_test_kill()
			ok = save_file()
		else:
			ok = save_file()
			_test_kill()
			Save.write(player, Game.zone, "storage")
	return ok


