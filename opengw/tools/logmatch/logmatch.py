#!/usr/bin/env python3
"""logmatch: diff a live PassiveLogger log against ours (a bubble run of the same map), no tokens. A reader, not a gate: exit 0 always.
usage: logmatch.py LIVE OURS [--out DIR] [--ledger wire-ledger.table.md] [--opcodes Opcodes.h]      LIVE, OURS: an events-*.jsonl or a session dir of them
Writes <session>.match.md (session = LIVE's session dir name) with one line per finding, sorted by message count, kinds:
  missing (headers only in live) | cut (only in ours) | shape (field count / nesting) | value (small value sets per header and field,
  also per value of the header's selector field, and per agent model where both logs have the model) | order (named header sequences
  around a trigger; same header and field count with the values ranked in a different position order) | rate (messages per second).
Header names: our wire ledger first, then GWCA's Opcodes.h marked with * (not the ledger's), else ?.
Logs stay local: nothing here prints a log's text, only header numbers, counts and the small constants the value check lists."""
import argparse, collections, glob, json, os, re, statistics, sys

OPCODES = '${OPENGW_DATA:-./data}/gwdevhub/GWToolboxpp/Dependencies/GWCA/include/GWCA/Packets/Opcodes.h'
LEDGER = './local'
VMAX, WIN = 8, 12  # a field is a constant set at most VMAX values; an order window is WIN messages each side of the trigger
# named sequences: (name, trigger header, headers in the order the live client sends them); edit the table, not the code
ORDERS = (('equipment', 0x6E, (0x20, 0x6E, 0x48, 0x22)), ('transfer', 0x1A6, (0x1A6, 0x99, 0x17C, 0x186, 0x17D, 0x19A)),
          ('dialog', 0x80, (0x80, 0x81, 0x7E)), ('skill hit', 0xE4, (0xE4, 0xA4, 0xA0, 0xA1)), ('chest open', 0x161, (0x161, 0x147, 0xA0)),
          ('skill grant', 0xDC, (0xDC, 0xD9, 0x1C)), ('quest reward', 0x4A, (0x4D, 0x52, 0x52, 0x4A)))


def files(p):
    return sorted(glob.glob(os.path.join(p, 'events-*.jsonl'))) if os.path.isdir(p) else [p]


def load(p):
    """(sc records [t, h, f or None for a header-only one], the map ids of the snap records)"""
    sc, maps = [], collections.Counter()
    for fn in files(p):
        for line in open(fn, errors='replace'):
            try: r = json.loads(line)
            except ValueError: continue
            if r.get('d') == 'sc' and isinstance(r.get('h'), int):
                sc.append((r.get('t', 0), r['h'], None if r.get('x') else r.get('f', [])))
            elif r.get('d') == 'snap' and 'map' in r: maps[r['map']] += 1
    return sc, maps


def names(path):
    out = {}
    try:
        for line in open(path):
            m = re.match(r'#define\s+GAME_SMSG_(\w+)\s+\(0x([0-9A-Fa-f]+)\)', line)
            if m: out.setdefault(int(m.group(2), 16), m.group(1))
    except OSError: pass
    return out


def ledger(path):
    """{header: name} from the ledger's server-to-client sections: table rows '| 0xN | NAME / GWCA NAME |' and '- 0xN NAME: unused' lines"""
    out, sc = {}, False
    try:
        for line in open(path):
            if line.startswith('#'): sc = bool(re.search(r'server.to.client', line, re.I))
            m = sc and (re.match(r'\|\s*0x([0-9A-Fa-f]+)\s*\|\s*(\w+)\s*[/|]', line) or re.match(r'- 0x([0-9A-Fa-f]+) (\w+):', line))
            if m: out.setdefault(int(m.group(1), 16), m.group(2))
    except OSError: pass
    return out


def shape(f): return ''.join('L' if isinstance(x, list) else 'v' for x in f)


def lowcard(vals):
    d = len(vals)
    return d == 1 or (d <= VMAX and len(vals.elements) >= 2 * d)


def fieldsets(rows):
    """{field index: Counter of values} for the scalar number fields (a hash string or an array is not compared)"""
    out = collections.defaultdict(collections.Counter)
    for f in rows:
        for i, x in enumerate(f):
            if isinstance(x, (int, float)) and not isinstance(x, bool): out[i][x] += 1
    return out


class C(collections.Counter):
    @property
    def elements(self): return list(super().elements())


def fmt(vs): return '{' + ', '.join(str(v) for v in sorted(vs)) + '}'


def diff(a, b):
    """live {..} vs ours {..}, and what only one side has when both share a value"""
    t = f'live {fmt(a)} vs ours {fmt(b)}'
    return t + (f' (only live {fmt(set(a) - set(b))}, only ours {fmt(set(b) - set(a))})' if set(a) & set(b) else '')


def selector(lrows, orows, done, tag, strict):
    """lines per value of the selector field (the first with 2 to 32 values in live), for the other fields"""
    out, L, O = [], fieldsets(lrows), fieldsets(orows)
    sel = next((i for i in sorted(L) if 2 <= len(L[i]) <= 32 and i in O), None)
    for s in sorted(set(L[sel]) & set(O[sel])) if sel is not None else ():
        lr = [f for f in lrows if len(f) > sel and f[sel] == s]
        orr = [f for f in orows if len(f) > sel and f[sel] == s]
        l2, o2 = fieldsets(lr), fieldsets(orr)
        for i in sorted(set(l2) & set(o2) - done - {sel}):
            a, b = C(l2[i]), C(o2[i])
            if (not strict or lowcard(a) and lowcard(b)) and len(a) <= VMAX and len(b) <= VMAX and set(a) != set(b):
                out.append((f'f{i} where f{sel}={s}{tag}', diff(a, b)))
    return out


def agent(f, models):
    """the model of the agent a row names (its first {'a': id} field), if a spawn told us"""
    return next((models.get(x['a']) for x in f if isinstance(x, dict) and 'a' in x), None)


def values(h, lrows, orows, lm, om):
    """value lines for one header: per field, per selector value, then per selector value for each agent model in both logs"""
    out, L, O = [], fieldsets(lrows), fieldsets(orows)
    if max(len(lrows), len(orows)) < 2: return out
    done = set()
    for i in sorted(set(L) & set(O)):
        a, b = C(L[i]), C(O[i])
        if lowcard(a) and lowcard(b):
            done.add(i)
            if set(a) != set(b): out.append((f'f{i}', diff(a, b)))
    out += selector(lrows, orows, done, '', True)
    for m in sorted({agent(f, lm) for f in lrows} & {agent(f, om) for f in orows} - {None}):
        out += selector([f for f in lrows if agent(f, lm) == m], [f for f in orows if agent(f, om) == m], set(), f' for model {m}', False)
    return out


def ranks(f):
    """the field positions as ranks among the row's own numbers ('x' for a non-number): the shape of the order, not the ids"""
    n = sorted({x for x in f if isinstance(x, (int, float))})
    return ','.join(str(n.index(x)) if isinstance(x, (int, float)) else 'x' for x in f)


def permuted(lrows, orows):
    """(live patterns, ours) when the header keeps its field count but every rank pattern differs; only for a handful of patterns"""
    a, b = collections.Counter(ranks(f) for f in lrows), collections.Counter(ranks(f) for f in orows)
    n = {len(f) for f in lrows} | {len(f) for f in orows}
    return (a, b) if len(n) == 1 and a and b and not set(a) & set(b) and max(len(a), len(b)) <= 4 else None


def order(recs, trig, seq):
    """Counter of the order the seq headers first appear in, in the window around each trigger"""
    hs = [r[1] for r in recs]
    out = collections.Counter()
    for i, h in enumerate(hs):
        if h == trig:
            seen = []
            for x in hs[max(0, i - WIN):i + WIN + 1]:
                if x in seq and x not in seen: seen.append(x)
            out['<'.join(f'{x:X}' for x in seen)] += 1
    return out


def rates(recs):
    """{header: (n, median, p95)} of the messages per second in the seconds the header came"""
    sec = collections.defaultdict(collections.Counter)
    for t, h, _ in recs: sec[h][t // 1000] += 1
    out = {}
    for h, c in sec.items():
        v = sorted(c.values())
        out[h] = (sum(v), statistics.median(v), v[min(len(v) - 1, int(0.95 * len(v)))])
    return out


def compare(live, ours, nm):
    """[(count, kind, header or None, text)]"""
    name = lambda h: f'0x{h:X} {nm.get(h, "?")}'
    lc, oc = collections.Counter(r[1] for r in live), collections.Counter(r[1] for r in ours)
    out = [(lc[h], 'missing', h, f'{name(h)}: live {lc[h]} messages, ours none') for h in lc if h not in oc]
    out += [(oc[h], 'cut', h, f'{name(h)}: ours {oc[h]} messages, live none') for h in oc if h not in lc]
    models = lambda recs: {r[2][0]: r[2][1] for r in recs if r[1] == 0x20 and r[2] and len(r[2]) > 1}
    lm, om = models(live), models(ours)
    by = lambda recs: {h: [r[2] for r in recs if r[1] == h and r[2] is not None] for h in {r[1] for r in recs}}
    lrows, orows = by(live), by(ours)
    for h in sorted(set(lc) & set(oc)):
        ls, os_ = collections.Counter(shape(f) for f in lrows[h]), collections.Counter(shape(f) for f in orows[h])
        if ls and os_ and set(ls) != set(os_):
            out.append((lc[h] + oc[h], 'shape', h, f'{name(h)}: live {dict(ls)} vs ours {dict(os_)}'))
        for field, d in values(h, lrows[h], orows[h], lm, om):
            out.append((lc[h] + oc[h], 'value', h, f'{name(h)} {field}: {d} (n {lc[h]}/{oc[h]})'))
        pm = permuted(lrows[h], orows[h])
        if pm:
            top = lambda c: ' | '.join(f'{k} x{n}' for k, n in c.most_common())
            out.append((lc[h] + oc[h], 'order', h, f'{name(h)} field order: same fields, values rank differently by position: live {top(pm[0])} vs ours {top(pm[1])}'))
    for nme, trig, seq in ORDERS:
        a, b = order(live, trig, seq), order(ours, trig, seq)
        if (a or b) and a.most_common(1) != b.most_common(1):
            top = lambda c: ', '.join(f'{k or "-"} x{n}' for k, n in c.most_common(3)) or 'no trigger'
            out.append((sum(a.values()) + sum(b.values()), 'order', trig, f'{nme} (around 0x{trig:X}, headers in hex): live {top(a)} vs ours {top(b)}'))
    lr, orr = rates(live), rates(ours)
    for h in sorted(set(lr) & set(orr)):
        (n1, m1, p1), (n2, m2, p2) = lr[h], orr[h]
        if min(n1, n2) >= 10 and (max(m1, m2) >= 2 * min(m1, m2) or max(p1, p2) >= 2 * min(p1, p2)):
            out.append((n1 + n2, 'rate', h, f'{name(h)}: live median {m1:g} p95 {p1:g} per s, ours median {m2:g} p95 {p2:g} (n {n1}/{n2})'))
    return sorted(out, key=lambda x: -x[0])


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument('live'); ap.add_argument('ours')
    ap.add_argument('--out', default='.'); ap.add_argument('--opcodes', default=OPCODES); ap.add_argument('--ledger', default=LEDGER)
    a = ap.parse_args(argv)
    (live, lmaps), (ours, omaps) = load(a.live), load(a.ours)
    nm = {h: n + '*' for h, n in names(a.opcodes).items()} | ledger(a.ledger)  # (the ledger's name wins; * marks a GWCA-only one)
    found = compare(live, ours, nm)
    sess = os.path.basename(os.path.dirname(os.path.abspath(files(a.live)[0]))) if files(a.live) else 'live'
    lines = [f'# {sess}: live vs ours', '', f'live {len(live)} messages, snap maps {dict(lmaps) or "none"}; ours {len(ours)} messages, snap maps {dict(omaps) or "none"}.',
             'Check the maps agree before reading on. Value lines are heuristics: a field counts only when it holds a few values that repeat.',
             'Names: the wire ledger first; * = only in GWCA\'s Opcodes.h; ? = neither.', '']
    for kind in ('missing', 'cut', 'shape', 'value', 'order', 'rate'):
        rows = [f for f in found if f[1] == kind]
        lines += [f'## {kind} ({len(rows)})', ''] + [f'- {t}' for _, _, _, t in rows] + ['']
    os.makedirs(a.out, exist_ok=True)
    path = os.path.join(a.out, f'{sess}.match.md')
    open(path, 'w').write('\n'.join(lines))
    print(f'logmatch: {path}: ' + ', '.join(f'{k} {sum(1 for f in found if f[1] == k)}' for k in ('missing', 'cut', 'shape', 'value', 'order', 'rate')))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
