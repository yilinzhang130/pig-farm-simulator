#!/usr/bin/env python3
"""Collects every text a player can see, in the order of the code. Usage: tools/texts.py [--missing]  (texts without Chinese)
A text is T("...") in the code, or a phrase or capitalised word inside one of the tables that scripts/lang.gd names."""
import re, glob, os, sys, json
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
LIT = r'"((?:[^"\\]|\\.)*)"'
def span(t, i):
    d = 0; q = False; k = i
    while k < len(t):
        c = t[k]
        if q:
            if c == '\\': k += 1
            elif c == '"': q = False
        elif c == '"': q = True
        elif c == '#':
            k = t.find('\n', k); continue
        elif c in '([{': d += 1
        elif c in ')]}': d -= 1
        elif c == '\n' and d == 0: break
        k += 1
    return t[i:k]
def texts():
    out = {}; lang = open('scripts/lang.gd').read(); tables = re.findall(r'"res://(scripts/\w+\.gd)": \[([^\]]*)\]', lang)
    small = lambda name, before: name == 'WORK' or re.search(r'"short": *$', before)       # single lower-case words are for players only here
    for path, names in tables:
        t = open(path).read()
        for name in re.findall(LIT, names):
            m = re.search(r'^static var ' + name + r'\b', t, re.M); body = re.sub(r'#[^"\n]*$', '', span(t, m.start()), flags=re.M)
            for s in re.finditer(LIT, body):
                v = s.group(1); key = re.match(r'\s*:', body[s.end():])
                if not key and re.search('[A-Za-z]{2}', v) and (' ' in v or v[0].isupper() or small(name, body[max(0, s.start() - 12):s.start()])): out.setdefault(v, path[8:-3] + ' ' + name)
    for path in sorted(glob.glob('scripts/*.gd')):
        if path.endswith('lang.gd') or path.endswith('zh.gd'): continue
        for m in re.finditer(r'\bT\(' + LIT + r'\)', open(path).read()): out.setdefault(m.group(1), path[8:-3])
    return out
def chinese():
    t = open('scripts/zh.gd').read(); return dict(re.findall(r'^\t' + LIT + r': ' + LIT + r',$', t, re.M))
if __name__ == '__main__':
    have = chinese() if '--missing' in sys.argv else {}
    for s, w in texts().items():
        if s not in have: print(w + '\t' + s)
