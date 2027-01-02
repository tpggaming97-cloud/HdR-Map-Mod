"""Decodes the strip exactly as the window does. usage: python3 run.py [own.lua]"""
import subprocess, os, shutil, sys
here = os.path.dirname(os.path.abspath(__file__))
o = subprocess.run([shutil.which('texlua') or 'luajit', here + '/' + (sys.argv[1] if len(sys.argv) > 1 else 'sim.lua'), here + '/../HdRMap'], capture_output=True, text=True)
print(o.stderr[-1500:]); last = None; pages = set(); prev = None
for L in o.stdout.splitlines():
    tag, _, b = L.partition('\t')
    if len(b) == 390 and b[:6] == '000111': b = b[6:]
    if len(b) != 384 or set(b) - set('01'): print(L[:300]); continue
    pos = 0
    def g(n):
        global pos
        v = int(b[pos:pos+n], 2); pos += n; return v
    w = [int(b[i*16:i*16+16], 2) for i in range(24)]; s = 7
    for v in w[:23]: s = (s * 31 + v) % 65536
    assert s == w[23] and g(12) == 0xA5C and g(4) == 5
    f = g(8); r = dict(fl=f, map=g(16), page=g(5), x=round(g(16)/65535, 4), y=round(g(16)/65535, 4), face=g(10), shown=g(16), sp=g(5), rect=(g(13), g(13), g(13), g(13)), seq=g(8))
    r['party'] = [t for t in ((g(4), round(g(16)/65535, 3), round(g(16)/65535, 3)) for _ in range(4)) if t[0]]
    r['live'] = (g(13), g(13), g(13), g(13))
    if tag == 'scan':
        if f & 4: assert f & 32 and f & 64; pages.add((r['shown'], r['sp']))
        continue
    if (tag, r) != last: print(tag, r)
    last = (tag, r)
print('pages saved by scan:', len(pages))
