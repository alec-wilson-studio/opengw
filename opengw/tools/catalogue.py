#!/usr/bin/env python3
"""catalogue: a re-runnable inventory of the game's Gw.dat and Gw.snapshot archives.

Stdlib only. Reads the archives through archive.py (this folder) and never writes to them.

  catalogue.py --gamedir DIR --cache CACHEDIR [--dat FILE] [--convert-log LOG] --out OUTROOT

Each run writes OUTROOT/<YYYYMMDD-HHMM>/ (with -2, -3... appended if that minute already has a run):
  catalogue.tsv  one row per file id
  summary.md     totals, per-type decode status, failures, cache files used, diff against the previous run
  diff.tsv       added / removed / changed file ids against the previous run (only if there is one)
OUTROOT/latest.txt names the newest run. Old runs are never deleted.
"""
import argparse
import collections
import datetime
import glob
import json
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # python3 -I drops the script folder
import archive  # noqa: E402

DECODER_TYPES = {"ffna-map", "ffna-model", "dds", "mp3?", "text", "amat", "ffna-type8"}
FAIL_WORDS = re.compile(r"didn't parse|undecodable|failed|no usable|error|skipped", re.I)
ID_RE = re.compile(r"\b(?:texture|model|map file|animation|file) (\d+)\b")  # the converter names the failed file first
COLS = ["archive", "file_id", "mft_index", "type", "size", "crc", "referenced_by", "decodes", "why"]


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def ints(x):
    """Every int inside a (nested) list."""
    if isinstance(x, bool) or x is None:
        return
    if isinstance(x, int):
        yield x
    elif isinstance(x, list):
        for v in x:
            yield from ints(v)


def cache_refs(cache):
    """file id -> set of tokens, from the cache's own json (only keys that hold file ids)."""
    refs = collections.defaultdict(set)
    used = collections.Counter()
    for p in sorted(glob.glob(os.path.join(cache, "maps", "*", "props.json"))):
        used["maps/*/props.json"] += 1
        for m in load(p).get("models", []):
            for i in ints([m.get("file_id"), m.get("textures")]):
                refs[i].add("map:" + os.path.basename(os.path.dirname(p)))
    for p in sorted(glob.glob(os.path.join(cache, "effects", "*.json"))):
        used["effects/*.json"] += 1
        for i in ints(load(p).get("textures")):
            refs[i].add("effect:" + os.path.splitext(os.path.basename(p))[0])
    for key, s in load(os.path.join(cache, "skills.json")).items():
        used["skills.json"] += 1
        for i in ints([s.get("icon"), s.get("icon_tex")]):
            refs[i].add("skill:" + key)
    used["maps.json, attributes.json, text_blocks.json (not read for ids)"] = 0
    return refs, used


def cache_ids(cache):
    """Numeric file and folder names anywhere in the cache: the ids that have output."""
    have = set()
    for _root, dirs, files in os.walk(cache):
        for name in dirs + files:
            head = name.split(".")[0]
            if head.isdigit():
                have.add(int(head))
    return have


def convert_failures(path):
    """file id -> reason, and reason -> count, from our converter's failure lines."""
    fails, reasons = {}, collections.Counter()
    if not path:
        return fails, reasons
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            if not line.startswith("opengw data:") or not FAIL_WORDS.search(line):
                continue
            text = " ".join(line.replace("opengw data:", "").split())
            m = ID_RE.search(text)
            if not m:  # a summary line such as "0 failed" or a non-file id, not a failed file
                continue
            reason = re.sub(r"\b\d+\b", "", text).strip()[:100]
            reasons[reason] += 1
            fails.setdefault(int(m.group(1)), reason)
    return fails, reasons


def decode_status(fid, typ, have, fails):
    if fid in have:
        return "yes", ""
    if fid in fails:
        return "failed", fails[fid]
    if typ in DECODER_TYPES or typ.startswith(("ATEX-", "ATTX-")):
        return "decoder", "not used by pre-war"
    return "no", "no decoder for %s" % typ


def clean(x):
    return " ".join(str(x).split())


def latest_run(out):
    try:
        with open(os.path.join(out, "latest.txt"), encoding="utf-8") as f:
            run = os.path.join(out, f.read().strip())
    except OSError:
        return None
    return run if os.path.exists(os.path.join(run, "catalogue.tsv")) else None


def new_run(out):
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M")
    run, n = os.path.join(out, stamp), 2
    while os.path.exists(run):
        run = os.path.join(out, "%s-%d" % (stamp, n))
        n += 1
    os.makedirs(run)
    return run


def load_tsv(path):
    rows = {}
    with open(path, encoding="utf-8") as f:
        next(f)
        for line in f:
            c = line.rstrip("\n").split("\t")
            rows[(c[0], int(c[1]))] = c
    return rows


def diff(old, rows):
    """(change, key, old row, new row) for every file id added, removed or changed (size, crc or type)."""
    new = {(r[0], r[1]): r for r in rows}
    out = []
    for k, r in new.items():
        o = old.get(k)
        if o is None:
            out.append(("added", k, None, r))
        elif (o[3], o[4], o[5]) != (clean(r[3]), clean(r[4]), clean(r[5])):
            out.append(("changed", k, o, r))
    out += [("removed", k, o, None) for k, o in old.items() if k not in new]
    return out


def pct(n, total):
    return "%.1f" % (100.0 * n / total) if total else "0.0"


def table(head, rows):
    out = ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)]
    out += ["| " + " | ".join(clean(c) for c in r) + " |" for r in rows]
    return out


def summary(run, a, dat_path, arcs, rows, reasons, used, have, prev, changes, elapsed):
    status = collections.Counter(r[7] for r in rows)
    total = len(rows)
    by_type = collections.defaultdict(collections.Counter)
    size_no, bytes_no = collections.Counter(), collections.Counter()
    for r in rows:
        by_type[r[3]][r[7]] += 1
        if r[7] == "no":
            size_no[r[3]] += 1
            bytes_no[r[3]] += int(r[4])
    tcount = collections.Counter({t: sum(c.values()) for t, c in by_type.items()})
    top = [t for t, _ in tcount.most_common(30)]
    per_type = [[t, tcount[t]] + [pct(by_type[t][s], tcount[t]) for s in ("yes", "decoder", "failed", "no")]
                for t in top]
    other = [t for t in by_type if t not in top]
    if other:
        n = sum(tcount[t] for t in other)
        per_type.append(["(%d other types)" % len(other), n] + [
            pct(sum(by_type[t][s] for t in other), n) for s in ("yes", "decoder", "failed", "no")])
    lines = [
        "# Catalogue %s" % os.path.basename(run), "",
        "- gamedir: `%s`" % a.gamedir, "- dat: `%s`" % dat_path, "- cache: `%s`" % a.cache,
        "- convert-log: `%s`" % (a.convert_log or "-"), "- elapsed: %.0f s" % elapsed, "",
        "## Totals", "",
    ]
    lines += table(["archive", "data entries", "file ids", "bytes (stored)"],
                   [[lab, n, ids, b] for lab, (n, ids, b) in arcs.items()]) + [""]
    lines += table(["decodes", "file ids", "share %"],
                   [[s, status[s], pct(status[s], total)] for s in ("yes", "decoder", "failed", "no")]) + [""]
    lines += ["## Per type (top 30 by count; % of that type's ids)", ""]
    lines += table(["type", "ids", "% yes", "% decoder", "% failed", "% no"], per_type) + [""]
    lines += ["## Types we cannot read", ""]
    lines += table(["type", "ids", "stored bytes"],
                   [[t, size_no[t], bytes_no[t]] for t, _ in size_no.most_common(30)]) + [""]
    lines += ["## Pre-war convert failures (from --convert-log)", ""]
    lines += table(["count", "reason"], [[n, r] for r, n in reasons.most_common(40)]) if reasons else ["(none)"]
    lines += ["", "## Cache files used for referenced_by and decodes", ""]
    lines += ["- %s: %d files" % (k, v) if v else "- %s" % k for k, v in used.items()]
    lines += ["- cache ids with output (numeric names): %d" % len(have), ""]
    lines += ["## Diff", ""]
    if prev is None:
        lines.append("No earlier run in OUTROOT: no diff.")
    else:
        kinds = collections.Counter(c[0] for c in changes)
        lines.append("Against `%s`: added %d, removed %d, changed %d." % (
            os.path.basename(prev), kinds["added"], kinds["removed"], kinds["changed"]))
        lines.append("")
        ct = collections.defaultdict(collections.Counter)
        for c, _k, o, r in changes:
            ct[(o or r)[3]][c] += 1
        lines += table(["type", "added", "removed", "changed"],
                       [[t, c["added"], c["removed"], c["changed"]] for t, c in
                        sorted(ct.items(), key=lambda kv: -sum(kv[1].values()))[:20]])
    return "\n".join(lines) + "\n"


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--gamedir", required=True)
    p.add_argument("--cache", required=True)
    p.add_argument("--dat", help="read this file in place of GAMEDIR/Gw.dat (for the pre-image diff)")
    p.add_argument("--convert-log")
    p.add_argument("--out", required=True)
    a = p.parse_args(argv)
    t0 = time.time()
    os.makedirs(a.out, exist_ok=True)
    prev = latest_run(a.out)
    refs, used = cache_refs(a.cache)
    have = cache_ids(a.cache)
    fails, reasons = convert_failures(a.convert_log)
    dat_path = a.dat or os.path.join(a.gamedir, "Gw.dat")
    rows, arcs = [], collections.OrderedDict()
    for label, path in (("Gw.dat", dat_path), ("Gw.snapshot", os.path.join(a.gamedir, "Gw.snapshot"))):
        arc = archive.Archive(path)
        types = {}
        for fid, idx in sorted(arc.by_file_id.items()):
            e = arc.entries[idx]
            if idx not in types:
                types[idx] = archive.entry_type(arc, e)
            status, why = decode_status(fid, types[idx], have, fails)
            rows.append([label, fid, idx, types[idx], e.size, "%08x" % e.crc,
                         ";".join(sorted(refs.get(fid, ()))), status, clean(why)])
        arcs[label] = (len(arc.files()), len(arc.by_file_id), os.path.getsize(path))
        arc.f.close()
    run = new_run(a.out)
    with open(os.path.join(run, "catalogue.tsv"), "w", encoding="utf-8") as f:
        f.write("\t".join(COLS) + "\n")
        for r in rows:
            f.write("\t".join(clean(c) for c in [r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8]]) + "\n")
    changes = []
    if prev:
        changes = diff(load_tsv(os.path.join(prev, "catalogue.tsv")), rows)
        with open(os.path.join(run, "diff.tsv"), "w", encoding="utf-8") as f:
            f.write("\t".join(["change", "archive", "file_id", "old_type", "new_type", "old_size", "new_size",
                               "old_crc", "new_crc"]) + "\n")
            for c, k, o, r in changes:
                f.write("\t".join(clean(x) for x in [
                    c, k[0], k[1], o[3] if o else "", r[3] if r else "", o[4] if o else "",
                    r[4] if r else "", o[5] if o else "", r[5] if r else ""]) + "\n")
    text = summary(run, a, dat_path, arcs, rows, reasons, used, have, prev, changes, time.time() - t0)
    with open(os.path.join(run, "summary.md"), "w", encoding="utf-8") as f:
        f.write(text)
    with open(os.path.join(a.out, "latest.txt"), "w", encoding="utf-8") as f:
        f.write(os.path.basename(run) + "\n")
    print("%s: %d file ids, %d changes vs %s (%.0f s)" % (
        run, len(rows), len(changes), os.path.basename(prev) if prev else "none", time.time() - t0))
    return 0


if __name__ == "__main__":
    sys.exit(main())
