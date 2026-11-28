#!/usr/bin/env python3
"""Fourth part of the art generator: sprites for the 3.0 gameplay -- surprise
and robot blocks, new power-ups (ice mushroom, rocket boots, rainbow candy,
magnet), hazards (cannon, fire bar, fan), two new enemies (hopper, charger),
the helper robot "Xiao Tie" with its propeller, effects and a few UI icons.

    python3 tools/gen_art4.py        (also run by gen_art.py)

Everything is original and drawn by code, in the same chunky style as the
rest of the game: bold dark outlines, soft vertical gradients, a white
highlight and friendly faces. Authored at 2x (one tile = 128 px)."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svglib import (Svg, circle, ellipse, rect, path, poly, line, group, rrect_path,  # noqa: E402
                    mix, dark, light, f)

WHITE = "#FFFFFF"
INK = "#2E3040"
EYE = "#1B1C26"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sprites")
CYAN = "#6FF4FF"          # the robot's glowing eyes / lights
RAINBOW = ["#FF5A5F", "#FF9F40", "#FFE14A", "#6FDB5C", "#3FB8FF", "#A78BFA"]


def save(svg, name):
    svg.save(OUT, name)


# ---------------------------------------------------------------- helpers ----
# (small copies of the helpers in gen_art.py / gen_art3.py, so this file has no
# import-order ties to them)
def star_points(cx, cy, R, r, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        a = math.radians(rot + i * 180.0 / n)
        rr = R if i % 2 == 0 else r
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return pts


def beyes(cx, cy, gap, r, look=5, brow="angry", bw=None):
    """Boss-style eyes with brows -- same as gen_art3.beyes."""
    out = []
    for sx in (-1, 1):
        ex = cx + sx * gap
        out.append(ellipse(ex, cy, r, r * 1.16, WHITE))
        out.append(circle(ex + look, cy + r * 0.12, r * 0.56, EYE))
        out.append(circle(ex + look + r * 0.2, cy - r * 0.14, r * 0.21, WHITE))
        if brow == "angry":
            out.append(line([(ex - sx * r * 1.2, cy - r * 0.62), (ex + sx * r * 1.05, cy - r * 1.62)], EYE, bw or r * 0.3))
    return out


def stroke2(d, c, w, o, ow=4.5):
    """A fat line with an outline (drawn as two strokes)."""
    return [path(d, None, o, w + ow * 2), path(d, None, c, w)]


def sparkle(cx, cy, R, c=WHITE, op=None):
    return poly(star_points(cx, cy, R, R * 0.28, 4), c, op=op)


def snowflake(cx, cy, r, c=WHITE, sw=3.5):
    d = ""
    for i in range(3):
        a = math.radians(90 + i * 60)
        dx, dy = math.cos(a) * r, math.sin(a) * r
        d += "M %s %s L %s %s " % (f(cx - dx), f(cy - dy), f(cx + dx), f(cy + dy))
    for i in range(6):
        a = math.radians(90 + i * 60)
        bx, by = cx + math.cos(a) * r * 0.58, cy + math.sin(a) * r * 0.58
        for s in (-1, 1):
            b = a + s * math.radians(42)
            d += "M %s %s L %s %s " % (f(bx), f(by), f(bx + math.cos(b) * r * 0.36), f(by + math.sin(b) * r * 0.36))
    return path(d.strip(), None, c, sw)


def rivet(x, y, r, c, o):
    return [circle(x, y, r, c, o, 2.5), circle(x - r * 0.3, y - r * 0.32, r * 0.34, WHITE, op=0.8)]


def screw(x, y, r, c, o, rot=35):
    a = math.radians(rot)
    dx, dy = math.cos(a) * r * 0.62, math.sin(a) * r * 0.62
    return [circle(x, y, r, c, o, 2.5), line([(x - dx, y - dy), (x + dx, y + dy)], o, 2.5)]


def block_base(s, c, o, sw=8):
    """The rounded tile body every block shares (same frame as items/brick.svg)."""
    return [rect(4, 4, 120, 120, 16, s.lin([light(c, 0.25), c, dark(c, 0.12)]), o, sw),
            rect(13, 13, 102, 102, 10, None, light(c, 0.55), 4, op=0.7)]


def robot_face(cx, cy, w, h, s, screen="#1C2740", o=INK, sw=5, cheeks=True, eye_glow=True):
    """Dark rounded screen with two glowing eyes and a smile."""
    out = [rect(cx - w / 2, cy - h / 2, w, h, h * 0.3, s.lin(["#2B3A58", screen]), o, sw),
           path("M %s %s Q %s %s %s %s" % (f(cx - w * 0.36), f(cy - h * 0.34), f(cx - w * 0.2), f(cy - h * 0.42),
                                            f(cx + w * 0.1), f(cy - h * 0.4)), None, WHITE, max(2.0, h * 0.06), op=0.25)]
    ex, ew, eh = w * 0.22, w * 0.16, h * 0.42
    for sx in (-1, 1):
        x = cx + sx * ex
        if eye_glow:
            out.append(ellipse(x, cy - h * 0.06, ew * 1.05, eh * 0.78, CYAN, op=0.28))
        out.append(rect(x - ew / 2, cy - h * 0.06 - eh / 2, ew, eh, ew / 2, s.lin([WHITE, CYAN])))
        out.append(ellipse(x - ew * 0.12, cy - h * 0.06 - eh * 0.2, ew * 0.2, eh * 0.14, WHITE))
        if cheeks:
            out.append(ellipse(cx + sx * w * 0.38, cy + h * 0.16, w * 0.07, h * 0.07, "#FF7FA8", op=0.6))
    out.append(path("M %s %s Q %s %s %s %s" % (f(cx - w * 0.13), f(cy + h * 0.22), f(cx), f(cy + h * 0.36),
                                               f(cx + w * 0.13), f(cy + h * 0.22)), None, CYAN, max(2.5, h * 0.075)))
    return out


# ----------------------------------------------------------------- blocks ----
def gen_blocks():
    # surprise block: bright gold, rivets and a big outlined question mark
    c, o = "#FFC22E", "#8A4B00"
    s = Svg(128, 128)
    s.add(block_base(s, c, o))
    s.add(ellipse(40, 24, 20, 6, WHITE, op=0.45, rot=-8))
    for x, y in ((24, 24), (104, 24), (24, 104), (104, 104)):
        s.add(rivet(x, y, 5.5, "#FFE07A", "#B06A00"))
    hook = "M 45 49 C 45 33 55 26 64 26 C 76 26 84 34 84 45 C 84 56 75 60 70 63 C 66 66 64 69 64 76"
    s.add(group([path(hook, None, "#B06A00", 16), circle(64, 96, 8.5, "#B06A00")], transform="translate(3 4)", op=0.55))
    s.add(path(hook, None, o, 27), circle(64, 96, 13.5, o))
    s.add(path(hook, None, WHITE, 16), circle(64, 96, 8.5, WHITE))
    save(s, "items/qblock.svg")

    # ...and once it has been bumped: dull, empty, a little dented
    c, o = "#A8937C", "#54443A"
    s = Svg(128, 128)
    s.add(block_base(s, c, o))
    s.add(rect(30, 30, 68, 68, 12, dark(c, 0.12), op=0.45))
    s.add(path("M 32 96 L 96 96 L 96 32", None, light(c, 0.35), 4, op=0.6))
    for x, y in ((24, 24), (104, 24), (24, 104), (104, 104)):
        s.add(rivet(x, y, 5, light(c, 0.2), dark(c, 0.35)))
    save(s, "items/qblock_used.svg")

    # robot block: steel blue with a little robot face (screws instead of rivets)
    c, o = "#6E9CCB", "#1F3354"
    s = Svg(128, 128)
    body = rrect_path(9, 9, 110, 110, 12, 12, 12, 12)
    cp = s.clip(path(body))
    s.add(block_base(s, c, o))
    s.add(group([poly([(-10, 92), (92, -10), (112, -10), (10, 92)], WHITE, op=0.14),
                 poly([(30, 140), (140, 30), (140, 44), (44, 140)], WHITE, op=0.1)], extra=cp))
    for x, y in ((22, 22), (106, 22), (22, 106), (106, 106)):
        s.add(screw(x, y, 5.5, light(c, 0.45), o))
    for x in (50, 64, 78):
        s.add(line([(x - 4, 110), (x + 4, 110)], o, 4, op=0.45))
    s.add(rect(17, 54, 12, 24, 4, s.lin([light(c, 0.4), dark(c, 0.1)]), o, 4))
    s.add(rect(99, 54, 12, 24, 4, s.lin([light(c, 0.4), dark(c, 0.1)]), o, 4))
    s.add(line([(64, 40), (64, 26)], o, 5))
    s.add(circle(64, 23, 10, "#FF6B6B", op=0.3))
    s.add(circle(64, 23, 6.5, s.lin(["#FFB3B3", "#FF5A5F"]), o, 3.5))
    s.add(robot_face(64, 66, 74, 54, s, o=o))
    save(s, "items/robot_block.svg")


# --------------------------------------------------------------- power-ups ----
def gen_powerups():
    # ice mushroom: same silhouette as mushroom_big, frosty cap with snowflakes and icicles
    s = Svg(112, 104)
    o = "#1F6F9E"
    s.add(path("M 38 62 Q 33 84 38 96 Q 56 103 74 96 Q 79 84 74 62 Z", s.lin(["#FFF6E3", "#F1DDB8"]), "#9A6A3A", 5))
    for x, top, ln in ((17, 68, 13), (95, 68, 12)):
        s.add(path("M %s %s L %s %s L %s %s Z" % (f(x - 6), f(top), f(x), f(top + ln), f(x + 6), f(top)),
                   s.lin(["#FFFFFF", "#AEE8FF"]), o, 3))
    cap = "M 8 62 C 6 36 30 20 56 20 C 82 20 106 36 104 62 C 104 74 86 78 56 78 C 26 78 8 74 8 62 Z"
    cp = s.clip(path(cap))
    snow = ("M 0 0 L 112 0 L 112 38 Q 100 42 96 36 Q 90 46 82 37 Q 74 44 66 35 Q 58 45 50 36 Q 42 44 34 35 "
            "Q 26 43 18 36 Q 10 42 0 38 Z")
    s.add(path(cap, s.lin(["#9BE6FF", "#3DAEE6"])))
    s.add(group([ellipse(56, 76, 52, 9, "#E3F8FF", op=0.95),
                 path(snow, s.lin(["#FFFFFF", "#E6F8FF"])),
                 snowflake(32, 54, 8.5, WHITE, 3.2), snowflake(78, 52, 9.5, WHITE, 3.4), snowflake(56, 66, 5.5, WHITE, 2.6),
                 ellipse(32, 29, 12, 4.5, WHITE, op=0.9, rot=-20)], extra=cp))
    s.add(path(cap, None, o, 5))
    s.add(sparkle(94, 22, 9))
    save(s, "items/mushroom_ice.svg")

    # rocket boots: a pair of red-and-white boots with fins and little flames under the soles
    s = Svg(112, 104)
    boot = ("M 7 -58 L 25 -58 Q 28 -58 28 -55 L 28 -29 Q 30 -23 38 -22 Q 52 -19 52 -7 L 52 0 L 0 0 "
            "L 0 -12 Q 2 -18 4 -24 L 4 -55 Q 4 -58 7 -58 Z")

    # each boot is drawn in local coords (heel at x=0, sole at y=0) inside a translated group
    fin = [(5, -44), (-13, -17), (-13, -1), (2, -8)]
    for tx, ty, red, o in ((52, 77, "#E23E46", "#6E1A22"), (17, 83, "#FF5A5F", "#7A1E26")):
        bootg = [path("M 9 -2 Q 11 11 26 21 Q 41 11 43 -2 Z", s.lin(["#FFC23B", "#FF6A2A"]), "#C8401E", 3),
                 path("M 16 -2 Q 18 7 26 13 Q 34 7 36 -2 Z", s.lin(["#FFFDE0", "#FFE066"])),
                 poly(fin, WHITE)]
        cpf = s.clip(poly(fin))
        bootg.append(group([rect(-16, -18, 22, 20, 0, red)], extra=cpf))
        bootg.append(poly(fin, None, o, 4))
        cpb = s.clip(path(boot))
        inner = [rect(-4, -62, 60, 64, 0, s.lin([light(red, 0.22), red, dark(red, 0.12)])),
                 rect(-4, -62, 60, 12, 0, s.lin([WHITE, "#DCE4F0"])),
                 line([(-4, -50), (56, -50)], o, 3, op=0.5),
                 rect(-4, -9, 60, 12, 0, s.lin([WHITE, "#C9D3E2"])),
                 line([(-4, -9), (56, -9)], o, 3, op=0.5),
                 path("M 10 -34 L 22 -42 M 10 -26 L 24 -36", None, WHITE, 4.5),
                 ellipse(42, -15, 6, 3, WHITE, op=0.55, rot=15)]
        bootg.append(group(inner, extra=cpb))
        bootg.append(path(boot, None, o, 4.5))
        s.add(group(bootg, transform="translate(%s %s)" % (f(tx), f(ty))))
    s.add(sparkle(98, 16, 8))
    save(s, "items/rocket.svg")

    # rainbow candy: swirl lollipop
    s = Svg(104, 104)
    s.add(rect(47, 60, 10, 42, 5, s.lin(["#FFFFFF", "#DCE4F0"], 0, 0, 1, 0), "#7C86A0", 3.5))
    s.add(line([(48, 70), (56, 66)], "#FF8FB8", 3, op=0.8), line([(48, 80), (56, 76)], "#FF8FB8", 3, op=0.8),
          line([(48, 90), (56, 86)], "#FF8FB8", 3, op=0.8))
    cx, cy, R = 52, 40, 33
    disc = circle(cx, cy, R)
    cp = s.clip(disc)
    # a rainbow ribbon wound into a spiral, with white candy showing between the turns
    turns = 2.6
    th_max = turns * 2 * math.pi
    a = (R + 3) / th_max
    segs = []
    n = 100
    for i in range(n):
        t0, t1 = th_max * i / n, th_max * (i + 1) / n
        p0 = (cx + math.cos(t0) * a * t0, cy + math.sin(t0) * a * t0)
        p1 = (cx + math.cos(t1) * a * t1, cy + math.sin(t1) * a * t1)
        k = (i / float(n)) * (len(RAINBOW) - 0.01)
        c0, c1 = RAINBOW[int(k)], RAINBOW[min(int(k) + 1, len(RAINBOW) - 1)]
        segs.append(line([p0, p1], mix(c0, c1, k - int(k)), math.pi * a * 1.25))
    s.add(circle(cx, cy, R, s.rad([(0, WHITE), (1, "#FFF0F6")])))
    s.add(group(segs + [ellipse(cx - 12, cy - 17, 13, 6, WHITE, op=0.6, rot=-30),
                        ellipse(cx + 8, cy + 30, 30, 8, "#000000", op=0.08)], extra=cp))
    s.add(circle(cx, cy, R, None, "#6A3C8C", 5))
    s.add(sparkle(88, 12, 10), sparkle(14, 74, 6, "#FFF2A0"))
    save(s, "items/candy.svg")

    # magnet: red horseshoe with silver tips and little "pull" arcs
    s = Svg(104, 104)
    o = "#6E1A22"
    hs = "M 18 84 L 18 48 A 34 34 0 0 1 86 48 L 86 84 L 62 84 L 62 48 A 10 10 0 0 0 42 48 L 42 84 Z"
    cp = s.clip(path(hs))
    g = [rect(0, 0, 104, 104, 0, s.lin([(0, "#FF8A8E"), (0.5, "#F2434A"), (1, "#C42A33")])),
         rect(0, 66, 104, 20, 0, s.lin(["#FFFFFF", "#B9C3D3"])),
         line([(0, 66), (104, 66)], o, 4),
         path("M 26 62 L 26 48 A 26 26 0 0 1 52 22", None, WHITE, 5, op=0.5),
         line([(26, 72), (26, 80)], WHITE, 4, op=0.9), line([(70, 72), (70, 80)], WHITE, 4, op=0.9)]
    s.add(path(hs, "#000000"), group(g, extra=cp), path(hs, None, o, 5))
    for d in ("M 8 92 Q 14 98 22 98", "M 4 82 Q 4 94 12 100", "M 96 92 Q 90 98 82 98", "M 100 82 Q 100 94 92 100"):
        s.add(path(d, None, WHITE, 3.5, op=0.9))
    for d in ("M 88 14 Q 96 20 96 30", "M 16 14 Q 8 20 8 30"):
        s.add(path(d, None, WHITE, 3.5, op=0.75))
    save(s, "items/magnet.svg")

    # snowball (what the panda throws with the ice power)
    s = Svg(48, 48)
    s.add(circle(24, 24, 17.5, s.rad([(0, WHITE), (0.6, "#F2FBFF"), (1, "#AEE0FF")], 0.42, 0.38, 0.62), "#3F7FB8", 4))
    s.add(circle(30, 30, 2.4, "#BFE6FF"), circle(20, 32, 1.8, "#BFE6FF"), circle(32, 20, 1.6, "#BFE6FF"))
    s.add(ellipse(18, 17, 5.5, 3.2, WHITE, rot=-35))
    s.add(sparkle(37, 11, 7))
    save(s, "items/snowball.svg")


# --------------------------------------------------------------------- fx ----
def gen_fx():
    # ice cube drawn over a frozen creature
    s = Svg(128, 128)
    s.add(rect(6, 6, 116, 116, 22, s.lin(["#C9F4FF", "#7FD8F5"]), op=0.5))
    s.add(rect(6, 6, 116, 116, 22, None, "#E9FDFF", 6))
    s.add(rect(14, 14, 100, 100, 15, None, WHITE, 3, op=0.45))
    s.add(path("M 22 50 L 22 32 Q 22 22 32 22 L 52 22", None, WHITE, 6, op=0.9))
    s.add(line([(30, 72), (72, 30)], WHITE, 5, op=0.55), line([(36, 88), (88, 36)], WHITE, 3, op=0.35))
    s.add(path("M 106 82 L 106 98 Q 106 106 98 106 L 84 106", None, WHITE, 4, op=0.6))
    s.add(sparkle(98, 26, 9), circle(24, 102, 3, WHITE, op=0.8))
    save(s, "fx/ice_cube.svg")

    # rocket jet flame, pointing down (nozzle end at the top)
    s = Svg(48, 80, centered=True)
    outer = "M -16 -34 C -22 -18 -16 -2 -9 12 C -5 22 -2 30 0 38 C 2 30 5 22 9 12 C 16 -2 22 -18 16 -34 Q 0 -40 -16 -34 Z"
    mid = "M -11 -33 C -15 -18 -10 -4 -5 8 C -3 15 -1 21 0 26 C 1 21 3 15 5 8 C 10 -4 15 -18 11 -33 Q 0 -37 -11 -33 Z"
    core = "M -6 -32 C -8 -20 -5 -10 -2 -2 C -1 2 0 6 0 9 C 0 6 1 2 2 -2 C 5 -10 8 -20 6 -32 Q 0 -34 -6 -32 Z"
    s.add(path(outer, s.lin(["#FF8A2A", "#F2501E", "#E0301E"]), "#A8261E", 3))
    s.add(path(mid, s.lin(["#FFD23F", "#FF9A2E"])))
    s.add(path(core, s.lin(["#FFFFFF", "#FFF6B0"])))
    save(s, "fx/flame.svg")

    # round fireball with flicker tips
    s = Svg(64, 64)
    n = 9
    d = ""
    for i in range(n):
        a0 = math.radians(-90 + i * 360.0 / n)
        a1 = math.radians(-90 + (i + 0.5) * 360.0 / n)
        a2 = math.radians(-90 + (i + 1) * 360.0 / n)
        tip = (32 + math.cos(a1) * 29, 32 + math.sin(a1) * 29)
        p0 = (32 + math.cos(a0) * 21, 32 + math.sin(a0) * 21)
        p2 = (32 + math.cos(a2) * 21, 32 + math.sin(a2) * 21)
        if i == 0:
            d += "M %s %s " % (f(p0[0]), f(p0[1]))
        c1 = (32 + math.cos(a1 - 0.18) * 24, 32 + math.sin(a1 - 0.18) * 24)
        c2 = (32 + math.cos(a1 + 0.3) * 23, 32 + math.sin(a1 + 0.3) * 23)
        d += "Q %s %s %s %s Q %s %s %s %s " % (f(c1[0]), f(c1[1]), f(tip[0]), f(tip[1]), f(c2[0]), f(c2[1]), f(p2[0]), f(p2[1]))
    s.add(path(d + "Z", s.rad([(0, "#FFD23F"), (0.6, "#FF8A2A"), (1, "#F2501E")], 0.45, 0.42, 0.6), "#A8261E", 3.5))
    s.add(circle(31, 33, 14, s.rad([(0, "#FFF6B0"), (1, "#FFC23A")], 0.45, 0.4, 0.6)))
    s.add(circle(30, 34, 8, "#FFFDF0"))
    s.add(ellipse(25, 27, 4.5, 2.6, WHITE, op=0.9, rot=-35))
    save(s, "fx/fireball.svg")

    # wind streak (particle): soft white wavy line, tapered at both ends
    s = Svg(32, 96)
    left, right = [], []
    m = 32
    for i in range(m + 1):
        t = i / float(m)
        y = 92 - 88 * t
        x = 16 + 7 * math.sin(2 * math.pi * 1.15 * t + 0.4)
        w = 5.4 * math.sin(math.pi * t) ** 0.8
        dxdy = 7 * 2 * math.pi * 1.15 * math.cos(2 * math.pi * 1.15 * t + 0.4) / -88.0
        nl = math.sqrt(1 + dxdy * dxdy)
        left.append((x - w / nl, y - w * dxdy / nl))
        right.append((x + w / nl, y + w * dxdy / nl))
    s.add(poly(left + right[::-1], WHITE, op=0.8))
    save(s, "fx/wind.svg")

    # bubble shield
    s = Svg(192, 192)
    s.add(circle(96, 96, 88, s.rad([(0, "#BFF6FF", 0.0), (0.62, "#9BEBFF", 0.12), (0.88, "#6FDFFF", 0.38),
                                    (1, "#CFFAFF", 0.7)])))
    s.add(circle(96, 96, 88, None, "#7FE8FF", 7, op=0.75))
    s.add(circle(96, 96, 88, None, WHITE, 3, op=0.95))
    s.add(path("M 34 84 A 64 64 0 0 1 84 32", None, WHITE, 9, op=0.8))
    s.add(circle(42, 104, 5, WHITE, op=0.75))
    s.add(path("M 158 112 A 64 64 0 0 1 116 158", None, WHITE, 5, op=0.45))
    s.add(sparkle(134, 46, 11, WHITE, 0.9))
    save(s, "fx/shield.svg")

    # laser beam segment: only vertical variation, so it can be stretched or tiled sideways
    s = Svg(128, 40)
    s.add(rect(0, 0, 128, 40, 0, s.lin([(0, "#3FD8FF", 0), (0.2, "#3FD8FF", 0.3), (0.34, "#6FF4FF", 0.85),
                                         (0.42, WHITE, 1), (0.58, WHITE, 1), (0.66, "#6FF4FF", 0.85),
                                         (0.8, "#3FD8FF", 0.3), (1, "#3FD8FF", 0)])))
    s.add(rect(0, 18, 128, 4, 0, WHITE))
    save(s, "fx/beam.svg")


# ---------------------------------------------------------------- hazards ----
def gen_hazards():
    # cannon block: iron barrel pointing left on a stone pedestal with a star
    s = Svg(128, 128)
    iron, io = "#555D77", "#1B1C26"
    stone, so = "#A9B0C2", INK
    s.add(circle(115, 36, 7.5, s.lin([light(iron, 0.3), dark(iron, 0.2)]), io, 4.5))
    barrel = "M 28 17 L 92 13 A 23 23 0 0 1 92 59 L 28 55 Z"
    s.add(path(barrel, s.lin([(0, light(iron, 0.35)), (0.45, iron), (1, dark(iron, 0.35))]), io, 5))
    s.add(rect(56, 14, 10, 44, 3, s.lin([light(iron, 0.45), dark(iron, 0.25)]), io, 3.5))
    s.add(line([(34, 24), (88, 21)], WHITE, 5, op=0.35))
    s.add(rect(9, 11, 24, 50, 9, s.lin([light(iron, 0.4), iron, dark(iron, 0.3)]), io, 5))
    s.add(ellipse(11, 36, 7, 21, light(iron, 0.2), io, 4))
    s.add(ellipse(11, 36, 4, 14, "#12131A"))
    s.add(line([(16, 16), (28, 16)], WHITE, 3.5, op=0.45))
    s.add(rect(7, 66, 114, 58, 13, s.lin([light(stone, 0.2), stone, dark(stone, 0.18)]), so, 7))
    s.add(rect(15, 73, 98, 44, 8, None, light(stone, 0.5), 3, op=0.6))
    s.add(poly([(50, 62), (64, 40), (80, 40), (94, 62)], s.lin([light(iron, 0.25), dark(iron, 0.15)]), io, 5))
    s.add(circle(72, 44, 8, s.lin([light(iron, 0.5), iron]), io, 4), circle(72, 44, 2.5, io))
    s.add(rect(6, 58, 116, 14, 7, s.lin([light(iron, 0.35), dark(iron, 0.1)]), io, 5))
    s.add(line([(14, 62), (114, 62)], WHITE, 3, op=0.3))
    star = star_points(64, 96, 16, 7.5)
    s.add(poly(star, "#B97A00", "#B97A00", 8), poly(star, s.lin(["#FFF29A", "#FFC21A"]), "#FFC21A", 2))
    for x, y in ((22, 84), (106, 84), (22, 109), (106, 109)):
        s.add(rivet(x, y, 4, light(stone, 0.35), dark(stone, 0.4)))
    save(s, "items/cannon.svg")

    # cannon ball: flies to the left, speed streaks trail to the right
    s = Svg(80, 80, centered=True)
    for y, x0, x1, w in ((-15, 8, 37, 5), (0, 14, 38, 6), (15, 8, 33, 5), (-25, 2, 22, 3), (24, 0, 20, 3)):
        s.add(line([(x0, y), (x1, y)], WHITE, w, op=0.85))
    s.add(circle(-6, 0, 27, s.rad([(0, "#8A93AE"), (0.55, "#4A5068"), (1, "#2A2E3E")], 0.36, 0.3, 0.75), "#15161E", 5))
    s.add(ellipse(-18, -15, 8, 4.5, WHITE, op=0.55, rot=-35), circle(-7, -21, 2.4, WHITE, op=0.45))
    s.add(beyes(-13, -1, 9.5, 7, look=-2.5, bw=3.6))
    s.add(path("M -20 15 Q -14 11 -7 15", None, EYE, 3.2))
    s.add(ellipse(-28, 9, 4.5, 3, "#FF8FA3", op=0.55), ellipse(3, 9, 4.5, 3, "#FF8FA3", op=0.55))
    save(s, "enemies/cannonball.svg")

    # fire bar hub: heat-darkened stone with a big brass bolt in the middle
    c, o = "#A6968A", "#4A3A30"
    s = Svg(128, 128)
    s.add(block_base(s, c, o))
    s.add(path("M 18 40 L 34 46 L 40 30 M 96 112 L 90 98 L 108 92", None, o, 3.5, op=0.35))
    s.add(circle(64, 64, 38, s.rad([(0, "#3A2A24", 0.55), (0.75, "#3A2A24", 0.35), (1, "#3A2A24", 0)])))
    for i in range(4):
        a = math.radians(45 + i * 90)
        s.add(rivet(64 + math.cos(a) * 44, 64 + math.sin(a) * 44, 5, light(c, 0.35), dark(c, 0.45)))
    gold, go = "#FFC94A", "#7A4A0A"
    s.add(circle(64, 64, 29, s.lin([light(gold, 0.35), gold, "#D9902A"]), go, 5))
    hexa = [(64 + math.cos(math.radians(30 + i * 60)) * 18, 64 + math.sin(math.radians(30 + i * 60)) * 18) for i in range(6)]
    s.add(poly(hexa, s.lin([light(gold, 0.5), "#E8A83A"]), go, 4))
    s.add(circle(64, 64, 7, s.lin(["#5A4030", "#2E2018"]), go, 3))
    s.add(ellipse(52, 50, 8, 4, WHITE, op=0.6, rot=-40))
    s.add(ellipse(40, 22, 18, 5, WHITE, op=0.3, rot=-8))
    save(s, "items/firebar_hub.svg")

    # floor fan / vent (bottom-anchored): a short drum with a grate on top, propeller showing through
    s = Svg(128, 64)
    teal, to = "#3FB5AE", "#1C4A50"
    metal, mo = "#C6D2DC", "#3A4A55"
    s.add(rect(18, 54, 18, 10, 4, mo), rect(92, 54, 18, 10, 4, mo))
    drum = "M 8 24 L 8 46 A 56 12 0 0 0 120 46 L 120 24 Z"
    cpd = s.clip(path(drum))
    s.add(path(drum, s.lin([(0, teal), (0.3, light(teal, 0.35)), (0.7, teal), (1, dark(teal, 0.28))], 0, 0, 1, 0)))
    s.add(group([path("M 8 36 A 56 12 0 0 0 120 36", None, to, 3, op=0.3),
                 path("M 54 52 L 64 43 L 74 52", None, WHITE, 4.5, op=0.9)], extra=cpd))
    s.add(path(drum, None, to, 5))
    s.add(ellipse(64, 24, 56, 15, s.lin([WHITE, metal, dark(metal, 0.15)]), to, 5))
    hole = ellipse(64, 25, 46, 10.5)
    cph = s.clip(hole)
    blades = []
    for i in range(3):
        a = 30 + i * 120
        blades.append(ellipse(math.cos(math.radians(a)) * 22, math.sin(math.radians(a)) * 22, 23, 11,
                              "#E8EEF4", "#4A5A66", 5, rot=a))
    blades.append(circle(0, 0, 10, "#FFD24A", "#4A5A66", 5))
    grate = [line([(x, 8), (x, 42)], metal, 3) for x in range(28, 104, 12)]
    s.add(group([ellipse(64, 25, 46, 10.5, "#14262C"),
                 group(blades, transform="translate(64 26) scale(1 0.26)"),
                 ellipse(64, 25, 46, 10.5, None, "#000000", 6, op=0.35)] + grate +
                [ellipse(64, 25, 24, 5.5, None, metal, 2.5)], extra=cph))
    s.add(ellipse(64, 25, 46, 10.5, None, to, 3.5))
    s.add(path("M 22 18 Q 40 11 62 10", None, WHITE, 3.5, op=0.8))
    save(s, "items/fan.svg")


# ---------------------------------------------------------------- enemies ----
def gen_enemies():
    # hopper "跳跳蛙": round green frog blob with springy folded legs (bottom-anchored, faces right)
    s = Svg(120, 110)
    c = "#6CD65A"
    o = dark(c, 0.55)
    g_body = s.lin([(0, light(c, 0.35)), (0.55, c), (1, dark(c, 0.15))])
    # back foot (behind the body)
    s.add(ellipse(36, 104, 19, 5.5, dark(c, 0.08), o, 4.5))
    for x in (46, 55):
        s.add(circle(x, 103.5, 4.2, dark(c, 0.08), o, 3))
    s.add(ellipse(36, 104, 16, 3.5, dark(c, 0.08)))
    # body + eye bumps as one blob: outlines first, then fills
    parts = [("e", 60, 66, 45, 36), ("c", 54, 36, 16), ("c", 86, 38, 15)]
    for p in parts:
        if p[0] == "e":
            s.add(ellipse(p[1], p[2], p[3], p[4], o, o, 10))
        else:
            s.add(circle(p[1], p[2], p[3], o, o, 10))
    s.add(ellipse(60, 66, 45, 36, g_body))
    s.add(circle(54, 36, 16, s.lin([light(c, 0.4), c])), circle(86, 38, 15, s.lin([light(c, 0.4), c])))
    s.add(ellipse(68, 84, 28, 15, light(c, 0.55), op=0.85))
    s.add(circle(28, 58, 5, dark(c, 0.22), op=0.5), circle(36, 46, 3.5, dark(c, 0.22), op=0.5),
          circle(22, 72, 3, dark(c, 0.22), op=0.5))
    s.add(ellipse(46, 26, 6, 3, WHITE, op=0.6, rot=-30))
    # folded, springy back leg in front of the body, and a little front leg
    s.add(ellipse(30, 84, 21, 16, s.lin([light(c, 0.3), c, dark(c, 0.1)]), o, 5, rot=-28))
    s.add(path("M 16 86 Q 26 74 40 78 M 20 94 Q 32 84 46 88", None, o, 3, op=0.35))
    s.add(ellipse(24, 76, 6, 3, WHITE, op=0.5, rot=-30))
    s.add(path("M 88 86 Q 92 96 92 102", None, o, 15), path("M 88 86 Q 92 96 92 102", None, c, 6))
    s.add(ellipse(98, 104, 14, 5, c, o, 4))
    for x in (90, 99, 108):
        s.add(circle(x, 103.5, 3.8, c, o, 3))
    s.add(ellipse(98, 104, 11, 3, c))
    # big eyes with sly half lids
    for ex, ey, r in ((56, 38, 10.5), (87, 40, 10)):
        s.add(ellipse(ex, ey, r, r * 1.12, WHITE))
        s.add(circle(ex + 3, ey + 2.5, r * 0.58, EYE), circle(ex + 5, ey, r * 0.22, WHITE))
        cpe = s.clip(ellipse(ex, ey, r, r * 1.12))
        s.add(group([poly([(ex - r - 2, ey - r * 1.3), (ex + r + 2, ey - r * 1.3), (ex + r + 2, ey - r * 0.25),
                           (ex - r - 2, ey - r * 0.55)], light(c, 0.15))], extra=cpe))
        s.add(line([(ex - r + 1, ey - r * 0.5), (ex + r - 1, ey - r * 0.28)], o, 3.5))
    # mischievous grin with a little tongue
    s.add(path("M 66 60 Q 84 78 104 58 Q 86 70 66 60 Z", "#8A2E3A", EYE, 3))
    s.add(path("M 86 70 Q 92 76 98 68 Q 92 70 86 70 Z", "#FF7F9A"))
    s.add(path("M 104 58 q 4 -3 4 -8", None, EYE, 3))
    s.add(ellipse(60, 62, 6, 4, "#FF8FA3", op=0.6))
    s.body = [group(s.body, transform="translate(0 -2)")]     # foot outlines end right at the bottom edge
    save(s, "enemies/hopper.svg")

    # charger "冲冲猪": a determined little boar (bottom-anchored, faces right)
    s = Svg(150, 110)
    c = "#C98652"
    o = "#5A3420"
    hoof = "#4A3428"
    g_body = s.lin([(0, light(c, 0.3)), (0.55, c), (1, dark(c, 0.15))])
    for x, near in ((34, False), (92, False), (50, True), (110, True)):    # legs (the body covers their tops)
        s.add(rect(x, 76, 16, 28, 6, c if near else dark(c, 0.2), o, 4.5))
        s.add(rect(x - 1, 97, 18, 11, 5, hoof if near else dark(hoof, 0.2), o, 4))
        s.add(line([(x + 8, 99), (x + 8, 106)], light(hoof, 0.25), 2.5))
    up = [path("M 18 56 C 6 56 6 44 14 44 C 20 44 20 52 12 52", None, o, 4.5)]     # curly tail
    # mane bristles on the back
    up.append(poly([(34, 44), (40, 26), (48, 40), (56, 22), (64, 38), (72, 20), (80, 36), (88, 22), (94, 40)],
                   dark(c, 0.45), o, 4))
    for ex in (100, 122):                                                          # ears
        up.append(poly([(ex - 10, 40), (ex - 2, 16), (ex + 9, 36)], c, o, 4.5))
        up.append(poly([(ex - 5, 36), (ex - 2, 24), (ex + 4, 34)], "#F4A89A"))
    up += [ellipse(66, 68, 52, 31, o, o, 10), circle(108, 62, 30, o, o, 10),
           ellipse(66, 68, 52, 31, g_body), circle(108, 62, 30, g_body),
           ellipse(70, 86, 34, 8, light(c, 0.4), op=0.6),
           ellipse(48, 48, 16, 5, WHITE, op=0.4, rot=-12)]
    # snout, tusk, eyes
    up += [ellipse(132, 72, 13, 14, s.lin(["#FFC2B4", "#F09A8A"]), o, 4.5),
           ellipse(129, 68, 2.8, 4, "#7A3A30"), ellipse(138, 68, 2.4, 4, "#7A3A30"),
           path("M 113 84 Q 117 87 121 85", None, EYE, 3),
           path("M 114 89 Q 107 75 120 62 Q 119 76 126 86 Z", "#FFF8E8", o, 3.5)]
    up += beyes(108, 56, 10, 7.5, look=3, bw=3.6)
    up.append(ellipse(96, 74, 6, 4, "#FF8FA3", op=0.55))
    s.add(group(up, transform="translate(0 -7)"))
    save(s, "enemies/charger.svg")


# ------------------------------------------------------------------ robot ----
def gen_robot():
    """Xiao Tie, the helper robot. Centered canvas; the propeller (separate sprite) sits at y = -80."""
    s = Svg(160, 180, centered=True)
    body_c, o = "#E9F0F8", "#2A3550"
    blue = "#4FA3E8"
    gb = s.lin([(0, WHITE), (0.55, body_c), (1, "#B9C8DC")])
    # jet nozzle under the body
    s.add(path("M -13 50 L 13 50 L 17 66 Q 0 70 -17 66 Z", s.lin([light(blue, 0.2), dark(blue, 0.25)]), o, 4.5))
    s.add(ellipse(0, 66, 16, 4, "#1C2740"))
    # arms (behind the body)
    for sx in (-1, 1):
        d = "M %d 20 Q %d 26 %d 38" % (sx * 26, sx * 42, sx * 46)
        s.add(stroke2(d, light(blue, 0.15), 8, o, 4))
        s.add(circle(sx * 47, 40, 8.5, gb, o, 4.5))
    # round body with a chest light
    s.add(ellipse(0, 30, 31, 26, gb, o, 5))
    s.add(path("M -26 22 Q 0 32 26 22", None, blue, 4, op=0.5))
    s.add(circle(0, 34, 12, CYAN, op=0.3))
    s.add(circle(0, 34, 7.5, s.lin([WHITE, CYAN]), o, 3.5))
    s.add(ellipse(-15, 14, 7, 3.5, WHITE, op=0.8, rot=-20))
    # neck
    s.add(rect(-9, -2, 18, 10, 3, s.lin([light(blue, 0.2), dark(blue, 0.2)]), o, 4))
    # antenna with a glowing ball (the propeller hub goes just above it)
    s.add(line([(0, -54), (0, -64)], o, 5))
    s.add(circle(0, -69, 10, "#FF6B6B", op=0.3))
    s.add(circle(0, -69, 6.5, s.lin(["#FFC2C2", "#FF5A5F"]), o, 3.5))
    # ear pods
    for sx in (-1, 1):
        s.add(rect(sx * 52 - 7, -38, 14, 26, 6, s.lin([light(blue, 0.3), dark(blue, 0.15)]), o, 4.5))
    # head
    s.add(rect(-48, -56, 96, 62, 22, gb, o, 5))
    s.add(path("M -34 -50 Q -10 -54 14 -51", None, WHITE, 5, op=0.9))
    s.add(robot_face(0, -24, 76, 44, s, o=o, sw=4))
    save(s, "robot/robot.svg")

    # propeller: two rotor blades and a hub (animated by squashing scale.x)
    s = Svg(140, 30, centered=True)
    po = "#2A3550"
    blade = "M 0 -4 C 20 -9 46 -10 62 -7 C 69 -5 69 5 62 7 C 46 10 20 9 0 4 Z"
    for sx in (-1, 1):
        g = group([path(blade, s.lin(["#FFE07A", "#FFB43C", "#F08A1E"]), po, 4),
                   path("M 14 -3 C 30 -6 46 -7 58 -5", None, WHITE, 2.5, op=0.75)],
                  transform="scale(%d 1)" % sx)
        s.add(g)
    s.add(rect(-3.5, 2, 7, 11, 2, "#6A7894", po, 2.5))
    s.add(ellipse(0, 0, 11, 8, s.lin(["#8FC8F5", "#4FA3E8"]), po, 3.5))
    s.add(ellipse(-3, -2.5, 3.5, 1.8, WHITE, op=0.8))
    save(s, "robot/propeller.svg")


# --------------------------------------------------------------------- ui ----
def icon_shapes(name, c=WHITE, sw=9):
    """White glyphs in a 96x96 box (same style as gen_art2.icon_shapes)."""
    if name == "robot":
        return [line([(48, 30), (48, 18)], c, 7), circle(48, 13, 7, c),
                rect(19, 32, 58, 46, 14, None, c, sw),
                rect(5, 46, 9, 20, 4, c), rect(82, 46, 9, 20, 4, c),
                circle(37, 52, 7, c), circle(59, 52, 7, c),
                path("M 39 65 Q 48 71 57 65", None, c, 5)]
    if name == "shop":
        aw = ("M 16 18 L 80 18 L 88 42 Q 88 50 80 50 Q 72 50 70 43 Q 68 50 59 50 Q 50 50 48 43 Q 46 50 37 50 "
              "Q 28 50 26 43 Q 24 50 16 50 Q 8 50 8 42 Z")
        return [path(aw, c, c, 4),
                path("M 18 54 L 18 84 L 78 84 L 78 54", None, c, sw),
                rect(40, 60, 16, 24, 3, c)]
    if name == "trophy":
        cup = "M 26 14 L 70 14 L 70 34 C 70 50 60 60 48 60 C 36 60 26 50 26 34 Z"
        return [path(cup, c, c, 4),
                path("M 26 22 L 18 22 C 10 22 10 42 28 46", None, c, 7),
                path("M 70 22 L 78 22 C 86 22 86 42 68 46", None, c, 7),
                rect(43, 56, 10, 16, 2, c), rect(30, 70, 36, 8, 3, c), rect(24, 76, 48, 10, 4, c)]
    if name == "settings":
        teeth = [group([rect(41, 6, 14, 18, 4, c)], transform="rotate(%d 48 48)" % (i * 45)) for i in range(8)]
        return teeth + [circle(48, 48, 26, None, c, 13), circle(48, 48, 7, c)]
    if name == "joystick":
        return [ellipse(48, 78, 34, 11, c), rect(42, 38, 12, 40, 5, c), circle(48, 28, 18, c)]
    if name == "buttons":
        return [circle(25, 48, 21, None, c, 7), circle(71, 48, 21, None, c, 7),
                path("M 29 37 L 19 48 L 29 59", None, c, 7), path("M 67 37 L 77 48 L 67 59", None, c, 7)]
    if name == "clock":
        return [circle(48, 56, 30, None, c, sw), rect(38, 6, 20, 9, 4, c), rect(44, 12, 8, 12, 2, c),
                group([rect(70, 18, 14, 8, 3, c)], transform="rotate(45 77 22)"),
                line([(48, 56), (48, 38)], c, 7), line([(48, 56), (60, 64)], c, 6), circle(48, 56, 5, c)]
    raise KeyError(name)


def gen_controls():
    """On-screen joystick for phones: a ring (same look as the touch buttons) and the knob."""
    s = Svg(300, 300)
    s.add(circle(150, 150, 138, "#1B2A4A", op=0.18))
    s.add(circle(150, 150, 138, WHITE, op=0.16))
    s.add(circle(150, 150, 138, None, WHITE, 8, op=0.8))
    s.add(circle(150, 150, 70, None, WHITE, 4, op=0.35))
    for a in (0, 90, 180, 270):
        s.add(group([path("M 138 34 L 150 20 L 162 34", None, WHITE, 8, op=0.85)], transform="rotate(%d 150 150)" % a))
    save(s, "ui/joy_base.svg")
    s = Svg(160, 160)
    s.add(circle(80, 84, 66, "#1B2A4A", op=0.22))
    s.add(circle(80, 78, 64, s.rad([(0, WHITE), (0.55, "#FFE3B8"), (1, "#FFA63B")], 0.38, 0.32, 0.75), WHITE, 7))
    s.add(circle(80, 78, 40, None, "#FFFFFF", 4, op=0.55))
    s.add(ellipse(60, 52, 20, 11, WHITE, op=0.8, rot=-30))
    save(s, "ui/joy_knob.svg")


def gen_ui():
    gen_controls()
    for n in ("robot", "shop", "trophy", "clock", "settings", "joystick", "buttons"):
        s = Svg(96, 96)
        s.add(icon_shapes(n))
        save(s, "ui/icon_%s.svg" % n)

    # badges for the level-select buttons
    s = Svg(64, 64)
    o = "#1E3A6A"
    s.add(circle(32, 32, 28, s.lin(["#6CC4FF", "#2F7FE0"]), o, 4))
    s.add(ellipse(22, 14, 9, 3.5, WHITE, op=0.45, rot=-20))
    s.add(line([(32, 20), (32, 13)], INK, 3), circle(32, 11, 3.6, "#FF6B6B", INK, 2))
    s.add(rect(10, 26, 6, 12, 2.5, "#9FCBF2", INK, 2.5), rect(48, 26, 6, 12, 2.5, "#9FCBF2", INK, 2.5))
    s.add(rect(14, 19, 36, 28, 9, s.lin([WHITE, "#C9D6E6"]), INK, 3))
    s.add(rect(19, 24, 26, 17, 6, "#1C2740"))
    s.add(rect(24, 27, 5, 8, 2.5, CYAN), rect(35, 27, 5, 8, 2.5, CYAN))
    s.add(path("M 28 37.5 Q 32 40 36 37.5", None, CYAN, 2))
    save(s, "ui/badge_robot.svg")

    s = Svg(64, 64)
    o = "#2A1A55"
    gold, go = "#FFD23F", "#9A6A00"
    s.add(circle(32, 32, 28, s.lin(["#7A5CD6", "#4A2F9A"]), o, 4))
    s.add(ellipse(22, 14, 9, 3.5, WHITE, op=0.35, rot=-20))
    gg = s.lin([light(gold, 0.45), gold, "#F0A81A"])
    s.add(path("M 22 22 L 16 22 C 11 22 12 34 23 35", None, go, 6.5), path("M 42 22 L 48 22 C 53 22 52 34 41 35", None, go, 6.5))
    s.add(path("M 22 22 L 16 22 C 11 22 12 34 23 35", None, gold, 3), path("M 42 22 L 48 22 C 53 22 52 34 41 35", None, gold, 3))
    s.add(rect(28, 36, 8, 10, 1.5, gg, go, 2.5))
    s.add(rect(21, 45, 22, 8, 3, gg, go, 2.5))
    s.add(path("M 20 15 L 44 15 L 44 26 C 44 34 38 39 32 39 C 26 39 20 34 20 26 Z", gg, go, 3))
    s.add(poly(star_points(32, 25, 5.5, 2.4), WHITE, op=0.9))
    s.add(line([(24, 19), (24, 27)], WHITE, 2.4, op=0.7))
    save(s, "ui/badge_trophy.svg")


# ------------------------------------------------------------------- main ----
def main(out_dir):
    global OUT
    OUT = out_dir
    gen_blocks()
    gen_powerups()
    gen_fx()
    gen_hazards()
    gen_enemies()
    gen_robot()
    gen_ui()


if __name__ == "__main__":
    main(os.path.join(ROOT, "assets", "sprites"))
