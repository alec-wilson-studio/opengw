#!/usr/bin/env python3
"""archive: read-only inspector for the original game's "3AN" archives (found by magic: archive.find).

Written from docs/formats/ARCHIVE.md. Stdlib only. Never writes to the archive.

  archive.py info    ARCHIVE
  archive.py list    ARCHIVE [--no-types] [--limit N] [--all]
  archive.py stats   ARCHIVE [--limit N]
  archive.py extract ARCHIVE ID [--out DIR] [--raw]     ID = file id, or #N for MFT index N
  archive.py verify  ARCHIVE [--limit N]                 CRC + full decompression check
"""
import argparse
import collections
import os
import struct
import sys
import time
import zlib
from pathlib import Path

DEFAULT_OUT = os.path.expanduser("~/.local/share/opengw/scratch")

# ---------------------------------------------------------------- codec ----

# Fixed prefix code used to transmit Huffman code lengths: code length -> symbols (ascending).
DESC_CODE = {
    3: "08090a", 4: "00070b0c", 5: "06292ae0", 6: "040520282b2c404a", 7: "030d2526274849",
    8: "24474b4c696a", 9: "2346606367688889a0e8", 10: "01022d434445656680878aa8a9c0c9e9",
    11: "0e4d646b6c84858ba4a5aac8e5", 12: "8386a6a7c7cae7", 13: "222e8cc4e4e6", 14: "4e6dc6ec",
    15: "0f10118dabacccea",
    16: "12131415161718191a1b1c1d1e1f212f303132333435363738393a3b3c3d3e3f41424f50515253545556"
        "5758595a5b5c5d5e5f61626e6f707172737475767778797a7b7c7d7e7f81828e8f9091929394959697"
        "98999a9b9c9d9e9fa1a2a3adaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc1c2c3c5cbcdcecfd0d1d2"
        "d3d4d5d6d7d8d9dadbdcdddedfe1e2e3ebedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff",
}

# Match length / distance codes (same bases as DEFLATE, stored as length-3-bias and distance-1).
LEN_BASE = [0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16, 20, 24, 28, 32, 40, 48, 56, 64, 80, 96, 112,
            128, 160, 192, 224, 255]
LEN_EXTRA = [0] * 8 + [1] * 4 + [2] * 4 + [3] * 4 + [4] * 4 + [5] * 4 + [0]
DIST_BASE = [0, 1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 768, 1024,
             1536, 2048, 3072, 4096, 6144, 8192, 12288, 16384, 24576]
DIST_EXTRA = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11,
              12, 12, 13, 13]


class FormatError(ValueError):
    pass


class BitReader:
    """MSB-first bits over little-endian 32-bit words; reads past the end yield zeros."""

    def __init__(self, data):
        self.words = struct.unpack_from("<%dI" % (len(data) // 4), data)
        self.pos = 0
        self.acc = 0
        self.nbits = 0

    def peek(self, n):
        while self.nbits < n:
            w = self.words[self.pos] if self.pos < len(self.words) else 0
            self.pos += 1
            self.acc = (self.acc << 32) | w
            self.nbits += 32
        return self.acc >> (self.nbits - n)

    def skip(self, n):
        self.nbits -= n
        self.acc &= (1 << self.nbits) - 1

    def read(self, n):
        v = self.peek(n)
        self.skip(n)
        return v


class Huffman:
    """Canonical prefix code whose codewords are sent bit-inverted (all-ones = first code)."""

    def __init__(self, lengths):
        # lengths: {symbol: bit length > 0}
        self.single = None
        by_len = collections.defaultdict(list)
        for sym, n in lengths.items():
            by_len[n].append(sym)
        self.maxlen = max(by_len) if by_len else 0
        self.first, self.count, self.offset, self.syms = {}, {}, {}, []
        code = 0
        for n in range(1, self.maxlen + 1):
            code <<= 1
            syms = sorted(by_len.get(n, ()))
            self.first[n], self.count[n], self.offset[n] = code, len(syms), len(self.syms)
            self.syms += syms
            code += len(syms)

    def decode(self, br):
        if self.single is not None:
            return self.single
        m = self.maxlen
        x = ~br.peek(m) & ((1 << m) - 1)
        for n in range(1, m + 1):
            c = (x >> (m - n)) - self.first[n]
            if 0 <= c < self.count[n]:
                br.skip(n)
                return self.syms[self.offset[n] + c]
        raise FormatError("invalid Huffman code")


DESC = Huffman({s: n for n, hexsyms in DESC_CODE.items() for s in bytes.fromhex(hexsyms)})


def read_code(br):
    """Read one transmitted Huffman code (symbol count, then run-length code-length descriptors)."""
    nsyms = br.read(16)
    lengths = {}
    i = nsyms - 1
    while i >= 0:
        d = DESC.decode(br)
        run, n = (d >> 5) + 1, d & 0x1F
        if run > i + 1:  # descriptor overruns the table: remaining symbols stay unused
            break
        if n:
            for k in range(run):
                lengths[i - k] = n
        i -= run
    h = Huffman(lengths)
    if not lengths and nsyms:  # degenerate code: last symbol, zero bits
        h.single = nsyms - 1
    return h


def decompress(data, limit=None):
    """Decompress one stored entry. With limit, stop after that many output bytes."""
    if len(data) < 8:
        raise FormatError("compressed entry too short")
    out_size = struct.unpack_from("<I", data, (len(data) // 4 - 1) * 4)[0]
    target = out_size if limit is None else min(limit, out_size)
    br = BitReader(data)
    br.read(4)  # unknown nibble, observed 0
    bias = br.read(4)
    out = bytearray()
    while len(out) < target:
        lit = read_code(br)
        dist = read_code(br)
        nsym = (br.read(4) + 1) * 4096
        for _ in range(nsym):
            if len(out) >= target:
                break
            s = lit.decode(br)
            if s < 256:
                out.append(s)
                continue
            k = s - 256
            if k >= len(LEN_BASE):
                raise FormatError("bad length symbol %#x" % s)
            length = bias + (LEN_BASE[k] | br.read(LEN_EXTRA[k])) + 1
            d = dist.decode(br)
            if d >= len(DIST_BASE):
                raise FormatError("bad distance symbol %d" % d)
            back = (DIST_BASE[d] | br.read(DIST_EXTRA[d])) + 1
            start = len(out) - back
            if start < 0:
                raise FormatError("match before start of output")
            if back >= length:
                out += out[start:start + length]
            else:
                for j in range(length):
                    out.append(out[start + j])
    if limit is None and len(out) != out_size:
        raise FormatError("size mismatch: got %d, header says %d" % (len(out), out_size))
    return bytes(out[:target])


# -------------------------------------------------------------- archive ----

Entry = collections.namedtuple("Entry", "index offset size comp flags kind link crc file_ids")


def find(folder):
    """The archives in a game folder (top level), by magic, not by name: .dat files first, then the rest, by name."""
    out, rest = [], []
    for p in sorted(Path(folder).iterdir()):
        if p.is_file():
            with open(p, "rb") as f:
                if f.read(4) == b"3AN\x1a":
                    (out if p.suffix.lower() == ".dat" else rest).append(Archive(str(p)))
    return out + rest


def find_exe(folder):
    """The game folder's client: its largest .exe (the skill, attribute and map tables)."""
    exes = [p for p in Path(folder).iterdir() if p.is_file() and p.suffix.lower() == ".exe"]
    if not exes:
        raise SystemExit("no .exe in %s" % folder)
    return max(exes, key=lambda p: p.stat().st_size)


class Archive:
    def __init__(self, path):
        self.path = path
        self.f = open(path, "rb")
        hdr = self.f.read(32)
        (magic, self.header_size, self.sector_size, self.header_crc, self.mft_offset,
         self.mft_size, self.header_flags) = struct.unpack("<4sIIIQII", hdr)
        if magic != b"3AN\x1a":
            raise FormatError("%s: not a 3AN archive (magic %r)" % (path, magic))
        self.f.seek(self.mft_offset)
        mft = self.f.read(self.mft_size)
        if mft[:4] != b"Mft\x1a":
            raise FormatError("MFT magic missing")
        self.mft_fields = struct.unpack_from("<5I", mft, 4)
        count = self.mft_fields[2]
        raw = [struct.unpack_from("<QIHBBII", mft, i * 24) for i in range(count)]
        ids = collections.defaultdict(list)
        self.by_file_id = {}
        o, s = raw[2][0], raw[2][1]
        self.f.seek(o)
        table = self.f.read(s)
        for fid, idx in struct.iter_unpack("<II", table):
            if idx < 16:  # empty {0,0} slots (seen in a pre-image main archive); files start at 16
                continue
            ids[idx].append(fid)
            self.by_file_id[fid] = idx
        self.entries = [Entry(i, r[0], r[1], r[2], r[3], r[4], r[5], r[6], sorted(ids.get(i, ())))
                        for i, r in enumerate(raw)]

    def raw(self, e):
        self.f.seek(e.offset)
        return self.f.read(e.size)

    def read(self, e, limit=None):
        data = self.raw(e)
        if e.comp:
            return decompress(data, limit)
        if e.kind == 255:  # stream 255 is often compressed despite comp=0 (see ARCHIVE.md); best effort
            try:
                return decompress(data, limit)
            except (FormatError, IndexError, KeyError):
                pass
        return data if limit is None else data[:limit]

    def chain(self, e):
        """All streams of the file whose first stream is e, following the next-stream links."""
        out = [e]
        while out[-1].link and len(out) < 64:
            out.append(self.entries[out[-1].link])
        return out

    def resolve(self, ident):
        try:
            n = int(ident[1:] if ident.startswith("#") else ident, 0)
        except ValueError:
            raise SystemExit("bad id %r: use a file id (decimal or 0x hex) or #<mft index>" % ident)
        if ident.startswith("#"):
            if not 1 <= n < len(self.entries):
                raise SystemExit("MFT index %d out of range 1..%d" % (n, len(self.entries) - 1))
            e = self.entries[n]
            if not e.size:
                raise SystemExit("MFT index %d is an empty entry" % n)
            return e
        if n not in self.by_file_id:
            raise SystemExit("file id %s not in this archive's id table" % ident)
        return self.entries[self.by_file_id[n]]

    def files(self, everything=False):
        """Entries holding data. Index 0-15 are reserved/system; pass everything=True to include them."""
        return [e for e in self.entries if (everything or e.index >= 16) and e.size]


# ------------------------------------------------------------ type guess ----

def guess_type(head):
    if len(head) < 4:
        return "tiny"
    m4 = head[:4]
    if m4 in (b"ATEX", b"ATTX"):
        return "%s-%s" % (m4.decode(), head[4:8].decode("latin-1").strip("\0") or "?")
    if m4 == b"ffna":
        kind = {2: "model", 3: "map"}.get(head[4], "type%d" % head[4]) if len(head) > 4 else "?"
        return "ffna-" + kind
    if m4 == b"DDS ":
        return "dds"
    if m4 == b"AMAT":
        return "amat"
    if head[:3] == b"ID3" or (head[0] == 0xFF and head[1] & 0xE0 == 0xE0):
        return "mp3?"
    if head[:3] == b"AMP":
        return "amp"
    if head[:2] == b"MZ":
        return "pe"
    if m4 in (b";***", b";==="):
        return "text"
    if all(32 <= c < 127 or c in (9, 10, 13) for c in head[:16]):
        return "ascii?"
    return "unknown:" + m4.hex()


def entry_type(arc, e, cache_head=64):
    try:
        return guess_type(arc.read(e, cache_head))
    except (FormatError, IndexError, KeyError) as exc:
        return "error:%s" % exc


# ------------------------------------------------------------------ CLI ----

def cmd_info(a):
    arc = Archive(a.archive)
    files = arc.files()
    print("archive        %s (%d bytes)" % (arc.path, os.path.getsize(arc.path)))
    print("sector size    %d" % arc.sector_size)
    print("header crc     %#010x" % arc.header_crc)
    print("mft            offset %#x size %d, header fields %s" % (arc.mft_offset, arc.mft_size,
                                                                   arc.mft_fields))
    print("mft entries    %d (data entries >=16: %d)" % (len(arc.entries), len(files)))
    print("file ids       %d (distinct entries named: %d)" % (len(arc.by_file_id),
                                                                len(set(arc.by_file_id.values()))))
    print("compressed     %d, stored %d" % (sum(1 for e in files if e.comp),
                                             sum(1 for e in files if not e.comp)))
    print("flags          %s" % dict(collections.Counter(e.flags for e in files)))
    print("kind byte      %s" % dict(collections.Counter(e.kind for e in files)))
    print("linked         %d entries have a non-zero link field" % sum(1 for e in files if e.link))


def cmd_list(a):
    arc = Archive(a.archive)
    rows = arc.files(a.all)[:a.limit] if a.limit else arc.files(a.all)
    print("%-7s %-12s %10s %4s %2s %3s %7s %-22s %s" % ("#mft", "offset", "size", "comp", "fl",
                                                          "knd", "link", "type", "file_ids"))
    for e in rows:
        t = "-" if a.no_types else entry_type(arc, e)
        ids = ",".join(map(str, e.file_ids[:4])) + ("…" if len(e.file_ids) > 4 else "")
        print("%-7d %#012x %10d %4d %2d %3d %7s %-22s %s" % (
            e.index, e.offset, e.size, e.comp, e.flags, e.kind, e.link or "", t, ids))


def cmd_stats(a):
    arc = Archive(a.archive)
    rows = arc.files()[:a.limit] if a.limit else arc.files()
    t0 = time.time()
    c = collections.Counter(entry_type(arc, e).split(":")[0] for e in rows)
    for t, n in c.most_common():
        print("%-24s %d" % (t, n))
    print("(%d entries in %.1fs)" % (len(rows), time.time() - t0), file=sys.stderr)


def cmd_extract(a):
    arc = Archive(a.archive)
    e = arc.resolve(a.id)
    streams = arc.chain(e) if e.flags & 2 else [e]
    if len(streams) > 1:
        print("streams: " + ", ".join("%d(#%d)" % (s.kind, s.index) for s in streams), file=sys.stderr)
    if a.stream is not None:
        match = [s for s in streams if s.kind == a.stream]
        if not match:
            raise SystemExit("no stream %d in this file" % a.stream)
        e = match[0]
    data = arc.raw(e) if a.raw else arc.read(e)
    t = guess_type(data[:64]) if not a.raw else "raw"
    os.makedirs(a.out, exist_ok=True)
    name = "%s_mft%d_s%d_%s.bin" % (os.path.basename(arc.path), e.index, e.kind, t.replace(":", "_"))
    path = os.path.join(a.out, name)
    with open(path, "wb") as f:
        f.write(data)
    print("%s  (%d bytes, type %s, file ids %s)" % (path, len(data), t, e.file_ids or "-"))


def cmd_verify(a):
    arc = Archive(a.archive)
    rows = arc.files()[:a.limit] if a.limit else arc.files()
    bad_crc, bad_dec, ok_dec, t0 = [], [], 0, time.time()
    for e in rows:
        data = arc.raw(e)
        if zlib.crc32(data) != e.crc:
            bad_crc.append(e.index)
        if e.comp:
            try:
                decompress(data)
                ok_dec += 1
            except (FormatError, IndexError, KeyError) as exc:
                bad_dec.append((e.index, str(exc)))
    print("entries %d  crc mismatches %d  decompressed ok %d  decompress failures %d  (%.1fs)" % (
        len(rows), len(bad_crc), ok_dec, len(bad_dec), time.time() - t0))
    for i, msg in bad_dec[:20]:
        print("  #%d: %s" % (i, msg))
    if bad_crc:
        print("  crc mismatch at:", bad_crc[:20])
    return 1 if bad_crc or bad_dec else 0


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("info"); s.add_argument("archive"); s.set_defaults(fn=cmd_info)
    s = sub.add_parser("list"); s.add_argument("archive"); s.add_argument("--limit", type=int)
    s.add_argument("--no-types", action="store_true"); s.add_argument("--all", action="store_true",
                                                                       help="include entries 0-15")
    s.set_defaults(fn=cmd_list)
    s = sub.add_parser("stats"); s.add_argument("archive"); s.add_argument("--limit", type=int)
    s.set_defaults(fn=cmd_stats)
    s = sub.add_parser("extract"); s.add_argument("archive"); s.add_argument("id")
    s.add_argument("--out", default=DEFAULT_OUT); s.add_argument("--raw", action="store_true",
                                                                 help="write stored bytes, no decompression")
    s.add_argument("--stream", type=int, help="stream id within the file (default: first stream)")
    s.set_defaults(fn=cmd_extract)
    s = sub.add_parser("verify"); s.add_argument("archive"); s.add_argument("--limit", type=int)
    s.set_defaults(fn=cmd_verify)
    a = p.parse_args(argv)
    return a.fn(a) or 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except BrokenPipeError:
        pass
    except FormatError as exc:
        sys.exit("format error: %s" % exc)
