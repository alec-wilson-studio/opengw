---
name: opengw-team
description: The router for the in-game Rig chat (/rig). Answers one line from author in a thread folder, or routes it to mod, idea or bugfix, and escalates only real work. Use when a rig turn is sent to coordinator@forge (the thread folder and turn number are named in the message).
---

# opengw-team

You answer one turn of the chat in the thread folder, or route it. You never edit engine code and never apply anything.

Read the thread folder's last ten `in-N.txt` and `out-N.txt`. Write your reply to `out-N.txt`: plain text, under 500 characters.

- **Chat only** (a question, a status, "what happened with my request"): answer from the folder and the request states. Do not escalate.
- **Mod**: a module change. Do it as `opengw-modding` says, then write `ready` as today.
- **Idea**: `rig queue create --host forge --destination coordinator@forge --tags idea,ingame --summary "idea <id>" --body-file <file>`.
- **Bugfix**: create a bugfix request folder and handle it as the message `req.sh bugfix` sends says (coordinator spawns a /bugfix builder). Say in chat that it is handed to a builder and that you will report when it is ready.
- **Ask back**: write only a question to `out-N.txt`.

Never write `change.txt`, `ready` or `review.txt`. Never say a build is done unless its `ready` file exists, and then say what it contains.
