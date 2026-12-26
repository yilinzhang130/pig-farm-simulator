#!/usr/bin/env python3
"""Cuts a big TrueType font down to the characters the browser version needs.
Players on a computer use their own Chinese font. A browser cannot lend its fonts to a game, so the web version brings one.
Usage: python3 tools/font.py <full font.ttf> <small font.ttf> [latin|common|all]
Keeps everything written in scripts/, plus the 3,755 most common Chinese characters (common) or 6,763 (all), so names that players type also show.
With latin it keeps only the letters of European languages."""
import glob, os, struct, sys

def table(d):
    n = struct.unpack('>H', d[4:6])[0]
    if any(sum(struct.unpack('>II', d[20 + 16 * i:28 + 16 * i])) > len(d) for i in range(n)): sys.exit('This font file is not complete.')
    return {d[12 + 16 * i:16 + 16 * i].decode(): d[slice(*(lambda o, l: (o, o + l))(*struct.unpack('>II', d[20 + 16 * i:28 + 16 * i])))] for i in range(n)}

def read_cmap(c):
    best = {}
    for i in range(struct.unpack('>H', c[2:4])[0]):
        o = struct.unpack('>I', c[8 + 8 * i:12 + 8 * i])[0]; f = struct.unpack('>H', c[o:o + 2])[0]; m = {}
        if f == 12:
            for g in range(struct.unpack('>I', c[o + 12:o + 16])[0]):
                a, b, s = struct.unpack('>III', c[o + 16 + 12 * g:o + 28 + 12 * g])
                for k in range(a, b + 1): m[k] = s + k - a
        elif f == 4:
            n = struct.unpack('>H', c[o + 6:o + 8])[0] // 2; w = lambda at: struct.unpack('>%dH' % n, c[at:at + 2 * n])
            end, start, delta, ro = w(o + 14), w(o + 16 + 2 * n), w(o + 16 + 4 * n), w(o + 16 + 6 * n)
            for j in range(n):
                for k in range(start[j], min(end[j], 0xFFFE) + 1):
                    if ro[j] == 0: g = (k + delta[j]) & 0xFFFF
                    else:
                        at = o + 16 + 6 * n + 2 * j + ro[j] + 2 * (k - start[j]); g = struct.unpack('>H', c[at:at + 2])[0]
                        if g: g = (g + delta[j]) & 0xFFFF
                    if g: m[k] = g
        if len(m) > len(best): best = m
    return best

def wanted(level):
    s = set(range(0x20, 0x7F)) | set(range(0xA0, 0x100)) | set(map(ord, '–—‘’“”…·•×÷≈≤≥→←↑↓°￥¥€£'))
    if level == 'latin': return s
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'scripts', '*.gd')
    for f in glob.glob(here): s |= {ord(c) for c in open(f, encoding='utf-8').read() if ord(c) > 126}
    for row in list(range(0xA1, 0xA4)) + list(range(0xB0, 0xF8 if level == 'all' else 0xD8)):
        for col in range(0xA1, 0xFF):
            try: s.add(ord(bytes([row, col]).decode('gb2312')))
            except UnicodeDecodeError: pass
    return s

def parts(g):
    """Where a glyph made of other glyphs names them."""
    if len(g) < 10 or struct.unpack('>h', g[:2])[0] >= 0: return
    at = 10
    while True:
        f, i = struct.unpack('>HH', g[at:at + 4]); yield at + 2, i
        at += 4 + (4 if f & 1 else 2) + (2 if f & 8 else 4 if f & 64 else 8 if f & 128 else 0)
        if not f & 32: return

def main(src, dst, level='common'):
    t = table(open(src, 'rb').read()); cm = read_cmap(t['cmap']); want = wanted(level)
    long_ = struct.unpack('>h', t['head'][50:52])[0]; count = struct.unpack('>H', t['maxp'][4:6])[0]
    loca = struct.unpack('>%dI' % (count + 1), t['loca'][:4 * count + 4]) if long_ else [2 * x for x in struct.unpack('>%dH' % (count + 1), t['loca'][:2 * count + 2])]
    glyph = lambda i: t['glyf'][loca[i]:loca[i + 1]]
    keep = [0]; new = {0: 0}
    def add(i):
        if i not in new: new[i] = len(keep); keep.append(i)
    chars = {c: cm[c] for c in sorted(want) if c in cm}
    for g in chars.values(): add(g)
    for i in keep:                              # grows while it runs
        for _, k in parts(glyph(i)): add(k)
    glyf = bytearray(); at = [0]
    for i in keep:
        g = bytearray(glyph(i))
        for o, k in list(parts(bytes(g))): g[o:o + 2] = struct.pack('>H', new[k])
        glyf += g + b'\0' * (-len(g) % 4); at.append(len(glyf))
    many = struct.unpack('>H', t['hhea'][34:36])[0]
    def metric(i):
        if i < many: return t['hmtx'][4 * i:4 * i + 4]
        return t['hmtx'][4 * many - 4:4 * many - 2] + t['hmtx'][4 * many + 2 * (i - many):4 * many + 2 * (i - many) + 2]
    runs = []
    for c, g in chars.items():
        if runs and c == runs[-1][1] + 1 and new[g] == runs[-1][2] + c - runs[-1][0]: runs[-1][1] = c
        else: runs.append([c, c, new[g]])
    c12 = struct.pack('>HHIII', 12, 0, 16 + 12 * len(runs), 0, len(runs)) + b''.join(struct.pack('>III', *r) for r in runs)
    out = {k: t[k] for k in ['OS/2', 'cvt ', 'fpgm', 'prep', 'gasp', 'name'] if k in t}
    out['cmap'] = struct.pack('>HHHHIHHI', 0, 2, 0, 4, 20, 3, 10, 20) + c12
    out['glyf'] = bytes(glyf); out['loca'] = struct.pack('>%dI' % len(at), *at); out['hmtx'] = b''.join(metric(i) for i in keep)
    out['head'] = t['head'][:8] + b'\0' * 4 + t['head'][12:50] + struct.pack('>h', 1) + t['head'][52:]
    out['hhea'] = t['hhea'][:34] + struct.pack('>H', len(keep)); out['maxp'] = t['maxp'][:4] + struct.pack('>H', len(keep)) + t['maxp'][6:]
    out['post'] = struct.pack('>I', 0x00030000) + t['post'][4:32]
    pad = lambda b: b + b'\0' * (-len(b) % 4); total = lambda b: sum(struct.unpack('>%dI' % (len(pad(b)) // 4), pad(b))) & 0xFFFFFFFF
    n = len(out); e = n.bit_length() - 1; head = struct.pack('>IHHHH', 0x00010000, n, 16 << e, e, 16 * n - (16 << e)); body = b''; rows = b''
    for k in sorted(out): rows += k.encode() + struct.pack('>III', total(out[k]), 12 + 16 * n + len(body), len(out[k])); body += pad(out[k])
    whole = bytearray(head + rows + body); fix = (0xB1B0AFBA - total(bytes(whole))) & 0xFFFFFFFF
    for i in range(n):
        if whole[12 + 16 * i:16 + 16 * i] == b'head': o = struct.unpack('>I', whole[20 + 16 * i:24 + 16 * i])[0]; whole[o + 8:o + 12] = struct.pack('>I', fix)
    open(dst, 'wb').write(whole)
    print('%s: %d characters, %d shapes, %d KB; not in the font: %s' % (os.path.basename(dst), len(chars), len(keep), len(whole) // 1024, ''.join(chr(c) for c in sorted(want) if c not in cm and c > 0x2000)))

if __name__ == '__main__': main(*sys.argv[1:])
