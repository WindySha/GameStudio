"""Second half of the art generator: backgrounds, decorations, UI icons, app icon.
Imported and run by gen_art.py."""
import math
import os
import random

from svglib import (Svg, circle, ellipse, rect, path, poly, line, group, rrect_path,
                    mix, dark, light, f)

WHITE = "#FFFFFF"
INK = "#2E3040"
OUT = None
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def save(svg, name):
    svg.save(OUT, name)


def blob(circles, fill, outline=None, sw=5):
    """Union of circles drawn as one soft shape with a single outline."""
    out = []
    if outline:
        out += [circle(x, y, r, outline, outline, sw * 2) for x, y, r in circles]
    out += [circle(x, y, r, fill) for x, y, r in circles]
    return out


# ------------------------------------------------------------ backgrounds ----
BW = 2048


def profile(base, comps, step=16, w=BW):
    pts = []
    for x in range(0, w + 1, step):
        y = base
        for amp, k, ph in comps:
            y += amp * math.sin(2 * math.pi * k * x / w + ph)
        pts.append((x, y))
    return pts


def prof_y(pts, x, w=BW):
    x = x % w
    i = int(x // 16)
    return pts[min(i, len(pts) - 1)][1]


def hill(s, pts, h, top, bottom, w=BW):
    d = "M 0 %s L " % f(h) + " L ".join("%s %s" % (f(x), f(y)) for x, y in pts) + " L %s %s Z" % (f(w), f(h))
    return path(d, s.lin([top, bottom]))


def pine(x, y, hgt, wd, c, snow=None):
    out = []
    tiers = 3
    for i in range(tiers):
        t = i / float(tiers)
        ty = y - hgt + hgt * 0.78 * t
        by = ty + hgt * 0.42
        hw = wd * (0.45 + 0.55 * (t + 0.33))
        out.append(poly([(x, ty), (x + hw / 2, by), (x - hw / 2, by)], c))
        if snow:
            out.append(poly([(x, ty), (x + hw * 0.22, ty + (by - ty) * 0.45), (x, ty + (by - ty) * 0.3),
                             (x - hw * 0.22, ty + (by - ty) * 0.45)], snow))
    out.append(rect(x - wd * 0.07, y - hgt * 0.14, wd * 0.14, hgt * 0.16, 0, dark(c, 0.25)))
    return out


def round_tree(x, y, r, c, trunk):
    return [rect(x - r * 0.12, y - r * 1.1, r * 0.24, r * 1.2, 0, trunk),
            circle(x, y - r * 1.6, r, c),
            circle(x - r * 0.35, y - r * 1.8, r * 0.45, light(c, 0.12))]


def gen_backgrounds(themes):
    rnd = random.Random(7)

    # ---- meadow
    pal = themes["meadow"]
    s = Svg(BW, 512)
    p = profile(210, [(70, 2, 0.4), (26, 5, 1.7)])
    s.add(hill(s, p, 512, pal["far"], light(pal["far"], 0.45)))
    save(s, "bg/meadow_far.svg")
    s = Svg(BW, 512)
    p = profile(250, [(52, 3, 2.0), (18, 7, 0.3)])
    trees = []
    for i in range(14):
        x = (i + rnd.uniform(0.15, 0.85)) * BW / 14.0
        trees += round_tree(x, prof_y(p, x) + 12, rnd.uniform(26, 44), dark(pal["mid"], 0.14), dark(pal["mid"], 0.3))
    s.add(trees)
    s.add(hill(s, p, 512, pal["mid"], light(pal["mid"], 0.3)))
    save(s, "bg/meadow_mid.svg")
    s = Svg(BW, 400)
    p = profile(190, [(40, 4, 1.0), (16, 9, 2.2)])
    bushes = []
    for i in range(18):
        x = (i + rnd.uniform(0.1, 0.9)) * BW / 18.0
        y = prof_y(p, x) + 10
        r = rnd.uniform(20, 34)
        bushes += blob([(x - r * 0.8, y, r * 0.7), (x, y - r * 0.4, r), (x + r * 0.9, y, r * 0.75)], dark(pal["near"], 0.1))
    s.add(bushes)
    s.add(hill(s, p, 400, pal["near"], light(pal["near"], 0.2)))
    save(s, "bg/meadow_near.svg")

    # ---- desert
    pal = themes["desert"]
    s = Svg(BW, 512)
    p = profile(300, [(34, 2, 1.1), (12, 5, 0.2)])
    pyr = []
    for cx, hw, hh in ((360, 190, 210), (640, 120, 130), (1460, 230, 250), (1790, 110, 120)):
        by = 330
        c = light(pal["far"], 0.12)
        pyr.append(poly([(cx - hw, by), (cx, by - hh), (cx + hw, by)], c))
        pyr.append(poly([(cx, by - hh), (cx + hw, by), (cx + hw * 0.25, by)], dark(pal["far"], 0.1)))
    s.add(pyr)
    s.add(hill(s, p, 512, pal["far"], light(pal["far"], 0.35)))
    save(s, "bg/desert_far.svg")
    s = Svg(BW, 512)
    p = profile(270, [(58, 2, 3.0), (20, 6, 1.2)])
    cacti = []
    cc = mix(pal["mid"], "#7FA85A", 0.6)
    for i in range(7):
        x = (i + rnd.uniform(0.2, 0.8)) * BW / 7.0
        y = prof_y(p, x) + 8
        hh = rnd.uniform(60, 96)
        cacti.append(rect(x - 9, y - hh, 18, hh, 9, cc))
        cacti.append(path("M %s %s h -22 v -26" % (f(x), f(y - hh * 0.45)), None, cc, 12))
        cacti.append(path("M %s %s h 22 v -32" % (f(x), f(y - hh * 0.3)), None, cc, 12))
    s.add(cacti)
    s.add(hill(s, p, 512, pal["mid"], light(pal["mid"], 0.25)))
    save(s, "bg/desert_mid.svg")
    s = Svg(BW, 400)
    p = profile(200, [(44, 3, 0.5), (14, 8, 2.9)])
    s.add(hill(s, p, 400, pal["near"], light(pal["near"], 0.2)))
    save(s, "bg/desert_near.svg")

    # ---- snow
    pal = themes["snow"]
    s = Svg(BW, 512)
    peaks = [(0, 330), (150, 150), (290, 290), (470, 90), (640, 280), (820, 170), (990, 300), (1180, 110),
             (1360, 290), (1530, 190), (1700, 310), (1880, 140), (2048, 330)]
    d = "M 0 512 L " + " L ".join("%s %s" % (f(x), f(y)) for x, y in peaks) + " L 2048 512 Z"
    s.add(path(d, s.lin([pal["far"], light(pal["far"], 0.5)])))
    for i in range(1, len(peaks) - 1, 2):
        x, y = peaks[i]
        s.add(poly([(x, y), (x + 46, y + 56), (x + 18, y + 44), (x, y + 66), (x - 20, y + 42), (x - 44, y + 54)], WHITE, op=0.95))
    save(s, "bg/snow_far.svg")
    s = Svg(BW, 512)
    p = profile(280, [(50, 3, 1.4), (16, 7, 0.9)])
    trees = []
    for i in range(16):
        x = (i + rnd.uniform(0.15, 0.85)) * BW / 16.0
        trees += pine(x, prof_y(p, x) + 14, rnd.uniform(90, 150), rnd.uniform(60, 84), "#8DB9DC", WHITE)
    s.add(trees)
    s.add(hill(s, p, 512, pal["mid"], WHITE))
    save(s, "bg/snow_mid.svg")
    s = Svg(BW, 400)
    p = profile(200, [(36, 4, 2.3), (12, 9, 0.4)])
    s.add(hill(s, p, 400, pal["near"], "#DCECFA"))
    save(s, "bg/snow_near.svg")

    # ---- night
    pal = themes["night"]
    s = Svg(BW, 512)
    p = profile(260, [(60, 2, 2.2), (20, 5, 0.6)])
    trees = []
    for i in range(22):
        x = (i + rnd.uniform(0.1, 0.9)) * BW / 22.0
        trees += pine(x, prof_y(p, x) + 16, rnd.uniform(110, 190), rnd.uniform(56, 80), pal["far"])
    s.add(trees)
    s.add(hill(s, p, 512, pal["far"], light(pal["far"], 0.12)))
    save(s, "bg/night_far.svg")
    s = Svg(BW, 512)
    p = profile(290, [(46, 3, 0.2), (16, 7, 2.6)])
    trees = []
    for i in range(12):
        x = (i + rnd.uniform(0.15, 0.85)) * BW / 12.0
        trees += round_tree(x, prof_y(p, x) + 12, rnd.uniform(34, 56), light(pal["mid"], 0.06), dark(pal["mid"], 0.2))
    s.add(trees)
    s.add(hill(s, p, 512, pal["mid"], light(pal["mid"], 0.1)))
    for i in range(26):
        x, y = rnd.uniform(0, BW), rnd.uniform(330, 500)
        s.add(circle(x, y, rnd.uniform(3, 6), "#8CF5D9", op=rnd.uniform(0.25, 0.6)))
    save(s, "bg/night_mid.svg")
    s = Svg(BW, 400)
    p = profile(210, [(34, 4, 1.9), (14, 9, 0.1)])
    s.add(hill(s, p, 400, pal["near"], dark(pal["near"], 0.2)))
    save(s, "bg/night_near.svg")

    # ---- candy
    pal = themes["candy"]
    s = Svg(BW, 512)
    scoops = []
    for i in range(8):
        x = (i + 0.5) * BW / 8.0
        r = (150, 110, 170, 120, 140, 100, 160, 125)[i]
        col = (pal["far"], "#FFD6A8", pal["far"], "#BDE9FF", pal["far"], "#FFD6A8", pal["far"], "#BDE9FF")[i]
        scoops.append(circle(x, 360, r, col))
        scoops.append(ellipse(x - r * 0.35, 360 - r * 0.55, r * 0.3, r * 0.16, WHITE, op=0.35, rot=-25))
        scoops.append(circle(x, 360 - r - 8, 14, "#FF5A7A"))
    s.add(scoops)
    s.add(rect(0, 360, BW, 160, 0, s.lin([pal["far"], light(pal["far"], 0.4)])))
    save(s, "bg/candy_far.svg")
    s = Svg(BW, 512)
    p = profile(280, [(48, 3, 2.8), (16, 6, 1.0)])
    lol = []
    for i in range(10):
        x = (i + rnd.uniform(0.2, 0.8)) * BW / 10.0
        y = prof_y(p, x) + 10
        hh = rnd.uniform(70, 120)
        col = rnd.choice(["#FF8FB8", "#FFC857", "#8FD8FF", "#C6A5FF"])
        lol.append(rect(x - 4, y - hh, 8, hh, 3, WHITE))
        lol.append(circle(x, y - hh, 30, col))
        lol.append(circle(x, y - hh, 19, light(col, 0.5)))
        lol.append(circle(x, y - hh, 9, col))
    s.add(lol)
    s.add(hill(s, p, 512, pal["mid"], light(pal["mid"], 0.35)))
    save(s, "bg/candy_mid.svg")
    s = Svg(BW, 400)
    p = profile(200, [(36, 4, 0.9), (12, 9, 2.0)])
    drops = []
    for i in range(14):
        x = (i + rnd.uniform(0.1, 0.9)) * BW / 14.0
        y = prof_y(p, x) + 14
        r = rnd.uniform(22, 36)
        col = rnd.choice(["#FF9FB0", "#FFD77A", "#A8E6A1", "#B9B4FF"])
        drops.append(path("M %s %s a %s %s 0 0 1 %s 0 Z" % (f(x - r), f(y), f(r), f(r * 1.15), f(2 * r)), col))
    s.add(drops)
    s.add(hill(s, p, 400, pal["near"], light(pal["near"], 0.3)))
    save(s, "bg/candy_near.svg")

    # ---- sky objects
    s = Svg(420, 420)
    s.add(circle(210, 210, 208, s.rad([(0, "#FFF7C2", 0.9), (0.42, "#FFF2A8", 0.55), (1, "#FFF2A8", 0)])))
    s.add(circle(210, 210, 86, s.rad([(0, "#FFFBE0"), (1, "#FFE066")])))
    save(s, "bg/sun.svg")
    s = Svg(360, 360)
    s.add(circle(180, 180, 178, s.rad([(0, "#DCE6FF", 0.7), (0.45, "#C9D6FF", 0.3), (1, "#C9D6FF", 0)])))
    s.add(circle(180, 180, 78, s.lin(["#FFFDF0", "#F2E7BE"])))
    for x, y, r in ((150, 150, 16), (206, 196, 22), (168, 214, 10), (214, 142, 9)):
        s.add(circle(x, y, r, "#E3D6A6", op=0.75))
    save(s, "bg/moon.svg")
    clouds = [
        [(70, 96, 46), (130, 70, 62), (204, 84, 54), (262, 102, 40)],
        [(60, 90, 40), (116, 78, 50), (176, 60, 58), (240, 84, 48), (296, 98, 36)],
        [(64, 84, 44), (128, 72, 54), (190, 90, 44)],
    ]
    for i, cs in enumerate(clouds):
        wd = int(max(x + r for x, y, r in cs) + 24)
        s = Svg(wd, 150)
        cp = s.clip(rect(0, 0, wd, 128))
        s.add(group([circle(x, y + 8, r, "#C7DDF2") for x, y, r in cs], extra=cp, op=0.7))
        s.add(group([circle(x, y, r, WHITE) for x, y, r in cs], extra=cp))
        save(s, "bg/cloud_%d.svg" % i)
    s = Svg(1400, 700)
    cols = ["#FF7B7B", "#FFB56B", "#FFE66B", "#8FE38A", "#7FC8FF", "#B79CFF"]
    for i, c in enumerate(cols):
        r = 640 - i * 34
        s.add(path("M %s 700 A %s %s 0 0 1 %s 700" % (f(700 - r), f(r), f(r), f(700 + r)), None, c, 35, op=0.5,
                   extra='stroke-linecap="butt"'))
    save(s, "bg/rainbow.svg")


# ------------------------------------------------------------ decorations ----
def flower(s, cx, top, petal, centre, stem="#4FA62E", h=96):
    out = [path("M %s %s Q %s %s %s %s" % (f(cx), f(h), f(cx - 6), f((h + top) / 2), f(cx), f(top + 6)), None, stem, 5),
           ellipse(cx - 11, h - 26, 10, 5, stem, rot=30), ellipse(cx + 11, h - 36, 10, 5, stem, rot=-30)]
    for i in range(5):
        a = math.radians(-90 + i * 72)
        out.append(circle(cx + math.cos(a) * 13, top + math.sin(a) * 13, 10.5, petal, dark(petal, 0.3), 3))
    out.append(circle(cx, top, 8.5, centre, dark(centre, 0.3), 3))
    return out


def tuft(cx, base, cols, n=5, hgt=40, spread=26):
    out = []
    for i in range(n):
        t = i / float(n - 1) - 0.5
        x0 = cx + t * spread
        tipx = cx + t * spread * 2.6
        tipy = base - hgt * (1.0 - abs(t) * 0.9)
        out.append(path("M %s %s Q %s %s %s %s Q %s %s %s %s Z" % (
            f(x0 - 5), f(base), f(x0 - 4), f(base - hgt * 0.5), f(tipx), f(tipy),
            f(x0 + 6), f(base - hgt * 0.4), f(x0 + 5), f(base)), cols[i % len(cols)], dark(cols[0], 0.35), 2.5))
    return out


def mushroom(cx, base, w, hgt, cap, glow=False):
    out = []
    if glow:
        out.append(None)
    out.append(rect(cx - w * 0.16, base - hgt * 0.6, w * 0.32, hgt * 0.6, w * 0.1, "#F2ECFF", "#6A5CA8", 3))
    d = "M %s %s C %s %s %s %s %s %s Z" % (
        f(cx - w / 2), f(base - hgt * 0.5), f(cx - w / 2), f(base - hgt * 1.15), f(cx + w / 2), f(base - hgt * 1.15),
        f(cx + w / 2), f(base - hgt * 0.5))
    out.append(path(d, cap, dark(cap, 0.45), 3.5))
    out.append(circle(cx - w * 0.18, base - hgt * 0.78, w * 0.07, WHITE, op=0.9))
    out.append(circle(cx + w * 0.14, base - hgt * 0.68, w * 0.05, WHITE, op=0.9))
    return [o for o in out if o]


def gen_deco(themes):
    # ---------------- meadow
    for i, (pc, cc) in enumerate((("#FF6B8B", "#FFE066"), ("#FFFFFF", "#FFC21A"))):
        s = Svg(72, 96)
        s.add(flower(s, 36, 30, pc, cc))
        save(s, "deco/meadow_s%d.svg" % i)
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#6CCB3C", "#8FE05A", "#57B030"]))
    save(s, "deco/meadow_s2.svg")
    s = Svg(150, 90)
    g, go = "#4DB848", "#2E7D32"
    s.add(blob([(40, 62, 30), (76, 46, 38), (112, 62, 30)], g, go, 4))
    s.add(circle(64, 34, 9, light(g, 0.3), op=0.8))
    for x, y in ((50, 60), (86, 50), (108, 66), (72, 70)):
        s.add(circle(x, y, 6, "#FF5A6E", "#B3203D", 2.5))
    save(s, "deco/meadow_s3.svg")
    s = Svg(240, 330)
    s.add(rect(106, 190, 28, 140, 8, s.lin(["#A9703F", "#8A5A33"], 0, 0, 1, 0), "#5B3A20", 5))
    s.add(blob([(120, 104, 92), (58, 150, 52), (182, 150, 54)], "#5BC24F", "#2E7D32", 5))
    s.add(circle(86, 70, 30, "#8BE06E", op=0.6))
    s.add(circle(150, 130, 18, "#3FA143", op=0.5))
    s.add(circle(70, 160, 14, "#3FA143", op=0.5))
    save(s, "deco/meadow_b0.svg")
    s = Svg(170, 380)
    s.add(rect(73, 250, 24, 130, 8, s.lin(["#A9703F", "#8A5A33"], 0, 0, 1, 0), "#5B3A20", 5))
    s.add(ellipse(85, 150, 68, 138, s.lin(["#7BD45C", "#46A94A"]), "#2E7D32", 5))
    s.add(ellipse(62, 96, 20, 46, "#A4EC85", op=0.5, rot=12))
    save(s, "deco/meadow_b1.svg")

    # ---------------- desert
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#D7B45F", "#E9CC7E", "#C29A45"]))
    save(s, "deco/desert_s0.svg")
    s = Svg(110, 64)
    s.add(path("M 8 62 L 18 28 L 46 10 L 84 18 L 102 62 Z", s.lin(["#D9B48A", "#B98C63"]), "#7A4A22", 5))
    s.add(path("M 24 30 L 46 16 L 70 20", None, "#F1D9B6", 5, op=0.9))
    save(s, "deco/desert_s1.svg")
    s = Svg(96, 92)
    g = "#6FBF5A"
    s.add(ellipse(48, 58, 38, 34, s.lin([light(g, 0.25), g]), dark(g, 0.45), 5))
    for x in (30, 48, 66):
        s.add(path("M %d 28 Q %d 58 %d 88" % (x, x + (x - 48) * 0.3, x), None, dark(g, 0.25), 3))
    s.add(flower(s, 48, 18, "#FF8FB8", "#FFE066", stem=g, h=30)[3:])
    save(s, "deco/desert_s2.svg")
    s = Svg(80, 96)
    c = "#D9733F"
    s.add(path("M 22 10 L 58 10 L 54 24 C 76 40 74 82 56 94 L 24 94 C 6 82 4 40 26 24 Z", s.lin([light(c, 0.25), c]), dark(c, 0.45), 5))
    s.add(path("M 12 50 L 22 42 L 32 50 L 40 42 L 48 50 L 58 42 L 68 50", None, "#FFE0B0", 4))
    save(s, "deco/desert_s3.svg")
    s = Svg(280, 380)
    tr = "#B98652"
    s.add(path("M 128 380 Q 110 260 150 120", None, "#7A4A22", 34))
    s.add(path("M 128 380 Q 110 260 150 120", None, tr, 24))
    for y in range(160, 370, 34):
        s.add(line([(112 + (380 - y) * 0.02, y), (140 + (380 - y) * 0.02, y - 6)], "#7A4A22", 3, op=0.5))
    lg, lo = "#57B947", "#2E7D32"
    for a, ln in ((-160, 120), (-120, 110), (-60, 110), (-20, 122), (-195, 96), (15, 96)):
        ar = math.radians(a)
        ex, ey = 150 + math.cos(ar) * ln, 118 + math.sin(ar) * ln * 0.75 + 30
        mx, my = 150 + math.cos(ar) * ln * 0.55, 118 + math.sin(ar) * ln * 0.9 - 24
        s.add(path("M 150 118 Q %s %s %s %s Q %s %s 150 118 Z" % (f(mx), f(my), f(ex), f(ey), f(mx + 6), f(my + 30)),
                   lg, lo, 4))
    s.add(circle(144, 128, 12, "#8A5A33", "#5B3A20", 3))
    s.add(circle(162, 132, 11, "#8A5A33", "#5B3A20", 3))
    save(s, "deco/desert_b0.svg")
    s = Svg(190, 330)
    g = "#62B257"
    go = dark(g, 0.45)
    fillg = s.lin([light(g, 0.2), g, dark(g, 0.1)], 0, 0, 1, 0)
    s.add(path("M 60 190 L 34 190 L 34 120", None, go, 40))
    s.add(path("M 60 190 L 34 190 L 34 120", None, g, 30))
    s.add(path("M 130 230 L 158 230 L 158 150", None, go, 40))
    s.add(path("M 130 230 L 158 230 L 158 150", None, g, 30))
    s.add(rect(66, 30, 58, 310, 29, fillg, go, 5))
    for x in (84, 95, 106):
        s.add(line([(x, 50), (x, 322)], dark(g, 0.2), 3, op=0.7))
    s.add(circle(95, 26, 11, "#FF8FB8", "#C2477A", 3))
    save(s, "deco/desert_b1.svg")

    # ---------------- snow
    s = Svg(150, 90)
    s.add(blob([(40, 62, 30), (76, 46, 38), (112, 62, 30)], "#7FB6A8", "#3E6F78", 4))
    s.add(blob([(40, 48, 22), (76, 30, 30), (112, 48, 22)], WHITE))
    save(s, "deco/snow_s0.svg")
    s = Svg(90, 104)
    ic = "#BFE9FF"
    s.add(poly([(20, 102), (28, 40), (42, 102)], light(ic, 0.3), "#5B9BD0", 4))
    s.add(poly([(34, 102), (46, 8), (62, 102)], ic, "#5B9BD0", 4))
    s.add(poly([(54, 102), (68, 50), (78, 102)], light(ic, 0.5), "#5B9BD0", 4))
    s.add(line([(46, 24), (44, 80)], WHITE, 4, op=0.8))
    save(s, "deco/snow_s1.svg")
    s = Svg(120, 56)
    s.add(blob([(30, 44, 22), (60, 34, 28), (92, 44, 22)], WHITE, "#A9C9E8", 3))
    s.add(path("M 64 30 L 74 6 M 70 16 L 82 12", None, "#8A5A33", 4))
    save(s, "deco/snow_s2.svg")
    s = Svg(120, 160)
    s.add(path("M 22 86 L 4 66 M 98 86 L 116 64", None, "#8A5A33", 5))
    s.add(circle(60, 112, 44, s.lin([WHITE, "#DCEBFA"]), "#8FB0D6", 4))
    s.add(circle(60, 50, 32, s.lin([WHITE, "#E6F1FC"]), "#8FB0D6", 4))
    s.add(circle(50, 44, 4.5, INK), circle(70, 44, 4.5, INK))
    s.add(poly([(60, 52), (88, 58), (60, 62)], "#FF9A3D", "#C96A12", 2.5))
    s.add(path("M 30 74 Q 60 90 90 74", None, "#FF5A5F", 11))
    s.add(circle(60, 104, 4, INK), circle(60, 124, 4, INK))
    save(s, "deco/snow_s3.svg")
    for i, (w, h) in enumerate(((200, 320), (240, 400))):
        s = Svg(w, h)
        s.add(rect(w / 2 - 12, h - 50, 24, 50, 4, "#8A5A33", "#5B3A20", 4))
        g = "#3F9E8C"
        for t in range(3):
            ty = 10 + t * (h - 70) / 3.4
            by = ty + (h - 60) * 0.48
            hw = w * (0.26 + 0.11 * t)
            s.add(poly([(w / 2, ty), (w / 2 + hw, by), (w / 2 - hw, by)], s.lin([light(g, 0.12), dark(g, 0.1)]), "#1F5E58", 5))
            s.add(path("M %s %s L %s %s Q %s %s %s %s Q %s %s %s %s Z" % (
                f(w / 2), f(ty + 2), f(w / 2 + hw * 0.42), f(ty + (by - ty) * 0.42),
                f(w / 2 + hw * 0.2), f(ty + (by - ty) * 0.34), f(w / 2), f(ty + (by - ty) * 0.5),
                f(w / 2 - hw * 0.2), f(ty + (by - ty) * 0.34), f(w / 2 - hw * 0.42), f(ty + (by - ty) * 0.42)), WHITE))
        save(s, "deco/snow_b%d.svg" % i)

    # ---------------- night
    s = Svg(110, 110)
    s.add(circle(55, 60, 52, s.rad([(0, "#7DF9FF", 0.55), (1, "#7DF9FF", 0)])))
    s.add(mushroom(55, 108, 62, 62, "#3FD8E8"))
    save(s, "deco/night_s0.svg")
    s = Svg(130, 100)
    s.add(circle(60, 56, 48, s.rad([(0, "#FF9CF0", 0.5), (1, "#FF9CF0", 0)])))
    s.add(mushroom(44, 98, 46, 46, "#FF7BD5"))
    s.add(mushroom(88, 98, 36, 34, "#FF9CE0"))
    save(s, "deco/night_s1.svg")
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#2FB89A", "#5FE3C4", "#1E8F78"]))
    save(s, "deco/night_s2.svg")
    s = Svg(110, 170)
    s.add(circle(55, 46, 54, s.rad([(0, "#FFE38A", 0.6), (1, "#FFE38A", 0)])))
    s.add(rect(50, 70, 10, 100, 4, "#3A3160", "#1D1838", 3))
    s.add(rect(36, 22, 38, 50, 10, s.lin(["#FFF6C9", "#FFC94A"]), "#1D1838", 4))
    s.add(rect(30, 14, 50, 12, 5, "#3A3160", "#1D1838", 3))
    save(s, "deco/night_s3.svg")
    s = Svg(260, 340)
    s.add(path("M 130 340 Q 120 250 132 180", None, "#1D1838", 36))
    s.add(path("M 130 340 Q 120 250 132 180", None, "#473B78", 26))
    s.add(blob([(130, 110, 90), (64, 156, 52), (196, 156, 54)], "#2C8E9A", "#12384A", 5))
    s.add(circle(96, 76, 28, "#4FC2C6", op=0.4))
    for x, y in ((80, 130), (120, 80), (170, 120), (140, 160), (200, 170), (60, 170)):
        s.add(circle(x, y, 16, "#FFE38A", op=0.25))
        s.add(circle(x, y, 7, "#FFF2B8"))
    save(s, "deco/night_b0.svg")
    s = Svg(220, 380)
    s.add(path("M 110 380 Q 90 300 116 230 Q 140 170 104 90", None, "#1D1838", 32))
    s.add(path("M 110 380 Q 90 300 116 230 Q 140 170 104 90", None, "#473B78", 22))
    s.add(path("M 118 226 Q 160 200 176 160", None, "#1D1838", 20))
    s.add(path("M 118 226 Q 160 200 176 160", None, "#473B78", 11))
    s.add(blob([(104, 70, 56), (60, 100, 36), (146, 100, 36)], "#2C8E9A", "#12384A", 5))
    s.add(blob([(178, 150, 36)], "#2C8E9A", "#12384A", 5))
    s.add(circle(86, 50, 18, "#4FC2C6", op=0.4))
    for x, y in ((90, 80), (130, 60), (176, 150)):
        s.add(circle(x, y, 15, "#FFE38A", op=0.25))
        s.add(circle(x, y, 6.5, "#FFF2B8"))
    save(s, "deco/night_b1.svg")

    # ---------------- candy
    def lollipop(s, cx, cy, r, c1, c2, base):
        out = [rect(cx - r * 0.09, cy, r * 0.18, base - cy, r * 0.08, WHITE, "#C9A9B5", 3)]
        out.append(circle(cx, cy, r, c1, dark(c1, 0.4), 4))
        for k, rr in enumerate((0.74, 0.5, 0.26)):
            out.append(circle(cx, cy, r * rr, c2 if k % 2 == 0 else c1))
        out.append(ellipse(cx - r * 0.4, cy - r * 0.45, r * 0.22, r * 0.12, WHITE, op=0.6, rot=-35))
        return out

    s = Svg(84, 140)
    s.add(lollipop(s, 42, 40, 34, "#FF6FA8", "#FFFFFF", 140))
    save(s, "deco/candy_s0.svg")
    s = Svg(130, 60)
    for x, r, c in ((38, 30, "#8FE38A"), (92, 26, "#FFB56B")):
        s.add(path("M %s 58 a %s %s 0 0 1 %s 0 Z" % (f(x - r), f(r), f(r * 1.5), f(2 * r)), s.lin([light(c, 0.3), c]), dark(c, 0.4), 4))
        for k in range(5):
            s.add(circle(x - r * 0.6 + k * r * 0.3, 44 - (k % 2) * 12, 2.2, WHITE, op=0.9))
    save(s, "deco/candy_s1.svg")
    s = Svg(84, 130)
    hook = "M 30 128 L 30 44 A 20 20 0 0 1 70 44 L 70 60"
    s.add(path(hook, None, "#C2304A", 22))
    s.add(path(hook, None, WHITE, 15))
    for y in (112, 88, 64):
        s.add(line([(22, y), (38, y - 12)], "#FF4D6D", 7))
    s.add(line([(31, 34), (42, 22)], "#FF4D6D", 7))
    s.add(line([(56, 22), (66, 34)], "#FF4D6D", 7))
    save(s, "deco/candy_s2.svg")
    s = Svg(100, 110)
    s.add(poly([(20, 60), (80, 60), (72, 108), (28, 108)], s.lin(["#8FD8FF", "#5BB6F0"]), "#2F6FA3", 4))
    for x in (34, 46, 58, 70):
        s.add(line([(x, 64), (x - (50 - x) * 0.12, 104)], "#2F6FA3", 3, op=0.5))
    s.add(blob([(30, 54, 18), (50, 40, 24), (72, 54, 18)], "#FFB3D4", "#C2477A", 4))
    s.add(circle(50, 16, 10, "#FF4D6D", "#A8203D", 3))
    save(s, "deco/candy_s3.svg")
    s = Svg(190, 350)
    s.add(lollipop(s, 95, 90, 82, "#7FC8FF", "#FFFFFF", 350))
    save(s, "deco/candy_b0.svg")
    s = Svg(260, 340)
    s.add(rect(118, 180, 24, 160, 8, s.lin(["#FFFFFF", "#F3D9E6"], 0, 0, 1, 0), "#C9A9B5", 4))
    for y in range(200, 330, 30):
        s.add(line([(118, y), (142, y + 14)], "#FF8FB8", 6))
    s.add(blob([(130, 104, 88), (62, 150, 52), (198, 150, 54), (96, 60, 46), (170, 66, 44)], "#FFB8DC", "#D46AA5", 5))
    s.add(circle(92, 66, 26, WHITE, op=0.45))
    s.add(circle(170, 130, 16, "#FF8FC7", op=0.5))
    save(s, "deco/candy_b1.svg")


# --------------------------------------------------------------------- ui ----
def icon_shapes(name, c=WHITE, sw=11):
    """Glyphs drawn inside a 96x96 box."""
    if name == "left":
        return [path("M 58 20 L 30 48 L 58 76", None, c, 15)]
    if name == "right":
        return [path("M 38 20 L 66 48 L 38 76", None, c, 15)]
    if name == "jump":
        return [path("M 20 50 L 48 20 L 76 50", None, c, 15), line([(48, 26), (48, 78)], c, 15)]
    if name == "pause":
        return [rect(22, 18, 18, 60, 6, c), rect(56, 18, 18, 60, 6, c)]
    if name == "play":
        return [poly([(30, 18), (76, 48), (30, 78)], c, c, 8)]
    if name == "next":
        return [poly([(18, 20), (52, 48), (18, 76)], c, c, 8), poly([(52, 20), (84, 48), (52, 76)], c, c, 8)]
    if name == "back":
        return [path("M 44 20 L 16 48 L 44 76", None, c, 14), line([(18, 48), (80, 48)], c, 14)]
    if name == "home":
        return [path("M 12 50 L 48 16 L 84 50", None, c, sw),
                path("M 24 46 L 24 82 L 40 82 L 40 60 L 56 60 L 56 82 L 72 82 L 72 46", None, c, sw)]
    if name == "retry":
        return [path("M 76 48 A 28 28 0 1 1 62 24", None, c, sw), poly([(54, 6), (80, 22), (54, 38)], c, c, 4)]
    if name == "levels":
        out = []
        for x in (18, 54):
            for y in (18, 54):
                out.append(rect(x, y, 26, 26, 7, c))
        return out
    if name in ("music_on", "music_off"):
        out = [line([(38, 70), (38, 22), (74, 14), (74, 62)], c, 9),
               ellipse(28, 70, 13, 10, c), ellipse(64, 62, 13, 10, c)]
        if name == "music_off":
            out.append(line([(14, 14), (84, 84)], "#FF5A5F", 11))
        return out
    if name in ("sound_on", "sound_off"):
        out = [poly([(12, 38), (30, 38), (52, 18), (52, 78), (30, 58), (12, 58)], c, c, 6)]
        if name == "sound_on":
            out += [path("M 64 34 Q 74 48 64 62", None, c, 8), path("M 74 22 Q 92 48 74 74", None, c, 8)]
        else:
            out.append(path("M 64 34 L 88 62 M 88 34 L 64 62", None, "#FF5A5F", 10))
        return out
    if name == "lock":
        return [path("M 30 44 L 30 32 A 18 18 0 0 1 66 32 L 66 44", None, c, 10),
                rect(20, 42, 56, 42, 10, c), circle(48, 60, 6, "#5B647A"), rect(45, 60, 6, 14, 2, "#5B647A")]
    if name == "fullscreen":
        return [path("M 16 36 L 16 16 L 36 16 M 60 16 L 80 16 L 80 36 M 80 60 L 80 80 L 60 80 M 36 80 L 16 80 L 16 60",
                     None, c, sw)]
    raise KeyError(name)


def gen_ui():
    names = ["left", "right", "jump", "pause", "play", "next", "back", "home", "retry", "levels",
             "music_on", "music_off", "sound_on", "sound_off", "lock", "fullscreen"]
    for n in names:
        s = Svg(96, 96)
        s.add(icon_shapes(n))
        save(s, "ui/icon_%s.svg" % n)
    # on-screen touch buttons (normal + pressed)
    for n in ("left", "right", "jump"):
        for state, op in (("", 0.22), ("_down", 0.5)):
            s = Svg(300, 300)
            s.add(circle(150, 150, 138, "#1B2A4A", op=0.18 if state == "" else 0.1))
            s.add(circle(150, 150, 138, WHITE, op=op))
            s.add(circle(150, 150, 138, None, WHITE, 8, op=0.8))
            s.add(group(icon_shapes(n), transform="translate(54 54) scale(2)", op=0.95))
            save(s, "ui/touch_%s%s.svg" % (n, state))
    # paw print used as a decorative stamp
    s = Svg(96, 96)
    s.add(ellipse(48, 62, 24, 20, WHITE))
    for x, y, r in ((20, 38, 10), (38, 22, 11), (60, 22, 11), (78, 38, 10)):
        s.add(circle(x, y, r, WHITE))
    save(s, "ui/paw.svg")


def panda_head(s):
    fur, shade = "#FFFFFF", "#DDE5F0"
    out = []
    for sx in (-1, 1):
        out.append(circle(sx * 46, -44, 23, INK))
        out.append(circle(sx * 46, -44, 10, "#55586C"))
    out.append(ellipse(0, 0, 64, 57, s.lin([(0, fur), (0.65, fur), (1, shade)]), INK, 5))
    out.append(ellipse(-26, 2, 15.5, 19.5, INK, rot=18))
    out.append(ellipse(26, 2, 15.5, 19.5, INK, rot=-18))
    out.append(ellipse(-43, 25, 10, 6.5, "#FF9EB5", op=0.75))
    out.append(ellipse(43, 25, 10, 6.5, "#FF9EB5", op=0.75))
    out.append(ellipse(0, 20, 7.5, 5, INK))
    out.append(path("M -9 29 Q -4.5 35 0 29 Q 4.5 35 9 29", None, INK, 3.2))
    for cx in (-25, 25):
        out.append(circle(cx, 0, 9, WHITE))
        out.append(circle(cx + 1, 1, 6.2, "#1B1C26"))
        out.append(circle(cx + 3, -2, 2.6, WHITE))
    return out


def gen_icon():
    s = Svg(512, 512)
    bg = rrect_path(0, 0, 512, 512, 112, 112, 112, 112)
    cp = s.clip(path(bg))
    inner = [rect(0, 0, 512, 512, 0, s.lin(["#5CC3FF", "#3A8DFF"])),
             circle(256, 600, 330, "#7BD24B"), circle(256, 606, 322, "#57B030", op=0.0),
             circle(110, 130, 34, WHITE, op=0.5), circle(160, 120, 44, WHITE, op=0.5), circle(206, 136, 30, WHITE, op=0.5)]
    s.add(group(inner, extra=cp))
    pts = []
    for i in range(10):
        a = math.radians(-90 + i * 36)
        rr = 52 if i % 2 == 0 else 25
        pts.append((400 + math.cos(a) * rr, 118 + math.sin(a) * rr))
    s.add(poly(pts, "#E08A00", "#E08A00", 16))
    s.add(poly(pts, s.lin(["#FFF29A", "#FFC21A"]), "#FFC21A", 6))
    s.add(group([path("M -62 46 Q 0 92 62 46 L 60 80 Q 0 120 -60 80 Z", "#FF5A5F", "#C4343B", 4)],
                transform="translate(256 300) scale(2.35)"))
    s.add(group(panda_head(s), transform="translate(256 290) scale(2.35)"))
    s.save(ROOT, "icon.svg")
    # adaptive-icon layers for Android (foreground must keep to the centre 66%)
    s = Svg(432, 432)
    s.add(rect(0, 0, 432, 432, 0, s.lin(["#5CC3FF", "#3A8DFF"])))
    s.save(ROOT, "assets/icons/adaptive_bg.svg")
    s = Svg(432, 432)
    s.add(group(panda_head(s), transform="translate(216 226) scale(1.55)"))
    s.save(ROOT, "assets/icons/adaptive_fg.svg")


def gen_theme_data(themes):
    """Colours the game needs at run time (sky gradient, fill under each background strip)."""
    L, D = light, dark
    fills = {
        "meadow": (L(themes["meadow"]["far"], 0.45), L(themes["meadow"]["mid"], 0.3), L(themes["meadow"]["near"], 0.2)),
        "desert": (L(themes["desert"]["far"], 0.35), L(themes["desert"]["mid"], 0.25), L(themes["desert"]["near"], 0.2)),
        "snow": (L(themes["snow"]["far"], 0.5), WHITE, "#DCECFA"),
        "night": (L(themes["night"]["far"], 0.12), L(themes["night"]["mid"], 0.1), D(themes["night"]["near"], 0.2)),
        "candy": (L(themes["candy"]["far"], 0.4), L(themes["candy"]["mid"], 0.35), L(themes["candy"]["near"], 0.3)),
    }
    out = ["class_name ThemeData", "extends RefCounted",
           "## Generated by tools/gen_art.py - do not edit by hand.", "", "const THEMES := {"]
    for name, pal in themes.items():
        far, mid, near = fills[name] if name in fills else pal["fills"]     # extra worlds carry their own
        out.append('\t"%s": {' % name)
        out.append('\t\t"sky": ["%s", "%s", "%s"],' % tuple(pal["sky"]))
        out.append('\t\t"far": "%s", "mid": "%s", "near": "%s",' % (far, mid, near))
        out.append('\t\t"ground": "%s", "cap": "%s",' % (pal["body"], pal["cap"]))
        out.append("\t},")
    out.append("}")
    with open(os.path.join(ROOT, "scripts", "theme_data.gd"), "w") as fh:
        fh.write("\n".join(out) + "\n")


def main(out_dir):
    global OUT
    OUT = out_dir
    from gen_art import THEMES
    gen_theme_data(THEMES)
    gen_backgrounds(THEMES)
    gen_deco(THEMES)
    gen_ui()
    gen_icon()
