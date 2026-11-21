extends SceneTree
## A mod's malformed constants.json and skills.json (a bare number, a row with no id) read from many threads at once: the bad rows are skipped
## with a warning (no script error: leansuite fails the row on one), every thread finishes and a core knob still reads its core row.
## Headless: godot --headless --audio-driver Dummy --path godot --script res://tests/cachelock_bad_test.gd

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const WORKERS := 32


func _init() -> void:
	var dir := "user://modules/cachelock_bad"
	DirAccess.make_dir_recursive_absolute(dir)
	FileAccess.open(dir.path_join("module.json"), FileAccess.WRITE).store_string('{"format": 1, "id": "cachelock_bad", "name": "bad", "version": "1.0.0", "opengw": ">=0.2", "overrides": ["constants.json", "skills.json"]}')
	FileAccess.open(dir.path_join("constants.json"), FileAccess.WRITE).store_string('[42, {"value": 1}, {"id": "cachelock_bad_row"}]')
	FileAccess.open(dir.path_join("skills.json"), FileAccess.WRITE).store_string("[42]")  # (data("skills") names every row: errors while it is being built)
	var dir2 := "user://modules/cachelock_bad2"  # a second module with the same constants row id: the data() builder reports the clash from a worker
	DirAccess.make_dir_recursive_absolute(dir2)
	FileAccess.open(dir2.path_join("module.json"), FileAccess.WRITE).store_string('{"format": 1, "id": "cachelock_bad2", "name": "bad2", "version": "1.0.0", "opengw": ">=0.2", "overrides": ["constants.json"]}')
	FileAccess.open(dir2.path_join("constants.json"), FileAccess.WRITE).store_string('[{"id": "cachelock_bad_row", "value": 2}]')
	Game.mods = ["cachelock_bad", "cachelock_bad2"]
	Content.reset()
	var done := [0]
	var m := Mutex.new()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(_k: int) -> void:
		for i in 5:
			Content.knob("run_speed")
			Content.data("constants")
			Content.data("skills")
		m.lock()
		done[0] += 1
		m.unlock(), WORKERS, WORKERS))
	Game.mods = []
	DirAccess.remove_absolute(dir.path_join("module.json"))
	DirAccess.remove_absolute(dir.path_join("constants.json"))
	DirAccess.remove_absolute(dir.path_join("skills.json"))
	DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(dir2.path_join("module.json"))
	DirAccess.remove_absolute(dir2.path_join("constants.json"))
	DirAccess.remove_absolute(dir2)
	var clashed: bool = Content.clashes.has("constants cachelock_bad_row")
	var want := -1.0  # the bad rows are skipped: every other knob still reads its core row
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/constants.json")):
		if r.id == "run_speed":
			want = float(r.value)
	var kept: bool = want >= 0.0 and is_equal_approx(Content.knob("run_speed"), want)
	print("cachelock bad test: %s (%d of %d threads finished, clash recorded: %s)" % ["ok" if done[0] == WORKERS and clashed and kept else "FAIL", done[0], WORKERS, clashed])
	quit(0 if done[0] == WORKERS and clashed and kept else 1)
