#!/usr/bin/env python3
"""The skill code split moves whole functions and nothing else (giants batch 4, part B).

generic_skill.gd is the name every caller preloads; it may be the top of a chain of files, each `extends` the one below it
(static functions, consts and static vars are inherited). This reads the chain from generic_skill.gd down and the base file
from git (splitcheck.json rev) and fails unless: the multiset of (function, text) is identical (a move cannot edit a body), the
top-level const and static var lines are identical, a name is defined once, no file is over 1000 lines, and no function calls a
name that only a file above it defines (a lower file cannot see its children).
Usage: splitcheck.py"""
import collections, json, os, re, subprocess, sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
GODOT = os.path.join(ROOT, "godot")
CFG = json.load(open(os.path.join(ROOT, "tools", "splitcheck.json")))
LIMIT = 1000


def parse(text):
    lines = text.split("\n")
    starts = [i for i, l in enumerate(lines) if re.match(r"(static )?func ", l)]
    funcs = []
    for k, s in enumerate(starts):
        e = starts[k + 1] if k + 1 < len(starts) else len(lines)
        j = s + 1
        while j < e and (lines[j] == "" or lines[j][0] in " \t"):
            j += 1
        while j > s + 1 and lines[j - 1] == "":
            j -= 1
        funcs.append((re.match(r"(?:static )?func (\w+)", lines[s]).group(1), "\n".join(lines[s:j])))
    tops, i = [], 0
    while i < len(lines):
        if re.match(r"(const|static var) ", lines[i]):
            blk = [lines[i]]
            while sum(x.count(c) for x in blk for c in "{[(") != sum(x.count(c) for x in blk for c in "}])"):
                i += 1
                blk.append(lines[i])
            tops.append("\n".join(blk))
        i += 1
    return funcs, tops


def chain():
    files, path = [], "generic_skill.gd"
    while path:
        text = open(os.path.join(GODOT, path)).read()
        files.append((path, text))
        m = re.search(r'^extends "res://([\w/]+\.gd)"', text, re.M)
        path = m.group(1) if m else None
    return files  # top first


def main():
    base = subprocess.run(["git", "show", CFG["rev"] + ":opengw/godot/generic_skill.gd"], capture_output=True, text=True, cwd=ROOT, check=True).stdout
    bf, bt = parse(base)
    files = chain()
    bad, nf, nt, where = [], [], [], {}
    for path, text in files:
        f, t = parse(text)
        nf += f
        nt += t
        n = text.count("\n") + 1
        if n > LIMIT:
            bad.append(f"{path}: {n} lines, over {LIMIT}")
        for name, _ in f:
            if name in where:
                bad.append(f"{name}: defined in {where[name]} and {path}")
            where[name] = path
    if collections.Counter(nf) != collections.Counter(bf):
        a, b = collections.Counter(nf), collections.Counter(bf)
        bad += [f"function changed or added: {k[0]}" for k in (a - b)] + [f"function lost: {k[0]}" for k in (b - a)]
    if collections.Counter(nt) != collections.Counter(bt):
        bad.append("top-level const / static var lines differ from the base")
    rank = {p: i for i, (p, _) in enumerate(reversed(files))}  # 0 = the bottom
    for path, text in files:
        f, _ = parse(text)
        for name, body in f:
            for c in set(re.findall(r"(?<![\.\w])(\w+)\(", body)):
                if c in where and rank[where[c]] > rank[path]:
                    bad.append(f"{path}: {name} calls {c}, defined above it in {where[c]}")
    if bad:
        print("splitcheck:\n  " + "\n  ".join(bad))
        return 1
    print(f"splitcheck: ok, {len(bf)} functions in {len(files)} file(s), largest {max(t.count(chr(10)) + 1 for _, t in files)} lines")
    return 0


sys.exit(main())
