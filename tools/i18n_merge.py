#!/usr/bin/env python3
"""merge translation parts (JSON files: Korean -> English) into game/lang/en.json; empty values are skipped."""
import json, sys, os
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'lang', 'en.json')
E = json.load(open(P, encoding='utf-8')) if os.path.exists(P) else {}
n = 0
for f in sys.argv[1:]:
    for k, v in json.load(open(f, encoding='utf-8')).items():
        if v != '' and E.get(k) != v:
            # same placeholders in the same order (a wrong %d / %s crashes the format)
            import re
            ph = lambda s: re.findall(r'%[-0-9.]*[dsf]', s)
            if ph(k) != ph(v): print('PLACEHOLDER MISMATCH:', repr(k), '->', repr(v)); continue
            E[k] = v; n += 1
json.dump(E, open(P, 'w', encoding='utf-8'), ensure_ascii=False, indent=0, sort_keys=True)
print('merged', n, 'total', len(E))
