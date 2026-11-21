extends SceneTree
## Content's lazy caches from worker threads: from a cold cache, many WorkerThreadPool tasks make the first read of a knob
## and of a table at once (Content.knob, .data, .text_id's block table, .asset). Without Content._lock this aborts or reads a
## half-built cache. Headless: godot --headless --audio-driver Dummy --path godot --script res://tests/cachelock_test.gd
## Every worker must read the number a one-thread read gives and run to its end (a script error in a worker ends it early: counted); the process must not die (leansuite fails on a non-zero rc).

const Content := preload("res://content.gd")
const ROUNDS := 12
const WORKERS := 32


func _init() -> void:
	var ids := []
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/constants.json")):
		if typeof(r.get("value")) in [TYPE_INT, TYPE_FLOAT]:  # (a text or list row is not a knob Content.knob can read)
			ids.append(r.id)
	var kinds := []  # every core table: the first read of each inserts into Content._cache while other workers read it
	for f in DirAccess.get_files_at("res://opengw-core"):
		if f.ends_with(".json") and f != "items.json":  # (items' builder runs mods.gd and the conditions, which keep lazy statics of their own: not worker-safe, and no worker reads it)
			kinds.append(f.get_basename())
	var names := "user://cachelock_names.json"  # a names file: row_name's first read is in a worker too
	FileAccess.open(names, FileAccess.WRITE).store_string('{"7": {"name": "Seven", "url": ""}}')
	Content.names_path = names
	Content.reset()
	var want := {}
	for id in ids:
		want[id] = Content.knob(id)
	var rows: int = Content.data("constants").size()
	var bad := 0
	for round in ROUNDS:
		Content.reset()  # cold: the first read of everything is in a worker
		var wrong := [0, 0]  # wrong reads, workers that finished
		var m := Mutex.new()
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(k: int) -> void:
			var n := 0
			for i in 40:
				var id: String = ids[(k * 7 + i) % ids.size()]
				if Content.knob(id) != want[id]:
					n += 1
			for j in 6:
				Content.data(kinds[(k * 5 + j) % kinds.size()])
			if Content.row_name({id = "x", wiki = 7}) != "Seven" or Content.data("constants").size() != rows or Content.data("text_blocks") == null or Content.asset("x/none", ["png"]) != "":
				n += 1
			m.lock()
			wrong[0] += n
			wrong[1] += 1
			m.unlock(), WORKERS, WORKERS))
		bad += wrong[0] + WORKERS - wrong[1]
	DirAccess.remove_absolute(names)
	print("cachelock test: %s (%d rounds x %d workers, %d wrong reads)" % ["ok" if bad == 0 else "FAIL", ROUNDS, WORKERS, bad])
	quit(0 if bad == 0 else 1)
