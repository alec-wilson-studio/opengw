#!/usr/bin/env python3
"""doccheck: every path and flag token in opengw/docs/*.md must be real (stdlib only).

A path token (`tools/...`, `godot/...`, `docs/...`, relative to opengw/) must exist under opengw/.
A flag token (`--name`) must appear in a .gd, .sh or .py file of the tree, as `--name`, or as the quoted name
in tests/test.gd (where test flags are registered as "name"), or in tools/doccheck-allow.txt (one token per line,
`# reason` after it). Prints each unknown token as `file:line token` and exits 1 if any.
The hooks table between the hooks:begin and hooks:end markers in docs/MODDING.md must equal `opengw hooks --md`.
A path token is not part of an absolute path (`/srv/...`) or of an `opengw/...` path. Placeholders (`<x>`, `{a,b}`,
`*`, `$VAR`) are not names and are skipped.
usage: python3 opengw/tools/doccheck.py   (any working directory)
"""
import glob
import os
import re
import subprocess
import sys

OPENGW = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
TREE = os.path.dirname(OPENGW)
PATH_RE = re.compile(r"(?<![/\w.-])(?:tools|godot|docs)/\S+")
FLAG_RE = re.compile(r"--[a-z][a-z0-9-]+")
TRAIL = "`.,;:)]}'\"|*"
PLACEHOLDER = re.compile(r"[<{*$]")


def allowed():
    """The flags named in tools/doccheck-allow.txt (text before a `#`)."""
    path = os.path.join(OPENGW, "tools", "doccheck-allow.txt")
    if not os.path.exists(path):
        return set()
    with open(path, encoding="utf-8") as f:
        return {line.split("#", 1)[0].strip() for line in f} - {""}


def code_text():
    """All .gd, .sh and .py text in the tree except this file, joined (flags are looked up in it)."""
    parts = []
    me = os.path.realpath(__file__)
    paths = [p for ext in ("gd", "sh", "py") for p in glob.glob(os.path.join(TREE, "**", "*." + ext), recursive=True)]
    paths.append(os.path.join(OPENGW, "plugin", "opengw-modding", "bin", "opengw"))  # the opengw command has no extension
    for path in paths:
        if os.path.realpath(path) == me:
            continue
        with open(path, encoding="utf-8", errors="replace") as f:
            parts.append(f.read())
    return "\n".join(parts)


def hooks_table_error():
    """One line when the hooks table in MODDING.md differs from `opengw hooks --md`; None when they agree."""
    md = os.path.join(OPENGW, "docs", "MODDING.md")
    with open(md, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"<!-- hooks:begin -->(.*?)<!-- hooks:end -->", text, re.S)
    if m is None:
        return "docs/MODDING.md: no hooks:begin / hooks:end markers"
    out = subprocess.run([sys.executable, os.path.join(OPENGW, "tools", "opengw"), "hooks", "--md"],
                         stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    if out.returncode != 0:
        return "docs/MODDING.md: opengw hooks --md failed (rc %d): %s" % (out.returncode, out.stderr.strip())
    if m.group(1).strip("\n") != out.stdout.strip("\n"):
        return "docs/MODDING.md: hooks table differs from opengw hooks --md (regenerate it)"
    return None


def main():
    err = hooks_table_error()
    if err:
        print(err)
        return 1
    code = code_text()
    with open(os.path.join(OPENGW, "godot", "tests", "test.gd"), encoding="utf-8") as f:
        tests = f.read()  # a quoted name counts as a flag only here, where test flags are registered
    allow = allowed()
    unknown = 0
    for doc in sorted(glob.glob(os.path.join(OPENGW, "docs", "*.md"))):
        rel = os.path.relpath(doc, OPENGW)
        with open(doc, encoding="utf-8") as f:
            for n, line in enumerate(f, 1):
                for m in PATH_RE.finditer(line):
                    tok = m.group(0).split("#", 1)[0].rstrip(TRAIL)
                    if PLACEHOLDER.search(tok) or not tok:
                        continue
                    if not os.path.exists(os.path.join(OPENGW, tok)):
                        print("%s:%d %s" % (rel, n, tok))
                        unknown += 1
                for m in FLAG_RE.finditer(line):
                    tok = m.group(0)
                    if tok not in allow and tok not in code and '"%s"' % tok[2:] not in tests:
                        print("%s:%d %s" % (rel, n, tok))
                        unknown += 1
    print("%d unknown tokens" % unknown)
    return 1 if unknown else 0


if __name__ == "__main__":
    sys.exit(main())
