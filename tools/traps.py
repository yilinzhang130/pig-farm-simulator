#!/usr/bin/env python3
"""Finds an else or elif that follows a line with two ifs on it. GDScript gives it to the second if, which is hardly ever meant.
Also checks that every sound the game asks for is a recording it has, or is on the list of silent ones."""
import glob, os, re, sys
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
s = open("scripts/sound.gd", encoding="utf-8").read(); const = lambda n: re.search(r"const %s := (.*)" % n, s).group(1)
many = {k: int(v) for k, v in re.findall(r'"(\w+)": (\d+)', const("MANY"))}; words = lambda n: re.findall(r'"(\w+)"', const(n)); same = dict(re.findall(r'"(\w+)": "(\w+)"', const("SAME")))
known = set(many) | set(words("ONE")) | set(same) | set(words("SILENT")); files = {k + str(i) for k, n in many.items() for i in range(n)} | set(words("ONE")) | set(words("LOOPS"))
have = {os.path.basename(f)[:-4] for f in glob.glob("assets/sound/*.res")}; asked = set(re.findall(r"^(\w+) +(?:cut|loop) ", open("tools/recordings.txt").read(), re.M))
for a, b, why in [(files, have, "no file for the sound"), (have, files, "a sound file nobody uses"), (files, asked, "no recording listed for")]:
    for n in sorted(a - b): bad += 1; print(why, n)
for f in sorted(glob.glob("scripts/*.gd")):
    for m in re.finditer(r'(?:sound\.(?:play|at)|noise\.emit|_firm_sound|_room_sound)\((.*)', open(f, encoding="utf-8").read()):
        for a, b in re.findall(r'^"(\w+)"|(?<=else )"(\w+)"', m.group(1).split("; ")[0].split(", ")[0] if " if " not in m.group(1).split(";")[0] else m.group(1).split(";")[0]):
            if (a or b) not in known: bad += 1; print("%s asks for a sound that does not exist: %s" % (f, a or b))
def second(l, j):                                   # the second thing given to a call whose first one starts at j
    d = 0; out = [""]
    for ch in l[j:]:
        if ch in "([{": d += 1
        if ch in ")]}":
            if d == 0: break
            d -= 1
        if ch == "," and d == 0: out.append(""); continue
        out[-1] += ch
    return out[1] if len(out) > 1 else ""
for f in sorted(glob.glob("scripts/*.gd")):
    for m in re.finditer(r"(?<!\w)(?:ok|_result)\(", open(f, encoding="utf-8").read()):
        w = re.fullmatch(r'\s*"(\w+)"', second(m.string, m.end()))
        if w and w.group(1) not in known: bad += 1; print("%s: a button asks for a sound that does not exist: %s" % (f, w.group(1)))
for n in sorted(set(re.findall(r'"(\w+)"', re.search(r"const LEVEL := (.*)", open("scripts/music.gd").read()).group(1))) ^ {os.path.basename(f)[:-4] for f in glob.glob("assets/music/*.res")}): bad += 1; print("music without a file, or a file nobody plays:", n)
print("%d sounds, all from recordings" % len(have)); sys.exit(1 if bad else 0)
