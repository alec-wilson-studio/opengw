extends RefCounted
## First-run converters: game install (read-only) -> the per-user asset cache. Written from docs/formats/*.md; the game needs
## no Python.
## Output files are the same as the Python tools' (see their docstrings). Functions return "" or an error message.

const Dat := preload("res://archive.gd")
const Content := preload("res://content.gd")

const CHUNK_MAP_INFO := 0x2000000C
const CHUNK_TERRAIN := 0x20000002
const CHUNK_PATHING := 0x20000008
const CHUNK_SHORE := 0x20000010  # "ROHS": shoreline polylines (MAP.md "Water")
const TERRAIN_MAGIC := 0x87821134
const TILE := 32
const VERSION := 61  # 61: a clip's track leads with the value at the segment's own start, never a key from an earlier segment (a prop's bone with no key in the segment gets no track: the idle of a building left walls and roof in the collapse pose, L3; characters keep the old lead); 60: env water colours in R, G, B, A order (stored B, G, R, A) and their params [+5, f0-f8], sky layer_params [cloud speed, cloud speed, sun half-width] (ENV-1b); 59: terrain.json texture_surfaces (terrain tag 0x05: a surface code per terrain texture; footsteps by surface, AUDIO.md); 58: a clip-less model's idle is its first own segment that moves (animated props whose first segment is a still pose now animate; ID-1); 57: skinned meshes carry bones4 (each vertex's 1-3 group bones, equal weights; SK-4); 56: skills.json area, sacrifice, causes, purpose, special, weapons, raw_bits (skill table fields, RULES.md batch 3, ST-2); 55: human clip "cast" (363540b9: arms raised, then drawn in; optional, exact hash only, CA-1) and "getup" (315a0638: lying to standing, KD-2); 54: human clip "knockdown" (32fc5eaa, else 32fc5ea3: a fall and get-up; optional, exact hash only, KD-1); 53: human emote clips "kneel" (89873bbc) and "cheer" (9123dc88), optional, exact hash only (E-3); 52: models/*.bin sub-mesh header 24 bytes (+ solid index count: triangles with no drawn texel sorted last, left out of collision) (merged after 51); 51: human clip "sit" (8988b077, a seated loop from 0xFA8-referenced files; optional, M-3) (merged after 50); 50: skills.json bonus0, bonus15, args (skill description numbers, TT-2); 49: every prop emitter layout whose block counts add up (blocks own records in file order; record kinds 0, 1, 3); 48: particle emitters on props (props.json models[].emitters: flames, glows); 47: blend-mode-2 (effect) surfaces drawn additive (models/*.bin u32 blend, chars meshes blend); 46: model() starts at the first sub-model header whose chain is clean (216069, 10927 keep their last piece); 45: prop models whose sub-model chain has an undecoded block between (rescan), list textures not counted as skipped models; 44: terrain textures keep their own format/size (terrain.json texture_formats); 43: CACHE/text_blocks.json names_unreadable: listed rows whose skill names fail the name check (N-1b); 42: animated props (moving FA1 segment: chars/prop_<id>.json, props.json models[].anim); 41: CACHE/text_blocks.json, later text blocks skill names point into, derived from a neighbour and checked (skill names) (N-1, merged after 40); 40: terrain.json texture_ids (footstep surfaces); 38: every sky-layer and water record (meta.env.sky_texs, water_texs (slice 6, merged after 37); 37: animation events per clip (chars/*.json clips.<clip>.events) and the first footstep bank pair (footsteps); 35: sound bank parameters and scripts (terrain.json audio.params, audio/sfx.json); 34: the map's water (env tag 6: texture, du/dv map, colours; meta.env.water_tex); 33: the map's sky textures (env tag 5: panorama, cloud bands, sun; meta.env.sky_tex); 31: prop lightmaps (blend-mode-6 slot on its own UV set, models/*.bin uv2 + tex2); 30: baked terrain light (shade.u8, terrain tag 0x09); 29: environment volumes (per-region fog and sky, meta.env); 27: whole-body models (creatures, NPC bodies) skip the UV-253 reflection slot; 26: a material's base texture skips environment-UV (253+) slots; 25: skills.json combo, combo_req, weapon_req, target, adrenaline (systems); 24: models.json stalker/bear/foe17279 from geometry+animation pairs; 23: environment (fog, sky) per map; 22: later text blocks (text_blocks.json); 21: hair styles (heads_<p>.json hair_<sex>); 20: skin texture on body models' empty 2nd texture; 19: clips from 0xFA8-referenced animation files; 18: professions 7-10; 17: water level per map; 16: text only from the 28 per-language blocks; 15: icons for every profession's skills; 14: every profession's body + heads, skill name blocks; 13: attributes.json from the client exe; 12: maps.json from the client exe; 11: skill icons (DXTL); 10: text in every language; 9: skills.json from the client exe; bump when the cache format or content grows; an older cache converts again (main.gd)
# Cache stamps (PF-2). Each part of the cache has its own number in PARTS; its stamp is "VERSION.part" (CACHE/version.txt
# for the cache-wide parts, terrain.json map_stamp for each map). Bump rule: a change to one part's output bumps that
# part's number only, and only that part converts again on the next start (map: each map again on its next visit); text
# also reruns when skills, maps or attributes do (it converts the text blocks their tables name). Bump VERSION itself
# (everything converts again) for a change to code the parts share (archive reading, texture decode, model or animation
# parsing: a map's animated props use the character code) or when unsure. Note each bump in the PARTS comment. To see
# which parts a change touched (and to prove "byte-identical"): convert into two caches, before and after, then
# `python3 tools/cachediff.py <before> <after>` lists the parts that differ (CD-2).
const PARTS := {map = 12, skills = 12, maps = 2, attributes = 1, text = 1}  # skills 12: skills.json campaign is the record's +8 (GWCA Skill.h; +4 was the unknown h0004) and first_release = h0004 == 1 (the pool filter, spec); map 12: terrain.json keeps the bounds, heights, water and water_bodies; the texture, prop, audio and env data and the model, sound and texture files are no longer written (the converter keeps the tables and the map's pathing and terrain); skills 11: skills.json keeps `effects` (slot -> file id, numbers) and no longer carries icon_tex; the character part is gone (body size is the body_sizes.json row); 1: as of VERSION 60; maps 2: record start moved to the client's (party_max was the next map's) + region, type, flags, levels (MECHANICS §5); character 16: the strafe_left, strafe_right and back rows st_<key> (anim_rules.json state_families); map 11: the loop guard also checks a bone's turn, by angle (a rotation-only collapse no longer loops); map 10: an animated prop loops only a segment that comes back (OM-1: no more falling roofs); skills 10: effect models/*.bin headers 28 bytes too (GL-2); map 9: terrain.json water_bodies (water planes at every shoreline level); map 8: models/*.bin header 28 bytes (+ env layer texture, GL-2); map 7: env ambient colours (tag 1) and each volume's ambient index; map 6, character 12: model LODs (LD-2); map 6 also: a cut-out surface whose texture keeps no texel at all (light shafts drawn as blend 0) is written as blend 3, an overlay drawn alpha-blended (SH-1); skills 9: effect models/*.bin carry the LD-2 LOD count (0) too; map 5: env sun (tag 3 alpha B), fog i32 pair kept for later (LOOK-B2/B6); skills 8: effect table found by shape (the 10-27 client update moved it); skills 5: act1, act2 (the skill's animation-family ids, +0x50/+0x54); character 11: per-skill cast clips act_<key> and the idle / run rows st_<key> (anim_map.gd; state family ids corrected); map 4: paths.mesh trapezoid neighbours, portals (PATH-PLAN B1); character 10: only the armor pieces armor_look.gd shows are converted (per slot the last of its columns, headgear the first 8); 9: head pieces from columns 19 and 17; 8: body meshes carry their piece index and chars/*.json slots (the slot each piece fills), per-profession armor parts chars/armor_<item>_<m|f>.json + chars/armor_<p>.json (AM-1); 7: chars/*.json cues + cue_banks, the body's footstep cue table (0xFA1 tail) with its sound banks (B17); 6: player attack clips named attack_<letter> per anim_rules.json attack_rows (B16); map 3: the CV-3 rigs write in _char no longer fails on the map path (props: 62 errors gone, 62 animated props as before CV-3); map 2: env wind, sun_elevation (SD-1); character 2: human emote clips wave, bow, laugh, dance (E-4);  skills 2: exhaustion + overcast (EX-1); 3: elite (EL-2); 4: desc_text (TX-1); character 3: chars/*.json cylinder (0xFA1 body radius, height; PJ-1b); 4: chars/rigs.json hand bones (CV-3, COMBAT-VISUALS 2b); 5: the bow is no longer baked into bodies, chars/weapon_bow.json instead (CV-3); character 14: chars/weapon_<type>.json for every weapon_grips.json item_type (the client item table's first model of the type, CV-2c); character 13: wave is the one-hand clip 30033239 (E-4b; the clip tables are opengw-core/clips.json); character 15: every record of the type, chars/weapon_<type>_<k>.json + weapon_models.json (R1a)
const CACHE_PARTS := ["skills", "maps", "attributes", "text"]  # the cache-wide parts, in convert order
const PART_DEPS := {text = ["skills", "maps", "attributes"]}


static func part_stamp(part: String) -> String:
	return "%d.%d" % [VERSION, PARTS[part]]


static func stale_parts(cache: String) -> Array:
	## The cache-wide parts whose stamp in CACHE/version.txt isn't this converter's, in convert order (text with a part it
	## depends on). An older cache's version.txt (one number) or none: all of them.
	var path := cache.path_join("version.txt")
	var st = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var out := CACHE_PARTS.filter(func(p): return not (st is Dictionary and st.get(p) == part_stamp(p)))
	for p in PART_DEPS:
		if p not in out and PART_DEPS[p].any(func(d): return d in out):
			out.append(p)
	return CACHE_PARTS.filter(func(p): return p in out)


static func stamp_part(cache: String, part: String) -> void:
	## Mark one cache-wide part current (after it converted).
	var path := cache.path_join("version.txt")
	var st = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not st is Dictionary:
		st = {}
	st[part] = part_stamp(part)
	_write(path, JSON.stringify(st).to_utf8_buffer())


static func map_current(map_dir: String) -> bool:
	## A map's cache is current when its terrain.json carries this converter's map stamp (per map: other maps keep an
	## older cache until visited).
	if not FileAccess.file_exists(map_dir.path_join("terrain.json")):
		return false  # not converted yet
	var meta = JSON.parse_string(FileAccess.get_file_as_string(map_dir.path_join("terrain.json")))
	return meta is Dictionary and meta.get("map_stamp") == part_stamp("map")

var arcs: Array = []  # the folder's archives, .dat first (archive.gd find)
var game_dir := ""  # the user's game install (read-only)
var exe_path := ""  # its client .exe (archive.gd find_exe): it holds the skill, attribute and map tables (MECHANICS.md)
var progress := 0.0  # 0..1 over map + character, for the first-run bar (read from the main thread)
var step := ""  # what is being converted now
var cancel := false  # set from the main thread to stop early (quitting mid-conversion)


static func open(game_dir: String):
	var c = load("res://convert.gd").new()
	c.game_dir = game_dir
	c.exe_path = Dat.find_exe(game_dir)
	for p in Dat.find(game_dir):
		var a = Dat.open(p)
		if a:
			c.arcs.append(a)
	return c


func has_file(fid: int) -> bool:
	return arcs.any(func(a): return a.has(fid))


var perf := {}  # ms per part of a conversion (setup.gd prints it): read, decode texture, parse model


func _took(part: String, t0: int) -> void:
	perf[part] = perf.get(part, 0) + Time.get_ticks_msec() - t0


var _memo = null  # file id -> bytes, set by the caller for code that reads files one by one (_prefetch fills it), else null


func read(fid: int) -> PackedByteArray:
	if _memo != null and _memo.has(fid):
		return _memo[fid]
	var t0 := Time.get_ticks_msec()
	for a in arcs:
		if a.has(fid):
			var d: PackedByteArray = a.read(fid)
			_took("read", t0)
			if _memo != null:
				_memo[fid] = d
			return d
	return PackedByteArray()


func _raw(fid: int) -> PackedByteArray:
	## read for worker threads: no memo, no perf (archive.gd locks its file; decompression runs in parallel).
	for a in arcs:
		if a.has(fid):
			return a.read(fid)
	return PackedByteArray()


func _prefetch(fids: Array) -> void:
	## Read fids on worker threads into the memo (set by the caller), for code that then reads them one by one.
	var got := []
	got.resize(fids.size())
	_each(fids.size(), func(k: int) -> void: got[k] = _raw(fids[k]))
	for k in fids.size():
		_memo[fids[k]] = got[k]


static func _each(n: int, fn: Callable) -> void:
	## fn(k) for k in n on worker threads, then wait. The map's files read and decode independently; results go
	## into pre-sized arrays and are written out in order afterwards, so the output is the same as one by one.
	## ponytail: 4 threads; more gained nothing in a 3-map bench (they contend).
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(fn, n, 4))


func read_stream_with(fid: int, chunk: int) -> PackedByteArray:
	## The first stream of the file that holds chunk (models keep geometry in a later stream sometimes).
	for a in arcs:
		if a.has(fid):
			for i in a.chain(fid):
				var d: PackedByteArray = a.read_index(i)
				if chunks(d).has(chunk):
					return d
			return PackedByteArray()
	return PackedByteArray()


static func chunks(data: PackedByteArray) -> Dictionary:
	## ffna: "ffna", u8 type, then {u32 id, u32 size, data}.
	var out := {}
	var off := 5
	if data.size() < 5 or data.slice(0, 4).get_string_from_ascii() != "ffna":
		return out
	while off + 8 <= data.size():
		var size := data.decode_u32(off + 4)
		out[data.decode_u32(off)] = data.slice(off + 8, off + 8 + size)
		off += 8 + size
	return out


static func file_refs(body: PackedByteArray, off: int, n: int) -> Array:
	var out := []
	for k in n:
		out.append(body.decode_u16(off + 6 * k) - 0xFF00FF + body.decode_u16(off + 6 * k + 2) * 0xFF00)
	return out


static func _write(path: String, data: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(data)


# -------------------------------------------------------------------- map ----

static func _untile(values: PackedByteArray, es: int, width: int, height: int) -> PackedByteArray:
	## TILE x TILE blocks, blocks row-major, values row-major inside a block; es = bytes per value.
	var out := PackedByteArray()
	out.resize(es * width * height)
	var tiles_x := width / TILE
	var run := TILE * es
	for i in values.size() / run:
		var tile := i / TILE
		var dst := ((tile / tiles_x * TILE + i % TILE) * width + tile % tiles_x * TILE) * es
		for k in run:
			out[dst + k] = values[i * run + k]
	return out


static func _paths(p: PackedByteArray) -> PackedByteArray:
	## Walkable trapezoids from the pathing chunk (MAP.md, "Pathing"), all planes, 6 x f32 each; empty if off.
	var o := 12  # u32 signature, version, ?; then {u8 tag, u32 size, data}, plane list in tag 8
	while o < p.size() and p[o] != 8:
		o += 5 + p.decode_u32(o + 1)
	if o >= p.size():
		return PackedByteArray()
	var q := o + 9
	var out := PackedByteArray()
	for _k in p.decode_u32(o + 5):
		var n11 := p.decode_u32(q + 5)
		var n_traps := p.decode_u32(q + 13)  # tag 0: 8 x u32 counts
		q += 37
		q += 5 + 8 * n11  # tag 11: its size field doesn't match; 8 bytes per count does
		q += 5 + p.decode_u32(q + 1)  # tag 1
		for i in n_traps:  # tag 2: 44-byte trapezoids, the shape is at +20
			out.append_array(p.slice(q + 5 + 44 * i + 20, q + 5 + 44 * i + 44))
		q += 5 + 44 * n_traps
		for _t in 6:  # tags 3, 4, 5, 6, 10, 9
			q += 5 + p.decode_u32(q + 1)
	if q != o + 5 + p.decode_u32(o + 1):
		return PackedByteArray()
	return out


static func _paths_mesh(p: PackedByteArray) -> PackedByteArray:
	## paths.mesh (MAP.md, "Pathing"): per plane the trapezoid records (44 bytes as on disk), portals (9 bytes) and the
	## trapezoid-index list (u32); empty if the walk or a size doesn't match.
	var o := 12
	while o < p.size() and p[o] != 8:
		o += 5 + p.decode_u32(o + 1)
	if o >= p.size():
		return PackedByteArray()
	var q := o + 9
	var n_planes := p.decode_u32(o + 5)
	var head := PackedByteArray()
	head.resize(4 + 12 * n_planes)
	head.encode_u32(0, n_planes)
	var body := PackedByteArray()
	for k in n_planes:
		var n_traps := p.decode_u32(q + 13)  # tag 0: 8 x u32 counts, [6] portals, [7] index list
		var n_portals := p.decode_u32(q + 29)
		var n_list := p.decode_u32(q + 33)
		head.encode_u32(4 + 12 * k, n_traps)
		head.encode_u32(8 + 12 * k, n_portals)
		head.encode_u32(12 + 12 * k, n_list)
		var n11 := p.decode_u32(q + 5)
		q += 37 + 5 + 8 * n11  # tag 11
		q += 5 + p.decode_u32(q + 1)  # tag 1
		body.append_array(p.slice(q + 5, q + 5 + 44 * n_traps))
		q += 5 + 44 * n_traps
		for _t in 4:  # tags 3, 4, 5, 6
			q += 5 + p.decode_u32(q + 1)
		if p[q] != 10 or p.decode_u32(q + 1) != 4 * n_list:
			return PackedByteArray()
		var list := p.slice(q + 5, q + 5 + 4 * n_list)
		q += 5 + 4 * n_list
		if p[q] != 9 or p.decode_u32(q + 1) != 9 * n_portals:
			return PackedByteArray()
		body.append_array(p.slice(q + 5, q + 5 + 9 * n_portals))
		body.append_array(list)
		q += 5 + 9 * n_portals
	if q != o + 5 + p.decode_u32(o + 1):
		return PackedByteArray()
	return head + body


const WATER_NEAR_MAIN := 100.0  # a shoreline this close to the main level is the main water (a second plane doubled the tint)
const WATER_SAME_BODY := 60.0  # shorelines this close in level, with touching boxes, are one body of water (GUESSES.md)


static func _shores(sh: PackedByteArray, h: PackedFloat32Array, w: int, rows: int, b: Dictionary) -> Array:
	## Shore chunk (MAP.md "Water"): "ROHS", u32 3, then records {u32 ?, u32 0, f32 ×3, u32 n, n × (f32 x, f32 y)}.
	## -> per record [level, min x, min y, max x, max y]: the level is the median terrain height (game units, +down)
	## along the shoreline (where land meets water).
	var out := []
	if sh.size() < 12 or sh.slice(0, 4).get_string_from_ascii() != "ROHS":
		return out
	var p := 8
	while p + 24 <= sh.size():
		var n := sh.decode_u32(p + 20)
		if n == 0 or n > 5000 or p + 24 + n * 8 > sh.size():
			break
		var hs := []
		var box := [INF, INF, -INF, -INF]
		for k in n:
			var x := sh.decode_float(p + 24 + k * 8)
			var y := sh.decode_float(p + 28 + k * 8)
			box = [minf(box[0], x), minf(box[1], y), maxf(box[2], x), maxf(box[3], y)]
			var c := clampi(int((x - b.min_x) / 96.0), 0, w - 1)
			var r := clampi(int((b.max_y - y) / 96.0), 0, rows - 1)
			hs.append(h[r * w + c])
		hs.sort()
		out.append([hs[hs.size() / 2]] + box)
		p += 24 + n * 8
	return out


static func _water(shores: Array):
	## The map's main water level: the median over shorelines; null without shorelines.
	if shores.is_empty():
		return null
	var levels := shores.map(func(s): return s[0])
	levels.sort()
	return levels[levels.size() / 2]


static func _water_bodies(shores: Array, main) -> Array:
	## Water off the main level (raised lakes, pools, river steps): shorelines within WATER_SAME_BODY of each other's
	## level whose boxes touch merge into one body [level, min x, min y, max x, max y]; shorelines within WATER_NEAR_MAIN
	## of the main level are left out.
	var bodies := []
	for s in shores:
		if main != null and absf(s[0] - main) < WATER_NEAR_MAIN:
			continue
		var into = null
		for body in bodies:
			if absf(body[0] - s[0]) < WATER_SAME_BODY and s[1] <= body[3] and s[3] >= body[1] and s[2] <= body[4] and s[4] >= body[2]:
				into = body
				break
		if into == null:
			bodies.append(s.duplicate())
		else:
			into[1] = minf(into[1], s[1])
			into[2] = minf(into[2], s[2])
			into[3] = maxf(into[3], s[3])
			into[4] = maxf(into[4], s[4])
	return bodies


func convert_map(file_id: int, cache: String) -> String:
	## CACHE/maps/<file_id>/: terrain.f32, paths.f32, paths.mesh, terrain.json.
	for a in arcs:
		if not a.has(file_id):
			continue
		var c := {}
		var index := -1
		for i in a.chain(file_id):
			c = chunks(a.read_index(i))
			if c.has(CHUNK_TERRAIN):
				index = i
				break
		if index < 0:
			print("opengw data: %s: no terrain stream for map file %d; trying the next archive" % [a.path, file_id])
			continue
		var out_dir := cache.path_join("maps/%d" % file_id)
		step = "walkable areas"
		progress = 0.02
		var paths := _paths(c[CHUNK_PATHING])
		if paths.is_empty():
			return "pathing chunk didn't parse (MAP.md, Pathing)"
		_write(out_dir.path_join("paths.f32"), paths)
		var mesh := _paths_mesh(c[CHUNK_PATHING])
		if mesh.is_empty():
			print("opengw data: map file %d: pathing mesh didn't parse; paths.mesh not written (MAP.md, Pathing)" % file_id)
		else:
			_write(out_dir.path_join("paths.mesh"), mesh)
		var info: PackedByteArray = c[CHUNK_MAP_INFO]
		var b := {min_x = info.decode_float(5), min_y = info.decode_float(9), max_x = info.decode_float(13),
			max_y = info.decode_float(17)}
		var t: PackedByteArray = c[CHUNK_TERRAIN]
		if t.decode_u32(0) != TERRAIN_MAGIC:
			return "terrain magic %x" % t.decode_u32(0)
		var recs := {}
		var p := 8  # u32 magic, u32 version, then (u8 tag, u32 len, payload) until tag 0xFF
		while p < t.size() and t[p] != 0xFF:
			var n := t.decode_u32(p + 1)
			recs[t[p]] = t.slice(p + 5, p + 5 + n)
			p += 5 + n
		var width: int = recs[0].decode_u32(0)
		var height: int = recs[0].decode_u32(4)
		if width % TILE or height % TILE or recs[1].size() != 4 * width * height:
			return "unexpected terrain grid %dx%d" % [width, height]
		var grid := _untile(recs[1], 4, width, height)
		_write(out_dir.path_join("terrain.f32"), grid)
		var h := grid.to_float32_array()
		var lo := INF
		var hi := -INF
		for v in h:
			lo = minf(lo, v)
			hi = maxf(hi, v)
		var meta := {
			file_id = file_id, cache_version = VERSION, map_stamp = part_stamp("map"), width = width, height = height,
			spacing_x = (b.max_x - b.min_x) / width, spacing_y = (b.max_y - b.min_y) / height,
			bounds = b, height_min = lo, height_max = hi,
			height_axis = "+down (game units); negate for up",
			terrain_version = t.decode_u32(4),
			source = {archive = a.path.get_file(), mft_index = index, stream = a.entries[index][3],
				crc = "%08x" % a.entries[index][5]},
			converted = Time.get_datetime_string_from_system(),
		}
		var shores := _shores(c.get(CHUNK_SHORE, PackedByteArray()), h, width, height, b)
		meta.water = _water(shores)
		meta.water_bodies = _water_bodies(shores, meta.water)
		if cancel:
			return "cancelled"  # no terrain.json: the cache stays incomplete and converts again next start
		_write(out_dir.path_join("terrain.json"), JSON.stringify(meta, "  ", false, true).to_utf8_buffer())
		return ""
	return "no usable terrain for map file %d" % file_id


static func text_block(b: PackedByteArray) -> Array:
	## A game text file (TEXT.md): 1024 records {u16 size, u16 ?, u16 flags, data[size - 6]}. Plain records
	## (flags 0x10) are UTF-16 strings; any other record is left null (encrypted: not read, see TEXT.md).
	var out := []
	var o := 0
	while o + 6 <= b.size() and out.size() < 1024:
		var size := b.decode_u16(o)
		if size < 6 or o + size > b.size():
			return []
		out.append(_utf16(b, o + 6, o + size) if b.decode_u16(o + 4) == 0x10 else null)
		o += size
	return out if out.size() == 1024 else []


static func _utf16(b: PackedByteArray, from: int, to: int):
	## UTF-16LE -> String, or null if it holds an unpaired surrogate (some plain records do; Godot's own decoder
	## crashed on them: "double free or corruption" in a worker thread).
	var s := ""
	var i := from
	while i + 1 < to:
		var u := b.decode_u16(i)
		i += 2
		if u >= 0xD800 and u < 0xDC00 and i + 1 < to and b.decode_u16(i) >= 0xDC00 and b.decode_u16(i) < 0xE000:
			u = 0x10000 + ((u - 0xD800) << 10) + (b.decode_u16(i) - 0xDC00)
			i += 2
		elif u >= 0xD800 and u < 0xE000:
			return null
		s += String.chr(u)
	return s


func convert_text(cache: String) -> String:
	## CACHE/text/<file id>.json: the plain strings of every text file text_ids.json links to (names our ids use).
	step = "text"
	var fids := {}
	var links: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/text_ids.json"))
	var english := {}  # English text file ids to convert: text_ids.json links + blocks the client exe tables name
	for cat in links:
		for id in links[cat]:
			english[int(links[cat][id][0])] = true
	var attrs = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("attributes.json")))
	for a in (attrs.values() if attrs is Dictionary else []):  # attribute + profession names (one block)
		if int(a.name_text) / 1024 < Content.TEXT_BLOCKS:
			english[Content.TEXT_BASE + int(a.name_text) / 1024] = true
	var maps = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("maps.json")))
	for m in (maps.values() if maps is Dictionary else []):  # every map's name (world map labels)
		if int(m.name_text) > 0 and int(m.name_text) / 1024 < Content.TEXT_BLOCKS:  # later blocks: file unknown
			english[Content.TEXT_BASE + int(m.name_text) / 1024] = true
	var skills = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("skills.json")))
	for k in (skills.values() if skills is Dictionary else []):  # skill names of the 6 campaign 1 professions (first release)
		if int(k.profession) in range(1, 11) and (k.get("first_release", false) or int(k.profession) > 6) and int(k.name_text) / 1024 < Content.TEXT_BLOCKS:
			english[Content.TEXT_BASE + int(k.name_text) / 1024] = true
	for row in Content.data("text_blocks").values():  # later blocks (TEXT.md §3b): their listed files as they are
		for f in row:
			if f != null and has_file(int(f)):
				fids[int(f)] = true
	var at := {}  # later blocks skill names point into: block -> record indexes
	for k in (skills.values() if skills is Dictionary else []):
		var kb := int(k.name_text) / 1024
		if kb >= Content.TEXT_BLOCKS:
			if not at.has(kb):
				at[kb] = []
			at[kb].append(int(k.name_text) % 1024)
	var wanted := at.keys().filter(func(kb): return not Content.data("text_blocks").has(str(kb)))
	var base := _foreign_share(text_block(read(Content.TEXT_BASE + 2)), range(1024))  # language 0's own script mix
	var derived := {}  # CACHE/text_blocks.json: blocks whose neighbour's file (Content.derived_block_file) reads as names
	for kb in wanted:  # ... in language 0's script mix; one-sided only from a neighbour that reads as names itself
		var d := Content.derived_block_file(kb)
		var df: int = d[0]
		if df < 0 or not has_file(df):
			continue
		var blk := text_block(read(df))
		var nb: int = d[1]
		if nb >= 0 and not _reads_as_names(text_block(read(int(Content.data("text_blocks")[str(nb)][0]))), at.get(nb, [])):
			continue
		if _reads_as_names(blk, at[kb]) and _foreign_share(blk, at[kb]) <= base + 0.15:
			var row := [df]
			row.resize(Content.TEXT_LANGS)
			derived[str(kb)] = row  # English only: other languages fall back to it (Content.text_id)
			fids[df] = true
	var unreadable := []  # listed blocks (text_blocks.json) whose skill-name records fail the same checks: drifted rows
	for kb in at:
		var row = Content.data("text_blocks").get(str(kb))
		if row != null and has_file(int(row[0])):
			var cb := text_block(read(int(row[0])))
			if not _reads_as_names(cb, at[kb]) or _foreign_share(cb, at[kb]) > base + 0.15:
				unreadable.append(kb)
	derived["names_unreadable"] = unreadable  # Content.skill_name: 'Skill <id>' for names in these blocks
	_write(cache.path_join("text_blocks.json"), JSON.stringify(derived).to_utf8_buffer())
	print("opengw data: text: later blocks from a neighbour, read as names: %s of %d skill-name blocks not in text_blocks.json; listed blocks whose skill names don't read as names: %s" % [
		derived.keys().filter(func(k): return k != "names_unreadable"), wanted.size(), unreadable])
	for f in english:
		var b: int = f - Content.TEXT_BASE
		for l in (Content.TEXT_LANGS if b >= 0 and b < Content.TEXT_BLOCKS else 1):  # every language of the block
			if has_file(f + Content.TEXT_BLOCKS * l):
				fids[f + Content.TEXT_BLOCKS * l] = true
	_memo = {}
	_prefetch(fids.keys())
	for fid in fids:
		var block := text_block(read(fid))
		if block.is_empty():
			_memo = null
			return "text file %d didn't parse (TEXT.md)" % fid
		_write(cache.path_join("text/%d.json" % fid), JSON.stringify(block).to_utf8_buffer())
	_memo = null
	print("opengw data: text: %d file(s) of plain strings from the user's game files" % fids.size())
	return ""


static func _foreign_share(block: Array, idx) -> float:
	## Share of the plain records at idx with a character past ASCII: language 0's own base file sets the expected mix.
	var seen := 0
	var foreign := 0
	for i in idx:
		var t = block[i] if i < block.size() else null
		if t == null or String(t) == "":
			continue
		seen += 1
		for c in String(t):
			if c.unicode_at(0) > 127:
				foreign += 1
				break
	return float(foreign) / seen if seen else 0.0


static func _reads_as_names(block: Array, idx: Array) -> bool:
	## 80 %+ of the plain records at idx are clean short names (Content.name_like, no private-use, replacement or
	## control characters): any language passes; a file of other text, or of plain-flagged noise, doesn't.
	var seen := 0
	var good := 0
	for i in idx:
		var t = block[i] if i < block.size() else null
		if t == null:
			continue  # encrypted: absent, no evidence either way
		seen += 1
		var clean := Content.name_like(t)
		for c in String(t):
			var u := c.unicode_at(0)
			if u < 32 or (u >= 0xE000 and u <= 0xF8FF) or u == 0xFFFD:
				clean = false
				break
		good += int(clean)
	return seen > 0 and good >= 0.8 * seen


const SKILL_SIZE := 164  # bytes per skill record in the client exe (MECHANICS.md)
# ST-2: bit fields of a skill record (RULES.md "Skill table fields"): [offset, skills.json key, {bit: name}].
# +24 and +28 are both conditions the skill causes (same bit order); +32 what it is for; +16 special flags; +36 the
# weapons an attack skill needs (bit 2 undecoded).
const SKILL_BITS := [
	[24, "causes", {0: "bleeding", 1: "blind", 2: "burning", 3: "crippled", 4: "deep_wound", 5: "disease", 6: "slow",
		7: "knockdown", 8: "poison", 9: "dazed", 10: "weakness", 11: "cold"}],
	[24, "purpose", {12: "protect_ally"}],  # +24 bit 12 is not a condition: its skills heal, protect or cleanse an ally
	[28, "causes", {0: "bleeding", 4: "deep_wound", 7: "knockdown", 10: "weakness"}],
	[32, "purpose", {0: "interrupt", 1: "heal", 2: "heal", 3: "resurrect", 7: "block", 8: "energy", 9: "damage",
		11: "remove_hex", 12: "remove_condition", 13: "remove_enchantment"}],
	[16, "special", {0: "exhaustion", 1: "touch", 2: "elite", 11: "resurrection", 15: "offhand", 18: "corpse"}],  # EX-1: bit 0 exhaustion; EL-2: bit 2 elite
	[36, "weapons", {0: "axe", 1: "bow", 3: "daggers", 4: "hammer", 5: "scythe", 6: "spear", 7: "sword"}],  # = weapon_req
]


static func skill_table(exe: PackedByteArray) -> int:
	## File offset of the client exe's skill table: records of SKILL_SIZE bytes whose first u32 is the skill id, 0, 1, 2 ...
	## Found by that shape (no fixed offset, so a client update doesn't break it). -1 if not found.
	for i in range(SKILL_SIZE * 3, exe.size() - SKILL_SIZE * 2, 4):
		if exe.decode_u32(i) == 3 and exe.decode_u32(i - SKILL_SIZE) == 2 and exe.decode_u32(i + SKILL_SIZE) == 4 \
				and exe.decode_u32(i - SKILL_SIZE * 2) == 1 and exe.decode_u32(i - SKILL_SIZE * 3) == 0:
			return i - SKILL_SIZE * 3
	return -1


static func _presearing_ids() -> Array:
	## The pre-war skills (presearing.gd POOL: every profession's pool, each id once).
	var ids := []
	for pool in preload("res://presearing.gd").POOL.values():
		for id in pool:
			if not id in ids:
				ids.append(id)
	return ids


## GFX-C1: the skill record's six effect ids (RQ-GFX-R2) index a table of 2077 rows of 16 bytes; row +4 is the archive file id of the model
## (+8 gated, ignored); skills.json keeps the file ids (numbers only; which slot a skill has decides how it travels). 2077 (0x81D) = no effect.
const EFFECT_ROWS := 2077
const EFFECT_NONE := 0x81D
const EFFECT_SLOTS := {"caster_overhead": 0x74, "caster_body": 0x78, "target_body": 0x7C, "target_overhead": 0x80, "projectile_1": 0x84, "projectile_2": 0x88}


static func effect_files(exe: PackedByteArray) -> Dictionary:
	## GFX-C1: effect id -> the archive file id of its model, from the client exe's effect table, found by its shape like
	## skill_table() (no fixed address: the 10-27 client update moved it): EFFECT_ROWS rows of 16 bytes numbered 0 .. 2076 by
	## their first u32, except one stray no-effect row (id 0x81D, no file). {} when the exe has no such table.
	for t in range(0, exe.size() - EFFECT_ROWS * 16, 4):
		if exe.decode_u32(t) != 0 or exe.decode_u32(t + 16) != 1 or exe.decode_u32(t + 32) != 2:
			continue
		var out := {}
		var ok := true
		for i in EFFECT_ROWS:
			var id := exe.decode_u32(t + i * 16)
			var fid := exe.decode_u32(t + i * 16 + 4)
			if id != i and not (id == EFFECT_NONE and fid == 0):
				ok = false
				break
			if id == i and fid != 0:
				out[i] = fid
		if ok:
			return out
	return {}


func convert_skills(cache: String) -> String:
	## CACHE/skills.json: numbers read from the client exe skill table (MECHANICS.md), {skill id: {field: value}}.
	step = "skills"
	var exe := FileAccess.get_file_as_bytes(exe_path)
	var base := skill_table(exe)
	var files := effect_files(exe)  # GFX-C1: effect id -> model file id, for the slots below
	if base < 0:  # no .exe (only the archives were given) or an unknown client: opengw-core's numbers stay in use
		print("opengw data: skills: no skill table in %s (missing .exe?); using opengw-core's numbers" % exe_path)
		_write(cache.path_join("skills.json"), "{}".to_utf8_buffer())
		return ""
	var out := {}
	var n := 0
	while base + (n + 1) * SKILL_SIZE <= exe.size() and exe.decode_u32(base + n * SKILL_SIZE) == n:
		var o := base + n * SKILL_SIZE
		out[str(n)] = {campaign = exe.decode_u32(o + 8), first_release = exe.decode_u32(o + 4) == 1, type = exe.decode_u32(o + 12), profession = exe[o + 40],
			attribute = exe[o + 41], energy = exe[o + 53], activation = exe.decode_float(o + 60),
			aftercast = exe.decode_float(o + 64), duration0 = exe.decode_u32(o + 68), duration15 = exe.decode_u32(o + 72),
			recharge = exe.decode_u32(o + 76), scale0 = exe.decode_u32(o + 92), scale15 = exe.decode_u32(o + 96),
			icon = exe.decode_u32(o + 140), name_text = exe.decode_u32(o + 152), desc_text = exe.decode_u32(o + 160),  # TX-1: its own description id (90 records aren't name + 1)
			combo = exe[o + 48], combo_req = exe.decode_u32(o + 20), weapon_req = exe.decode_u32(o + 36),
			target = exe[o + 49], adrenaline = exe.decode_u32(o + 56),  # MECHANICS.md §1 (systems: attack chains, weapons)
			bonus0 = exe.decode_u32(o + 100), bonus15 = exe.decode_u32(o + 104), args = exe.decode_u32(o + 88),  # TT-2: description numbers
			area = exe.decode_float(o + 108), sacrifice = exe[o + 54], act1 = exe.decode_u32(o + 80), act2 = exe.decode_u32(o + 84)}  # ST-2 (RULES.md "Skill table fields"):
		# area 156 adjacent, 240 nearby, 312 in the area, 1000 earshot; sacrifice: percent of maximum health (0 = none)
		var r: Dictionary = out[str(n)]
		var left := {}  # offset -> bits no name took: raw_bits.<offset>, only when any is set
		for f in SKILL_BITS:
			var v := exe.decode_u32(o + int(f[0]))
			var names: Array = r.get(f[1], [])
			for b in f[2]:
				if v & (1 << int(b)) and not f[2][b] in names:
					names.append(f[2][b])
			r[f[1]] = names
			left[f[0]] = left.get(f[0], v) & ~f[2].keys().reduce(func(a, b): return a | (1 << int(b)), 0)
		r.overcast = exe[o + 52] if "exhaustion" in r.special else 0  # EX-1 (RULES.md): byte 52 is its overcast (5 or 10)
		r.raw_bits = {}
		for k in left:
			if left[k]:
				r.raw_bits[str(k)] = left[k]
		var effs := {}  # GFX-C1: the six model file ids (slot -> file id), none where the slot is EFFECT_NONE or has no file
		for slot in EFFECT_SLOTS:
			var e := exe.decode_u32(o + int(EFFECT_SLOTS[slot]))
			if e != EFFECT_NONE and e < EFFECT_ROWS and files.has(e):
				effs[slot] = files[e]
		if not effs.is_empty():
			r.effects = effs
		n += 1
	_write(cache.path_join("skills.json"), JSON.stringify(out).to_utf8_buffer())
	# check against opengw-core's numbers (QA): energy, activation, recharge per skill we use
	var same := 0
	var ours: Array = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/skills.json"))
	for s in ours:
		var r = out.get(str(int(s.id)))
		if r and r.energy == int(s.energy_cost if s.energy_cost != null else 0) \
				and absf(r.activation - float(s.activation_time if s.activation_time != null else 0)) < 0.001 \
				and r.recharge == int(s.recharge_time if s.recharge_time != null else 0):
			same += 1
		else:
			print("opengw data: skill %d differs from opengw-core: %s" % [int(s.id), r])
	print("opengw data: skills: %d read from the client exe at 0x%x; opengw-core energy/activation/recharge agree on %d of %d" % [
		n, base, same, ours.size()])
	return ""


const ATTR_SIZE := 20  # bytes per attribute record in the client exe (MECHANICS.md §6)


func convert_attributes(cache: String) -> String:
	## CACHE/attributes.json: per attribute id, {profession, name_text, desc_text, primary} from the client exe
	## attribute table, found by shape: u32 at +4 = the record index for 30+ records in a row (MECHANICS.md §6).
	step = "attributes"
	var exe := FileAccess.get_file_as_bytes(exe_path)
	var base := -1
	for i in range(0, exe.size() - ATTR_SIZE * 31, 4):
		if exe.decode_u32(i + 4) != 0 or exe.decode_u32(i + ATTR_SIZE + 4) != 1:
			continue
		var k := 2
		while k < 31 and exe.decode_u32(i + k * ATTR_SIZE + 4) == k and exe.decode_u32(i + k * ATTR_SIZE + 16) <= 1:
			k += 1
		if k == 31:
			base = i
			break
	var out := {}
	var n := 0
	while base >= 0 and base + (n + 1) * ATTR_SIZE <= exe.size() and exe.decode_u32(base + n * ATTR_SIZE + 4) == n:
		var o := base + n * ATTR_SIZE
		out[str(n)] = {profession = exe.decode_u32(o), name_text = exe.decode_u32(o + 8),
			desc_text = exe.decode_u32(o + 12), primary = exe.decode_u32(o + 16) == 1}
		n += 1
	_write(cache.path_join("attributes.json"), JSON.stringify(out).to_utf8_buffer())
	print("opengw data: attributes: %d from the client exe%s" % [n, "" if base >= 0 else " (no attribute table: missing .exe?)"])
	return ""


const MAP_SIZE := 124  # bytes per map record in the client exe (MECHANICS.md §5)
const MAP_NAME_AT := 0x74  # the record's name text id
const MAP_ANCHOR := [146, 10464, 148, 10478]  # two maps' name text ids that pin the table (numbers, MECHANICS.md)


func convert_maps(cache: String) -> String:
	## CACHE/maps.json: per game map id, numbers from the client exe map table: region, type, flags, max party, level range,
	## icon position, world-map rectangle, name/next text id (MECHANICS.md §5). Skipped like the skills without the client exe.
	step = "maps"
	var exe := FileAccess.get_file_as_bytes(exe_path)
	var base := -1
	for i in range(0, exe.size() - MAP_SIZE * 3, 4):
		if exe.decode_u32(i) == MAP_ANCHOR[1] and exe.decode_u32(i + (MAP_ANCHOR[2] - MAP_ANCHOR[0]) * MAP_SIZE) == MAP_ANCHOR[3]:
			base = i - MAP_NAME_AT - MAP_ANCHOR[0] * MAP_SIZE
			break
	var out := {}
	if base >= 0:
		var n := 0
		while base + (n + 1) * MAP_SIZE <= exe.size() and n < 2000:
			var o := base + n * MAP_SIZE
			var name := exe.decode_u32(o + MAP_NAME_AT)
			if n > MAP_ANCHOR[2] and (name == 0 or name > 0x1000000):  # past the end of the table
				break
			out[str(n)] = {name_text = name, next_text = exe.decode_u32(o + MAP_NAME_AT + 4), region = exe.decode_u32(o + 8),
				type = exe.decode_u32(o + 12), flags = exe.decode_u32(o + 16), party_max = exe.decode_u32(o + 28),
				levels = [exe.decode_u32(o + 48), exe.decode_u32(o + 52)], icon = [exe.decode_u32(o + 64), exe.decode_u32(o + 68)],
				rect = [exe.decode_u32(o + 72), exe.decode_u32(o + 76), exe.decode_u32(o + 80), exe.decode_u32(o + 84)]}
			n += 1
	_write(cache.path_join("maps.json"), JSON.stringify(out).to_utf8_buffer())
	print("opengw data: maps: %d map records from the client exe%s" % [out.size(), "" if base >= 0 else " (no map table: missing .exe?)"])
	return ""


static func model_key(m: Dictionary) -> String:
	## The key of a models.json entry: {model, anim (default: the model file)} or {items, female, anim, bow}.
	if m.has("items"):
		return "i%s_%d%s" % ["-".join(m["items"].map(func(x): return str(int(x)))), int(m.anim), "_bow" if m.get("bow") else ""]
	return "m%d_%d" % [int(m.model), int(m.get("anim", m.model))]
