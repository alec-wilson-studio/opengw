"""Fails (rc 1) when a name from the user's game text appears in tracked files. Prints counts and paths, never a name.
usage: namecheck.py <worktree> <cache> (exit 1 when an outside list is missing, unless OPENGW_NAMECHECK_NO_LISTS=1). Names: every string text_ids.json links, plus the profession names; the cache's
text/<file id>.json holds them (English). Case-sensitive, word-bounded. tools/namecheck-allow.txt: `skip <category>` leaves a
category (maps, skills, items, professions) unchecked until its own rename slice, `file <path suffix>` skips a file,
`credit <path> <word>` lets one word stand in that one file, for a licence's credit and nothing else, any other line is a
plain word that may appear. Never put any other name in that file.
Foe, NPC, item and region names are not in the text files: foes come from the local wiki copy (OPENGW_WIKI, a dir of page
files; each foes.json `wiki` id's page title), the rest from OPENGW_NAMES (default ${OPENGW_DATA:-./data}/namecheck/names_extra.json), a JSON list kept outside git. A foe's species
tag (foes.json) may repeat a name."""
import json, os, re, subprocess, sys
from pathlib import Path

wt, cache = Path(sys.argv[1]), Path(sys.argv[2])
core = wt / "opengw/godot/opengw-core"
TEXT_BASE = 185423
blocks = json.loads((cache / "text_blocks.json").read_text()) if (cache / "text_blocks.json").exists() else {}
_files = {}


def record(fid, i):
    if fid not in _files:
        p = cache / "text" / f"{fid}.json"
        _files[fid] = json.loads(p.read_text()) if p.exists() else []
    f = _files[fid]
    return f[i] if i < len(f) else None


def clean(t):  # content.gd _clean: grammar tag and plural markup
    return re.sub(r"^\[[A-Z]{1,2}\]|\[[a-z]+\]", "", t)


allow = Path(__file__).with_name("namecheck-allow.txt").read_text().splitlines()
skip = tuple(l[5:] for l in allow if l.startswith("file "))
off = {l[5:] for l in allow if l.startswith("skip ")}
credit = [l.split()[1:] for l in allow if l.startswith("credit ")]
ok = {l for l in allow if l and not l.startswith(("file ", "skip ", "credit ", "#"))}
cats = {}  # name -> categories it came from
for cat, links in json.loads((core / "text_ids.json").read_text()).items():
    for fid, i in links.values():
        cats.setdefault(record(fid, i), set()).add(cat)
for p in list(range(2059, 2067)) + [31548, 31549]:  # profession names 1-10 (content.gd profession_name)
    b = p // 1024
    fid = TEXT_BASE + b if b < 28 else (blocks.get(str(b)) or [None])[0]
    if fid:
        cats.setdefault(record(fid, p % 1024), set()).add("professions")
names = {clean(n) for n, c in cats.items() if n and c - off}
foes = json.loads((core / "foes.json").read_text())
wd = Path(os.environ.get("OPENGW_WIKI", "${OPENGW_WIKI:-./cache/wiki}"))
wiki = {str(r["wiki"]) for r in foes if "wiki" in r}
for f in (wd.iterdir() if wd.is_dir() else []):
    head = f.read_bytes()[:4096].decode("utf-8", "replace")
    t, i = re.search(r'"wgTitle":("[^"]*")', head), re.search(r'"wgArticleId":(\d+)', head)
    if t and i and i.group(1) in wiki:
        names.add(json.loads(t.group(1)).split(" (")[0])
extra = os.environ.get("OPENGW_NAMES") or "${OPENGW_DATA:-./data}/namecheck/names_extra.json"
if Path(extra).exists():
    names |= set(json.loads(Path(extra).read_text()))
heroes = os.environ.get("OPENGW_HERO_NAMES") or "${OPENGW_DATA:-./data}/catalogue/hero_names.json"  # the client's hero names (GWCA HeroID), a JSON list kept outside git
if Path(heroes).exists():
    names |= set(json.loads(Path(heroes).read_text()))
print(f"namecheck: hero names list {heroes if Path(heroes).exists() else 'NOT FOUND (client hero names unchecked)'}")
pending_path = os.environ.get("OPENGW_PENDING_SCRUB") or "${OPENGW_DATA:-./data}/catalogue/pending_scrub.json"  # names that wait for the pre-public scrub: listed, not failing, not invisible
pending = {n.lower() for n in json.loads(Path(pending_path).read_text())} if Path(pending_path).exists() else set()
missing = [str(x) for x in (extra, heroes, pending_path) if not Path(x).exists()]  # fail closed: a run without an outside list proves nothing
if not any((cache / "text").glob("*.json")):
    missing.append(f"{cache} (the name cache: no text/*.json)")  # a wrong cache gives fewer names, and the game text goes unchecked
if not wd.is_dir() or not any(wd.iterdir()):
    missing.append(f"{wd} (the wiki copy: no pages, the foe names go unchecked)")
if missing and os.environ.get("OPENGW_NAMECHECK_NO_LISTS") != "1":
    sys.exit("namecheck: FAILED, an outside names source is missing (%s); set OPENGW_NAMECHECK_NO_LISTS=1 to run without it, knowingly" % ", ".join(missing))
names -= {r.get("species") for r in foes}
print(f"namecheck: extra names list {extra if Path(extra).exists() else 'NOT FOUND (NPC, item, region names unchecked)'}")
names -= {r.get("species") for r in json.loads((core / "foes.json").read_text())}
names = {n for n in names if len(n) >= 4 and n not in ok and n.lower() not in pending}


def matcher(words):  # case-insensitive, word-bounded: the name in a path or a file, in any case
    return re.compile(r"(?<![A-Za-z0-9_])(" + "|".join(map(re.escape, sorted(words, key=len, reverse=True))) + r")(?![A-Za-z0-9_])", re.I) if words else None


rx, rx_pending = matcher(names), matcher(pending)
files = subprocess.run(["git", "-C", str(wt), "ls-files"], capture_output=True, text=True, check=True).stdout.split("\n")
hits, waiting = {}, {}
for f in files:
    if f.rsplit(".", 1)[-1] not in ("gd", "json", "md", "py", "sh", "txt", "tscn") or f.endswith(skip) and skip:
        continue
    try:
        lines = (wt / f).read_text(encoding="utf-8").splitlines()
    except (OSError, UnicodeDecodeError):
        lines = []
    n = len(rx.findall(f)) + sum(m not in [w for p, w in credit if f in (p, "opengw/tools/namecheck-allow.txt")] for l in lines for m in rx.findall(l))  # the path is checked too
    if n:
        hits[f] = n
    w = len(rx_pending.findall(f)) + sum(len(rx_pending.findall(l)) for l in lines) if rx_pending else 0
    if w:
        waiting[f] = w
print(f"namecheck: {len(names)} names, {sum(hits.values())} hits in {len(hits)} files")
for f, n in sorted(hits.items(), key=lambda x: -x[1])[:25]:
    print(f"  {n:4d} {f}")
print(f"namecheck: pending the pre-public scrub ({len(pending)} names, not failing): {sum(waiting.values())} hits in {len(waiting)} files")
for f, n in sorted(waiting.items(), key=lambda x: -x[1])[:25]:
    print(f"  {n:4d} {f}")
sys.exit(1 if hits else 0)
