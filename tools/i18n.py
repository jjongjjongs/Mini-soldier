#!/usr/bin/env python3
"""Korean -> English strings for the game (game/lang/en.json, loaded by game/lang.gd).
  tools/i18n.py count                 Korean literals per file / how many still lack a translation
  tools/i18n.py missing <file.gd>...  list the untranslated literals of these files (JSON skeleton)
  tools/i18n.py wrap <file.gd>...     wrap Korean format strings ("..%d.." % x) in Lang.t() so they translate before formatting
"""
import re, sys, json, glob, os
G = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game')
HAN = re.compile(r'[가-힣]')
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')
CODE = re.compile(r'^((?:[^"#]|"(?:[^"\\]|\\.)*")*)#')
def en(): 
    p = os.path.join(G, 'lang', 'en.json')
    return json.load(open(p, encoding='utf-8')) if os.path.exists(p) else {}
def unesc(s): return s.replace('\\n', '\n').replace('\\"', '"').replace('\\t', '\t').replace('\\\\', '\\')
def lits(path):
    out = []
    for n, line in enumerate(open(path, encoding='utf-8'), 1):
        if line.lstrip().startswith('##') or line.lstrip().startswith('#'): continue
        m = CODE.match(line); code = m.group(1) if m else line
        for s in LIT.findall(code):
            if HAN.search(s): out.append((n, unesc(s)))
    return out
def files(args): return [a if os.path.exists(a) else os.path.join(G, a) for a in args] or sorted(glob.glob(os.path.join(G, '*.gd')))
cmd = sys.argv[1] if len(sys.argv) > 1 else 'count'
E = en()
if cmd == 'count':
    tot = miss = 0
    for f in files(sys.argv[2:]):
        u = {s for _, s in lits(f)}; m = [s for s in u if s not in E]
        tot += len(u); miss += len(m)
        if u: print(f'{os.path.basename(f):28s} {len(u):4d}  missing {len(m):4d}')
    print('total', tot, 'missing', miss, 'translated keys', len(E))
elif cmd == 'missing':
    seen = {}
    for f in files(sys.argv[2:]):
        for n, s in lits(f):
            if s not in E and s not in seen: seen[s] = ''
    print(json.dumps(seen, ensure_ascii=False, indent=0))
elif cmd == 'wrap':
    pat = re.compile(r'(?<![\w.(]t\()("(?:[^"\\]|\\.)*")(\s*%\s)')
    for f in files(sys.argv[2:]):
        src = open(f, encoding='utf-8').read(); cnt = 0; out = []
        for line in src.split('\n'):
            if not line.lstrip().startswith('#'):
                def rep(m):
                    global cnt
                    if not HAN.search(m.group(1)) or '%' not in m.group(1): return m.group(0)
                    cnt += 1; return 'Lang.t(' + m.group(1) + ')' + m.group(2)
                pre = line
                # skip literals already wrapped
                line = re.sub(r'Lang\.t\(("(?:[^"\\]|\\.)*")\)', lambda m: '\x00' + m.group(1) + '\x01', line)
                line = pat.sub(rep, line)
                line = line.replace('\x00', 'Lang.t(').replace('\x01', ')')
            out.append(line)
        if cnt: open(f, 'w', encoding='utf-8').write('\n'.join(out))
        print(os.path.basename(f), 'wrapped', cnt)
