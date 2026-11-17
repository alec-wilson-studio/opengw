#!/usr/bin/env python3
"""fmt_check test: synthetic rows, then the real wire.gd against the real msgdefs.c, whole and with one FMT entry mutated.
Run: python3 -I fmt_check_test.py (from this dir). Exit 1 on a failed row."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fmt_check

MD = '''MsgField GAME_SMSG_0032[4] = {
    {TYPE_MSG_HEADER, 32},
    {TYPE_AGENT_ID, 0},
    {TYPE_VECT2, 0},
    {TYPE_BLOB, 6},
};
MsgField GAME_SMSG_0353[4] = {
    {TYPE_MSG_HEADER, 353},
    {TYPE_STRING_16, 2},
    {TYPE_NESTED_STRUCT, 3},
    {TYPE_DWORD, 0},
};
'''
fails = 0


def row(name, good):
    global fails
    print(('ok   ' if good else 'FAIL ') + name)
    fails += not good


def wire(fmt):
    return 'static var FMT := {\n\t' + fmt + '\n}\n'


row('synthetic: same layout', fmt_check.check(MD, wire('0x20: "IffIH", 0x161: "IHH" + "I".repeat(4),')) == [])
row('synthetic: f for a 4-byte field, a blob as I and H', fmt_check.check(MD, wire('0x20: "fffIH",')) == [])
row('synthetic: I for a float fails', len(fmt_check.check(MD, wire('0x20: "IIfIH",'))) == 1)
row('synthetic: a field short fails', len(fmt_check.check(MD, wire('0x20: "IffI",'))) == 1)
row('synthetic: f for a 2-byte field fails', len(fmt_check.check(MD, wire('0x20: "IffIf",'))) == 1)
row('synthetic: a blob overfilled fails', len(fmt_check.check(MD, wire('0x20: "IffII",'))) == 1)
row('synthetic: a nested count off fails', len(fmt_check.check(MD, wire('0x161: "IHH" + "I".repeat(3),'))) == 1)
row('synthetic: a header not in msgdefs fails', fmt_check.check(MD, wire('0x21: "I",')) == ['0x21: not in msgdefs'])
md, wg = open(fmt_check.MSGDEFS).read(), open(fmt_check.WIRE).read()
n = len(fmt_check.fmts(wg))
row('real: %d FMT entries read, as many as the block lists' % n, n == wg[wg.index('static var FMT'):].split('\n}')[0].count(': "'))
row('real: wire.gd matches msgdefs', fmt_check.check(md, wg) == [])
row('real: 0x20 with one field dropped fails', len(fmt_check.check(md, wg.replace('0x20: "IIBBffHffBffIIIIIIIffffHIffH"', '0x20: "IIBBffHffBffIIIIIIffffHIffH"', 1))) == 1)
row('real: 0x161 with H for B fails', len(fmt_check.check(md, wg.replace('0x161: "IIBBHH', '0x161: "IIBHHH', 1))) == 1)
print('%d failed' % fails)
sys.exit(1 if fails else 0)
