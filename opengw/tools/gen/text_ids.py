"""Link our opengw-core ids to plain strings in the user's game text files (docs/formats/TEXT.md).

Writes godot/opengw-core/text_ids.json: NUMBERS ONLY, {category: {our id: [text file id, record index]}}. The game reads
the string itself from the user's install at runtime (convert.gd text_block). Matching uses the names opengw-core already
has; no text is written anywhere by this tool. Plain (flags 0x10) records only; encrypted records are not touched.

Map and skill names are NOT in git: they come from <names.json>, a scratch file outside git,
{"map" | "skill": [{"new": our id, "name": display name}]}.

Usage: python3 tools/gen/text_ids.py <game install dir> <names.json>     (read-only; stdlib only; a few minutes for the snapshot scan)
"""
import collections
import json
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parents[1]))  # archive.py sits in tools/
import archive  # noqa: E402

CORE = Path(__file__).resolve().parents[2] / "godot" / "opengw-core"
PLAIN = 0x10


def text_records(b):
    """The 1024 records of a text file as (flags, bytes), or None if b isn't one."""
    out, o = [], 0
    while o + 6 <= len(b) and len(out) < 1024:
        size, _, flags = struct.unpack_from("<HHH", b, o)
        if size < 6 or o + size > len(b):
            return None
        out.append((flags, b[o + 6:o + size]))
        o += size
    return out if len(out) == 1024 and len(b) - o <= 2 else None


def plain_strings(archives):
    """{plain string: [(file id, index), ...]} over every text file of the archives."""
    found = collections.defaultdict(list)
    for a in archives:
        for e in a.files():
            if e.size > 400000 or not e.file_ids:
                continue
            try:
                head = a.read(e, 64)
                if len(head) < 6 or struct.unpack_from("<H", head, 4)[0] not in range(5, 17):
                    continue
                recs = text_records(a.read(e))
            except Exception:  # not a text file (or an undecodable stream): skip
                continue
            for i, (flags, data) in enumerate(recs or ()):
                if flags == PLAIN:
                    found[data.decode("utf-16le", "replace")].append((min(e.file_ids), i))
    return found


def main():
    game_dir = Path(sys.argv[1])
    archives = archive.find(game_dir)
    found = plain_strings(archives)
    out = {}
    names = json.loads(Path(sys.argv[2]).read_text())
    for cat in ("skills", "maps", "items"):
        rows = names[{"skills": "skill", "maps": "map"}[cat]] if cat != "items" else json.loads((CORE / "items.json").read_text())
        hits = {str(r["new" if cat != "items" else "id"]): found.get(r["name"], []) for r in rows}
        # one text file per category where possible: the file holding most of the category's names
        votes = collections.Counter(f for h in hits.values() for f in {f for f, _ in h})
        out[cat] = {}
        for k, h in hits.items():
            if h:
                out[cat][k] = list(max(h, key=lambda fi: (votes[fi[0]], -fi[0], -fi[1])))
        print(f"{cat}: {len(out[cat])}/{len(rows)} linked", file=sys.stderr)
    (CORE / "text_ids.json").write_text(json.dumps(out, indent=1) + "\n")


if __name__ == "__main__":
    main()
