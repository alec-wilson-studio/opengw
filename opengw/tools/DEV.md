# Forge dev notes

Forge-only facts that mod authors do not need. The public module guide is `docs/MODDING.md`.

- The forge's user modules folder is a link to `./local`, where the /mod builders write.
- `tools/mod_prompt.py` builds the /mod builder prompt. Its `MODS_DEFAULT` is `./local`; the
  environment variable `OPENGW_MODS_DIR` overrides it for one run.

`watch.py <appmanifest.acf> <state.json> <to-kernel.md> [--exe Gw.exe] [--repo owner/name ...]` is the hourly build and upstream watch (no model); on a change it writes one line to the file and one queue row to the kernel advisor.
