#!/usr/bin/env python3
"""QL-1 quit lint: every test block dispatched in godot/tests/test.gd run() ends the run.

A block `if args.has("<flag>")...:` in run() ends when its last statement is get_tree().quit(), _done(), the same written
out (`if m._shot.is_empty(): get_tree().quit()`), or a call (direct, awaited or call_deferred) to a test.gd function
whose last statement ends. An if/elif chain at the end needs an else and every branch ending; a `match` at the end (a
staged test, match Game.test) needs its last stage ending. A trailing bare `return` defers to the statement before it. A hand-over to the next load (log out, restart, map or
dev-menu travel, a character switch, Play on the select screen) also ends the block: its next stage runs there (QL-2).

QT-1: it also fails a lambda that assigns a local of its enclosing function (`var check := func(): ok = ok and good`):
GDScript captures locals by value, so the outer one never changes and such a test printed PASS whatever it found.

Static, no Godot run: python3 opengw/tools/quitlint.py [path/to/test.gd]. Exit 1 on a block that doesn't end and isn't
in ALLOW. It replays the past lost quits (--chaintest, --hovertest, --rechargetest, --loottest) on their
fixes' parents and flags exactly those.
"""
import os
import re
import sys

# Blocks that don't end the run on purpose. A new entry needs its reason.
ALLOW = {
    # views and modifiers: they set something up; --screenshot (main.gd quits after it) or another test ends the run
    "viewchar": "view: a character in front of the camera",
    "camyaw": "modifier: camera angle",
    "campitch": "modifier: camera pitch",
    "devview": "view: the dev menu at start",
    "graphics": "view: Options > Graphics at start",
    "learnall": "modifier: learn the profession's skills (for --ui=skills)",
    "ui": "view: a window at start",
    "select": "view: the character select screen",
    "recruittest": "view: recruit with --hops/--screenshot to see them follow you",
    "timescale": "modifier: Engine.time_scale",
    "xp": "modifier: start with this much XP",
    "attrs": "modifier: attribute points (after --xp)",
    # staged: the block hands over (travel, a character switch, a restart); a later load's stage quits
    "travel": "staged: a zone change (main.dev_travel), the next load reports",
}

ENDERS = re.compile(r"^(await\s+)?(get_tree\(\)\.quit\(|_done\(\))")
# QL-2: a hand-over to the next load (log out, restart, travel, a character switch or Play): a staged test's next stage
# runs there (and is checked as its own block or match arm). Named calls only: a bare .play( is also an animation.
HANDOVER = re.compile(r"^(await\s+)?(?:[\w.]*\.)?(_do_log_out|_restart|compass\.travel|dev\.travel|dev\.switch|sel\.play|"
    r"change_zone|new_character|switch_to)\(")


def indent(line):
    return len(line) - len(line.lstrip("\t"))


def statements(lines, depth):
    """(start, end) line spans of the statements at this tab depth (continuations and nested blocks fold in)."""
    out = []
    for i, ln in enumerate(lines):
        s = ln.strip()
        if not s or s.startswith("#"):
            continue
        if indent(ln) == depth:
            out.append([i, i])
        elif indent(ln) > depth and out:
            out[-1][1] = i
    return out


def functions(src):
    fns, name, body = {}, None, []
    for ln in src.split("\n"):
        mt = re.match(r"^(static\s+)?func\s+(\w+)\s*\(", ln)
        if mt:
            if name:
                fns[name] = body
            name, body = mt.group(2), []
        elif name and ln and not ln.startswith(("\t", " ", "#")):
            fns[name], name, body = body, None, []
        elif name:
            body.append(ln)
    if name:
        fns[name] = body
    return fns


class Lint:
    def __init__(self, src):
        self.fns = functions(src)
        self.memo = {}

    def fn_ends(self, name):
        if name not in self.memo:
            self.memo[name] = False  # recursion guard
            self.memo[name] = self.block_ends(self.fns.get(name, []), 1)
        return self.memo[name]

    def call_ends(self, s):
        """A statement that is (or awaits / defers) a call to a test.gd function that ends."""
        mt = re.match(r"^(await\s+)?(\w+)(\.call_deferred)?\(", s)
        return bool(mt and mt.group(2) in self.fns and self.fn_ends(mt.group(2)))

    def block_ends(self, lines, depth):
        st = statements(lines, depth)
        while st:
            a, b = st[-1]
            head = lines[a].strip()
            if head == "return" and len(st) > 1:  # `_done()` then `return`: the statement before decides
                st.pop()
                continue
            if ENDERS.match(head) or HANDOVER.match(head) or self.call_ends(head):
                return True
            if head == "if m._shot.is_empty():" and self.block_ends(lines[a + 1:b + 1], depth + 1):  # _done(), written out
                return True
            if head.startswith(("if ", "elif ", "else:")):  # every branch of the chain at the end, with an else
                k, chain = len(st) - 1, []
                while k >= 0:
                    h = lines[st[k][0]].strip()
                    chain.insert(0, st[k])
                    if h.startswith("if "):
                        break
                    if not h.startswith(("elif ", "else:")):
                        return False
                    k -= 1
                if not lines[chain[-1][0]].strip().startswith("else:"):
                    return False
                return all(self.block_ends(lines[x + 1:y + 1], depth + 1) for x, y in chain)
            if head.startswith("match "):  # a staged test (match Game.test): its last stage ends; earlier ones hand over
                body = lines[a + 1:b + 1]
                arms = [(x, y) for x, y in statements(body, depth + 1) if not body[x].strip().startswith("_:")]
                return bool(arms) and self.block_ends(body[arms[-1][0] + 1:arms[-1][1] + 1], depth + 2)
            return False
        return False


# QT-1: a lambda that assigns a captured local of its enclosing function. GDScript lambdas capture locals by value, so
# `var check := func(...): ok = ok and good` changes the lambda's own copy and the outer `ok` never changes (the test
# then prints PASS whatever it found). Members (class vars) are fine: the lambda shares self.
LAMBDA = re.compile(r"(?<![\w.])func\s*\(([^)]*)\)\s*(?:->\s*[\w\[\]]+\s*)?:")
ASSIGN = re.compile(r"(?<![\w.\]\)])([A-Za-z_]\w*)\s*(?:[-+*/%|&^]|<<|>>)?=(?!=)")


def _code(line):
    """The line without string literals and its comment (rough: enough for names and '=')."""
    return re.sub(r'"(?:\\.|[^"\\])*"' + r"|'(?:\\.|[^'\\])*'", '""', line).split("#", 1)[0]


def _no_dicts(lines):
    """Lines with dictionary literals blanked (their `key = value` aren't assignments), across lines too."""
    text = "\n".join(lines)
    while True:
        new = re.sub(r"\{[^{}]*\}", lambda m: "()" + "\n" * m.group(0).count("\n"), text)
        if new == text:
            return text.split("\n")
        text = new


def _own_part(rest):
    """A one-line lambda's body: up to the bracket that closes the call it sits in (or a comma at its own level)."""
    depth = 0
    for k, ch in enumerate(rest):
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
            if depth < 0:
                return rest[:k]
        elif ch == "," and depth == 0:
            return rest[:k]
    return rest


def _names(params):
    return {p.split(":")[0].split("=")[0].strip() for p in params.split(",") if p.strip()}


def lambda_captures(src):
    """(function, line number, name) for each assignment inside a lambda to a local or parameter of its function."""
    out = []
    lines = src.split("\n")
    fn, fn_params, fn_start = None, set(), 0
    for i, raw in enumerate(lines):
        mt = re.match(r"^(?:static\s+)?func\s+(\w+)\s*\(([^)]*)\)", raw)
        if mt:
            fn, fn_params, fn_start = mt.group(1), _names(mt.group(2)), i
            continue
        if fn is None or raw.startswith("func") or not raw.startswith("\t"):
            if raw and not raw.startswith(("\t", " ", "#")):
                fn = None
            continue
        code = _code(raw)
        for lm in LAMBDA.finditer(code):
            depth = indent(raw)
            rest = _own_part(code[lm.end():]).strip()
            # a one-line lambda is its rest of line; only a lambda whose body starts on the next line owns the deeper lines
            body = _no_dicts([rest] if rest else [""] + [_code(x) for x in _lambda_tail(lines, i + 1, depth)])
            own = _names(lm.group(1))
            outer = set(fn_params)
            for x in lines[fn_start + 1:i + 1]:  # the function's locals declared up to the lambda
                outer |= set(re.findall(r"\bvar\s+(\w+)", _code(x)))
                outer |= set(re.findall(r"\bfor\s+(\w+)\s+in\b", _code(x)))
            for k, b in enumerate(body):
                own |= set(re.findall(r"\bvar\s+(\w+)", b)) | set(re.findall(r"\bfor\s+(\w+)\s+in\b", b))
                own |= set().union(*[_names(m.group(1)) for m in LAMBDA.finditer(b)]) if LAMBDA.search(b) else set()
                for am in ASSIGN.finditer(re.sub(r"\bvar\s+\w+", "", b)):
                    name = am.group(1)
                    if name in outer and name not in own:
                        out.append((fn, i + 1 + k, name))
    return sorted(set(out))


def _lambda_tail(lines, j, depth):
    """The lines after a lambda's head that belong to it (deeper than the head's line)."""
    tail = []
    while j < len(lines):
        s = lines[j].strip()
        if s and not s.startswith("#") and indent(lines[j]) <= depth:
            break
        tail.append(lines[j])
        j += 1
    return tail


def run_blocks(fns):
    """(flag, body lines) for each top-level `if args.has("flag")...:` block in run()."""
    body = fns["run"]
    out = []
    for a, b in statements(body, 1):
        mt = re.match(r'^\tif args\.has\("(\w+)"\)', body[a])
        if mt:
            out.append((mt.group(1), body[a + 1:b + 1], a))
    return out


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "godot", "tests", "test.gd")
    src = open(path).read()
    lint = Lint(src)
    blocks = run_blocks(lint.fns)
    bad = [(f, at) for f, lines, at in blocks if not lint.block_ends(lines, 2) and f not in ALLOW]
    stale = sorted(set(ALLOW) - {f for f, _, _ in blocks})
    for f, at in bad:
        print("quitlint: FAIL --%s: its run() block (line +%d of run) never quits: end it (or its test function) with"
            " _done() / get_tree().quit()" % (f, at))
    for f in sorted({f for f, lines, _ in blocks if f in ALLOW and lint.block_ends(lines, 2)}):
        print("quitlint: note: --%s ends on its own now; its ALLOW entry can go" % f)
    for f in stale:
        print("quitlint: note: ALLOW lists --%s, which run() no longer dispatches" % f)
    caps = lambda_captures(src)
    for fn, at, name in caps:
        print("quitlint: FAIL %s line %d: a lambda assigns %s, a local of %s; lambdas capture locals by value, so the"
            " outer %s never changes (use an Array/Dictionary holder, or recompute it after)" % (fn, at, name, fn, name))
    print("quitlint: %d test blocks, %d allowed without a quit, %d failing; %d lambda assignments to captured locals" % (
        len(blocks), sum(1 for f, _, _ in blocks if f in ALLOW), len(bad), len(caps)))
    return 1 if bad or caps else 0


if __name__ == "__main__":
    sys.exit(main())
