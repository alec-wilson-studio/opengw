#!/usr/bin/env python3
"""cachediff: which convert parts differ between two converted caches (CD-2).

  cachediff.py CACHE_A CACHE_B [--all]

Compares the two caches file by file and groups the differences by the convert part that writes them (convert.gd
PARTS: map, skills, maps, attributes, text), so a converter change shows which PARTS entry to bump, and a
"byte-identical" claim is one command. JSON files are compared as data, ignoring the conversion timestamp
(terrain.json "converted"); the per-part stamps (version.txt) are reported but not counted. Exit code 0 when no part
differs, 1 when one does. Stdlib only; reads the caches, writes nothing.

Which part writes what (convert.gd): maps/<id>/* -> map; skills.json -> skills; maps.json -> maps; attributes.json ->
attributes; text/*, text_blocks.json -> text. An older cache's models/*.bin, audio/* and chars/* count as map and
character, and its textures/* are shared (map props, the character, skill icons): a texture is put under every part
whose JSON names its file id, else "textures (unreferenced)".
"""
import collections
import hashlib
import json
import os
import sys

IGNORE_KEYS = {"converted"}  # terrain.json: when it was converted


def files(root):
    out = {}
    for d, _, names in os.walk(root):
        for n in names:
            p = os.path.join(d, n)
            out[os.path.relpath(p, root)] = p
    return out


def part_of(rel):
    top = rel.split(os.sep)[0]
    name = os.path.basename(rel)
    if top == "maps":
        return "map %s" % rel.split(os.sep)[1]
    if top in ("models", "audio") or (top == "chars" and name.startswith("prop_")):
        return "map (shared: %s)" % top
    if top == "chars":
        return "character"
    if top == "text" or name == "text_blocks.json":
        return "text"
    if name in ("skills.json", "maps.json", "attributes.json"):
        return name[:-5]
    if name == "version.txt":
        return "stamps"
    return "other: %s" % top


def numbers(x, out):
    """Every integer in a JSON value (texture file ids among them)."""
    if isinstance(x, bool):
        return
    if isinstance(x, (int, float)) and float(x).is_integer():
        out.add(int(x))
    elif isinstance(x, dict):
        for v in x.values():
            numbers(v, out)
    elif isinstance(x, list):
        for v in x:
            numbers(v, out)


def load_json(p):
    try:
        with open(p, encoding="utf-8") as f:
            return json.load(f)
    except (ValueError, UnicodeDecodeError):
        return None


def json_diff(a, b):
    """Top-level keys (or a note) that differ, ignoring IGNORE_KEYS; [] when equal as data."""
    if isinstance(a, dict) and isinstance(b, dict):
        return sorted(k for k in set(a) | set(b) if k not in IGNORE_KEYS and a.get(k) != b.get(k))
    return [] if a == b else ["(value)"]


def digest(p):
    h = hashlib.sha1()
    with open(p, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.digest()


def texture_owners(root):
    """texture file id -> parts whose JSON names it (props.json, chars, skills.json, terrain.json...)."""
    owners = collections.defaultdict(set)
    for rel, p in files(root).items():
        if rel.endswith(".json"):
            j = load_json(p)
            if j is not None:
                ns = set()
                numbers(j, ns)
                part = part_of(rel)
                for n in ns:
                    owners[n].add(part)
    return owners


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    a, b = argv[0], argv[1]
    show_all = "--all" in argv
    fa, fb = files(a), files(b)
    owners = None
    diffs = collections.defaultdict(list)  # part -> [(kind, rel, detail)]
    for rel in sorted(set(fa) | set(fb)):
        if rel not in fb:
            kind, detail = "removed", ""
        elif rel not in fa:
            kind, detail = "added", ""
        else:
            if os.path.getsize(fa[rel]) == os.path.getsize(fb[rel]) and digest(fa[rel]) == digest(fb[rel]):
                continue
            if rel.endswith(".json") or rel.endswith(".txt"):
                ja, jb = load_json(fa[rel]), load_json(fb[rel])
                if ja is not None and jb is not None:
                    keys = json_diff(ja, jb)
                    if not keys:
                        continue  # equal as data (the timestamp, key order)
                    kind, detail = "changed", "keys " + ", ".join(keys[:8])
                else:
                    kind, detail = "changed", ""
            else:
                kind, detail = "changed", "%d -> %d bytes" % (os.path.getsize(fa[rel]), os.path.getsize(fb[rel]))
        part = part_of(rel)
        if rel.split(os.sep)[0] == "textures":
            if owners is None:
                owners = texture_owners(b)
                for k, v in texture_owners(a).items():
                    owners[k] |= v
            try:
                tid = int(os.path.splitext(os.path.basename(rel))[0])
            except ValueError:
                tid = -1
            parts = sorted(p for p in owners.get(tid, ()) if p != "stamps")
            for p in parts or ["textures (unreferenced)"]:
                diffs[p].append((kind, rel, detail))
            continue
        diffs[part].append((kind, rel, detail))
    counted = sorted(p for p in diffs if p != "stamps")
    print("cachediff: %s vs %s: %d files vs %d" % (a, b, len(fa), len(fb)))
    for p in sorted(diffs):
        c = collections.Counter(k for k, _, _ in diffs[p])
        print("  %s: %s" % (p, ", ".join("%d %s" % (c[k], k) for k in ("changed", "added", "removed") if c[k])))
        for kind, rel, detail in diffs[p][: None if show_all else 5]:
            print("    %s %s%s" % (kind, rel, "  (%s)" % detail if detail else ""))
        if not show_all and len(diffs[p]) > 5:
            print("    ... %d more (--all)" % (len(diffs[p]) - 5))
    if not counted:
        print("no part differs (identical apart from timestamps%s)" % (" and stamps" if "stamps" in diffs else ""))
        return 0
    bump = sorted({"map" if p.startswith("map") else p for p in counted if not p.startswith(("other", "textures"))})
    print("parts that differ: %s" % ", ".join(counted))
    if bump:
        print("bump in convert.gd PARTS: %s (text also reruns after skills, maps or attributes)" % ", ".join(bump))
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
