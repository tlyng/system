#!/usr/bin/env python3
"""Flat 'neo-Tokyo at night' wallpaper in the Tokyo Night palette (5120x1440).

Original artwork, generated as SVG: layered flat silhouettes (no gradients beyond
banded sky), so it stays calm behind windows. Render with:

  nix shell nixpkgs#resvg nixpkgs#noto-fonts-cjk-sans -c sh -c \
    'python3 scripts/wallpaper-tokyo-night.py > /tmp/w.svg && \
     resvg --use-fonts-dir $(dirname $(fc-match -f "%{file}" "Noto Sans CJK JP")) \
       /tmp/w.svg assets/wallpaper-tokyo-night.png'

(see scripts/render-wallpaper.sh)
"""
import random
import sys

W, H = 5120, 1440
rnd = random.Random(1987)  # fixed seed: same image every run

# Tokyo Night (base16 tokyo-night-dark + the classic accents)
BG0 = "#16161E"
BG1 = "#1A1B26"
BG2 = "#1F2335"
BG3 = "#24283B"
BG4 = "#2F3549"
BG5 = "#414868"
FG_DIM = "#565F89"
FG = "#A9B1D6"
FG_HI = "#C0CAF5"
CYAN = "#7DCFFF"
BLUE = "#7AA2F7"
TEAL = "#2AC3DE"
PURPLE = "#BB9AF7"
PINK = "#F7768E"
ORANGE = "#FF9E64"
YELLOW = "#E0AF68"
GREEN = "#9ECE6A"

out = []
add = out.append

add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">')

# --- sky: flat bands, darkest at the top, a faint purple haze at the horizon
bands = [BG0, "#17171F", "#181924", BG1, "#1C1D2B", BG2, "#222538", "#262840", "#2B2A48", "#30294D"]
band_h = 860 / len(bands)
for i, c in enumerate(bands):
    add(f'<rect x="0" y="{i * band_h:.0f}" width="{W}" height="{band_h + 1:.0f}" fill="{c}"/>')
add(f'<rect x="0" y="860" width="{W}" height="{H - 860}" fill="#30294D"/>')

# --- stars
for _ in range(420):
    x, y = rnd.uniform(0, W), rnd.uniform(0, 760) ** 1.0
    r = rnd.choice([1.2, 1.5, 2, 2.5, 3.2])
    c = rnd.choice([FG_HI, FG_HI, FG, CYAN, PURPLE])
    o = rnd.uniform(0.25, 0.8) * (1 - y / 1100)
    add(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{r}" fill="{c}" opacity="{o:.2f}"/>')
# a few four-point sparkles
for x, y, s in [(620, 160, 14), (1880, 90, 10), (2950, 230, 12), (4480, 120, 16), (3560, 420, 9)]:
    add(f'<path d="M{x} {y - s} L{x + s * .25} {y - s * .25} L{x + s} {y} L{x + s * .25} {y + s * .25} '
        f'L{x} {y + s} L{x - s * .25} {y + s * .25} L{x - s} {y} L{x - s * .25} {y - s * .25} Z" fill="{FG_HI}" opacity="0.7"/>')

# --- ringed planet (small, far left) and the big moon (right third)
px, py = 980, 300
add(f'<circle cx="{px}" cy="{py}" r="70" fill="{BG5}"/>')
add(f'<path d="M{px - 70} {py} A70 70 0 0 1 {px + 70} {py} Z" fill="{FG_DIM}" opacity="0.5"/>')
add(f'<ellipse cx="{px}" cy="{py + 6}" rx="150" ry="26" fill="none" stroke="{PURPLE}" stroke-width="6" opacity="0.55" transform="rotate(-14 {px} {py})"/>')

mx, my, mr = 3700, 380, 230
for k, o in [(3.2, 0.05), (2.4, 0.07), (1.7, 0.10), (1.3, 0.14)]:
    add(f'<circle cx="{mx}" cy="{my}" r="{mr * k:.0f}" fill="{PURPLE}" opacity="{o}"/>')
add(f'<circle cx="{mx}" cy="{my}" r="{mr}" fill="#D5D6DB"/>')
add(f'<circle cx="{mx + 40}" cy="{my - 20}" r="{mr}" fill="#C8C9D6" opacity="0.55"/>')
for cx, cy, r in [(-70, -60, 38), (60, 50, 52), (-20, 110, 24), (100, -90, 20), (-120, 60, 18)]:
    add(f'<circle cx="{mx + cx}" cy="{my + cy}" r="{r}" fill="#B9BACB" opacity="0.6"/>')
# thin cloud bars across the moon
for y, x0, w in [(my + 120, mx - 420, 520), (my + 160, mx - 180, 620), (my - 40, mx + 120, 380)]:
    add(f'<rect x="{x0}" y="{y}" width="{w}" height="18" rx="9" fill="{BG3}" opacity="0.85"/>')

# --- Mount Fuji (left of centre)
fx, fy = 1700, 470
add(f'<path d="M{fx - 1100} 1000 L{fx - 160} {fy} Q{fx} {fy - 30} {fx + 160} {fy} L{fx + 1100} 1000 Z" fill="{BG4}"/>')
add(f'<path d="M{fx - 160} {fy} Q{fx} {fy - 30} {fx + 160} {fy} L{fx + 250} {fy + 90} L{fx + 150} {fy + 70} '
    f'L{fx + 80} {fy + 120} L{fx} {fy + 80} L{fx - 70} {fy + 125} L{fx - 150} {fy + 75} L{fx - 245} {fy + 95} Z" fill="{FG}" opacity="0.85"/>')

# --- skyline helper
def skyline(base_y, color, min_w, max_w, min_h, max_h, window_colors, window_p, spires, x0=-50, x1=W + 50):
    x = x0
    while x < x1:
        w = rnd.randint(min_w, max_w)
        h = rnd.randint(min_h, max_h)
        top = base_y - h
        shape = rnd.random()
        if shape < 0.15:  # stepped tower
            add(f'<rect x="{x}" y="{top + 40}" width="{w}" height="{h}" fill="{color}"/>')
            add(f'<rect x="{x + w * .2:.0f}" y="{top}" width="{w * .6:.0f}" height="60" fill="{color}"/>')
        elif shape < 0.25:  # slanted roof
            add(f'<path d="M{x} {base_y} L{x} {top + 50} L{x + w} {top} L{x + w} {base_y} Z" fill="{color}"/>')
        else:
            add(f'<rect x="{x}" y="{top}" width="{w}" height="{h}" fill="{color}"/>')
        if spires and rnd.random() < 0.25:
            sx = x + w // 2
            add(f'<rect x="{sx - 3}" y="{top - 90}" width="6" height="90" fill="{color}"/>')
            add(f'<circle cx="{sx}" cy="{top - 92}" r="6" fill="{PINK}"/>')
        if window_colors:
            for wy in range(top + 26, base_y - 20, 34):
                for wx in range(x + 14, x + w - 18, 26):
                    if rnd.random() < window_p:
                        add(f'<rect x="{wx}" y="{wy}" width="12" height="16" fill="{rnd.choice(window_colors)}" opacity="{rnd.uniform(.55, .95):.2f}"/>')
        x += w + rnd.randint(0, 24)

# far skyline (hazy)
add(f'<rect x="0" y="1000" width="{W}" height="{H}" fill="{BG3}"/>')
skyline(1010, BG3, 80, 200, 120, 300, None, 0, spires=True)
# mid skyline with sparse windows
skyline(1130, BG2, 110, 260, 180, 420, [TEAL, CYAN, PURPLE, YELLOW], 0.10, spires=True)

# --- maglev line across the city, with a train
ty = 905
add(f'<rect x="0" y="{ty}" width="{W}" height="16" fill="{BG4}"/>')
for x in range(120, W, 420):
    add(f'<rect x="{x}" y="{ty + 16}" width="22" height="{H - ty}" fill="{BG4}"/>')
add(f'<rect x="0" y="{ty + 4}" width="{W}" height="3" fill="{TEAL}" opacity="0.6"/>')
tx, tl = 2280, 1100
add(f'<rect x="{tx}" y="{ty - 58}" width="{tl}" height="56" rx="28" fill="{FG_HI}"/>')
add(f'<path d="M{tx + tl - 40} {ty - 58} Q{tx + tl + 130} {ty - 30} {tx + tl - 10} {ty - 2} Z" fill="{FG_HI}"/>')
add(f'<rect x="{tx + 20}" y="{ty - 34}" width="{tl + 20}" height="8" fill="{PINK}"/>')
for wx in range(tx + 50, tx + tl - 60, 58):
    add(f'<rect x="{wx}" y="{ty - 50}" width="38" height="14" rx="5" fill="{BG2}"/>')

# near skyline (darkest) with neon signs
add(f'<rect x="0" y="1260" width="{W}" height="{H}" fill="{BG0}"/>')
skyline(1300, BG0, 140, 320, 150, 290, [YELLOW, ORANGE, CYAN], 0.06, spires=False)

def sign(x, y, text, color, vertical=True, size=58):
    if vertical:
        h = len(text) * (size + 14) + 30
        add(f'<rect x="{x - 8}" y="{y - 8}" width="{size + 46}" height="{h + 16}" rx="14" fill="{color}" opacity="0.18"/>')
        add(f'<rect x="{x}" y="{y}" width="{size + 30}" height="{h}" rx="10" fill="{BG0}" stroke="{color}" stroke-width="5"/>')
        for i, ch in enumerate(text):
            add(f'<text x="{x + (size + 30) / 2}" y="{y + 28 + size * .88 + i * (size + 14):.0f}" font-family="Noto Sans CJK JP" '
                f'font-weight="bold" font-size="{size}" fill="{color}" text-anchor="middle">{ch}</text>')
    else:
        w = len(text) * (size + 8) + 40
        add(f'<rect x="{x - 8}" y="{y - 8}" width="{w + 16}" height="{size + 50}" rx="14" fill="{color}" opacity="0.18"/>')
        add(f'<rect x="{x}" y="{y}" width="{w}" height="{size + 34}" rx="10" fill="{BG0}" stroke="{color}" stroke-width="5"/>')
        add(f'<text x="{x + w / 2:.0f}" y="{y + 17 + size * .88:.0f}" font-family="Noto Sans CJK JP" font-weight="bold" '
            f'font-size="{size}" fill="{color}" text-anchor="middle">{text}</text>')

sign(820, 1010, "東京", PINK, size=50)
sign(1430, 1080, "ネオン", CYAN, vertical=False, size=46)
sign(3480, 1000, "未来", PURPLE, size=50)
sign(4300, 1010, "夜", TEAL, size=64)
sign(4620, 1110, "二〇八七", YELLOW, vertical=False, size=40)

# --- flying cars with light trails
for x, y, c, d in [(700, 560, PINK, 1), (2600, 470, CYAN, -1), (3300, 640, YELLOW, 1), (4700, 560, PURPLE, -1)]:
    add(f'<rect x="{x - d * 260 if d < 0 else x - 260}" y="{y + 9}" width="260" height="3" fill="{c}" opacity="0.45"/>')
    add(f'<rect x="{x}" y="{y}" width="44" height="18" rx="9" fill="{FG_HI}"/>')
    add(f'<circle cx="{x + (44 if d > 0 else 0)}" cy="{y + 9}" r="4" fill="{c}"/>')

# --- foreground: a hill with a torii gate, lower left
add(f'<path d="M-20 {H} L-20 1250 Q300 1190 620 1240 Q820 1270 900 {H} Z" fill="#101016"/>')
gx, gy = 330, 1218  # base of the left pillar
add(f'<rect x="{gx}" y="{gy - 200}" width="18" height="200" fill="{PINK}"/>')
add(f'<rect x="{gx + 190}" y="{gy - 200}" width="18" height="200" fill="{PINK}"/>')
add(f'<path d="M{gx - 60} {gy - 232} Q{gx + 104} {gy - 250} {gx + 268} {gy - 232} L{gx + 258} {gy - 212} '
    f'Q{gx + 104} {gy - 226} {gx - 50} {gy - 212} Z" fill="{PINK}"/>')
add(f'<rect x="{gx - 30}" y="{gy - 178}" width="268" height="14" fill="{PINK}"/>')
add(f'<rect x="{gx + 96}" y="{gy - 212}" width="16" height="36" fill="{PINK}"/>')

add('</svg>')
sys.stdout.write("\n".join(out))
