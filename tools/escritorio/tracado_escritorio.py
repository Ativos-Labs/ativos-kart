"""Traçado do Escritório Ativos: pontos de controle (x, z, y[, "flat"]) -> Curve3D.

Uso: python3 -I tracado_aquario.py <saida.png> [tabela]
Grava a vista de cima (cor = altura) em <saida.png> e a curva em <saida.png>.json; imprime
comprimento, raio mínimo, rampas e trechos que passam perto um do outro (o cruzamento).
Com um segundo argumento, imprime a posição/altura/rumo a cada 1% da volta.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pistas"))
import tracado as T
from PIL import Image, ImageDraw

# (x, z, y[, 'flat']). Tudo no chão: o que sobe (rampa de papelão, mesa) são as pontes de
# cena_escritorio.py, que levantam a pista com rampas curtas (a beirada da mesa é um degrau).
P = [
    (0, 40, 0, 'flat'),       # largada
    (0, -30, 0, 'flat'),
    (0, -110, 0, 'flat'),     # passa por baixo da bancada de mesas (y 18,75)
    (18, -185, 0),
    (75, -228, 0),
    (160, -242, 0, 'flat'),
    (250, -238, 0, 'flat'),   # trecho das coisas caindo da mesa (1)
    (325, -210, 0),
    (366, -150, 0),
    (358, -96, 0, 'flat'),
    (300, -76, 0, 'flat'),    # pé da rampa de papelão
    (230, -87, 0),            # rampa de papelão e o voo de asa-delta até a mesa (x 173 → 125)
    (150, -90, 0, 'flat'),    # em cima da bancada
    (60, -90, 0, 'flat'),
    (-30, -90, 0, 'flat'),    # cruza por cima da reta de largada
    (-95, -90, 0, 'flat'),    # beirada da mesa: o kart cai no chão
    (-160, -92, 0),
    (-212, -76, 0, 'flat'),
    (-242, -20, 0, 'flat'),
    (-244, 60, 0, 'flat'),    # trecho das coisas caindo da mesa (2)
    (-222, 140, 0),
    (-168, 192, 0),
    (-98, 204, 0),
    (-48, 168, 0, 'flat'),
    (0, 110, 0, 'flat'),
]

hs = T.handles(P)
pts, cum = T.bezier_samples(hs, step=0.5)
L = cum[-1]
print("length %.0f m, %d points" % (L, len(P)))

# resample every 2 m
def at(d):
    d %= L
    lo, hi = 0, len(cum) - 1
    while lo < hi:
        m = (lo + hi) // 2
        if cum[m] < d: lo = m + 1
        else: hi = m
    i = max(lo, 1)
    a, b = pts[i - 1], pts[i]
    s = cum[i] - cum[i - 1]
    t = (d - cum[i - 1]) / s if s else 0
    return tuple(x + (y - x) * t for x, y in zip(a, b))

N = int(L / 2)
S = [at(i * L / N) for i in range(N)]
# curvature radius (xz)
rads = []
for i in range(N):
    a, b, c = S[i - 4], S[i], S[(i + 4) % N]
    ax, az = b[0] - a[0], b[2] - a[2]
    bx, bz = c[0] - b[0], c[2] - b[2]
    cr = ax * bz - az * bx
    la, lb = math.hypot(ax, az), math.hypot(bx, bz)
    ang = math.asin(max(-1, min(1, cr / (la * lb))))
    r = (la + lb) / 2 / abs(ang) if abs(ang) > 1e-6 else 1e9
    rads.append((r, i / N, 1 if cr > 0 else -1))
mins = sorted(rads)[:1]
print("min radius %.1f at %.3f" % (mins[0][0], mins[0][1]))
# local minima of radius < 80
for i in range(N):
    r = rads[i][0]
    if r < 80 and all(r <= rads[(i + k) % N][0] for k in range(-10, 11)):
        print("  tight r=%.0f at %.3f (%s) y=%.1f" % (r, i / N, "R" if rads[i][2] < 0 else "L", S[i][1]))
# grade
for i in range(0, N, 1):
    pass
maxg = max(abs(S[(i + 5) % N][1] - S[i][1]) / 10.0 for i in range(N))
print("max grade %.1f%%" % (maxg * 100))
# close passes (not neighbours)
seen = []
for i in range(0, N, 3):
    for j in range(i + 60, N, 3):
        if N - (j - i) < 60: continue
        dx = S[i][0] - S[j][0]; dz = S[i][2] - S[j][2]
        d = math.hypot(dx, dz)
        if d < 50:
            seen.append((d, i / N, j / N, S[i][1] - S[j][1]))
seen.sort()
shown = []
for d, a, b, dy in seen:
    if any(abs(a - s[0]) < 0.03 and abs(b - s[1]) < 0.03 for s in shown): continue
    shown.append((a, b))
    print("close %.0f m: %.3f vs %.3f dy=%.1f" % (d, a, b, dy))

# plot
xs = [p[0] for p in S]; zs = [p[2] for p in S]
minx, maxx, minz, maxz = min(xs) - 60, max(xs) + 60, min(zs) - 60, max(zs) + 60
sc = 2.0
W, H = int((maxx - minx) * sc), int((maxz - minz) * sc)
img = Image.new("RGB", (W, H), (20, 30, 50))
dr = ImageDraw.Draw(img)
def px(p): return ((p[0] - minx) * sc, (p[2] - minz) * sc)
ys = [p[1] for p in S]
lo, hi = min(ys), max(ys)
for i in range(N):
    a, b = S[i], S[(i + 1) % N]
    t = (a[1] - lo) / (hi - lo + 1e-9)
    col = (int(60 + 195 * t), int(200 - 100 * t), int(255 - 200 * t))
    dr.line([px(a), px(b)], fill=col, width=int(15 * sc))
for k in range(20):
    p = S[int(k / 20 * N)]
    x, y = px(p)
    dr.text((x + 16, y), "%.2f y%.0f" % (k / 20, p[1]), fill=(255, 255, 255))
for k, p in enumerate(P):
    x, y = px((p[0], 0, p[1]))
    dr.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(255, 0, 0))
img.save(sys.argv[1] if len(sys.argv) > 1 else "/tmp/layout.png")
json.dump({"data": T.data_string(hs), "n": len(P)}, open((sys.argv[1] if len(sys.argv) > 1 else "/tmp/layout.png") + ".json", "w"))

if len(sys.argv) > 2:
    for k in range(100):
        p = at(k / 100 * L)
        q = at((k / 100 * L + 2) % L)
        hd = math.degrees(math.atan2(q[0] - p[0], -(q[2] - p[2])))
        print("%.2f x%6.0f z%6.0f y%5.1f hdg%5.0f" % (k / 100, p[0], p[2], p[1], hd))
