#!/usr/bin/env python3
"""Finds an else or elif that follows a line with two ifs on it. GDScript gives it to the second if, which is hardly ever meant."""
import glob, re, sys
bad = 0
def plain(s):                                       # without texts, comments, and anything inside brackets
    s = re.sub(r'"(?:[^"\\\\]|\\\\.)*"', '""', s).split("#")[0]; out = ""; deep = 0
    for c in s:
        if c in "([{": deep += 1
        if deep == 0: out += c
        if c in ")]}": deep -= 1
    return out.strip()
for f in sorted(glob.glob("scripts/*.gd") + glob.glob("tests/*.gd")):
    lines = open(f, encoding="utf-8").read().split("\n")
    for i, l in enumerate(lines):
        s = l.lstrip("\t")
        if not re.match(r"(else ?:|elif\b)", s): continue
        k = i - 1
        while k >= 0 and (not lines[k].strip() or lines[k].lstrip().startswith("#")): k -= 1
        up = lines[k]
        if len(up) - len(up.lstrip("\t")) != len(l) - len(s): continue
        if re.match(r"(if|elif)\b", plain(up)) and re.search(r"(: ?|; ?)if\b", plain(up)): bad += 1; print("%s:%d  this belongs to the second if above it: %s" % (f, i + 1, s[:90]))
sys.exit(1 if bad else 0)
