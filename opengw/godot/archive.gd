extends RefCounted
## Read-only reader for the original game's "3AN" archives (found by magic: find). GDScript port of tools/archive.py, written from
## docs/formats/ARCHIVE.md, so the game converts data without Python. Never writes to the archive.

# Fixed prefix code that transmits Huffman code lengths: code length -> symbols (ascending).
const DESC_CODE := {
	3: "08090a", 4: "00070b0c", 5: "06292ae0", 6: "040520282b2c404a", 7: "030d2526274849",
	8: "24474b4c696a", 9: "2346606367688889a0e8", 10: "01022d434445656680878aa8a9c0c9e9",
	11: "0e4d646b6c84858ba4a5aac8e5", 12: "8386a6a7c7cae7", 13: "222e8cc4e4e6", 14: "4e6dc6ec",
	15: "0f10118dabacccea",
	16: "12131415161718191a1b1c1d1e1f212f303132333435363738393a3b3c3d3e3f41424f50515253545556" +
		"5758595a5b5c5d5e5f61626e6f707172737475767778797a7b7c7d7e7f81828e8f9091929394959697" +
		"98999a9b9c9d9e9fa1a2a3adaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc1c2c3c5cbcdcecfd0d1d2" +
		"d3d4d5d6d7d8d9dadbdcdddedfe1e2e3ebedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff",
}
const LEN_BASE := [0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16, 20, 24, 28, 32, 40, 48, 56, 64, 80, 96, 112,
	128, 160, 192, 224, 255]
const LEN_EXTRA := [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
const DIST_BASE := [0, 1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 768, 1024,
	1536, 2048, 3072, 4096, 6144, 8192, 12288, 16384, 24576]
const DIST_EXTRA := [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11,
	12, 12, 13, 13]
const FAST := 10  # Huffman lookup-table bits; longer codes fall back to the canonical walk


class BitReader:
	## MSB-first bits over little-endian 32-bit words; reads past the end yield zeros.
	var words: PackedInt32Array
	var pos := 0
	var acc := 0
	var nbits := 0

	func _init(data: PackedByteArray) -> void:
		words = data.slice(0, data.size() / 4 * 4).to_int32_array()

	func peek(n: int) -> int:
		while nbits < n:
			var w: int = (words[pos] & 0xFFFFFFFF) if pos < words.size() else 0
			pos += 1
			acc = (acc << 32) | w
			nbits += 32
		return acc >> (nbits - n)

	func skip(n: int) -> void:
		nbits -= n
		acc &= (1 << nbits) - 1

	func read(n: int) -> int:
		var v := peek(n)
		skip(n)
		return v


class Huffman:
	## Canonical prefix code whose codewords are sent bit-inverted (all-ones = first code).
	var single := -1
	var maxlen := 0
	var first := PackedInt32Array()
	var count := PackedInt32Array()
	var offset := PackedInt32Array()
	var syms := PackedInt32Array()
	var table := PackedInt32Array()  # tbits-bit prefix -> sym << 8 | length, or -1
	var tbits := 0  # min(maxlen, FAST)

	func _init(lengths: Dictionary) -> void:  # {symbol: bit length > 0}
		var by_len := {}
		for s in lengths:
			by_len.get_or_add(lengths[s], []).append(s)
			maxlen = maxi(maxlen, lengths[s])
		first.resize(maxlen + 1)
		count.resize(maxlen + 1)
		offset.resize(maxlen + 1)
		var code := 0
		for n in range(1, maxlen + 1):
			code <<= 1
			var ss: Array = by_len.get(n, [])
			ss.sort()
			first[n] = code
			count[n] = ss.size()
			offset[n] = syms.size()
			for s in ss:
				syms.append(s)
			code += ss.size()
		tbits = mini(maxlen, FAST)
		table.resize(1 << tbits)
		table.fill(-1)
		for n in range(1, tbits + 1):
			for c in count[n]:
				var lo := (first[n] + c) << (tbits - n)
				for k in 1 << (tbits - n):
					table[lo + k] = syms[offset[n] + c] << 8 | n

	func decode(br: BitReader) -> int:
		if single >= 0:
			return single
		var m := maxlen
		var x := ~br.peek(m) & ((1 << m) - 1)
		var t := table[x >> (m - tbits)]
		if t >= 0:
			br.skip(t & 0xFF)
			return t >> 8
		for n in range(1, m + 1):
			var c := (x >> (m - n)) - first[n]
			if c >= 0 and c < count[n]:
				br.skip(n)
				return syms[offset[n] + c]
		push_error("archive: invalid Huffman code")
		return -1


static var _desc: Huffman


static func _init_desc() -> void:
	## The fixed descriptor code, set up once on the first open (main thread): worker threads only read it.
	var d := {}
	for n in DESC_CODE:
		var hex: String = DESC_CODE[n]
		for i in range(0, hex.length(), 2):
			d[hex.substr(i, 2).hex_to_int()] = n
	_desc = Huffman.new(d)


static func _read_code(br: BitReader) -> Huffman:
	## One transmitted Huffman code: symbol count, then run-length code-length descriptors.
	if _desc == null:
		_init_desc()
	var nsyms := br.read(16)
	var lengths := {}
	var i := nsyms - 1
	while i >= 0:
		var d := _desc.decode(br)
		var run := (d >> 5) + 1
		var n := d & 0x1F
		if run > i + 1:  # descriptor overruns the table: remaining symbols stay unused
			break
		if n:
			for k in run:
				lengths[i - k] = n
		i -= run
	var h := Huffman.new(lengths)
	if lengths.is_empty() and nsyms:  # degenerate code: last symbol, zero bits
		h.single = nsyms - 1
	return h


static func decompress(data: PackedByteArray, limit := -1) -> PackedByteArray:
	## Decompress one stored entry; with limit, stop after that many bytes. Empty on a format error.
	if data.size() < 8:
		return PackedByteArray()
	var out_size := data.decode_u32((data.size() / 4 - 1) * 4)
	var target := out_size if limit < 0 else mini(limit, out_size)
	var br := BitReader.new(data)
	br.read(4)  # unknown nibble, observed 0
	var bias := br.read(4)
	var out := PackedByteArray()
	out.resize(target)
	var o := 0
	# The symbol loop keeps the bit reader's state in locals and decodes through the codes' lookup tables inline
	# (GDScript calls cost more than the work); codes longer than the table go through Huffman.decode.
	var words := br.words
	var nw := words.size()
	var len_base := PackedInt32Array(LEN_BASE)  # locals: a member or constant read per symbol costs a reference
	var len_extra := PackedInt32Array(LEN_EXTRA)  # count, and worker threads would contend on it
	var dist_base := PackedInt32Array(DIST_BASE)
	var dist_extra := PackedInt32Array(DIST_EXTRA)
	var nlen := len_base.size()
	var ndist := dist_base.size()
	while o < target:
		var lit := _read_code(br)
		var dist := _read_code(br)
		var nsym := (br.read(4) + 1) * 4096
		var lsingle := lit.single
		var dsingle := dist.single
		var ltab := lit.table
		var lm := lit.maxlen
		var lsh := lit.maxlen - lit.tbits
		var dtab := dist.table
		var dm := dist.maxlen
		var dsh := dist.maxlen - dist.tbits
		var acc := br.acc
		var nb := br.nbits
		var pos := br.pos
		for _i in nsym:
			if o >= target:
				break
			var s := lsingle
			if s < 0:
				while nb < lm:
					acc = (acc << 32) | ((words[pos] & 0xFFFFFFFF) if pos < nw else 0)
					pos += 1
					nb += 32
				var t := ltab[(~(acc >> (nb - lm)) & ((1 << lm) - 1)) >> lsh]
				if t >= 0:
					nb -= t & 0xFF
					acc &= (1 << nb) - 1
					s = t >> 8
				else:
					br.acc = acc; br.nbits = nb; br.pos = pos
					s = lit.decode(br)
					acc = br.acc; nb = br.nbits; pos = br.pos
					if s < 0:
						return PackedByteArray()
			if s < 256:
				out[o] = s
				o += 1
				continue
			var k := s - 256
			if k >= nlen:
				return PackedByteArray()
			var e := len_extra[k]
			while nb < e:
				acc = (acc << 32) | ((words[pos] & 0xFFFFFFFF) if pos < nw else 0)
				pos += 1
				nb += 32
			var length := bias + (len_base[k] | (acc >> (nb - e))) + 1
			nb -= e
			acc &= (1 << nb) - 1
			var d := dsingle
			if d < 0:
				while nb < dm:
					acc = (acc << 32) | ((words[pos] & 0xFFFFFFFF) if pos < nw else 0)
					pos += 1
					nb += 32
				var t := dtab[(~(acc >> (nb - dm)) & ((1 << dm) - 1)) >> dsh]
				if t >= 0:
					nb -= t & 0xFF
					acc &= (1 << nb) - 1
					d = t >> 8
				else:
					br.acc = acc; br.nbits = nb; br.pos = pos
					d = dist.decode(br)
					acc = br.acc; nb = br.nbits; pos = br.pos
			if d < 0 or d >= ndist:
				return PackedByteArray()
			e = dist_extra[d]
			while nb < e:
				acc = (acc << 32) | ((words[pos] & 0xFFFFFFFF) if pos < nw else 0)
				pos += 1
				nb += 32
			var start := o - (dist_base[d] | (acc >> (nb - e))) - 1
			nb -= e
			acc &= (1 << nb) - 1
			if start < 0:
				return PackedByteArray()
			length = mini(length, target - o)
			for j in length:  # byte by byte: matches may overlap their own output
				out[o + j] = out[start + j]
			o += length
		br.acc = acc
		br.nbits = nb
		br.pos = pos
	return out


# ---------------------------------------------------------------- archive ----

var path := ""
var _f: FileAccess
var _lock := Mutex.new()
var entries: Array = []  # [offset, size, comp, kind, link, crc] by MFT index
var by_file_id := {}  # file id -> MFT index


const MAGIC := [0x33, 0x41, 0x4E, 0x1A]  # "3AN\x1a"


static func open(p: String):
	## The archive at p, or null if missing or not a 3AN archive. Opens read-only.
	var a = load("res://archive.gd").new()
	return a if a._open(p) else null


static func find(dir: String, dat_only := false) -> PackedStringArray:
	## The archives in a game folder (top level only), found by their magic, not by name: .dat files first, then
	## any other file (the snapshot), each group by name. dat_only: look at .dat files only (cheap folder scans).
	var out := PackedStringArray()
	var rest := PackedStringArray()
	var names := _files(dir)
	names.sort()
	for n in names:
		var dat := n.get_extension().to_lower() == "dat"
		if dat_only and not dat:
			continue
		var f := FileAccess.open(dir.path_join(n), FileAccess.READ)
		if f and f.get_length() >= 4 and Array(f.get_buffer(4)) == MAGIC:
			(out if dat else rest).append(dir.path_join(n))
	out.append_array(rest)
	return out


static func find_exe(dir: String) -> String:
	## The game folder's client: its largest .exe (the tables convert.gd reads), or "" if it has none.
	var best := ""
	for n in _files(dir):
		if n.get_extension().to_lower() == "exe" and (best.is_empty()
				or FileAccess.get_size(dir.path_join(n)) > FileAccess.get_size(best)):
			best = dir.path_join(n)
	return best


static func _files(dir: String) -> PackedStringArray:
	return DirAccess.get_files_at(dir) if not dir.is_empty() and DirAccess.dir_exists_absolute(dir) else PackedStringArray()


func _open(p: String) -> bool:
	path = p
	if _desc == null:
		_init_desc()
	_f = FileAccess.open(p, FileAccess.READ)
	if _f == null or Array(_f.get_buffer(4)) != MAGIC:
		return false
	_f.seek(16)
	var mft_offset := _f.get_64()
	var mft_size := _f.get_32()
	_f.seek(mft_offset)
	var mft := _f.get_buffer(mft_size)
	if mft.slice(0, 4) != PackedByteArray([0x4D, 0x66, 0x74, 0x1A]):  # "Mft\x1a"
		return false
	for i in mft.decode_u32(12):  # 24 bytes: u64 offset, u32 size, u16 comp, u8 flags, u8 kind, u32 link, u32 crc
		var o := i * 24
		entries.append([mft.decode_u64(o), mft.decode_u32(o + 8), mft.decode_u16(o + 12), mft[o + 15],
			mft.decode_u32(o + 16), mft.decode_u32(o + 20)])
	_f.seek(entries[2][0])
	var table := _f.get_buffer(entries[2][1])
	for o in range(0, table.size() - 7, 8):
		var idx := table.decode_u32(o + 4)
		if idx >= 16:  # empty {0,0} slots; files start at 16
			by_file_id[table.decode_u32(o)] = idx
	return true


func has(file_id: int) -> bool:
	return by_file_id.has(file_id)


func read_index(i: int, limit := -1) -> PackedByteArray:
	## Thread-safe: the file read is locked, decompression runs in parallel (convert.gd's map conversion).
	var e: Array = entries[i]
	_lock.lock()
	_f.seek(e[0])
	var data := _f.get_buffer(e[1])
	_lock.unlock()
	if e[2]:
		return decompress(data, limit)
	if e[3] == 255:  # stream 255 is often compressed despite comp=0 (ARCHIVE.md); best effort
		var d := decompress(data, limit)
		if not d.is_empty():
			return d
	return data if limit < 0 else data.slice(0, limit)


func read(file_id: int) -> PackedByteArray:
	return read_index(by_file_id[file_id]) if has(file_id) else PackedByteArray()


func chain(file_id: int) -> PackedInt32Array:
	## MFT indexes of every stream of the file, following the next-stream links.
	var out := PackedInt32Array([by_file_id[file_id]])
	while entries[out[-1]][4] and out.size() < 64:
		out.append(entries[out[-1]][4])
	return out
