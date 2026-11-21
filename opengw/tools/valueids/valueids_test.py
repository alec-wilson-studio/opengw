#!/usr/bin/env python3
"""valueids_test: the 0x9F-0xA3 table decodes logger rows into who-does-what events. Run: python3 -I valueids_test.py"""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import valueids as v

FAIL = []


def ok(name, cond):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond: FAIL.append(name)


def bits(x): return struct.unpack('<I', struct.pack('<f', x))[0]


T = v.table()
ok('every id names its headers and a source', all(r.get('name') and r.get('headers') and r.get('src') for r in T['ids'].values()))
ok('the five headers are 0x9F-0xA3', sorted(T['headers']) == ['0x9F', '0xA0', '0xA1', '0xA2', '0xA3'])
e = v.decode(0xA0, [4, {'a': 31}, {'a': 42}, 0])
ok('0xA0 4: the first agent attacks the second', e and e['kind'] == 'attack_started' and e['actor'] == 31 and e['target'] == 42)
e = v.decode(0xA0, [60, {'a': 77}, {'a': 2}, 194])
ok('0xA0 60: skill 194 started by 77 on 2', e and e['kind'] == 'skill_activated' and (e['actor'], e['target'], e['skill']) == (77, 2, 194))
e = v.decode(0x9F, [58, {'a': 77}, 0])
ok('0x9F 58: 77 finished its skill', e and e['kind'] == 'skill_finished' and e['actor'] == 77 and e['target'] is None)
e = v.decode(0xA3, [16, {'a': 2}, {'a': 77}, bits(-0.25)])
ok('0xA3 16: 77 hit 2 for a quarter of its health', e and e['kind'] == 'damage' and (e['actor'], e['target']) == (77, 2) and abs(e['value'] + 0.25) < 1e-6)
e = v.decode(0xA2, [34, {'a': 5}, 0.5])
ok('0xA2 34: health as a fraction', e and e['kind'] == 'health' and e['actor'] == 5 and e['value'] == 0.5)
ok('an unknown id is kept, named by number', v.decode(0x9F, [999, {'a': 1}, 0])['kind'] == 'id999')
ok('0xA1 is an effect, not a value id', v.decode(0xA1, [1.0, 2.0, 0, {'a': 9}, 33, 0, 0])['kind'] == 'play_effect')
ok('another header is not decoded', v.decode(0x29, [1, 2]) is None)
rows = [(0, 0xA0, [60, {'a': 77}, {'a': 2}, 194]), (1000, 0x9F, [58, {'a': 77}, 0]),
        (1500, 0xA0, [4, {'a': 77}, {'a': 2}, 0]), (2000, 0xA0, [60, {'a': 77}, {'a': 3}, 194]), (2400, 0x9F, [59, {'a': 77}, 0])]
s = v.summary(rows)[77]
ok('summary: attacks and skills by target, casts timed', s['attacks'] == {2: 1} and s['skills'] == {(194, 2): 1, (194, 3): 1}
   and s['finished'] == 1 and s['stopped'] == 1 and s['cast_ms'] == [1000, 400])
print('%d failed' % len(FAIL))
sys.exit(1 if FAIL else 0)
