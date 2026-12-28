#!/usr/bin/env python3
"""Generates Neon-Crash launcher icons and boot splash using Python stdlib only."""
import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
os.makedirs(ASSETS, exist_ok=True)


def write_png(path: str, w: int, h: int, rgba: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        raw.extend(rgba[y * stride : (y + 1) * stride])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else (hi if v > hi else v)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def seg_dist(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
    vx, vy = bx - ax, by - ay
    wx, wy = px - ax, py - ay
    l2 = vx * vx + vy * vy
    t = clamp((wx * vx + wy * vy) / max(1e-6, l2))
    return math.hypot(px - (ax + vx * t), py - (ay + vy * t))


def render_icon(w: int, h: int, bg_only: bool = False, fg_only: bool = False) -> bytearray:
    buf = bytearray(w * h * 4)
    cx, cy = w * 0.5, h * 0.5
    s = min(w, h) * 0.5
    cyan = (0.0, 240.0, 255.0)
    mag = (255.0, 42.0, 133.0)
    amber = (255.0, 184.0, 51.0)
    for y in range(h):
        for x in range(w):
            u = (x - cx) / s
            v = (y - cy) / s
            t = clamp((x / w + y / h) * 0.5)
            br, bg, bb = lerp(8, 22, t), lerp(12, 10, t), lerp(24, 38, t)
            # Subtle synthwave grid
            gx = abs(((x % max(8, w // 12)) / max(8, w // 12)) - 0.5)
            gy = abs(((y % max(8, h // 12)) / max(8, h // 12)) - 0.5)
            if gx < 0.04 or gy < 0.04:
                br += 6
                bg += 18
                bb += 28
            if bg_only:
                cr, cg, cb, ca = br, bg, bb, 255.0
            else:
                alpha = 0.0
                fr, fg, fb = 0.0, 0.0, 0.0
                # Double boost chevrons (>>>) pointing up
                for offset, col in [(-0.28, cyan), (0.04, mag), (0.34, amber)]:
                    d1 = seg_dist(u, v, -0.46, offset + 0.24, 0.0, offset - 0.22)
                    d2 = seg_dist(u, v, 0.0, offset - 0.22, 0.46, offset + 0.24)
                    d = min(d1, d2)
                    if d < 0.11:
                        glow = clamp(1.0 - d / 0.11)
                        if glow > alpha:
                            alpha = glow
                            fr, fg, fb = col
                # Neon speed frame
                box_d = max(abs(u), abs(v))
                if abs(box_d - 0.84) < 0.055:
                    g = clamp(1.0 - abs(box_d - 0.84) / 0.055)
                    if g > alpha:
                        alpha = g
                        fr, fg, fb = lerp(cyan[0], mag[0], t), lerp(cyan[1], mag[1], t), lerp(cyan[2], mag[2], t)
                if fg_only:
                    cr, cg, cb, ca = fr, fg, fb, alpha * 255.0
                else:
                    cr, cg, cb, ca = lerp(br, fr, alpha), lerp(bg, fg, alpha), lerp(bb, fb, alpha), 255.0
            idx = (y * w + x) * 4
            buf[idx] = int(clamp(cr, 0, 255))
            buf[idx + 1] = int(clamp(cg, 0, 255))
            buf[idx + 2] = int(clamp(cb, 0, 255))
            buf[idx + 3] = int(clamp(ca, 0, 255))
    return buf


def render_splash(w: int = 640, h: int = 360) -> bytearray:
    buf = bytearray(w * h * 4)
    cx, cy = w * 0.5, h * 0.5
    for y in range(h):
        for x in range(w):
            u = (x - cx) / (h * 0.5)
            v = (y - cy) / (h * 0.5)
            br, bg, bb = 7.0, 10.0, 19.0
            # Perspective cyber highway grid
            if v > 0.10:
                depth = 1.0 / (v + 0.04)
                gx = abs(((u * depth * 0.65) % 1.0) - 0.5)
                gy = abs(((depth * 0.65) % 1.0) - 0.5)
                if gx < 0.045 or gy < 0.045:
                    fade = clamp((v - 0.10) * 1.4)
                    bg += 95.0 * fade
                    bb += 145.0 * fade
            # Horizon magenta glow
            h_glow = math.exp(-abs(v - 0.10) * 16.0)
            br += 255.0 * 0.30 * h_glow
            bg += 42.0 * 0.25 * h_glow
            bb += 133.0 * 0.35 * h_glow
            # Center neon boost chevrons
            for off, col in [(-0.42, (0.0, 240.0, 255.0)), (-0.18, (255.0, 42.0, 133.0)), (0.04, (255.0, 184.0, 51.0))]:
                d = min(seg_dist(u, v, -0.34, off + 0.16, 0.0, off - 0.14), seg_dist(u, v, 0.0, off - 0.14, 0.34, off + 0.16))
                if d < 0.055:
                    g = clamp(1.0 - d / 0.055)
                    br, bg, bb = lerp(br, col[0], g), lerp(bg, col[1], g), lerp(bb, col[2], g)
            idx = (y * w + x) * 4
            buf[idx] = int(clamp(br, 0, 255))
            buf[idx + 1] = int(clamp(bg, 0, 255))
            buf[idx + 2] = int(clamp(bb, 0, 255))
            buf[idx + 3] = 255
    return buf


def main() -> None:
    write_png(os.path.join(ASSETS, "icon_192.png"), 192, 192, render_icon(192, 192))
    write_png(os.path.join(ASSETS, "icon_fg.png"), 432, 432, render_icon(432, 432, fg_only=True))
    write_png(os.path.join(ASSETS, "icon_bg.png"), 432, 432, render_icon(432, 432, bg_only=True))
    write_png(os.path.join(ASSETS, "splash.png"), 640, 360, render_splash(640, 360))
    print("Generated Neon-Crash icons and boot splash.")


if __name__ == "__main__":
    main()
