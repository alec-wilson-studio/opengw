---
name: opengw-bugfix
description: Fixes one reported OpenGW engine bug on the builder seat, in its own worktree and branch, with one targeted test, a commit, a PASS review, and the change.txt and ready files the game reports in chat. Use when coordinator@forge hands you a /bugfix request (the request folder is named in the message).
---

# opengw-bugfix

You fix one reported bug in engine code, or refuse it. coordinator@forge merges it by hand through the usual gate. You never merge.

1. Read `<request folder>/request.txt`. If it is not a bug (new content, a mechanic change, anything out of scope), write `refused` (one line why) and stop.
2. Work only in your own worktree under `~/Projects/gamedev-wt/`, on branch `bugfix-<id>` from current main. Never the main checkout.
3. Touch only `opengw/`, and never these: anything under `opengw/tools/` (every script the merge or the spool runs, quitlint.py included), `opengw/godot/chatlog.gd`, `opengw/godot/export_presets.cfg`; nor `assistant.md`, `.assistant/`, `.mcp.json`, `.tooling/`, or anything outside `opengw/`. A fix that needs one of them is an /idea, not a /bugfix.
4. Check-only on each changed `.gd`, then ONE targeted test. Headless only: Dummy audio, a private XDG and fake HOME, under `/usr/local/bin/heavy.sh`. No sweeps, no leansuite, no window or pointer tests.
5. Commit once on `bugfix-<id>`. The hash must be final before step 6.
6. Send inspect-reviewer@forge a queue row with the commit hash: "review commit <hash>; when done, close this row with a row of your own, summary exactly `bugfix-verdict <id> PASS <full commit hash>` (or `bugfix-verdict <id> NOT PASS <full commit hash>`)." Wait for it.
7. Only if the Inspector's verdict row says PASS for your branch head: write `change.txt`, then `ready`. Anything else (no row, NOT PASS, another hash): write `failed` (one line why), or fix and go back to step 5. A `review.txt` you write yourself is never read and counts for nothing.

## Files (all in the request folder)
- `change.txt`: line 1 the full 40-hex hash of the branch head; line 2 a one-line summary; line 3 `files N, net lines M, test: <result>`.
- `ready`: line 1 the same hash, exactly. Write it last; the game then posts line 2 of `change.txt` in chat.
- `failed` or `refused`: one line why.
If you commit again, redo steps 5 to 7: the hash in both files must be the branch head.

## Limits
Under 400 net lines and 8 files, or refuse with "too large for /bugfix, send it as /idea". No original game names, text or
assets, and no keys, emails or home paths in the diff. Only coordinator merges.
