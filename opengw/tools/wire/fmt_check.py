#!/usr/bin/env python3
"""fmt_check: wire.gd's FMT against OpenTyria's msgdefs.c (GAME_SMSG, the client's own descriptors, made by OT's
tools/packet.py), field by field. Allowed: f for a 4-byte field (the descriptors don't mark floats), and any run of
fields that fills a blob. Exit 1 with one line per header that differs.
Run: python3 -I fmt_check.py [msgdefs.c [wire.gd]]"""
import os, re, sys

MSGDEFS = '${OPENGW_RELAY_REPO:-../OpenTyria}/code/OpenTyria/msgdefs.c'
WIRE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/modules/bridge/wire.gd')
ONE = {'AGENT_ID': 'I', 'DWORD': 'I', 'FLOAT': 'f', 'VECT2': 'ff', 'VECT3': 'fff', 'BYTE': 'B', 'WORD': 'H'}
SIZE = {'B': 1, 'H': 2, 'I': 4, 'f': 4}


def defs(text):
    """{header: [(type, length)]} for GAME_SMSG, the header field left out."""
    return {int(h): [(t, int(n)) for t, n in re.findall(r'\{TYPE_(\w+), (\d+)\}', body)][1:]
            for h, body in re.findall(r'MsgField GAME_SMSG_(\d+)\[\d+\] = \{(.*?)\};', text, re.S)}


def fmts(text):
    """{header: FMT string} from wire.gd's FMT block ("X", "X".repeat(n), joined by +)."""
    block = text[text.index('static var FMT := {'):]
    block = block[:block.index('\n}')]
    out = {}
    for h, expr in re.findall(r'(0x[0-9A-F]+): ((?:"\w*"(?:\.repeat\(\d+\))?(?: \+ )?)+)', block):
        out[int(h, 16)] = ''.join(s * int(n or 1) for s, n in re.findall(r'"(\w*)"(?:\.repeat\((\d+)\))?', expr))
    return out


def expect(fields):
    """The descriptor as a list of tokens: one FMT char, or ('blob', bytes)."""
    out = []
    for i, (t, n) in enumerate(fields):
        if t in ONE: out += list(ONE[t])
        elif t == 'BLOB': out.append(('blob', n))
        elif t == 'STRING_16': out += ['I'] + ['H'] * n
        elif t.startswith('ARRAY_'): out += ['I'] + [{'8': 'B', '16': 'H', '32': 'I'}[t[6:]]] * n
        elif t == 'NESTED_STRUCT': return out + ['I'] + expect(fields[i + 1:]) * n  # a u32 count, then n of the rest
        else: raise ValueError(t)
    return out


def match(ours, want):
    i = 0
    for w in want:
        if isinstance(w, tuple):
            got = 0
            while got < w[1] and i < len(ours): got += SIZE[ours[i]]; i += 1
            if got != w[1]: return False
        elif i >= len(ours) or not (ours[i] == w or (ours[i] == 'f' and w == 'I')): return False
        else: i += 1
    return i == len(ours)


def check(msgdefs_text, wire_text):
    d = defs(msgdefs_text)
    return ['0x%X: %s' % (h, 'not in msgdefs' if h not in d else 'FMT %s, msgdefs %s' % (f, d[h]))
            for h, f in sorted(fmts(wire_text).items()) if h not in d or not match(f, expect(d[h]))]


if __name__ == '__main__':
    md, wg = (sys.argv[1:] + [MSGDEFS, WIRE][len(sys.argv) - 1:])[:2]
    bad = check(open(md).read(), open(wg).read())
    print('\n'.join(bad) or 'fmt_check: %d headers match msgdefs' % len(fmts(open(wg).read())))
    sys.exit(1 if bad else 0)
