#!/usr/bin/env python3
"""logmatch test: synthetic logs with no game text. Run: python3 -I logmatch_test.py (from this dir). Exit 1 on a failed row."""
import json, os, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import logmatch

def log(d, name, recs):
    p = os.path.join(d, name); os.makedirs(p)
    with open(os.path.join(p, 'events-0001.jsonl'), 'w') as f:
        for r in recs: f.write(json.dumps(r) + '\n')
    return p

def sc(t, h, f): return {'d': 'sc', 't': t, 'h': h, 'f': f}

live, ours = [], []
for i in range(20):                          # 0x20: kind f1 differs, speed f2 differs, id f0 is high cardinality
    live.append(sc(1000 + i * 100, 0x20, [i, 9, 12.0])); ours.append(sc(1000 + i * 100, 0x20, [i, 5, 13.0]))
for i in range(4):
    live.append(sc(5000 + i, 0xE9, [1, 100])); ours.append(sc(5000 + i, 0xE9, [1, 0, 7]))   # f1 value; ours has an extra field
live += [sc(6000 + i, 0x25, [i]) for i in range(3)]                  # missing
ours += [sc(6000 + i, 0x1A, [i]) for i in range(2)]                  # cut
live += [sc(7000, 0x6E, [1]), sc(7001, 0x48, [1])]                   # order: 48 after 6E in live
ours += [sc(7001, 0x48, [1]), sc(7002, 0x6E, [1])]                   # before it in ours
for recs, v in ((live, 20), (ours, 25)):    # a shared model: its 0x9F 41 differs; the global set is too varied to flag
    recs.append(sc(8100, 0x20, [900, 77, 1, 0]))
    recs += [sc(8200 + i, 0x9F, [41, {'a': 900}, v]) for i in range(2)] + [sc(8250, 0x9F, [42, {'a': 900}, 100])]
    recs += [sc(8300 + i, 0x9F, [41, {'a': 1000 + i}, 1000 + i]) for i in range(40)]
live += [sc(9000, 0x70, [{'a': 1}, 5, 0, 7, 6, 8]), sc(9001, 0x70, [{'a': 2}, 50, 0, 70, 60, 80])]   # ids ascend in ours, not in live
ours += [sc(9000, 0x70, [{'a': 1}, 5, 0, 6, 7, 8]), sc(9001, 0x70, [{'a': 2}, 50, 0, 60, 70, 80])]
live.append({'d': 'sc', 't': 8000, 'h': 0x2B, 'x': 'drop'})         # header-only: counts for missing, not for values
with tempfile.TemporaryDirectory() as d:
    a = log(d, 'S1', live + [{'d': 'snap', 'map': 1}]); b = log(d, 'S2', ours + [{'d': 'snap', 'map': 1}])
    assert logmatch.main([a, b, '--out', d, '--opcodes', '/nonexistent', '--ledger', '/nonexistent']) == 0
    txt = open(os.path.join(d, 'S1.match.md')).read()
want = ['0x25 ?: live 3 messages, ours none', '0x2B ?: live 1 messages', '0x1A ?: ours 2 messages, live none',
        '0xE9 ?: live {', '0x20 ?', 'f1: live {9, 77} vs ours {5, 77}', 'f2: live {1, 12.0} vs ours {1, 13.0}', 'f1: live {100} vs ours {0}',
        'equipment', 'f2 where f0=41 for model 77: live {20} vs ours {25}', '0x70 ? field order', 'live 20<6E<48 x1 vs ours 20<48<6E', 'snap maps {1: 1}']
bad = [w for w in want if w not in txt]
bad += ['id field listed' for l in txt.splitlines() if 'f0:' in l]
with tempfile.TemporaryDirectory() as d:    # names: the ledger's server-to-client rows first, GWCA's marked *, a client-to-server row ignored
    open(os.path.join(d, 'led.md'), 'w').write('## Used: server to client, bridge rows\n| 0x25 | OUR_NAME / GWCA OTHER | u32 |\n| 0x56 | (no OT name) | u32 |\n## Used: client to server (game)\n| 0x1A | CLIENT_ONLY | u32 |\n## Unused: every other server-to-client message (1)\n- 0x2B LINE_NAME: unused (handler 1)\n')
    open(os.path.join(d, 'ops.h'), 'w').write('#define GAME_SMSG_OTHER (0x25)\n#define GAME_SMSG_STATS (0x56)\n#define GAME_SMSG_FALLBACK (0x1A)\n')
    a = log(d, 'S3', [sc(1, h, [1]) for h in (0x25, 0x56, 0x1A, 0x2B)]); b = log(d, 'S4', [sc(1, 0x99, [1])])
    assert logmatch.main([a, b, '--out', d, '--opcodes', os.path.join(d, 'ops.h'), '--ledger', os.path.join(d, 'led.md')]) == 0
    t3 = open(os.path.join(d, 'S3.match.md')).read()
for w in ('0x25 OUR_NAME:', '0x2B LINE_NAME:', '0x56 STATS*:', '0x1A FALLBACK*:'):
    want.append(w)
    bad += [] if w in t3 else [w]
bad += ['a GWCA name beat the ledger' for w in ('0x25 OTHER',) if w in t3]
for w in bad: print('FAIL missing:', w)
print(txt if bad else 'logmatch_test: %d rows ok' % len(want))
sys.exit(1 if bad else 0)
