extends RefCounted
## Bridge wire (module bridge): packs one datagram per client message (u16 header, then the fields of OpenTyria's msgdefs, little
## endian, as foe_stub.gd sends it) and keeps the crash rules of the ledger (jobs/wire-ledger.table.md, F1-F13) before anything leaves:
## a message that would break one is dropped, logged "dropped <rule>", and counted. demotest's fake wire is this same checker.
## The layouts are OpenTyria's msgdefs.c (the client's own descriptors), with f where we read a 4-byte field as a float;
## tools/wire/fmt_check.py checks FMT against it, and the relay drops a wrong size (rule 12). FMT is one char per field
## (B u8, H u16, I u32, f f32); a string_16[n] is a u32 length, then n u16.

static var FMT := {
	0x20: "IIBBffHffBffIIIIIIIffffHIffH", 0x1E: "I", 0x21: "I", 0x22: "II", 0x28: "I", 0x29: "IffHH", 0x2C: "IffH", 0x25: "IffB", 0x27: "If", 0x2A: "IffHHI", 0x2B: "IfB", 0x2E: "Iff", 0x2D: "I", 0x35: "Iff",
	0x56: "IIIIIIBBI" + "HHHHHHHH", 0x5D: "I" + "H".repeat(122), 0x180: "I" + "H".repeat(122) + "BII", 0x17E: "", 0x80: "I" + "H".repeat(122), 0x81: "I", 0x7E: "BI" + "H".repeat(128) + "II", 0x5E: "HB", 0x9C: "II", 0x9F: "III", 0xA0: "IIII", 0xA1: "ffHIHBB", 0xA2: "IIf", 0xA3: "IIIf", 0xA4: "IffHfIIB", 0xA7: "III",
	0xD9: "IBHI", 0xDA: "I" + "I".repeat(9) + "I".repeat(9) + "B", 0xE4: "IHI", 0xE9: "I".repeat(15), 0xEE: "II", 0xEF: "II", 0xF1: "II", 0x57: "III" + "I".repeat(7),
	0xE3: "IHI", 0xE5: "IHII", 0xE2: "IHI", 0x42: "IHIII", 0x43: "IIII", 0x44: "II", 0xF0: "II", 0xE6: "IHI", 0xAE: "II", 0xAC: "IB", 0x26: "IB", 0x37: "IBB", 0x62: "II", 0x63: "II", 0x66: "IffH", 0x67: "ffH", 0x72: "HIII", 0x75: "I", 0x9A: "II", 0x9B: "II" + "H".repeat(32), 0x113: "II" + "H".repeat(32), 0x74: "HBBB" + "II" + "BB" + "I".repeat(11) + "I" + "H".repeat(32), 0x1C3: "HHHBB", 0x1C0: "HHI" + "H".repeat(20) + "BB", 0x1C1: "HH", 0x1C4: "HHH", 0x140: "HI", 0xB0: "HB", 0xB1: "HH", 0xB6: "II", 0xB7: "IBBB", 0xA6: "IBB", 0xDB: "I" + "I".repeat(128), 0x161: "IIBBHHBIIIII" + "H".repeat(64) + "I" + "I".repeat(64), 0x13E: "HIHB", 0x1A6: "ffIIII" + "IBHBIB",
	0x59: "IIIBIII" + "H".repeat(32), 0x6E: "I".repeat(10), 0x107: "IIIBI" + "H".repeat(32), 0x115: "II", 0x168: "HH", 0x159: "IH", 0x135: "IHI", 0x15A: "IB", 0x14D: "HI", 0xE0: "BI" + "I".repeat(16), 0xD7: "I" + "I".repeat(8), 0xD8: "I" + "I".repeat(4), 0xD4: "", 0xD5: "", 0xE1: "B", 0xC3: "BI", 0xCA: "Bf", 0xC4: "I", 0x144: "HB", 0xCB: "B", 0x84: "I" + "I".repeat(16), 0xF9: "I" + "I".repeat(16), 0x85: "B", 0xCC: "B", 0xC6: "BI", 0x169: "BI", 0x16A: "HI" + "I" + "III", 0x16B: "", 0x163: "HI" + "I" + "III", 0x164: "", 0x165: "", 0x166: "", 0x167: "B",
	0x36: "II", 0x38: "IB", 0x39: "IB", 0x3B: "IBBB",
	0x49: "IffHHI" + "I" + "H".repeat(8) + "I" + "H".repeat(8) + "I" + "H".repeat(8) + "H", 0x4C: "I" + "I" + "H".repeat(128) + "I" + "H".repeat(128), 0x4D: "IffHH", 0x52: "I", 0x4A: "I",
	0xCF: "II", 0xD0: "I", 0xD2: "IHI",  # adrenaline: gain, all lost, spent (live 08:00Z; constants.json "adrenaline")
	0x1C: "HB", 0xDC: "HI", 0xDE: "H",  # tomes: protocol notes's learn tick (ledger "Skill learn sequence")
	0x50: "II" + "I" + "H".repeat(8) + "I" + "H".repeat(8) + "I" + "H".repeat(8) + "H", 0x51: "IffHH", 0x53: "IffHH", 0x54: "I" + "I" + "H".repeat(128),  # milestone: protocol notes's load and step
}
const SKILL_MAX := 0xDAA  # F7: the highest skill id the client takes (RelayCheck.c RELAY_SKILL_MAX)
const ID3 := {0x9F: [41, 42, 65], 0xA2: [33, 34, 43, 44, 52, 53, 55, 56, 63], 0xA3: [16, 17, 18, 52, 55, 56, 61]}  # F3: ids whose agent fields may not be 0

const WORLD := 0  # a send's target: every client in the instance; else one OpenTyria player id (Entry.wire_player) gets it (coop-wire.plan.md)
var sink := Callable()  # sink(header: int, bytes: PackedByteArray): the udp send, or a test's recorder; bytes end with the u16 target
var box := Rect2(-1.0e9, -1.0e9, 2.0e9, 2.0e9)  # F5: the loaded map's box (game units); the bridge sets it from the zone
var live := {}  # F1: agent id -> game seconds it was created
var ever := {}  # F1: every id ever created (ids are never reused)
var flagged := {}  # F2: ids that had a 0x35 with two nonzero floats
var npcs := {}  # F10: npc ids a 0x56 went out for -> true while its flag 4 owes a 0x57 (F20)
var items := {}  # F22: item ids a 0x161 went out for; F23: ids a 0x13E went out for (items[id] = bagged)
var heroes := {}  # F16: hero ids a 0x74 went out for
var nolink := {}  # F19: agents whose skillbar was refused for want of a link: their 0x9C/0x9F/0xA2 and 0xD9 wait for a 0x72 too
var linked := {}  # F19: agents a skillbar may name: the player's own (adopt) and each a 0x72 went out for (the client maps a skill-list user by the hero link and asserts on none)
var points := {}  # F17: agents a 0x37 went out for (a second one asserts too)
var streams := {}  # F29-F31 (spec): item streams a 0x144 opened in this instance (the fork's own is 1)
var players := {}  # F60: player ids a 0x59 went out for
var owns := {}  # F32: each player's own agent (adopt)
var back := {}  # F32 (spec): a player's own agent -> game seconds a 0x22 gave the client's control back to it
var back_hold := 0.5  # F32: seconds after that 0x22 before a 0xD9 on that agent (the bridge sets it from bridge_handback_bar_s)
var gadgets := {}  # F27: gadget indexes a 0x107 went out for
var dropped: Array = []  # [[rule, header]]
var sent := {}  # header -> count


func adopt(id: int, now := 0.0) -> void:
	## An agent the client already has (the player's own): live, never created here.
	live[id] = now - 1.0e9
	ever[id] = true
	linked[id] = true
	owns[id] = true


func pack(h: int, v: Array) -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	var f: String = FMT[h]
	s.put_u16(h)
	for i in f.length():
		match f[i]:
			"B": s.put_u8(int(v[i]))
			"H": s.put_u16(int(v[i]))
			"I": s.put_u32(int(v[i]) & 0xFFFFFFFF)
			"f": s.put_float(float(v[i]))
	return s.data_array


var instance := 0  ## milestone: the OT instance (its server_id) the player is in: learned from the fork's hello and forwards, put on every send so the fork's one reader routes it there. 0: none yet (dropped there)


func frame(to: int, h: int, v: Array) -> PackedByteArray:
	## The datagram: the message, its target (OT's player id), then the instance tag (u32): the fork routes by it.
	var b := pack(h, v)
	b.append_array(PackedByteArray([to & 0xFF, (to >> 8) & 0xFF]))
	var n := b.size()
	b.resize(n + 4)
	b.encode_u32(n, instance)
	return b


func send(to: int, h: int, v: Array, now: float) -> bool:
	## Checks the rules, then sends to a player or the WORLD. false: dropped (logged, counted), nothing left.
	var rule := check(h, v, now)
	if rule != "":
		dropped.append([rule, h])
		print("opengw bridge: dropped %s 0x%X %s" % [rule, h, str(v.slice(0, 6))])
		return false
	var bytes := frame(to, h, v)
	_note(h, v, now)
	sent[h] = int(sent.get(h, 0)) + 1
	if sink.is_valid():
		sink.call(h, bytes)
	return true


func _f(bits) -> float:
	var s := StreamPeerBuffer.new()
	s.put_u32(int(bits) & 0xFFFFFFFF)
	s.seek(0)
	return s.get_float()


func _in_box(x: float, y: float) -> bool:
	return is_finite(x) and is_finite(y) and box.has_point(Vector2(x, y))


func _spot(x: float, y: float) -> bool:
	return _in_box(x, y) or (x == INF and y == INF)  # a flag point: in the box, or the client's no-flag value


func check(h: int, v: Array, now: float) -> String:
	## "" when the message keeps every rule, else the first rule it breaks.
	if not FMT.has(h):
		return "F12"  # not a message the bridge knows
	if h == 0x56 and (int(v[8]) < 1 or int(v[8]) > 7 or (int(v[9]) & 0x7FFF) < 0x100):
		return "F14"  # the NPC name: a coded string, its first word >= 0x100 (the client asserts on less)
	if (h == 0x5D or h == 0x80) and (int(v[1]) & 0x7FFF) < 0x100 or h == 0x7E and (int(v[2]) & 0x7FFF) < 0x100 or h == 0x1C0 and (int(v[3]) & 0x7FFF) < 0x100:
		return "F14"  # a chat line, a dialog body, a dialog button, a henchman's name
	if h == 0x107 and (int(v[1]) == 0 or int(v[4]) < 1 or int(v[4]) > 32 or (int(v[5]) & 0x7FFF) < 0x100):
		return "F27" if int(v[1]) == 0 else "F14"  # file id 0 asserts [0x16f]; the name is read on hover (F14's rule until an empty one is run)
	if h == 0xD8 and (int(v[0]) < 1 or int(v[0]) > 4 or v.slice(1, 1 + int(v[0])).has(0)):
		return "F70" if int(v[0]) < 1 or int(v[0]) > 4 else "F1"  # the capture dialog's boss rows: none asserts the client's 0xD4 (bossCount), past 4 is past the array; id 0 is no agent (the fork's rule too)
	if h == 0x20:
		if int(v[0]) == 0 or ever.has(int(v[0])):
			return "F1"  # a live id, or one that was removed: never created twice
		if int(v[2]) == 2 and not gadgets.has(int(v[1])):
			return "F27"  # a gadget: the 0x107 of its index first, or the client asserts [0x24b]
		if (int(v[2]) not in [1, 2, 4]) or _f(v[14]) > _f(v[12]):
			return "F13"
		if not _in_box(float(v[4]), float(v[5])):
			return "F5"
		if int(v[1]) >> 28 == 3 and not players.has(int(v[1]) & 0xFFFFFFF):
			return "F60"  # a player-class body: its 0x59 first, or the client's player table asserts [0x24b]
		return "F26" if int(v[2]) == 4 and not items.has(int(v[1])) else ""  # a ground item: its 0x161 first
	if h >= 0x21 and h <= 0x2F or h == 0x35 or h == 0x43 or h == 0xA7:
		if not live.has(int(v[0])):
			return "F1"
	if h == 0xA1 and not _in_box(float(v[0]), float(v[1])):
		return "F5"
	if h in [0x37, 0x62, 0x63, 0x66, 0x75, 0x81, 0x36, 0x38, 0x39, 0x3B, 0x26] and not live.has(int(v[0])) or (h == 0x1C3 or h == 0x1C4) and not live.has(int(v[2])) or (h == 0x1C0 or h == 0x1C1) and not live.has(int(v[1])):
		return "F1"
	if h == 0xAC and not live.has(int(v[0])):
		return "F40"  # the target setter asserts [0x339] on an agent the client lacks
	if h == 0x115 and not live.has(int(v[0])) or h == 0x168 and not live.has(int(v[1])) or h == 0x159 and not live.has(int(v[1])):
		return "F1"  # a gadget's state, a drop's source, a picker: a live agent (protocol notes)
	if h == 0x135 and not live.has(int(v[1])):
		return "F1"  # a drop's owner: a live agent
	if (h == 0x159 or h == 0x135 or h == 0x15A) and not items.has(int(v[0])):
		return "F23"
	if h == 0x6E and (not live.has(int(v[0])) or v.slice(1).any(func(i): return int(i) != 0 and not items.has(int(i)))):
		return "F1" if not live.has(int(v[0])) else "F24"  # worn items: each one's 0x161 first
	if h == 0x161 and (int(v[1]) == 0 or items.has(int(v[0]))):
		return "F22"  # the file id is not 0, and an item id goes out once
	if h == 0x13E and (not items.has(int(v[1])) or items[int(v[1])]):
		return "F23"  # its 0x161 first, and once per item (the relay fills bag and slot)
	if h == 0x14D and not items.get(int(v[1]), false):
		return "F23"  # an item leaves a bag it is in
	if h == 0x74 and int(v[4]) == 0:
		return "F18"  # the first file id: the party row's hero button asserts [0x16f] on 0 (run h3)
	if h == 0x74 and int(v[0]) >= 0x100 or h == 0x62 and int(v[1]) > 2:
		return "F16"  # the hero id of 0x74, the behaviour of 0x62 (the sender's own bound)
	if h == 0x37 and points.has(int(v[0])):
		return "F17"  # a second 0x37 for an agent asserts [0x171]
	if h == 0x144:
		return "F29" if int(v[0]) <= 1 or int(v[1]) != 1 else "F30" if streams.has(int(v[0])) else ""  # spec: a hero's stream (is_hero 1), never the fork's own (1); a second open asserts [0x7da] (00844a20)
	if h == 0x72:
		var why := "F16" if not heroes.has(int(v[0])) or int(v[0]) >= 0x100 or int(v[3]) > 2 else "F1" if not live.has(int(v[1])) else "" if points.has(int(v[1])) else "F17"
		return why if why != "" or streams.has(int(v[2])) else "F31"  # spec: her inventory id names a stream a 0x144 opened, else her K-window tab asserts 'inventory' [ItCliApi 488] (00843c20)
	if h == 0x63 and int(v[1]) != 0 and not live.has(int(v[1])):
		return "F1"
	if h == 0x66 and not _spot(float(v[1]), float(v[2])) or h == 0x67 and not _spot(float(v[0]), float(v[1])):
		return "F5"
	if h == 0x21 and int(v[0]) == 0:
		return "F1"
	if h == 0x35 and (float(v[1]) == 0.0 or float(v[2]) == 0.0):
		return "F2"
	if h == 0x29 and not _in_box(float(v[1]), float(v[2])):  # F11 (a walk lost soon after its 0x20) is the bridge's resend, not a drop (F-1)
		return "F5"
	if h == 0x2C and not _in_box(float(v[1]), float(v[2])):
		return "F5"
	if h == 0xA0 and int(v[0]) == 4:
		if not (flagged.has(int(v[1])) and flagged.has(int(v[2]))):
			return "F2"  # both sides, as rev sent it: attacker-only is SUSPECTED
	if h == 0xA4:  # a launch: a live shooter (F1), a row the client has (F15), a finite point in the box and a flight above 0 (F5)
		if not live.has(int(v[0])):
			return "F1"
		if int(v[5]) > 0x81C:
			return "F15"
		if not _in_box(float(v[1]), float(v[2])) or not is_finite(float(v[4])) or float(v[4]) <= 0.0:
			return "F5"
	if (h == 0x9C and nolink.has(int(v[0]))) or ((h == 0x9F or h == 0xA2) and nolink.has(int(v[1]))):
		return "F19"  # round 2: the same agent's health, energy and value notes (the client's skill list is theirs too)
	if h == 0xF1 and int(v[0]) == 0:
		return "F3"
	if ID3.has(h) and int(v[0]) in ID3[h]:
		return "F3" if int(v[1]) == 0 or (h == 0xA3 and int(v[2]) == 0) else _unborn(h, v)
	if ID3.has(h) and int(v[0]) not in ID3[h] and h != 0xA3 and not live.has(int(v[1])):
		return _unborn(h, v)
	if h == 0xA3 and (not live.has(int(v[1])) or not live.has(int(v[2]))):
		return "F4"
	if (h == 0xD9 or h == 0xDA) and live.has(int(v[0])) and not linked.has(int(v[0])):
		nolink[int(v[0])] = true
		return "F19"  # milestone: a skillbar for an agent that is neither the player nor a 0x72-linked hero asserts [GmCtlSkListContext.cpp(574)]; the relay drops it too (and says so)
	if h == 0xD9 and int(v[1]) > 7:
		return "F6"
	if h == 0xD9 and held(int(v[0]), now):
		return "F32"  # spec: his own K window's deck frames look up his weapon stream inside this 0xD9; right after the 0x22 that gives control back it is 0 and asserts 'inventory' [ItCliApi 488]
	if h == 0xDA:  # the skillbar's creation (milestone; the relay's case): a live agent, both counts 8, create 1, each skill within the bound
		if not live.has(int(v[0])):
			return "F1"
		if int(v[1]) != 8 or int(v[10]) != 8 or int(v[19]) != 1:
			return "F6"
		if range(2, 10).any(func(i): return int(v[i]) > SKILL_MAX):
			return "F7"
	if h == 0xE4 and (int(v[1]) >> 12) != 0:
		return "F7"
	if h in [0x1C, 0xDC, 0xDE] and int(v[0]) > SKILL_MAX:  # the relay's bound (RelayCheck.c RELAY_SKILL_MAX): the client sets a bit by the id
		return "F7"
	if h in [0xB7, 0xA6] and (int(v[1]) > 10 or int(v[2]) > 10):  # the relay's F68: the client indexes its profession tables by them
		return "F68"
	if h == 0xDB and int(v[0]) > 128:  # the relay's F69: OpenTyria's buffer holds 128 words
		return "F69"
	if h == 0xDC and int(v[1]) == 0:  # the client asserts on a count of 0 (ledger: Skill learn sequence)
		return "F63"
	if h == 0xEE and int(v[0]) > 14:
		return "F8"
	if h == 0x5E and (int(v[1]) > 7 or (int(v[0]) >> 12) != 0):
		return "F9"
	if h == 0x57 and (int(v[1]) > 8 or not npcs.has(int(v[0]))):
		return "F10"
	if h == 0xAE:  # F21: the look goes on a live agent, after its 0x56, and after its 0x57 when the 0x56 carries flag 4 (F20)
		return "F1" if not live.has(int(v[0])) else "F21" if int(v[1]) != 0 and (not npcs.has(int(v[1])) or npcs[int(v[1])]) else ""
	return ""


func _unborn(h: int, v: Array) -> String:
	## F4: a value for an agent not created (or already removed) is dropped by the client; 33/34 are kept by id.
	if h == 0xA2 and int(v[0]) in [33, 34]:
		return ""
	return "" if live.has(int(v[1])) else "F4"


func held(agent: int, now: float) -> bool:
	## F32: a 0x22 gave the client's control back to this player's own agent less than back_hold ago: its skillbar waits.
	return back.has(agent) and now - float(back[agent]) < back_hold


func _note(h: int, v: Array, now: float) -> void:
	match h:
		0x22:
			if owns.has(int(v[0])):
				back[int(v[0])] = now
		0x20:
			live[int(v[0])] = now
			ever[int(v[0])] = true
		0x21:
			live.erase(int(v[0]))
			flagged.erase(int(v[0]))
		0x35:
			flagged[int(v[0])] = true
		0x161:
			items[int(v[0])] = false
		0x13E:
			items[int(v[1])] = true
		0x14D:
			items.erase(int(v[1]))
		0x56:
			npcs[int(v[0])] = (int(v[5]) & 4) != 0
		0x57:
			if npcs.has(int(v[0])):
				npcs[int(v[0])] = false
		0x74:
			heroes[int(v[0])] = true
		0x144:
			streams[int(v[0])] = true
		0x72:
			linked[int(v[1])] = true
			nolink.erase(int(v[1]))
		0x59:
			players[int(v[0])] = true
		0x107:
			gadgets[int(v[0])] = true
		0x37:
			points[int(v[0])] = true
