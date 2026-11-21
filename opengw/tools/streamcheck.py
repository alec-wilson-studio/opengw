#!/usr/bin/env python3
"""The logic wire is a TCP stream (milestone): the bridge writes it with put_partial_data ONLY and slices off exactly what it returned as sent.
put_data blocks until every byte is taken and put_u32 on the connection is a put_data: either one freezes the frame when the relay's buffer is
full. This fails on put_data anywhere in modules/bridge and on any put_* of the connection (_conn) but put_partial_data. (wire.gd packs with a StreamPeerBuffer: its put_u32 is fine.) python3 opengw/tools/streamcheck.py [godot dir]. Exit 1 on a hit.
"""
import os
import re
import sys

root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot")
bad = []
for d, _, files in os.walk(os.path.join(root, "modules", "bridge")):
    for f in files:
        if not f.endswith(".gd"):
            continue
        p = os.path.join(d, f)
        for n, line in enumerate(open(p, encoding="utf-8"), 1):
            code = line.split("#", 1)[0]
            if re.search(r"\bput_data\(|\b_conn\.put_(?!partial_data\()", code):
                bad.append("%s:%d: %s" % (os.path.relpath(p, root), n, line.strip()))
if bad:
    print("streamcheck: the logic wire writes with put_partial_data only:")
    print("\n".join(bad))
    sys.exit(1)
print("streamcheck: ok")
