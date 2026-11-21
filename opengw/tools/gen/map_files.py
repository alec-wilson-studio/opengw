"""Link every map in the user's client exe map table to its map file, from local data only (MECHANICS.md §8).

A map record's world-map rectangle (the client exe map table, +0x48..+0x54) is the size of its map file's terrain grid at one
pixel per 96-unit cell. So: read every ffna type-3 map file's bounds (chunk 0x2000000C), take its grid size, and
match. Several files can share a size; maps sharing one rectangle share one file.

Several files share a size, so ambiguous maps are settled by terrain: placed by their rects, a map's heights must
correlate with its already-linked neighbours' over the overlap (propagated outward from the unique sizes).
Writes godot/opengw-core/map_files.json, NUMBERS ONLY: {map id: [file id, score, candidates, margin]} (score 1.0 = the
only file of that size, -1 = by elimination, -2 = by file-id proximity (low confidence), else the best neighbour height correlation; candidates = files of that
size; margin = best minus runner-up correlation, the confidence of a terrain link). Usage: python3 tools/gen/map_files.py <game install dir>   (read-only, stdlib, a few minutes)
"""
import collections
import json
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parents[1]))  # archive.py sits in tools/
import archive  # noqa: E402

CORE = Path(__file__).resolve().parents[2] / "godot" / "opengw-core"
MAP_INFO = 0x2000000C
MAP_SIZE, MAP_NAME_AT, RECT_AT = 124, 0x74, 0x48
ANCHOR = (146, 10464, 148, 10478)  # two maps' name text ids that pin the table (as convert.gd)


def map_bounds(a, e):
    """(min_x, min_y, max_x, max_y) of a map file stream, or None: walks chunks in the first 64 KB only."""
    try:
        head = a.read(e, 65536)
    except Exception:
        return None
    if head[:5] != b"ffna\x03":
        return None
    o = 5
    while o + 8 <= len(head):
        cid, size = struct.unpack_from("<II", head, o)
        if cid == MAP_INFO and o + 8 + 21 <= len(head):
            return struct.unpack_from("<4f", head, o + 8 + 5)
        o += 8 + size
    return None


SCRATCH = Path.home() / ".local/share/opengw/scratch/maplink"  # per-user cache, outside the repo


def map_files(archives):
    """{grid (w, h): [file ids]} over every map file (any stream of its chain with a map-info chunk). Cached."""
    cache = SCRATCH / "scan.json"
    if cache.exists():
        return {tuple(json.loads(k)): v for k, v in json.loads(cache.read_text()).items()}
    out = collections.defaultdict(list)
    seen = set()
    for a in archives:
        for e in a.files():
            if not e.file_ids or e.file_ids[0] in seen or e.size < 64:
                continue
            for s in a.chain(e):
                b = map_bounds(a, s)
                if b:
                    w, h = round((b[2] - b[0]) / 96), round((b[3] - b[1]) / 96)
                    out[(w, h)].append(min(e.file_ids))
                    seen.update(e.file_ids)
                    break
    SCRATCH.mkdir(parents=True, exist_ok=True)
    cache.write_text(json.dumps({json.dumps(list(k)): v for k, v in out.items()}))
    return out


def heights(archives, fid):
    """The map file's terrain heights, every 4th cell (rows north first, TEXT/MAP.md tiling), cached; or None."""
    import numpy as np
    path = SCRATCH / ("h%d.npy" % fid)
    if path.exists():
        return np.load(path)
    for a in archives:
        if fid not in a.by_file_id:
            continue
        for s in a.chain(a.entries[a.by_file_id[fid]]):
            try:
                b = a.read(s)
            except Exception:
                continue
            o = 5
            while o + 8 <= len(b):
                cid, size = struct.unpack_from("<II", b, o)
                if cid == 0x20000002:
                    t = b[o + 8:o + 8 + size]
                    p, recs = 8, {}
                    while p < len(t) and t[p] != 0xFF:
                        n = struct.unpack_from("<I", t, p + 1)[0]
                        recs[t[p]] = t[p + 5:p + 5 + n]
                        p += 5 + n
                    w, h = struct.unpack_from("<II", recs[0], 0)
                    tiles = np.frombuffer(recs[1], "<f4").reshape(h // 32, w // 32, 32, 32)
                    grid = tiles.transpose(0, 2, 1, 3).reshape(h, w)[::4, ::4].astype("float32")
                    np.save(path, grid)
                    return grid
                o += 8 + size
    return None


def corr(a, b):
    import numpy as np
    a, b = a.ravel(), b.ravel()
    if a.size < 64 or a.std() < 1 or b.std() < 1:
        return None
    return float(np.corrcoef(a, b)[0, 1])


def overlap(ra, ha, rb, hb):
    """Height correlation of two maps placed by their world-map rects (1 px = 1 cell; arrays every 4th cell)."""
    x1, y1 = max(ra[0], rb[0]), max(ra[1], rb[1])
    x2, y2 = min(ra[2], rb[2]), min(ra[3], rb[3])
    if x2 - x1 < 32 or y2 - y1 < 32:
        return None
    sa = ha[(y1 - ra[1]) // 4:(y2 - ra[1]) // 4, (x1 - ra[0]) // 4:(x2 - ra[0]) // 4]
    sb = hb[(y1 - rb[1]) // 4:(y2 - rb[1]) // 4, (x1 - rb[0]) // 4:(x2 - rb[0]) // 4]
    n0, n1 = min(sa.shape[0], sb.shape[0]), min(sa.shape[1], sb.shape[1])
    return corr(sa[:n0, :n1], sb[:n0, :n1])


def map_table(exe):
    u = lambda i: struct.unpack_from("<I", exe, i)[0]
    for i in range(0, len(exe) - MAP_SIZE * 3, 4):
        if u(i) == ANCHOR[1] and u(i + (ANCHOR[2] - ANCHOR[0]) * MAP_SIZE) == ANCHOR[3]:
            base = i - MAP_NAME_AT - ANCHOR[0] * MAP_SIZE
            break
    else:
        raise SystemExit("map table not found in the client exe")
    rows = []
    for n in range(2000):
        o = base + n * MAP_SIZE
        if n > ANCHOR[2] and (u(o + MAP_NAME_AT) == 0 or u(o + MAP_NAME_AT) > 0x1000000):
            break
        rows.append((n, struct.unpack_from("<4I", exe, o + RECT_AT)))
    return rows


def main():
    game_dir = Path(sys.argv[1])
    archives = archive.find(game_dir)
    by_size = map_files(archives)
    rows = map_table(archive.find_exe(game_dir).read_bytes())
    by_rect = collections.defaultdict(list)
    for n, r in rows:
        if r[2] > r[0] and r[3] > r[1]:
            by_rect[r].append(n)
    out, stats = {}, collections.Counter()
    cand = {r: sorted(by_size.get((r[2] - r[0], r[3] - r[1]), [])) for r in by_rect}
    # rect -> (file, score, candidates, margin). score: 1.0 = only file of that size; -1 = by elimination (its other
    # candidates belong to other rects); else the best neighbour height correlation. margin: best minus runner-up.
    pick = {r: (c[0], 1.0, len(c), 1.0) for r, c in cand.items() if len(c) == 1}
    for threshold in (0.9, 0.9, 0.9, 0.9, 0.8, 0.8):
        for r, c in cand.items():  # elimination: a file belongs to one rect (identical rects are one entry)
            if r not in pick and c:
                left = [f for f in c if f not in {v[0] for k, v in pick.items() if k != r}]
                if len(left) == 1:
                    pick[r] = (left[0], -1, len(c), 0.0)
        for r, c in cand.items():  # terrain: the candidate matching linked neighbours best
            if r in pick or not c:
                continue
            scored = []
            for f in c:
                hf = heights(archives, f)
                if hf is None:
                    continue
                sc = [overlap(r, hf, rn, heights(archives, pick[rn][0])) for rn in pick if rn != r]
                sc = [x for x in sc if x is not None]
                if sc:
                    scored.append((max(sc), f))
            # best first; on a tie (same correlation to 3 places: near-identical files) the lower file id, the base
            # file (55: 13565 over its lantern variant 352808; 400: 157175 over 198987)
            scored.sort(key=lambda t: (-round(t[0], 3), t[1]))
            if scored and scored[0][0] > threshold:
                margin = scored[0][0] - (scored[1][0] if len(scored) > 1 else 0.0)
                pick[r] = (scored[0][1], round(scored[0][0], 3), len(c), round(margin, 3))
    # last, weakest: file-id proximity to neighbouring map ids' files (score -2). Only with <= 3 candidates and
    # within 50 ids; it agrees with the terrain links 51 of 64 times (about 80 %), so it's a low-confidence tier.
    links = {n: pick[r][0] for r, ns in by_rect.items() if r in pick for n in ns}
    for r, c in cand.items():
        if r in pick or not 0 < len(c) <= 3:
            continue
        n0 = by_rect[r][0]
        near = [links[k] for k in range(n0 - 3, n0 + 4) if k in links]
        if near:
            best = min(c, key=lambda f: min(abs(f - x) for x in near))
            if min(abs(best - x) for x in near) <= 50:
                pick[r] = (best, -2, len(c), 0.0)
    for r, ids in by_rect.items():
        if r in pick:
            for n in ids:
                out[str(n)] = list(pick[r])
    for n, r in rows:
        stats[("linked" if str(n) in out else ("no rect" if r[2] <= r[0] else "rect, unresolved"))] += 1
    (CORE / "map_files.json").write_text(json.dumps(out, indent=0) + "\n")
    print("map files by grid size: %d files, %d sizes" % (sum(map(len, by_size.values())), len(by_size)), file=sys.stderr)
    print("table: %d maps, %d linked (%d unique size)" % (len(rows), len(out), sum(v[2] == 1 for v in out.values())),
          file=sys.stderr)
    for k in sorted(stats):
        print("  %s: %d" % (k, stats[k]), file=sys.stderr)
    v = list(out.values())
    print("  by unique size %d, by elimination %d, by file-id proximity %d, by terrain %d (margin < 0.05: %d)" % (
        sum(x[2] == 1 for x in v), sum(x[1] == -1 for x in v), sum(x[1] == -2 for x in v),
        sum(x[2] > 1 and x[1] not in (-1, -2) for x in v),
        sum(x[2] > 1 and x[1] not in (-1, -2) and x[3] < 0.05 for x in v)), file=sys.stderr)


if __name__ == "__main__":
    main()
