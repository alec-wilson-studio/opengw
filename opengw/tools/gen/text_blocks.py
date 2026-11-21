"""Map the text blocks past the first 28 to their files (TEXT.md §3b), from the user's install only.

Later blocks come in groups of text files close together in file id; inside a group each language is a run of
consecutive ids, English first, in the original language order. Blocks are numbered from 28 over the groups'
English runs in id order. That model drifts in places, so a block is only kept when the map names the client exe points
into it (map table, MECHANICS.md §5) read as names there (80 %+ of its plain ones; encrypted records count for
nothing). Per-language files only when the group has 10 runs of equal length; else English alone.

Writes godot/opengw-core/text_blocks.json, NUMBERS ONLY: {block: [file id for languages 0-9, or null]}.
Usage: python3 tools/gen/text_blocks.py <game install dir>   (read-only, stdlib; long: reads every text file)
"""
import collections
import json
import re
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parents[1]))  # archive.py sits in tools/
import archive  # noqa: E402
from text_ids import PLAIN, text_records  # noqa: E402

CORE = Path(__file__).resolve().parents[2] / "godot" / "opengw-core"
FIRST_LATER = 185423 + 28 * 10  # past the original 28 blocks x 10 languages


def later_text_files(archives):
    """{file id: {record index: plain string}} for every text file past the original range."""
    out = {}
    for a in archives:
        for e in a.files():
            if e.size > 400000 or not e.file_ids or min(e.file_ids) < FIRST_LATER or min(e.file_ids) in out:
                continue
            try:
                head = a.read(e, 64)
                if len(head) < 6 or struct.unpack_from("<H", head, 4)[0] not in range(5, 17):
                    continue
                recs = text_records(a.read(e))
            except Exception:
                continue
            if recs:
                out[min(e.file_ids)] = {i: d.decode("utf-16le", "replace") for i, (f, d) in enumerate(recs) if f == PLAIN}
    return out


def runs(ids):
    rs = [[ids[0]]]
    for f in ids[1:]:
        if f == rs[-1][-1] + 1:
            rs[-1].append(f)
        else:
            rs.append([f])
    return rs


def main():
    game_dir = Path(sys.argv[1])
    archives = archive.find(game_dir)
    texts = later_text_files(archives)
    ids = sorted(texts)
    groups, cur = [], [ids[0]]
    for f in ids[1:]:
        if f - cur[-1] > 300:
            groups.append(cur)
            cur = []
        cur.append(f)
    groups.append(cur)
    english, where = {}, {}
    b = 28
    for g in groups:
        rs = runs(g)
        for k, f in enumerate(rs[0]):
            english[b], where[b] = f, (rs, k)
            b += 1
    exe = archive.find_exe(game_dir).read_bytes()
    u = lambda i: struct.unpack_from("<I", exe, i)[0]
    names = []  # name text ids from the client exe map table, located as in map_files.py / convert.gd
    base = None
    for i in range(0, len(exe) - 124 * 3, 4):
        if u(i) == 10464 and u(i + 2 * 124) == 10478:
            base = i - 146 * 124
            break
    for n in range(898):
        t = u(base + n * 124)
        if t and t // 1024 >= 28:
            names.append(t)
    bork = lambda s: "Bork" in s or len(re.findall(r"(ee|oo|ae)", s)) >= 3
    score = collections.defaultdict(lambda: [0, 0])
    for t in names:
        s = texts.get(english.get(t // 1024), {}).get(t % 1024)
        if s is not None:
            score[t // 1024][0 if len(s) < 45 and not bork(s) else 1] += 1
    out = {}
    for blk, (good, bad) in score.items():
        if good and good / (good + bad) >= 0.8:
            rs, k = where[blk]
            out[str(blk)] = [r[k] for r in rs] if len(rs) == 10 and len({len(r) for r in rs}) == 1 \
                else [english[blk]] + [None] * 9
    (CORE / "text_blocks.json").write_text(json.dumps(out, indent=0) + "\n")
    print("later blocks kept: %d of %d checked; map names they resolve: %d of %d" % (
        len(out), len(score), sum(score[int(k)][0] for k in out), len(names)), file=sys.stderr)


if __name__ == "__main__":
    main()
