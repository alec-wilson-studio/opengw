## Player settings (docs/SETTINGS.md, slices S-1, S-3): mouse/camera feel, audio volumes and graphics, saved in opengw.cfg
## sections [mouse], [camera], [audio], [display] beside the others. Feel values are MULTIPLIERS on the constants.json values: 1.0 keeps
## the game as authored. Defaults live here only. --settings=<file> uses another cfg (tests); --tune logs the
## effective values on every change.

const Content := preload("res://content.gd")

const DEFAULTS := {
	mouse = {invert_y = false, click_to_move = true, single_click_attack = false},
	camera = {rotate = 1.0, turn_rate = 1.0, recentre = 1.0, zoom_step = 0.10, min_zoom = 25.0, max_zoom_units = 900.0, fov = 75.0},  # fov: degrees (client default 75 = 1.309 rad at 0xbf57c4); zoom limits in game units (client 25 at 0x94b5dc, 900 at 0x95050c); the bounds below are far wider than the original's
	audio = {master = 80, music = 60, effects = 80, ambience = 80, ui = 80, mute_unfocused = true},
	interface = {esc_closes_windows = true, recharge_numbers = false, damage_numbers = true, next_target = false, combat_log = false,
		chat_times = false, hit_effects = false, walk_over_pickup = false, theme = "minimal", bar_shape = "linear"},  # LP-1: off = click or Space picks up, as the original  # HF-1: not the original's, so off  # CL-1: the chat log's Combat log box (remembered), the time on chat lines  # CB-1: off = as authored  # SB-2: off = the slot shows only the sweep, as authored; DN-1
	# Graphics (S-3, LOOK-B1). Defaults = the client's look: shadows Medium (strength 0.6), 4x MSAA, slope and varied ground on.
	# A saved opengw.cfg value still wins: load_cfg reads it over these.
	display = {window_mode = 0, resolution = "1600x900", vsync = true, fps_cap = 0, render_scale = 1.0, ui_scale = 1.0,
		shadows = 2, shadow_strength = 0.6, draw_distance = 1.0, msaa = 2, fxaa = false, slope_textures = true,
		varied_tiles = true, foliage_sway = false, env_layers = false},  # slope_textures, varied_tiles (LOOK-B1: on); foliage_sway (FS-1), env_layers (GL-2: props' reflections and glows): off = as authored
}
# Slider ranges (min, max, step) for the Options panel; toggles have none.
static var RANGES: Dictionary:
	get: return Content.data("settings_ranges")
# Pick-one settings: [value, label]. Resolution's list is built from the screen (resolutions()).
const CHOICES := {
	"display/window_mode": [[0, "Windowed"], [1, "Borderless fullscreen"], [2, "Fullscreen"]],
	"display/fps_cap": [[0, "Off"], [30, "30"], [60, "60"], [120, "120"], [144, "144"]],
	"display/shadows": [[0, "Off"], [1, "Low"], [2, "Medium"], [3, "High"]],
	"display/msaa": [[0, "Off"], [1, "2x"], [2, "4x"], [3, "8x"]],
	"interface/theme": [["minimal", "Minimal"], ["classic", "Classic"], ["commander", "Commander"], ["hearth", "Hearth"]],  # UI-THEMING: themes/<id>.json
	"interface/bar_shape": [["linear", "Linear"], ["circle", "Circle"], ["spiral", "Spiral"]],  # UI-THEMING 4: bar_layout.gd
}

static var path := "user://opengw.cfg"
static var tune := false
static var persist := true  # false in a scripted run without its own --settings file: the user's opengw.cfg is never written
static var _v := {}
const KNOB := {zoom_step = "camera_zoom_step", min_zoom = "camera_min_zoom", max_zoom_units = "camera_max_zoom", fov = "camera_fov"}  # camera settings a package sets the default of (constants rows); a value the player set wins
static var _own := {}  # the camera keys the player set (saved file or slider)


static func load_cfg(cfg_path := "") -> void:
	if cfg_path:
		path = cfg_path
	_v = DEFAULTS.duplicate(true)
	_own.clear()
	var cfg := ConfigFile.new()
	preload("res://save.gd").cfg_load(cfg, path)
	for section in DEFAULTS:
		if not cfg.has_section(section):
			continue
		for key in cfg.get_section_keys(section):
			if not DEFAULTS[section].has(key):
				print("opengw settings: unknown %s.%s in %s ignored" % [section, key, path])
				continue
			var v = _valid(section, key, cfg.get_value(section, key))
			if v == null:  # SV-5: the default stays; the file isn't touched (set_value writes only its own key)
				print("opengw settings: %s.%s = %s in %s can't be used: the default %s" % [section, key,
					var_to_str(cfg.get_value(section, key)), path, DEFAULTS[section][key]])
				continue
			_v[section][key] = v
			if section == "camera":
				_own[key] = true
	print("opengw settings: loaded %s: %s" % [path, _v])


static func _valid(section: String, key: String, v):
	## SV-5: a value from the file as the setting's type, or null if it can't be one: a bool (or 0/1), a number (clamped
	## to its slider range, one of its choices), a "WxH" resolution.
	var def = DEFAULTS[section][key]
	var id := "%s/%s" % [section, key]
	if def is bool:
		return v if v is bool else (v == 1) if (v is int or v is float) and v in [0, 1] else null
	if def is String:
		if CHOICES.has(id):
			return v if v is String and CHOICES[id].any(func(c): return c[0] == v) else null
		return v if v is String and (key != "resolution" or RegEx.create_from_string("^[1-9][0-9]*x[1-9][0-9]*$").search(v)) else null
	if not (v is int or v is float):
		return null
	v = type_convert(v, typeof(def))
	if CHOICES.has(id):
		return v if CHOICES[id].any(func(c): return c[0] == v) else null
	if RANGES.has(id):
		var r: Array = RANGES[id]
		if v < r[0] or v > r[1]:
			print("opengw settings: %s = %s in %s is out of its range %s-%s: clamped" % [id, v, path, r[0], r[1]])
			v = type_convert(clampf(v, r[0], r[1]), typeof(def))
	return v


static func get_value(section: String, key: String):
	if _v.is_empty():
		load_cfg()
	if section == "camera" and KNOB.has(key) and not _own.has(key):
		return Content.knob(KNOB[key])
	return _v[section][key]


static func default_value(section: String, key: String):
	## What Restore Defaults sets: the authored default, or the package's camera knob.
	return Content.knob(KNOB[key]) if section == "camera" and KNOB.has(key) else DEFAULTS[section][key]


static func set_value(section: String, key: String, value) -> void:
	## Applies at once (the game reads get_value live; audio buses here) and saves.
	_v[section][key] = type_convert(value, typeof(DEFAULTS[section][key]))
	var follow: bool = section == "camera" and KNOB.has(key) and is_equal_approx(float(_v[section][key]), Content.knob(KNOB[key]))
	var cfg := ConfigFile.new()
	preload("res://save.gd").cfg_load(cfg, path)  # keep the other sections ([modules], [data], ...)
	if follow:  # the package's own value (Restore Defaults, Undo): not saved, so a later package change still moves it
		_own.erase(key)
		if cfg.has_section_key(section, key):
			cfg.erase_section_key(section, key)
	else:
		if section == "camera":
			_own[key] = true
		cfg.set_value(section, key, _v[section][key])
	if persist:
		preload("res://save.gd").cfg_save(cfg, path)
	print("opengw settings: %s.%s = %s%s" % [section, key, _v[section][key], "  (" + effective() + ")" if tune else ""])


static func effective() -> String:
	## --tune: what the game now uses, to copy back into constants.json once it feels right.
	return "mouse turn %.4f rad/px%s, keyboard turn %.2f rad/s, camera recentre %.2f/s, zoom step %d%%, max zoom %.0f units, volumes master %d music %d effects %d ambience %d" % [
		Content.knob("mouse_orbit_rad_px") * get_value("camera", "rotate"), " inverted" if get_value("mouse", "invert_y") else "",
		Content.knob("turn_rate") * get_value("camera", "turn_rate"),
		Content.knob("follow_timer_cap_s") * get_value("camera", "recentre"),
		roundi(get_value("camera", "zoom_step") * 100), get_value("camera", "max_zoom_units"),
		get_value("audio", "master"), get_value("audio", "music"), get_value("audio", "effects"), get_value("audio", "ambience")]
