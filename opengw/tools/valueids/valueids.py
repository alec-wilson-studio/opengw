#!/usr/bin/env python3
"""valueids: decode the logger's 0x9F-0xA3 rows (agent attribute updates) with valueids.json into who-does-what events. A reader: exit 0.
usage: valueids.py [--json OUT] LOG...      LOG: an events-*.jsonl or a session dir of them
Prints per actor: attack starts by target, skill starts by (skill, target), finished / stopped counts and cast times (start to finish
or stop). Logs stay local: only agent numbers, skill ids and counts are printed."""
import collections, glob, json, os, statistics, struct, sys

HERE = os.path.dirname(os.path.abspath(__file__))
STARTS = {'skill_activated', 'attack_skill_activated', 'instant_skill_activated'}
ENDS = {'skill_finished': 'finished', 'attack_skill_finished': 'finished', 'skill_stopped': 'stopped', 'attack_skill_stopped': 'stopped'}


def table(path=os.path.join(HERE, 'valueids.json')):
    return json.load(open(path))


T = table()
HEADERS = {int(k, 16): v for k, v in T['headers'].items()}


def agent(x): return x.get('a') if isinstance(x, dict) else x


def num(x):
    """a float field: as logged, or from its u32 bits"""
    if isinstance(x, int): return struct.unpack('<f', struct.pack('<I', x & 0xFFFFFFFF))[0]
    return x


def decode(h, f):
    """{kind, actor, target, value, skill} for a 0x9F-0xA3 row, else None"""
    hd = HEADERS.get(h)
    if hd is None or not f: return None
    if h == 0xA1:
        return {'kind': 'play_effect', 'actor': agent(f[3]) if len(f) > 3 else None, 'target': None, 'value': f[4] if len(f) > 4 else None, 'skill': None}
    row = dict(zip(hd['fields'], f))
    kind = T['ids'].get(str(row['id']), {}).get('name', 'id%s' % row['id'])
    val = num(row.get('value')) if h in (0xA2, 0xA3) else row.get('value')
    return {'kind': kind, 'actor': agent(row.get('actor')), 'target': agent(row.get('target')), 'value': val,
            'skill': val if kind in STARTS else None}


def summary(rows):
    """{actor: {attacks {target: n}, skills {(skill, target): n}, finished, stopped, cast_ms [..]}} from (t ms, h, f) rows"""
    out = collections.defaultdict(lambda: {'attacks': collections.Counter(), 'skills': collections.Counter(), 'finished': 0, 'stopped': 0, 'cast_ms': []})
    open_at = {}
    for t, h, f in rows:
        e = decode(h, f)
        if not e or e['actor'] is None: continue
        s = out[e['actor']]
        if e['kind'] == 'attack_started': s['attacks'][e['target']] += 1
        elif e['kind'] in STARTS:
            s['skills'][(e['skill'], e['target'])] += 1
            open_at[e['actor']] = t
        elif e['kind'] in ENDS:
            s[ENDS[e['kind']]] += 1
            if e['actor'] in open_at: s['cast_ms'].append(t - open_at.pop(e['actor']))
    return {a: {k: dict(v) if isinstance(v, collections.Counter) else v for k, v in s.items()} for a, s in out.items()}


def load(p):
    fs = sorted(glob.glob(os.path.join(p, 'events-*.jsonl'))) if os.path.isdir(p) else [p]
    rows = []
    for fn in fs:
        for line in open(fn, errors='replace'):
            try: r = json.loads(line)
            except ValueError: continue
            if r.get('d') == 'sc' and r.get('h') in HEADERS and not r.get('x'): rows.append((r.get('t', 0), r['h'], r.get('f') or []))
    return rows


def main(argv):
    out = None
    if argv[:1] == ['--json']: out, argv = argv[1], argv[2:]
    res = {}
    for p in argv:
        s = summary(load(p))
        res[p] = {str(a): {'attacks': {str(k): n for k, n in v['attacks'].items()}, 'skills': {'%s>%s' % k: n for k, n in v['skills'].items()},
                           'finished': v['finished'], 'stopped': v['stopped'], 'cast_ms': v['cast_ms']} for a, v in s.items()}
        acts = [v for v in s.values() if v['attacks'] or v['skills']]
        casts = [c for v in s.values() for c in v['cast_ms']]
        print('%s: %d actors, %d attack starts, %d skill starts, casts median %s ms' % (os.path.basename(p.rstrip('/')), len(acts),
              sum(sum(v['attacks'].values()) for v in s.values()), sum(sum(v['skills'].values()) for v in s.values()),
              statistics.median(casts) if casts else '-'))
    if out: json.dump(res, open(out, 'w'), indent=1)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
