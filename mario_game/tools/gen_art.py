#!/usr/bin/env python3
"""Generates every piece of art used by the game as SVG files.

    python3 tools/gen_art.py

All art is original and drawn by code (no external assets). Sprites are
authored at 2x size (one terrain tile = 128 px) and shown at half scale in
game so they stay crisp on high-dpi phones. Output goes to assets/sprites/.
The script is deterministic: running it twice gives identical files.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svglib import (Svg, circle, ellipse, rect, path, poly, line, group, rrect_path,  # noqa: E402
                    mix, dark, light, f)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sprites")

INK = "#2E3040"      # soft black used for the panda and for eyes
WHITE = "#FFFFFF"

# ---------------------------------------------------------------- themes ----
THEMES = {
    "meadow": dict(
        body="#C08552", body_d="#A9703F", body_l="#D49D6A", cap="#7BD24B", cap_l="#B6F070",
        cap_d="#57B030", outline="#5B3A20", cap_style="zig",
        slime="#7ED957", flyer="#FFD23F", spiky="#B98255", plank="#D9A066",
        sky=["#3FA9F5", "#8FD3FF", "#D8F3FF"], far="#9BDDB4", mid="#74CC7C", near="#55B95B"),
    "desert": dict(
        body="#DE9A55", body_d="#C98343", body_l="#EDB274", cap="#FFE08F", cap_l="#FFF4CC",
        cap_d="#F0C460", outline="#7A4A22", cap_style="wave",
        slime="#FFA24D", flyer="#FF8A5B", spiky="#6FBF5A", plank="#E9C48A",
        sky=["#38B6F1", "#9BDCF7", "#FFE9B8"], far="#F6CF94", mid="#F0B56B", near="#E49C4F"),
    "snow": dict(
        body="#7FA8D8", body_d="#6A93C6", body_l="#9DC2EA", cap="#FFFFFF", cap_l="#FFFFFF",
        cap_d="#D3E7FA", outline="#35557F", cap_style="round",
        slime="#9ADBFF", flyer="#BFE6FF", spiky="#8FB4E8", plank="#BFE3FF"),
    "night": dict(
        body="#5D4E8F", body_d="#4C3F7A", body_l="#7564AA", cap="#35C7A4", cap_l="#7DEBCF",
        cap_d="#229A80", outline="#261E45", cap_style="zig",
        slime="#B58CFF", flyer="#9A7BE0", spiky="#7F6BC4", plank="#8E79C9"),
    "candy": dict(
        body="#F3CE95", body_d="#E6B877", body_l="#FBE3BB", cap="#FF9ACB", cap_l="#FFCDE6",
        cap_d="#F06FB0", outline="#8A4B3A", cap_style="drip",
        slime="#FF8FC7", flyer="#FFB3DA", spiky="#FF7B7B", plank="#FFD3A8"),
}
THEMES["snow"].update(sky=["#6DB3EE", "#B9DDF8", "#F1FAFF"], far="#C4DBF3", mid="#E3F0FC", near="#FFFFFF")
THEMES["night"].update(sky=["#10153F", "#2A2A6E", "#5A4396"], far="#231F55", mid="#2B2766", near="#1C1A4A")
THEMES["candy"].update(sky=["#FF9DCB", "#FFC4DD", "#FFEFC9"], far="#D5B8FA", mid="#A9EBDD", near="#FFD1E8")

# The 15 extra worlds live in gen_art3.py. THEMES ends up in world order (1..20).
import gen_art3  # noqa: E402
THEMES.update(gen_art3.NEW_THEMES)
THEMES = dict((name, THEMES[name]) for name in gen_art3.WORLD_ORDER)


def save(svg, name):
    svg.save(OUT, name)


# ---------------------------------------------------------------- player ----
def gen_player():
    fur = "#FFFFFF"
    fur_shade = "#DDE5F0"
    outline = INK

    # head (pivot = centre of the head)
    s = Svg(200, 200, centered=True)
    for sx in (-1, 1):
        s.add(circle(sx * 46, -44, 23, INK))
        s.add(circle(sx * 46, -44, 10, "#55586C"))
    s.add(ellipse(0, 0, 64, 57, s.lin([(0, fur), (0.65, fur), (1, fur_shade)]), outline, 5))
    s.add(ellipse(-22, 2, 15.5, 19.5, INK, rot=18))
    s.add(ellipse(31, 2, 15.5, 19.5, INK, rot=-18))
    s.add(ellipse(-38, 25, 10, 6.5, "#FF9EB5", op=0.75))
    s.add(ellipse(48, 25, 9, 6.5, "#FF9EB5", op=0.75))
    s.add(ellipse(5, 20, 7.5, 5, INK))
    s.add(path("M -4 29 Q 0.5 35 5 29 Q 9.5 35 14 29", None, INK, 3.2))
    s.add(ellipse(-26, -36, 18, 8, WHITE, op=0.0))
    save(s, "player/head.svg")

    # eyes (same canvas as the head so they simply sit on top of it)
    def eyes(name, items):
        e = Svg(200, 200, centered=True)
        e.add(items)
        save(e, "player/eyes_%s.svg" % name)

    op = []
    for cx in (-21, 30):
        op.append(circle(cx, 0, 9, WHITE))
        op.append(circle(cx + 2, 1, 6.2, "#1B1C26"))
        op.append(circle(cx + 4, -2, 2.6, WHITE))
    eyes("open", op)
    eyes("blink", [path("M -29 1 Q -21 8 -13 1", None, WHITE, 3.6),
                   path("M 22 1 Q 30 8 38 1", None, WHITE, 3.6)])
    eyes("happy", [path("M -30 4 Q -21 -8 -12 4", None, WHITE, 4),
                   path("M 21 4 Q 30 -8 39 4", None, WHITE, 4)])
    eyes("hurt", [path("M -29 -6 L -15 1 L -29 8", None, WHITE, 4),
                  path("M 38 -6 L 24 1 L 38 8", None, WHITE, 4)])

    # body (pivot = centre)
    s = Svg(120, 120, centered=True)
    s.add(ellipse(0, 0, 38, 36, s.lin([(0, fur), (0.6, fur), (1, fur_shade)]), outline, 5))
    s.add(ellipse(4, 8, 20, 18, "#F3F6FB", op=0.9))
    save(s, "player/body.svg")

    # arm (pivot = shoulder)
    s = Svg(72, 120, centered=True)
    s.add(rect(-13, -11, 26, 52, 13, s.lin(["#3F4257", INK])))
    save(s, "player/arm.svg")

    # leg (pivot = hip)
    s = Svg(84, 110, centered=True)
    s.add(rect(-14, -9, 28, 36, 13, INK))
    s.add(ellipse(5, 27, 21, 13, s.lin(["#3F4257", INK])))
    save(s, "player/leg.svg")

    # scarf band around the neck (pivot = centre)
    red, red_d = "#FF5A5F", "#C4343B"
    s = Svg(150, 70, centered=True)
    s.add(path("M -50 -12 Q 0 12 52 -12 L 50 8 Q 0 32 -48 8 Z", s.lin([light(red, 0.15), red]), red_d, 4))
    save(s, "player/scarf.svg")

    # scarf tail (pivot = knot, the tail trails to the left)
    s = Svg(180, 90, centered=True)
    s.add(path("M 0 -9 L -62 -18 L -52 -2 L -66 14 L 0 9 Z", s.lin([light(red, 0.1), dark(red, 0.08)], 0, 0, 1, 0), red_d, 4))
    s.add(circle(0, 0, 11, red, red_d, 4))
    save(s, "player/scarf_tail.svg")


# --------------------------------------------------------------- enemies ----
def face(cx, cy, gap, look=2.5, r=11, angry=False, mouth=True, ink="#1B1C26"):
    """Two cute eyes (+ optional smile) centred on (cx, cy)."""
    out = []
    for sx in (-1, 1):
        ex = cx + sx * gap
        out.append(ellipse(ex, cy, r, r * 1.18, WHITE))
        out.append(circle(ex + look, cy + 1.5, r * 0.56, ink))
        out.append(circle(ex + look + 2, cy - 1.5, r * 0.22, WHITE))
        if angry:
            out.append(line([(ex - sx * r * 1.1, cy - r * 1.75), (ex + sx * r * 0.9, cy - r * 0.95)], ink, 4))
    if mouth:
        out.append(path("M %s %s q 6 6 12 0" % (f(cx - 6 + look), f(cy + r * 1.7)), None, ink, 3))
    return out


def gen_slime(theme, c, topper=None):
    """topper: optional callable(svg) -> shapes, a little ornament on the head (extra worlds)."""
    s = Svg(128, 104)
    d = ("M 12 96 C 3 96 5 70 12 56 C 22 27 44 11 64 11 C 84 11 106 27 116 56 "
         "C 123 70 125 96 116 96 Z")
    s.add(path(d, s.lin([(0, light(c, 0.35)), (0.55, c), (1, dark(c, 0.14))]), dark(c, 0.45), 5))
    s.add(ellipse(42, 33, 15, 8, WHITE, op=0.55, rot=-28))
    s.add(circle(60, 24, 4, WHITE, op=0.5))
    s.add(face(68, 58, 18))
    s.add(ellipse(36, 74, 8, 5, "#FF8FA3", op=0.6))
    s.add(ellipse(100, 74, 8, 5, "#FF8FA3", op=0.6))
    if topper:
        s.add(topper(s))
    save(s, "enemies/slime_%s.svg" % theme)


def gen_bee(theme, c, stripe=None, wing=("#EAF7FF", "#9CC9E8")):
    if stripe is None:
        stripe = "#4A3728" if theme != "snow" else "#5B86C4"
        if theme == "candy":
            stripe = "#D94F96"
    s = Svg(120, 104)
    # stinger
    s.add(poly([(6, 56), (24, 46), (24, 66)], dark(stripe, 0.1)))
    body = ellipse(62, 56, 44, 37)
    cp = s.clip(body)
    s.add(ellipse(62, 56, 44, 37, s.lin([(0, light(c, 0.35)), (0.6, c), (1, dark(c, 0.15))])))
    s.add(group([rect(26, 10, 13, 90, 0, stripe), rect(48, 10, 13, 90, 0, stripe)], extra=cp))
    s.add(ellipse(62, 56, 44, 37, None, dark(c, 0.5), 5))
    s.add(face(80, 52, 14, r=9.5))
    # antennae
    s.add(path("M 78 22 Q 80 8 90 6", None, dark(c, 0.5), 3.5))
    s.add(path("M 92 26 Q 100 14 110 14", None, dark(c, 0.5), 3.5))
    s.add(circle(90, 6, 4.5, dark(c, 0.5)))
    s.add(circle(110, 14, 4.5, dark(c, 0.5)))
    save(s, "enemies/flyer_%s.svg" % theme)

    w = Svg(72, 72, centered=True)   # wing, pivot = root at the bottom of the wing
    w.add(ellipse(0, -24, 17, 27, wing[0], wing[1], 3.5, op=0.88))
    w.add(ellipse(-4, -30, 6, 12, WHITE, op=0.7))
    save(w, "enemies/wing_%s.svg" % theme)


def gen_bat(theme, c):
    s = Svg(120, 104)
    dk = dark(c, 0.5)
    for ex in (38, 86):
        s.add(poly([(ex - 15, 34), (ex, 4), (ex + 15, 34)], c, dk, 5))
        s.add(poly([(ex - 6, 30), (ex, 16), (ex + 6, 30)], "#FF9EB5"))
    s.add(ellipse(62, 58, 42, 37, s.lin([(0, light(c, 0.3)), (0.6, c), (1, dark(c, 0.2))]), dk, 5))
    s.add(face(68, 54, 15, r=10, mouth=False))
    s.add(path("M 58 74 Q 68 82 78 74", None, "#1B1C26", 3))
    s.add(poly([(61, 76), (65, 76), (63, 83)], WHITE))
    s.add(poly([(71, 76), (75, 76), (73, 83)], WHITE))
    save(s, "enemies/flyer_%s.svg" % theme)

    w = Svg(120, 96, centered=True)  # bat wing, pivot = inner edge (centre of canvas), spreads to the left
    d = "M 0 -8 L -50 -30 Q -44 -10 -52 6 Q -40 0 -32 14 Q -22 4 -12 16 Q -6 6 0 12 Z"
    w.add(path(d, dark(c, 0.18), dk, 4))
    save(w, "enemies/wing_%s.svg" % theme)


def gen_spiky(theme, c, spike_c=None):
    s = Svg(132, 116)
    cx, cy, R = 66, 86, 48
    if spike_c is None:
        spike_c = {"meadow": "#F4E3C1", "desert": "#F7F3D0", "snow": "#FFFFFF", "night": "#E8DBFF", "candy": "#FFFFFF"}[theme]
    dk = dark(c, 0.5)
    spikes = []
    n = 7
    for i in range(n):
        a = math.radians(196 + i * (148.0 / (n - 1)))
        a0, a1 = a - 0.2, a + 0.2
        tip = (cx + math.cos(a) * (R + 26), cy + math.sin(a) * (R + 26) * 0.92)
        b0 = (cx + math.cos(a0) * (R - 4), cy + math.sin(a0) * (R - 4) * 0.9)
        b1 = (cx + math.cos(a1) * (R - 4), cy + math.sin(a1) * (R - 4) * 0.9)
        spikes.append(poly([b0, tip, b1], spike_c, dk, 4))
    s.add(spikes)
    s.add(ellipse(42, 106, 15, 8, dk))
    s.add(ellipse(92, 106, 15, 8, dk))
    d = "M 16 100 C 12 60 36 38 66 38 C 96 38 120 60 116 100 C 116 106 16 106 16 100 Z"
    s.add(path(d, s.lin([(0, light(c, 0.25)), (0.6, c), (1, dark(c, 0.18))]), dk, 5))
    s.add(ellipse(76, 86, 30, 18, light(c, 0.55), op=0.75))
    s.add(face(76, 76, 14, r=9.5, angry=True))
    save(s, "enemies/spiky_%s.svg" % theme)


def gen_boss():
    """The jelly king that guards the very last level."""
    c = "#FF7BB8"
    s = Svg(360, 300)
    dk = dark(c, 0.48)
    # crown
    gold, gold_d = "#FFD23F", "#D99A00"
    s.add(poly([(118, 74), (104, 14), (146, 46), (180, 4), (214, 46), (256, 14), (242, 74)],
               s.lin([light(gold, 0.3), gold]), gold_d, 6))
    for x, y in ((104, 14), (180, 4), (256, 14)):
        s.add(circle(x, y, 9, "#FF5A5F", gold_d, 4))
    d = ("M 30 284 C 6 284 10 210 30 164 C 60 92 126 56 180 56 C 234 56 300 92 330 164 "
         "C 350 210 354 284 330 284 Z")
    s.add(path(d, s.lin([(0, light(c, 0.35)), (0.55, c), (1, dark(c, 0.16))]), dk, 8))
    s.add(ellipse(112, 112, 40, 20, WHITE, op=0.5, rot=-28))
    s.add(circle(166, 88, 9, WHITE, op=0.5))
    s.add(face(190, 176, 48, look=6, r=28, angry=True, mouth=False))
    s.add(path("M 160 236 Q 190 252 220 236", None, "#1B1C26", 7))
    s.add(ellipse(100, 222, 22, 13, "#FF5A8A", op=0.55))
    s.add(ellipse(284, 222, 22, 13, "#FF5A8A", op=0.55))
    save(s, "enemies/boss.svg")
    save(s, "enemies/boss_11.svg")      # world 11 (candy) keeps the original Jelly King


# ----------------------------------------------------------------- items ----
def star_points(cx, cy, R, r, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        a = math.radians(rot + i * 180.0 / n)
        rr = R if i % 2 == 0 else r
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return pts


def gen_items():
    # small star
    s = Svg(80, 80)
    pts = star_points(40, 42, 29, 14.5)
    s.add(poly(pts, "#E08A00", "#E08A00", 11))
    s.add(poly(pts, s.lin(["#FFF29A", "#FFC21A"]), "#FFC21A", 4))
    s.add(ellipse(31, 33, 7, 4, WHITE, op=0.85, rot=-35))
    save(s, "items/star.svg")

    # sparkle (4-point) used by particles
    s = Svg(48, 48)
    s.add(poly(star_points(24, 24, 22, 6, 4, -90), WHITE))
    save(s, "fx/sparkle.svg")
    s = Svg(32, 32)
    s.add(circle(16, 16, 14, s.rad([(0, WHITE, 1), (0.6, WHITE, 0.85), (1, WHITE, 0)])))
    save(s, "fx/dot.svg")
    s = Svg(64, 64)
    s.add(circle(32, 32, 30, s.rad([(0, WHITE, 0.95), (0.7, WHITE, 0.7), (1, WHITE, 0)])))
    save(s, "fx/puff.svg")
    s = Svg(256, 256)
    s.add(circle(128, 128, 126, s.rad([(0, WHITE, 0.85), (0.35, WHITE, 0.35), (1, WHITE, 0)])))
    save(s, "fx/glow.svg")
    s = Svg(24, 40)
    s.add(rect(2, 2, 20, 36, 6, WHITE))
    save(s, "fx/confetti.svg")
    s = Svg(40, 40)
    s.add(poly(star_points(20, 21, 18, 8.5), WHITE))
    save(s, "fx/ministar.svg")
    s = Svg(40, 40)
    for i in range(6):
        a = math.radians(i * 60)
        s.add(line([(20, 20), (20 + math.cos(a) * 16, 20 + math.sin(a) * 16)], WHITE, 3.5))
    s.add(circle(20, 20, 4, WHITE))
    save(s, "fx/snowflake.svg")

    # big gems, three colours
    for i, c in enumerate(["#FF5C8A", "#3FB8FF", "#6FDB5C"]):
        s = Svg(104, 104)
        o = dark(c, 0.5)
        A, B, C, D = (30, 20), (74, 20), (94, 44), (10, 44)
        E, F, G = (38, 44), (66, 44), (52, 92)
        s.add(poly([A, B, C, G, D], o, o, 9))
        s.add(poly([A, D, E], light(c, 0.2)))
        s.add(poly([A, B, F, E], light(c, 0.55)))
        s.add(poly([B, C, F], c))
        s.add(poly([D, E, G], c))
        s.add(poly([E, F, G], light(c, 0.3)))
        s.add(poly([F, C, G], dark(c, 0.2)))
        s.add(poly(star_points(30, 28, 9, 2.6, 4, -90), WHITE, op=0.95))
        save(s, "items/gem_%d.svg" % i)
    s = Svg(104, 104)
    s.add(poly([(30, 20), (74, 20), (94, 44), (52, 92), (10, 44)], "#000000", "#000000", 9, op=0.28))
    s.add(poly([(30, 20), (74, 20), (94, 44), (52, 92), (10, 44)], None, WHITE, 3.5, op=0.75))
    save(s, "items/gem_empty.svg")

    # heart
    hd = "M 44 76 C 10 54 4 34 10 21 C 18 5 37 7 44 22 C 51 7 70 5 78 21 C 84 34 78 54 44 76 Z"
    s = Svg(88, 86)
    s.add(path(hd, s.lin(["#FF8A9B", "#F23D5C"]), "#B3203D", 5))
    s.add(ellipse(27, 25, 9, 5.5, WHITE, op=0.8, rot=-35))
    save(s, "items/heart.svg")
    s = Svg(88, 86)
    s.add(path(hd, "#000000", None, None, op=0.3))
    s.add(path(hd, None, WHITE, 4, op=0.7))
    save(s, "items/heart_empty.svg")

    # bouncy mushroom (spring)
    s = Svg(136, 104)
    s.add(rect(48, 50, 40, 50, 12, s.lin(["#FFF6E3", "#F1DDB8"]), "#B58B5A", 5))
    cap = "M 8 60 C 8 22 40 6 68 6 C 96 6 128 22 128 60 C 128 72 8 72 8 60 Z"
    cp = s.clip(path(cap))
    s.add(path(cap, s.lin(["#FF7B7F", "#F2434A"])))
    s.add(group([circle(40, 34, 12, WHITE), circle(76, 22, 9, WHITE), circle(104, 44, 11, WHITE),
                 circle(64, 56, 7, WHITE), circle(16, 56, 8, WHITE)], extra=cp))
    s.add(path(cap, None, "#A8272E", 5))
    s.add(ellipse(44, 20, 14, 5, WHITE, op=0.35, rot=-20))
    save(s, "items/spring.svg")

    # checkpoint pole + flags (flag pivot = left edge, middle)
    s = Svg(64, 240)
    s.add(ellipse(32, 230, 26, 9, "#000000", op=0.18))
    s.add(rect(26, 22, 12, 208, 6, s.lin(["#F4F6FA", "#AEB7C6"], 0, 0, 1, 0), "#5E6778", 4))
    s.add(circle(32, 18, 13, s.lin(["#FFE88A", "#FFB800"]), "#B97A00", 4))
    save(s, "items/pole.svg")
    for name, c in (("off", "#B9C2D0"), ("on", "#FF6B5E")):
        s = Svg(120, 96)
        d = "M 4 8 L 112 40 L 4 80 Z"
        s.add(path(d, s.lin([light(c, 0.25), c]), dark(c, 0.4), 5))
        if name == "on":
            s.add(poly(star_points(34, 44, 17, 8), "#FFE066", "#E08A00", 3))
        save(s, "items/flag_%s.svg" % name)

    # goal: hot-air balloon (envelope) and its basket
    s = Svg(260, 300)
    env = "M 130 8 C 204 8 250 62 250 126 C 250 188 196 226 162 280 L 98 280 C 64 226 10 188 10 126 C 10 62 56 8 130 8 Z"
    cp = s.clip(path(env))
    cols = ["#FF6B6B", "#FFD93D", "#4ECDC4", "#FFD93D", "#FF6B6B"]
    gores = [ellipse(130, 140, rx, 160, cols[i]) for i, rx in enumerate((128, 100, 70, 40, 14))]
    s.add(group(gores, extra=cp))
    s.add(group([ellipse(84, 78, 30, 54, WHITE, op=0.28, rot=24),
                 rect(0, 250, 260, 40, 0, "#000000", op=0.12)], extra=cp))
    s.add(path(env, None, "#8E3B46", 6))
    s.add(rect(96, 272, 68, 16, 7, "#FFB03B", "#8E5A12", 5))
    save(s, "items/balloon.svg")

    for name in ("back", "front"):
        s = Svg(136, 96)
        wood, wood_d = "#C98B4E", "#7B4B22"
        if name == "back":
            s.add(line([(26, 0), (30, 40)], wood_d, 5))
            s.add(line([(110, 0), (106, 40)], wood_d, 5))
            s.add(path("M 18 34 L 118 34 L 110 90 L 26 90 Z", dark(wood, 0.25), wood_d, 5))
        else:
            body = "M 14 40 L 122 40 L 112 92 Q 68 98 24 92 Z"
            cp = s.clip(path(body))
            s.add(path(body, s.lin([light(wood, 0.15), wood])))
            weave = [line([(x, 40), (x - 6, 96)], wood_d, 3, op=0.45) for x in range(30, 122, 18)]
            weave += [line([(14, y), (122, y)], wood_d, 3, op=0.45) for y in (58, 74)]
            s.add(group(weave, extra=cp))
            s.add(path(body, None, wood_d, 5))
            s.add(rect(8, 32, 120, 16, 8, light(wood, 0.3), wood_d, 5))
        save(s, "items/basket_%s.svg" % name)

    # spikes (anchor = bottom of a tile)
    s = Svg(128, 64)
    g = s.lin(["#FFFFFF", "#B8C2D4"], 0, 0, 1, 0)
    for i in range(4):
        x = 4 + i * 30
        s.add(poly([(x, 62), (x + 15, 8), (x + 30, 62)], g, "#5B647A", 4))
        s.add(line([(x + 13, 22), (x + 9, 50)], WHITE, 3, op=0.8))
    save(s, "items/spikes.svg")

    # wooden sign
    s = Svg(112, 128)
    wood, wood_d = "#D9A066", "#7B4B22"
    s.add(rect(49, 60, 14, 64, 4, dark(wood, 0.2), wood_d, 4))
    s.add(rect(8, 8, 96, 62, 12, s.lin([light(wood, 0.25), wood]), wood_d, 5))
    s.add(rect(51, 20, 10, 24, 5, "#FFFFFF"))
    s.add(circle(56, 55, 5.5, "#FFFFFF"))
    save(s, "items/sign.svg")

    # moving platforms (3 tiles wide) and crumbling block
    for name, arrows in (("h", "h"), ("v", "v")):
        s = Svg(384, 64)
        c = "#3CC8C0" if name == "h" else "#A78BFA"
        s.add(rect(4, 4, 376, 52, 20, s.lin([light(c, 0.35), c, dark(c, 0.15)]), dark(c, 0.5), 6))
        s.add(rect(14, 10, 356, 12, 6, WHITE, op=0.35))
        for cx in (96, 192, 288):
            if arrows == "h":
                s.add(path("M %d 26 l -12 10 l 12 10 M %d 26 l 12 10 l -12 10" % (cx - 8, cx + 8), None, WHITE, 5, op=0.9))
            else:
                s.add(path("M %d 34 l 10 -9 l 10 9 M %d 40 l 10 9 l 10 -9" % (cx - 10, cx - 10), None, WHITE, 5, op=0.9))
        save(s, "items/mover_%s.svg" % name)

    s = Svg(128, 56)
    c = "#C9CED9"
    s.add(rect(4, 4, 120, 46, 12, s.lin([light(c, 0.4), c]), "#5E6778", 5))
    s.add(path("M 30 6 L 40 22 L 30 34 L 38 48 M 80 6 L 72 20 L 86 30 L 78 48 M 40 22 L 56 26", None, "#5E6778", 3.5))
    save(s, "items/crumble.svg")


def gen_planks(theme, c, style_name=None):
    """One-way platforms: left end, middle, right end and single piece."""
    style_name = style_name or theme
    if style_name in gen_art3.PLANK_STYLES:
        return gen_art3.gen_planks_extra(theme, c, style_name)
    dk = dark(c, 0.48)
    for name, (tl, tr) in (("l", (16, 0)), ("m", (0, 0)), ("r", (0, 16)), ("s", (16, 16))):
        s = Svg(128, 48)
        shape = rrect_path(0, 2, 128, 40, tl, tr, tr, tl)
        cp = s.clip(path(shape))
        inner = [rect(0, 0, 128, 48, 0, s.lin([light(c, 0.3), c, dark(c, 0.12)])),
                 rect(0, 2, 128, 9, 0, WHITE, op=0.3),
                 rect(0, 32, 128, 12, 0, "#000000", op=0.12)]
        if style_name == "candy":
            for x in range(0, 128, 32):
                inner.append(rect(x + 14, 0, 4, 48, 0, dk, op=0.25))
        elif style_name == "snow":
            inner.append(line([(20, 34), (44, 12)], WHITE, 4, op=0.5))
            inner.append(line([(70, 36), (100, 10)], WHITE, 4, op=0.5))
        else:
            inner.append(line([(64, 4), (64, 44)], dk, 3, op=0.45))
            inner.append(circle(14, 22, 3, dk, op=0.45))
            inner.append(circle(114, 22, 3, dk, op=0.45))
        # outline: top + bottom always, sides only on the rounded ends
        inner.append(line([(0, 2), (128, 2)], dk, 9))
        inner.append(line([(0, 42), (128, 42)], dk, 9))
        s.add(group(inner, extra=cp))
        if tl or tr:
            s.add(group([path(shape, None, dk, 9)], extra=cp))
        save(s, "tiles/%s_plank_%s.svg" % (theme, name))


# ----------------------------------------------------------------- tiles ----
T = 128


def cap_edge(style_name, cap_h):
    """Lower edge of the grass/snow/frosting cap, drawn right-to-left. Tiles seamlessly."""
    d = ""
    if style_name == "zig":
        n = 6
        p = T / float(n)
        for i in range(n):
            x = T - i * p
            dep = 15 if i % 2 == 0 else 10
            d += " L %s %s L %s %s" % (f(x - p / 2), f(cap_h + dep), f(x - p), f(cap_h))
    elif style_name == "round":
        n = 3
        p = T / float(n)
        for i in range(n):
            x = T - i * p
            dep = (22, 30, 18)[i]
            d += " Q %s %s %s %s" % (f(x - p / 2), f(cap_h + dep), f(x - p), f(cap_h))
    elif style_name == "wave":
        n = 2
        p = T / float(n)
        for i in range(n):
            x = T - i * p
            d += " Q %s %s %s %s Q %s %s %s %s" % (
                f(x - p / 4), f(cap_h + 12), f(x - p / 2), f(cap_h),
                f(x - 3 * p / 4), f(cap_h - 12), f(x - p), f(cap_h))
    elif style_name == "drip":
        n = 4
        p = T / float(n)
        for i in range(n):
            x = T - i * p
            dep = (40, 16, 30, 12)[i]
            d += " L %s %s Q %s %s %s %s L %s %s" % (
                f(x - 4), f(cap_h), f(x - p / 2), f(cap_h + dep * 1.6), f(x - p + 4), f(cap_h), f(x - p), f(cap_h))
    else:
        d = gen_art3.cap_edge_extra(style_name, cap_h)
    return d


def gen_tile(theme, pal, mask, variant):
    U, D, L, R = [(mask >> i) & 1 for i in range(4)]     # 1 = solid neighbour on that side
    r = 30
    tl = r if (not U and not L) else 0
    tr = r if (not U and not R) else 0
    bl = r if (not D and not L) else 0
    br = r if (not D and not R) else 0
    s = Svg(T, T)
    shape = rrect_path(0, 0, T, T, tl, tr, br, bl)
    cp = s.clip(path(shape))
    rnd = random.Random("%s-%d-%d" % (theme, mask, variant))
    g = [rect(0, 0, T, T, 0, pal["body"])]

    # body detail ("tex"/"capdeco" let the extra worlds pick a look; the first five use their own name)
    tex = pal.get("tex", theme)
    capdeco = pal.get("capdeco", theme)
    top_free = 22 if U else 62
    if tex in gen_art3.TILE_TEX:
        g += gen_art3.tile_texture(tex, pal, rnd, U, top_free)
    elif tex == "desert":
        for y in (72, 104) if not U else (24, 60, 96):
            g.append(line([(0, y), (T, y)], pal["body_d"], 3, op=0.55))
        for i in range(3):
            x, y = rnd.uniform(16, 112), rnd.uniform(top_free, 112)
            g.append(ellipse(x, y, rnd.uniform(4, 7), rnd.uniform(3, 4.5), pal["body_l"], op=0.8))
    elif tex == "candy":
        for i in range(7):
            x, y = rnd.uniform(14, 114), rnd.uniform(top_free, 114)
            g.append(circle(x, y, rnd.uniform(3, 6.5), pal["body_d"], op=0.75))
    elif tex == "snow":
        for i in range(3):
            x, y = rnd.uniform(24, 100), rnd.uniform(top_free, 104)
            w = rnd.uniform(14, 26)
            g.append(poly([(x, y), (x + w, y + w * 0.35), (x + w * 0.4, y + w * 0.8)], pal["body_l"], op=0.6))
            g.append(line([(x - 6, y + 14), (x + 8, y + 24)], pal["body_d"], 3, op=0.6))
    else:
        for i in range(5):
            x, y = rnd.uniform(16, 112), rnd.uniform(top_free, 112)
            rx = rnd.uniform(5, 11)
            col = pal["body_d"] if i % 2 == 0 else pal["body_l"]
            g.append(ellipse(x, y, rx, rx * rnd.uniform(0.6, 0.85), col, op=0.75, rot=rnd.uniform(-30, 30)))

    # soft shading on exposed sides
    if not L:
        g.append(rect(0, 0, 12, T, 0, pal["body_l"], op=0.45))
    if not R:
        g.append(rect(T - 12, 0, 12, T, 0, pal["body_d"], op=0.55))
    if not D:
        g.append(rect(0, T - 16, T, 16, 0, dark(pal["body_d"], 0.12), op=0.6))

    if not U:
        cap_h = 34
        edge = cap_edge(pal["cap_style"], cap_h)
        shadow = "M 0 %s L %s %s%s Z" % (f(8), f(T), f(8), cap_edge(pal["cap_style"], cap_h + 9))
        g.append(path(shadow, dark(pal["body_d"], 0.25), op=0.45))
        capd = "M 0 0 L %s 0 L %s %s%s Z" % (f(T), f(T), f(cap_h), edge)
        g.append(path(capd, s.lin([(0, pal["cap_l"]), (0.45, pal["cap"]), (1, pal["cap_d"])])))
        g.append(rect(0, 6, T, 7, 0, pal["cap_l"], op=0.9 if capdeco != "snow" else 0.0))
        if capdeco in gen_art3.CAP_DECO:
            g += gen_art3.cap_deco(capdeco, pal, rnd, cap_h)
        elif capdeco == "candy":
            for i in range(6):
                x, y = rnd.uniform(10, 118), rnd.uniform(14, 34)
                col = rnd.choice(["#FFFFFF", "#FFE066", "#7FE3F0", "#B5F08A"])
                a = rnd.uniform(0, 180)
                g.append(rect(x - 6, y - 2, 12, 5, 2.5, col, extra='transform="rotate(%s %s %s)"' % (f(a), f(x), f(y))))
        elif capdeco in ("meadow", "night"):
            for i in range(3):
                x = rnd.uniform(12, 116)
                g.append(line([(x, 30), (x + 3, 18)], pal["cap_d"], 3, op=0.6))
        elif capdeco == "snow":
            for i in range(3):
                x, y = rnd.uniform(14, 114), rnd.uniform(14, 30)
                g.append(circle(x, y, rnd.uniform(2, 4), pal["cap_d"], op=0.9))
        elif capdeco == "desert":
            for i in range(4):
                x, y = rnd.uniform(10, 118), rnd.uniform(16, 32)
                g.append(circle(x, y, rnd.uniform(1.5, 3), pal["cap_d"], op=0.9))

    # outline only along exposed edges (stroke is centred on the edge; the clip keeps the inner half)
    ow = 11
    o = pal["outline"]
    if not U:
        d = ""
        if tl:
            d += "M 0 %s A %s %s 0 0 1 %s 0" % (f(tl), f(tl), f(tl), f(tl))
        else:
            d += "M 0 0"
        d += " L %s 0" % f(T - tr)
        if tr:
            d += " A %s %s 0 0 1 %s %s" % (f(tr), f(tr), f(T), f(tr))
        g.append(path(d, None, o, ow))
    if not D:
        d = ""
        if bl:
            d += "M 0 %s A %s %s 0 0 0 %s %s" % (f(T - bl), f(bl), f(bl), f(bl), f(T))
        else:
            d += "M 0 %s" % f(T)
        d += " L %s %s" % (f(T - br), f(T))
        if br:
            d += " A %s %s 0 0 0 %s %s" % (f(br), f(br), f(T), f(T - br))
        g.append(path(d, None, o, ow))
    if not L:
        g.append(line([(0, tl), (0, T - bl)], o, ow, extra='stroke-linecap="butt"'))
    if not R:
        g.append(line([(T, tr), (T, T - br)], o, ow, extra='stroke-linecap="butt"'))
    s.add(group(g, extra=cp))
    save(s, "tiles/%s_%02d_%d.svg" % (theme, mask, variant))


def gen_tiles():
    for theme, pal in THEMES.items():
        for mask in range(16):
            for v in range(2):
                gen_tile(theme, pal, mask, v)
        gen_planks(theme, pal["plank"], pal.get("plank_style"))


def gen_enemies():
    for theme, pal in THEMES.items():
        if theme in gen_art3.NEW_THEMES:
            continue                    # drawn by gen_art3.gen_theme_enemies
        gen_slime(theme, pal["slime"])
        gen_spiky(theme, pal["spiky"])
        if theme == "night":
            gen_bat(theme, pal["flyer"])
        else:
            gen_bee(theme, pal["flyer"])
    gen_boss()


def main():
    gen_player()
    gen_enemies()
    gen_items()
    gen_tiles()
    import gen_art2
    gen_art2.main(OUT)
    gen_art3.main(OUT)
    import gen_art4
    gen_art4.main(OUT)
    n = sum(len(fs) for _, _, fs in os.walk(OUT))
    print("art generated: %d files under %s" % (n, os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    main()
