#!/usr/bin/env python3
"""Merge the per-body results of game/_dev/holdfit.gd (holds.json.<body>.<gun>) into game/assets/soldier/holds.json."""
import json, glob, os
d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "assets", "soldier")
db = json.load(open(d + "/holds.json")) if os.path.exists(d + "/holds.json") else {}
for f in sorted(glob.glob(d + "/holds.json.*")):
    body, gun = os.path.basename(f)[len("holds.json."):].rsplit(".", 1)
    db.setdefault(body, {})[gun] = json.load(open(f)); os.remove(f)
    print("merged", body, gun, db[body][gun])
json.dump(db, open(d + "/holds.json", "w"), indent=1, sort_keys=True)
