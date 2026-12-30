"""Zeichnet die Item-Symbole (eigene Grafiken, ohne Fremdmaterial). Aufruf: python tools/make_item_icons.py"""
import math, os, struct, zlib

N = 256
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures", "items")


def seg(a, b, w):
    ax, ay, bx, by = *a, *b
    def d(x, y):
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy or 1)))
        return math.hypot(x - ax - dx * t, y - ay - dy * t) - w / 2
    return d


def line(pts, w):
    return [seg(pts[i], pts[i + 1], w) for i in range(len(pts) - 1)]


def disc(c, r):
    return lambda x, y: math.hypot(x - c[0], y - c[1]) - r


def arc(c, r, w, a0=0.0, a1=360.0):
    pts = [(c[0] + r * math.cos(math.radians(a0 + (a1 - a0) * i / 24)), c[1] + r * math.sin(math.radians(a0 + (a1 - a0) * i / 24))) for i in range(25)]
    return line(pts, w)


def poly(pts):
    def d(x, y):
        inside, best = False, 1e9
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            best = min(best, seg(a, b, 0)(x, y))
            if (a[1] > y) != (b[1] > y) and x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]:
                inside = not inside
        return -best if inside else best
    return d


ICONS = {
    "emp": ((0, 240, 255), [poly([(146, 30), (78, 140), (122, 140), (104, 226), (182, 108), (134, 108), (164, 30)])],
            arc((128, 128), 104, 12, 120, 240) + arc((128, 128), 104, 12, -60, 60)),
    "glitch": ((255, 42, 133), [poly(p) for p in (
        [(52, 56), (172, 56), (172, 92), (52, 92)], [(92, 108), (218, 108), (218, 144), (92, 144)],
        [(38, 160), (148, 160), (148, 196), (38, 196)])],
        line([(188, 74), (216, 74)], 22) + line([(40, 126), (66, 126)], 22) + line([(170, 178), (206, 178)], 22)),
    "drone": ((255, 176, 40), [disc((128, 128), 36)] + line([(66, 66), (190, 190)], 16) + line([(190, 66), (66, 190)], 16),
              sum((arc(c, 32, 12) for c in ((64, 64), (192, 64), (64, 192), (192, 192))), [])),
    "firewall": ((60, 255, 140), [poly([(128, 26), (214, 58), (200, 160), (128, 230), (56, 160), (42, 58)])], []),
    "jammer": ((190, 110, 255), line([(128, 118), (92, 224)], 16) + line([(128, 118), (164, 224)], 16) + line([(106, 186), (150, 186)], 14) + [disc((128, 104), 22)],
               arc((128, 104), 52, 13, 140, 220) + arc((128, 104), 52, 13, -40, 40) + arc((128, 104), 88, 13, 140, 220) + arc((128, 104), 88, 13, -40, 40)),
    "mystery": ((255, 224, 68), arc((128, 92), 46, 30, 180, 405) + line([(160, 125), (128, 150), (128, 168)], 30) + [disc((128, 212), 19)], []),
}
DETAIL = {"firewall": line([(88, 126), (118, 158), (172, 92)], 20)}


def write_png(path, pixels):
    raw = b"".join(b"\0" + pixels[y * N * 4:(y + 1) * N * 4] for y in range(N))
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


os.makedirs(OUT, exist_ok=True)
for name, (col, solid, extra) in ICONS.items():
    shapes, detail = solid + extra, DETAIL.get(name, [])
    px = bytearray(N * N * 4)
    for y in range(N):
        for x in range(N):
            d = min(s(x, y) for s in shapes)
            if d > 18:
                continue
            fill = max(0.0, min(1.0, 0.5 - d))
            rim = max(0.0, min(1.0, 6.5 - d))  # dunkler Rand, damit es vor hellem Licht lesbar bleibt
            glow = max(0.0, 1.0 - max(0.0, d - 6) / 12) * 0.35
            shade = 1.0 - max(0.0, min(1.0, -d / 16))
            c = [int(v + (255 - v) * 0.55 * (1 - shade)) for v in col]
            if detail:
                k = max(0.0, min(1.0, 0.5 - min(s(x, y) for s in detail)))
                c = [int(v * (1 - k) + 12 * k) for v in c]
            if fill >= 1.0:
                rgba = (*c, 255)
            elif rim > 0:
                base = [int(c[i] * fill + 10 * (1 - fill)) for i in range(3)]
                rgba = (*base, int(255 * max(fill, rim * 0.9)))
            else:
                rgba = (*col, int(255 * glow))
            px[(y * N + x) * 4:(y * N + x) * 4 + 4] = bytes(rgba)
    write_png(os.path.join(OUT, name + ".png"), bytes(px))
    print(name)
