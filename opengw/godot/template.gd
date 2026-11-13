extends RefCounted
## TM-1 (wiki "Skill template format"): the original's skill template string: Base64, read lowest bit first.
## Header: 4 bits type (14 = skill template) + 4 bits version (0); a template from before April 5, 2007 has only the
## 4-bit version (0). Professions: 2 bits code (bits per id = code * 2 + 4), primary, secondary. Attributes: 4 bits
## count, 4 bits code (bits per id = code + 4), then per attribute its id and 4 bits of points. Skills: 4 bits code
## (bits per id = code + 8), then eight skill ids. Tail: 1 bit, always 0. Profession, attribute and skill ids are the
## client's own (the page's indexes match the user's attribute and skill tables), so no names are typed here.

const Content := preload("res://content.gd")
const B64 := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"


static func attr_id(name: String) -> int:
	## The client attribute id of an English attribute name (the engine's keys), or -1.
	var attrs: Dictionary = Content._ref("attributes")
	for id in attrs:
		if Content.text_id(int(attrs[id].name_text), 0) == name:
			return int(id)
	return -1


static func attr_key(id: int) -> String:
	## The engine's key (English name) of a client attribute id, or "".
	var a = Content._ref("attributes").get(str(id))
	return Content.text_id(int(a.name_text), 0) if a else ""


static func _bits(n: int) -> int:
	var b := 0
	while n > 0:
		b += 1
		n >>= 1
	return b


static func encode(primary: int, secondary: int, attrs: Dictionary, skills: Array) -> String:
	## attrs: client attribute id -> points (0 left out); skills: up to 8 skill ids (0 = empty).
	var bits := []
	var put := func(v: int, n: int) -> void:
		for i in n:
			bits.append((v >> i) & 1)
	put.call(14, 4)
	put.call(0, 4)
	var pc := maxi(0, ceili(maxf(0.0, _bits(maxi(primary, secondary)) - 4) / 2.0))
	put.call(pc, 2)
	put.call(primary, pc * 2 + 4)
	put.call(secondary, pc * 2 + 4)
	var ids := attrs.keys().filter(func(k): return int(attrs[k]) > 0)
	ids.sort()
	var ac := maxi(0, _bits(ids.reduce(func(m, k): return maxi(m, int(k)), 0)) - 4)
	put.call(ids.size(), 4)
	put.call(ac, 4)
	for k in ids:
		put.call(int(k), ac + 4)
		put.call(clampi(int(attrs[k]), 0, 15), 4)
	var sk := []
	for i in 8:
		sk.append(int(skills[i]) if i < skills.size() else 0)
	var sc := maxi(0, _bits(sk.max()) - 8)
	put.call(sc, 4)
	for s in sk:
		put.call(s, sc + 8)
	bits.append(0)
	while bits.size() % 6:
		bits.append(0)
	var out := ""
	for i in range(0, bits.size(), 6):
		var v := 0
		for j in 6:
			v |= int(bits[i + j]) << j
		out += B64[v]
	return out


static func decode(code: String) -> Dictionary:
	## {primary, secondary, attrs: {client id: points}, skills: [8 ids]}, or {} when it isn't a skill template.
	var bits := []
	for ch in code.strip_edges():
		var v := B64.find(ch)
		if v < 0:
			return {}
		for j in 6:
			bits.append((v >> j) & 1)
	var at := [0]
	var take := func(n: int) -> int:
		var v := 0
		for i in n:
			if at[0] >= bits.size():
				at[0] = -1
				return 0
			v |= int(bits[at[0]]) << i
			at[0] += 1
		return v
	var first: int = take.call(4)
	if first == 14:
		if take.call(4) != 0:
			return {}  # an unknown version
	elif first != 0:
		return {}  # not a skill template (an equipment template is type 15)
	var pn: int = take.call(2) * 2 + 4
	var out := {primary = take.call(pn), secondary = take.call(pn), attrs = {}, skills = []}
	var count: int = take.call(4)
	var an: int = take.call(4) + 4
	for i in count:
		var id: int = take.call(an)
		out.attrs[id] = take.call(4)
	var sn: int = take.call(4) + 8
	for i in 8:
		out.skills.append(take.call(sn))
	if at[0] < 0:
		return {}  # cut short
	return out
