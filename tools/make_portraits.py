"""Fahrerbilder (eigene Zeichnungen) als SVG; tools/render_portraits.gd macht daraus PNG.

python tools/make_portraits.py <Zielordner für die SVG>
"""
import os
import sys

INK = "#080a12"


def path(d, fill="none", stroke=None, width=0, op=1.0, cap="round"):
    s = f'<path d="{d}" fill="{fill}"'
    if stroke:
        s += f' stroke="{stroke}" stroke-width="{width}" stroke-linecap="{cap}" stroke-linejoin="round"'
    return s + f' opacity="{op}"/>'


def circle(x, y, r, fill="none", stroke=None, width=0, op=1.0):
    s = f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}"'
    if stroke:
        s += f' stroke="{stroke}" stroke-width="{width}"'
    return s + f' opacity="{op}"/>'


def glow(d, col, w=4):
    """Leuchtlinie: breiter Schein, Farbe, heller Kern."""
    return (path(d, stroke=col, width=w * 4, op=0.14) + path(d, stroke=col, width=w * 2.1, op=0.32)
            + path(d, stroke=col, width=w) + path(d, stroke="#ffffff", width=w * 0.34, op=0.85))


def dot(x, y, r, col):
    return (circle(x, y, r * 3.2, col, op=0.14) + circle(x, y, r * 1.9, col, op=0.32)
            + circle(x, y, r, col) + circle(x, y, r * 0.45, "#ffffff"))


def background(top, bottom, accent, other):
    out = [f'<defs><linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">'
           f'<stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>'
           f'<radialGradient id="halo" cx="0.5" cy="0.5" r="0.5">'
           f'<stop offset="0" stop-color="{accent}" stop-opacity="0.75"/>'
           f'<stop offset="1" stop-color="{accent}" stop-opacity="0"/></radialGradient></defs>',
           '<rect width="256" height="256" fill="url(#bg)"/>',
           '<circle cx="128" cy="108" r="132" fill="url(#halo)"/>']
    # Stadt-Silhouette mit Fenstern
    for i, (x, w, h) in enumerate([(0, 30, 120), (28, 22, 86), (48, 18, 140), (192, 26, 132), (216, 18, 96), (232, 24, 156)]):
        out.append(f'<rect x="{x}" y="{256 - h}" width="{w}" height="{h}" fill="{INK}" opacity="0.72"/>')
        for k in range(6):
            wx, wy = x + 4 + (k * 7 + i * 5) % max(4, w - 10), 256 - h + 8 + (k * 19 + i * 11) % max(10, h - 20)
            out.append(f'<rect x="{wx}" y="{wy}" width="4" height="3" fill="{other if k % 3 else accent}" opacity="0.75"/>')
    out.append(path("M-10 70 L90 -10", stroke=other, width=9, op=0.22))
    out.append(path("M-10 96 L122 -10", stroke=other, width=3, op=0.3))
    out.append(path("M178 270 L268 188", stroke=accent, width=7, op=0.28))
    return "".join(out)


def shoulders(cloth, dark, accent, other):
    return (path("M22 256 L34 214 Q52 190 92 180 L164 180 Q204 190 222 214 L234 256 Z", cloth)
            + path("M128 182 L164 180 Q204 190 222 214 L234 256 L150 256 Z", dark)
            + path("M92 180 L112 214 L128 204 L144 214 L164 180 L150 170 L106 170 Z", dark)
            + glow("M44 234 Q56 204 92 188", accent, 3.4) + glow("M212 234 Q200 204 164 188", other, 3.4)
            + path("M70 256 L82 222 M186 256 L174 222", stroke=INK, width=3, op=0.6))


def neck(skin, shade):
    return path("M106 140 L150 140 L152 188 Q128 204 104 188 Z", skin) + path("M128 150 L150 140 L152 188 Q140 196 128 197 Z", shade)


HEAD = "M78 96 Q78 46 128 44 Q178 46 178 96 L174 128 Q168 156 146 170 Q128 180 110 170 Q88 156 82 128 Z"
HEAD_SHADE = "M128 44 Q178 46 178 96 L174 128 Q168 156 146 170 Q137 175 128 175 Q146 150 148 112 Q150 70 128 44 Z"


def head(skin, shade, accent, other):
    return (path(HEAD, skin) + path(HEAD_SHADE, shade)
            + path("M80 100 L82 128 Q88 154 108 168", stroke=accent, width=4, op=0.9)
            + path("M176 98 L173 126 Q167 153 148 168", stroke=other, width=3, op=0.8))


def eyes(col, y=108, brow=INK):
    return (path(f"M92 {y} L104 {y - 7} L118 {y - 1} L104 {y + 5} Z", INK)
            + path(f"M164 {y} L152 {y - 7} L138 {y - 1} L152 {y + 5} Z", INK)
            + dot(106, y - 1, 3.4, col) + dot(150, y - 1, 3.4, col)
            + path(f"M90 {y - 13} L120 {y - 10}", stroke=brow, width=5) + path(f"M166 {y - 13} L136 {y - 10}", stroke=brow, width=5))


def nose_mouth(shade, lip, smirk=True):
    mouth = "M112 148 Q128 153 146 143" if smirk else "M112 148 L144 148"
    return (path("M128 112 L124 134 L133 136", stroke=shade, width=3.5)
            + path(mouth, stroke=lip, width=5))


def neon_android():  # N3ON_01
    a, b = "#00f0ff", "#ff2a85"
    return (background("#06293a", "#070914", a, b) + shoulders("#27344d", "#161d2e", a, b)
            + path("M108 142 L148 142 L150 186 L106 186 Z", "#56627c") + path("M108 156 L148 156 M108 170 L148 170", stroke=INK, width=4)
            + path(HEAD, "#c9d6ea") + path(HEAD_SHADE, "#7a89a8")
            + path("M90 62 Q108 48 128 48", stroke="#ffffff", width=7, op=0.7)
            + path("M76 90 L180 90 L174 122 L144 126 L128 116 L112 126 L82 122 Z", INK)
            + glow("M90 104 L166 104", a, 8)
            + path("M128 44 L128 90 M128 128 L128 176 M110 134 L104 158 M146 134 L152 158", stroke="#3d4a66", width=2.5)
            + path("M112 152 L144 152 M116 158 L140 158", stroke=INK, width=3)
            + circle(74, 110, 13, "#27344d", a, 4) + circle(182, 110, 13, "#27344d", b, 4)
            + glow("M182 98 L204 46", b, 2.6) + dot(204, 46, 4.5, b))


def vbot():  # V-BOT
    a, b = "#ffb833", "#00f0ff"
    return (background("#3a2306", "#0c0a14", a, b) + shoulders("#4a3a22", "#2b2114", a, b)
            + path("M112 160 L144 160 L146 190 L110 190 Z", "#3a3f4c")
            + path("M66 92 Q68 40 128 38 Q188 40 190 92 L186 142 Q176 170 128 172 Q80 170 70 142 Z", "#d99a2b")
            + path("M128 38 Q188 40 190 92 L186 142 Q176 170 128 172 Q160 140 160 100 Q160 56 128 38 Z", "#9c6a15")
            + path("M82 62 Q98 46 124 44", stroke="#ffe0a0", width=8, op=0.75)
            + circle(128, 104, 42, INK) + circle(128, 104, 34, "none", "#3a3f4c", 5)
            + circle(128, 104, 24, a, op=0.28) + dot(128, 104, 13, a)
            + circle(116, 92, 6, "#ffffff", op=0.9)
            + path("M100 150 L156 150 M106 158 L150 158", stroke=INK, width=4)
            + circle(80, 140, 5, INK) + circle(176, 140, 5, INK)
            + glow("M84 56 L66 20", b, 2.4) + dot(66, 20, 4.5, b)
            + path("M58 86 L70 86 L70 126 L58 118 Z M186 86 L198 86 L198 118 L186 126 Z", "#3a3f4c", b, 2.5))


def hacker():  # KAIRO-9
    a, b = "#ff8c1a", "#8b5cff"
    return (background("#24124a", "#0a0714", b, a)
            + path("M46 214 Q40 70 128 26 Q216 70 210 214 L164 196 L92 196 Z", "#2a2342")
            + path("M128 26 Q216 70 210 214 L164 196 Q190 90 128 26 Z", "#181329")
            + shoulders("#2a2342", "#181329", a, b) + neck("#8a5a44", "#5f3b30")
            + head("#a8715a", "#6e4336", a, b)
            + path("M76 98 Q80 52 128 50 Q176 52 180 98 L172 84 Q128 66 84 84 Z", INK)
            + eyes(a, 106)
            + path("M84 126 L106 118 L128 124 L150 118 L172 126 L164 160 L140 178 L116 178 L92 160 Z", "#222838")
            + path("M128 124 L150 118 L172 126 L164 160 L140 178 L128 178 Z", "#141824")
            + circle(106, 150, 14, INK, b, 3.5) + circle(150, 150, 14, INK, b, 3.5) + dot(106, 150, 4, a) + dot(150, 150, 4, a)
            + glow("M118 132 L138 132", a, 2.6)
            + path("M84 126 L68 104 M172 126 L188 104", stroke="#3c465e", width=6)
            + glow("M62 190 Q58 96 128 40", b, 2.8))


def synth():  # SYNTH-X
    a, b = "#ff2a85", "#00f0ff"
    return (background("#3d0a2a", "#0c0712", a, b)
            + path("M62 176 Q42 36 128 30 Q212 32 196 150 L186 182 L160 150 L96 150 L76 188 Z", "#c01466")
            + shoulders("#1f2433", "#12151f", a, b) + neck("#e8b59a", "#b9806c") + head("#f2c4a8", "#c48a74", a, b)
            + eyes(b, 108, "#5a1036") + nose_mouth("#b9806c", "#e0246f")
            + path("M70 108 Q62 40 132 34 Q196 36 190 100 L176 66 Q150 92 80 104 Z", "#ff3d94")
            + path("M132 34 Q196 36 190 100 L176 66 Q166 44 132 34 Z", "#b3155f")
            + path("M82 92 Q104 52 160 46", stroke="#ffb3d5", width=5, op=0.8)
            + path("M70 108 L66 170 L84 150 L80 104 Z", "#ff3d94")
            + glow("M166 116 L156 130 L162 146", b, 2.2) + dot(166, 116, 3, b)
            + glow("M94 122 L112 124", a, 2)
            + dot(180, 136, 4.5, a) + glow("M180 142 L180 158", a, 2))


def punk():  # HEX-04
    a, b = "#39ff88", "#ff2a85"
    spikes = "M96 62 L84 8 L112 44 L118 2 L132 42 L152 6 L150 46 L176 22 L160 66 Q128 46 96 62 Z"
    return (background("#06331d", "#08100e", a, b) + shoulders("#23272f", "#14171d", a, b)
            + neck("#c78f6e", "#8f5f47") + head("#d9a07c", "#9b684d", a, b)
            + path("M80 90 Q84 50 128 46 Q172 50 176 90 Q150 62 128 62 Q106 62 80 90 Z", "#3a2a22", op=0.8)
            + path(spikes, a) + path("M132 42 L152 6 L150 46 L176 22 L160 66 Q148 52 132 50 Z", "#1a9c55")
            + path("M104 48 L98 26 M126 40 L121 18 M148 40 L152 24", stroke="#d8ffe8", width=3, op=0.8)
            + eyes(a, 108) + circle(150, 107, 19, "none", "#8a93a8", 6) + circle(150, 107, 19, "none", INK, 2) + dot(150, 107, 6.5, b)
            + path("M168 100 L186 88 L182 70", stroke="#8a93a8", width=5)
            + nose_mouth("#8f5f47", "#5c2b30") + circle(133, 140, 3, "none", "#e8edf8", 2)
            + path("M108 162 L120 170 M148 162 L136 170", stroke=INK, width=3, op=0.5)
            + circle(80, 122, 6, "none", a, 3) + path("M50 232 l10 -12 l10 12 M186 220 l10 12 l10 -12", stroke="#c9d6ea", width=4))


def volt():  # VOLT-77
    a, b = "#ffe13d", "#00a8ff"
    return (background("#07204a", "#070a16", b, a) + shoulders("#e0b800", "#8d7300", b, a)
            + path("M108 160 L148 160 L150 192 L106 192 Z", INK)
            + path("M62 104 Q62 30 128 28 Q194 30 194 104 L188 150 Q170 184 128 184 Q86 184 68 150 Z", "#ffd21f")
            + path("M128 28 Q194 30 194 104 L188 150 Q170 184 128 184 Q166 150 168 100 Q170 48 128 28 Z", "#c29400")
            + path("M80 62 Q94 40 124 36", stroke="#fff4b0", width=9, op=0.8)
            + path("M70 88 Q128 70 186 88 L180 128 Q128 142 76 128 Z", INK)
            + path("M76 92 Q128 76 180 92 L178 104 Q128 92 78 106 Z", b, op=0.55)
            + path("M86 120 L112 92 L124 92 L98 122 Z", "#ffffff", op=0.22)
            + glow("M94 110 L112 112 M144 112 L162 110", b, 4)
            + path("M140 28 L112 66 L128 66 L116 92 L152 52 L134 52 L152 30 Z", INK)
            + path("M96 148 L160 148 L150 170 L106 170 Z", "#20242e") + path("M110 154 L110 164 M122 154 L122 164 M134 154 L134 164 M146 154 L146 164", stroke=a, width=4)
            + circle(70, 132, 7, INK, b, 3) + circle(186, 132, 7, INK, b, 3))


def skull():  # ZERO-K
    a, b = "#ff3148", "#d9e4ff"
    return (background("#3a0710", "#0b0609", a, b) + shoulders("#2a1d24", "#170f14", a, b)
            + neck("#2a2f3c", "#171a23")
            + path("M76 92 Q76 36 128 34 Q180 36 180 92 L170 122 L174 140 L154 146 L150 176 L106 176 L102 146 L82 140 L86 122 Z", "#e7ecf6")
            + path("M128 34 Q180 36 180 92 L170 122 L174 140 L154 146 L150 176 L128 176 Q152 130 152 88 Q150 52 128 34 Z", "#9aa3b8")
            + path("M90 96 L118 104 L112 126 L94 122 Z", INK) + path("M166 96 L138 104 L144 126 L162 122 Z", INK)
            + dot(105, 112, 5, a) + dot(151, 112, 5, a)
            + path("M128 126 L120 142 L136 142 Z", INK)
            + path("M108 156 L148 156", stroke=INK, width=4)
            + path("M112 150 L112 172 M122 150 L122 174 M134 150 L134 174 M144 150 L144 172", stroke=INK, width=3.5)
            + path("M128 34 L122 60 L134 70 L126 88", stroke=INK, width=3)
            + glow("M84 66 L104 56", a, 3)
            + path("M62 100 Q60 40 100 26 M194 100 Q196 40 156 26", stroke="#3c4356", width=11)
            + glow("M62 100 Q60 40 100 26", a, 2.4) + glow("M194 100 Q196 40 156 26", a, 2.4))


def proxy():  # PROXY-8
    a, b = "#b46bff", "#39ffd0"
    return (background("#1f0a45", "#090614", a, b)
            + circle(70, 56, 30, "#7a2ff0") + circle(186, 56, 30, "#5a1fc0") + circle(62, 46, 9, "#c9a0ff", op=0.75)
            + shoulders("#232038", "#141224", a, b) + neck("#8d5a43", "#5e3a2c") + head("#a66c50", "#744634", a, b)
            + path("M76 104 Q70 36 128 34 Q188 36 180 104 L170 70 Q150 56 134 80 L128 58 Q108 84 86 76 Z", "#8b3cff")
            + path("M128 34 Q188 36 180 104 L170 70 Q158 46 128 34 Z", "#5a1fc0")
            + path("M92 60 Q108 42 132 40", stroke="#d9bcff", width=5, op=0.8)
            + eyes(b, 112, "#2a1040") + nose_mouth("#744634", "#d23f8f")
            + path("M82 96 L174 96 L170 122 L134 126 L128 118 L122 126 L86 122 Z", b, b, 2.5, 0.3)
            + glow("M84 96 L172 96", b, 2.6) + path("M94 118 L116 100 M148 118 L162 106", stroke="#ffffff", width=3, op=0.55)
            + path("M66 112 Q62 30 128 28 Q194 30 190 112", stroke="#2b2f42", width=11)
            + path("M54 92 h24 v46 h-24 z M178 92 h24 v46 h-24 z", "#2b2f42", a, 3.5)
            + dot(66, 115, 5, b) + dot(190, 115, 5, b)
            + glow("M74 138 Q84 164 108 154", a, 2.2) + dot(110, 153, 3.5, a))


def ronin():
    a, b = "#ff3b30", "#ffcf40"
    return (background("#3a0d06", "#0c0708", a, b) + shoulders("#7a1310", "#450a08", b, a)
            + path("M104 160 L152 160 L156 192 L100 192 Z", "#2a0f0e")
            + path("M58 110 Q60 36 128 34 Q196 36 198 110 L216 140 L184 134 L176 108 L80 108 L72 134 L40 140 Z", "#a81b16")
            + path("M128 34 Q196 36 198 110 L216 140 L184 134 L176 108 L152 108 Q160 58 128 34 Z", "#6e0f0c")
            + path("M128 62 Q96 52 78 8 Q92 34 118 40 L128 50 L138 40 Q164 34 178 8 Q160 52 128 62 Z", b)
            + dot(128, 58, 6, a)
            + path("M80 98 L176 98 L170 140 L150 170 L106 170 L86 140 Z", INK)
            + glow("M94 114 L118 120", b, 4) + glow("M162 114 L138 120", b, 4)
            + path("M90 134 L128 144 L166 134 L150 170 L106 170 Z", "#8d1612")
            + path("M108 150 L148 150 M112 158 L144 158 M118 165 L138 165", stroke=INK, width=3)
            + path("M128 144 L128 170", stroke=b, width=3)
            + path("M82 66 Q100 46 122 44", stroke="#ff8a70", width=6, op=0.7)
            + glow("M80 98 L176 98", a, 2.4))


def fox():
    a, b = "#ff7a1a", "#00f0ff"
    return (background("#06283a", "#0a0810", b, a) + shoulders("#2a2430", "#18151d", a, b)
            + neck("#d8a184", "#a5705a")
            + path("M66 116 L56 16 L108 58 Q128 52 148 58 L200 16 L190 116 L162 158 L128 186 L94 158 Z", "#ff7a1a")
            + path("M128 52 L148 58 L200 16 L190 116 L162 158 L128 186 Z", "#c0530a")
            + path("M66 36 L94 60 L74 76 Z M190 36 L162 60 L182 76 Z", "#3a1020")
            + glow("M72 46 L88 60", b, 2.4) + glow("M184 46 L168 60", b, 2.4)
            + path("M66 116 L102 128 L128 186 L94 158 Z", "#fff0e0") + path("M190 116 L154 128 L128 186 L162 158 Z", "#d9c4b4")
            + path("M82 98 L118 112 L90 116 Z", INK) + path("M174 98 L138 112 L166 116 Z", INK)
            + glow("M90 106 L112 112", b, 3) + glow("M166 106 L144 112", b, 3)
            + path("M118 168 L138 168 L128 184 Z", INK)
            + glow("M128 60 L128 92", b, 2.2) + dot(128, 100, 3.5, b)
            + glow("M80 128 L100 136 M84 140 L104 146", a, 1.8) + glow("M176 128 L156 136 M172 140 L152 146", a, 1.8))


def mechanic():
    a, b = "#4dd2ff", "#ff9d2e"
    return (background("#2e1a08", "#0a0a10", b, a) + shoulders("#33465c", "#1f2b3a", b, a)
            + neck("#b98063", "#825340") + head("#cf9273", "#915e47", a, b)
            + path("M78 92 Q80 40 128 40 Q176 40 178 92 Q154 70 128 70 Q102 70 78 92 Z", "#b9c0cc", op=0.45)
            + eyes(a, 112, "#dfe4ec")
            + path("M128 116 L122 136 L136 137", stroke="#915e47", width=4)
            + path("M82 130 Q94 146 112 142 Q128 134 144 142 Q162 146 174 130 Q178 170 154 190 Q128 204 102 190 Q78 170 82 130 Z", "#d7dce6")
            + path("M128 136 Q144 142 162 144 Q170 140 174 130 Q178 170 154 190 Q141 197 128 198 Z", "#9aa2b2")
            + path("M110 156 Q128 164 148 154", stroke="#5c3a30", width=5)
            + path("M94 164 L100 184 M112 176 L116 194 M140 176 L138 194 M162 164 L154 184", stroke="#8a92a4", width=3)
            + path("M76 76 L180 76", stroke="#2a2018", width=12)
            + circle(103, 72, 21, "#1c2a36", "#b07a34", 7) + circle(153, 72, 21, "#1c2a36", "#b07a34", 7)
            + circle(103, 72, 13, a, op=0.55) + circle(153, 72, 13, a, op=0.55)
            + circle(97, 66, 5, "#ffffff", op=0.85) + circle(147, 66, 5, "#ffffff", op=0.85)
            + glow("M164 140 L190 146", b, 2.2) + dot(194, 147, 4, b))


def glitch():
    a, b = "#2bffd5", "#ff2ad4"
    return (background("#031f22", "#07060f", a, b) + shoulders("#152a33", "#0b181e", a, b)
            + neck("#14333a", "#0d232a")
            + path(HEAD, "#0f2a32") + path(HEAD_SHADE, "#081a21")
            + path(HEAD, stroke=a, width=4)
            + path("M84 84 L172 84 M80 126 L176 126 M94 152 L162 152", stroke=a, width=2, op=0.55)
            + path("M104 48 Q92 104 110 170 M152 48 Q164 104 146 170 M128 44 L128 174", stroke=a, width=2, op=0.4)
            + path("M90 100 L118 100 L112 114 L96 114 Z", a) + path("M166 100 L138 100 L144 114 L160 114 Z", b)
            + dot(104, 107, 4, a) + dot(152, 107, 4, b)
            + glow("M108 146 L118 140 L128 150 L138 140 L148 146", a, 2.4)
            + path("M56 70 h58 v10 h-58 z", b, op=0.75) + path("M150 132 h64 v8 h-64 z", a, op=0.75)
            + path("M44 140 h30 v6 h-30 z M178 62 h36 v7 h-36 z M120 24 h40 v6 h-40 z", a, op=0.6)
            + path("M62 118 h26 v5 h-26 z M168 160 h30 v5 h-30 z", b, op=0.6))


# Reihenfolge = Nummer im Spiel; die ersten acht gehören den Bots (Data.BOT_NAMES)
FACES = [neon_android, vbot, hacker, synth, punk, volt, skull, proxy, ronin, fox, mechanic, glitch]


def svg(body):
    lines = "".join(f'<rect x="0" y="{y}" width="256" height="1.4" fill="#000000" opacity="0.16"/>' for y in range(2, 256, 5))
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">{body}{lines}</svg>'


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for i, face in enumerate(FACES):
        with open(os.path.join(out, f"face_{i:02d}.svg"), "w", encoding="utf-8") as f:
            f.write(svg(face()))
