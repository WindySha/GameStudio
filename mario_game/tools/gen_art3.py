"""Third part of the art generator: the 15 extra world themes (palettes, tile
looks, backgrounds, decorations, enemies) and the sprites for the newer
gameplay (power-ups, blocks, cloud rider, water enemies, one boss per world).
Imported and run by gen_art.py. Everything is original and drawn by code."""
import colorsys
import math
import os
import random
import re

from svglib import (Svg, circle, ellipse, rect, path, poly, line, group, rrect_path,
                    mix, dark, light, f, hex2rgb, rgb2hex)
import gen_art2 as A2

WHITE = "#FFFFFF"
INK = "#2E3040"
EYE = "#1B1C26"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sprites")
GA = None           # the gen_art module (set in main; avoids a circular import)
T = 128
BW = 2048

# The 20 worlds in play order; the five original themes come from gen_art.py.
WORLD_ORDER = ["meadow", "beach", "desert", "jungle", "snow", "ocean", "night", "autumn", "cave", "volcano",
               "candy", "sakura", "deepsea", "storm", "temple", "aurora", "swamp", "castle", "rainbow", "space"]

# ---------------------------------------------------------------- themes ----
# Same keys as gen_art.THEMES plus:
#   tex / capdeco / plank_style  which tile, cap and plank look to use
#   fills                        colour under the far / mid / near background strip
#   spike, stripe, flyer_kind, topper   enemy details
NEW_THEMES = {
    "beach": dict(
        body="#EBC683", body_d="#D9AE66", body_l="#F7DDA6", cap="#FFFFFF", cap_l="#FFFFFF",
        cap_d="#BFEDEA", outline="#7A5530", cap_style="round", tex="sand", capdeco="foam",
        slime="#4FD6C8", flyer="#FF9F6B", spiky="#FF8A7A", plank="#E8A85C", plank_style="wood",
        spike="#FFF3D6", stripe="#FFFFFF", flyer_kind="bee", topper="shell",
        sky=["#19B4D8", "#7CE3E0", "#E9FFF0"], far="#2CC5C9", mid="#F4DCA4", near="#F0CF95",
        fills=("#7FE3DC", "#F9EBC8", "#F6DFB4")),
    "jungle": dict(
        body="#7A5238", body_d="#64402B", body_l="#93694A", cap="#22B55F", cap_l="#6FE07F",
        cap_d="#128A45", outline="#3A2416", cap_style="round", tex="pebble", capdeco="blades",
        slime="#FF7A5C", flyer="#FFB02E", spiky="#C74FA0", plank="#C9A24A", plank_style="bamboo",
        spike="#F4E9FF", stripe="#3A2416", flyer_kind="bee", topper="sprout",
        sky=["#0F8F7A", "#57C79A", "#D6F5A8"], far="#3FAE88", mid="#1F8A5A", near="#0F6B40",
        fills=("#6CC7A0", "#2F9E69", "#0C5A36")),
    "ocean": dict(
        body="#EE8D8A", body_d="#D97575", body_l="#F9AFA8", cap="#FFE9B0", cap_l="#FFF7DC",
        cap_d="#F0CD86", outline="#7A3345", cap_style="wave", tex="pores", capdeco="desert",
        slime="#FF9F45", flyer="#FFD24A", spiky="#7A5BD6", plank="#8FE3C8", plank_style="shell",
        spike="#E8DBFF", stripe="#FF8A3D", flyer_kind="fish", topper="bubbles",
        sky=["#4CCBE8", "#2397D3", "#1667B0"], far="#3FA9DC", mid="#2389C4", near="#1B6FA8",
        fills=("#3294CC", "#1D78B2", "#165C90")),
    "autumn": dict(
        body="#9A6240", body_d="#82502F", body_l="#B37A55", cap="#F47B20", cap_l="#FFC24A",
        cap_d="#D2521A", outline="#4A2A14", cap_style="zig", tex="pebble", capdeco="leaves",
        slime="#D9502E", flyer="#FFB02E", spiky="#8A5A33", plank="#C98B4E", plank_style="wood",
        spike="#F4E3C1", stripe="#5B3418", flyer_kind="bee", topper="leaf",
        sky=["#F6A65A", "#FFD08A", "#FFF3D0"], far="#E7B07A", mid="#E08A3C", near="#EDBB45",
        fills=("#F1CFA4", "#EBAA66", "#F3D07C")),
    "cave": dict(
        body="#6E7896", body_d="#5A6380", body_l="#8892B0", cap="#C084FC", cap_l="#E9CCFF",
        cap_d="#9455E0", outline="#2A2D45", cap_style="crystal", tex="rock", capdeco="glow",
        slime="#4FE0C8", flyer="#7A8BD9", spiky="#9A8FA8", plank="#B89466", plank_style="wood",
        spike="#7DF3E6", stripe="#2A2D45", flyer_kind="bat", topper="crystal",
        sky=["#17110F", "#2A1F1C", "#42312B"], far="#3A2C2A", mid="#4A3833", near="#2A1E1C",
        fills=("#33272A", "#3D2E2A", "#1C1312")),
    "volcano": dict(
        body="#5E4E55", body_d="#4A3C43", body_l="#7A6870", cap="#FF7A1A", cap_l="#FFE066",
        cap_d="#E0421A", outline="#241A1E", cap_style="drip", tex="rock", capdeco="lava",
        glow="#FF8A2A",
        slime="#FF6A2A", flyer="#FFB02E", spiky="#6B5A60", plank="#9A8088", plank_style="stone",
        spike="#FFB347", stripe="#B3261E", flyer_kind="bee", topper="flame",
        sky=["#2B1320", "#7A2A2A", "#F2762E"], far="#5A2030", mid="#40182A", near="#2A0F1C",
        fills=("#4A1A2A", "#33121F", "#1C0912")),
    "sakura": dict(
        body="#8C5868", body_d="#774657", body_l="#A6707F", cap="#FFB3D1", cap_l="#FFE0EC",
        cap_d="#F07FAE", outline="#4A2434", cap_style="round", tex="pebble", capdeco="petals",
        slime="#A8E6A1", flyer="#FFF1E0", spiky="#C75A8A", plank="#E0604A", plank_style="wood",
        spike="#FFE0EC", stripe="#F07FAE", flyer_kind="bee", topper="petal",
        sky=["#6FC3F7", "#BFE3FA", "#FFE0EC"], far="#B9C6F2", mid="#8FD49A", near="#F9B4D0",
        fills=("#DCE3FA", "#B4E3BA", "#FCD3E3")),
    "deepsea": dict(
        body="#2A8F96", body_d="#1F7880", body_l="#45AEB2", cap="#FF6FD8", cap_l="#FFB8F0",
        cap_d="#D94FC0", outline="#0A2A3A", cap_style="round", tex="pores", capdeco="glow",
        glow="#9FFFE8",
        slime="#7DF9E0", flyer="#6FA8FF", spiky="#3A5FBF", plank="#5FD0E0", plank_style="shell",
        spike="#9FF5FF", stripe="#C9F7FF", flyer_kind="fish", topper="lure",
        sky=["#020B26", "#04214A", "#062F5E"], far="#0B3566", mid="#0A2A55", near="#061B3D",
        fills=("#092B55", "#082246", "#041230")),
    "storm": dict(
        body="#6F6A85", body_d="#5B566F", body_l="#8A85A0", cap="#D9B45A", cap_l="#F2DC8C",
        cap_d="#B8903A", outline="#2E2A40", cap_style="zig", tex="rock", capdeco="blades",
        slime="#7FB0E8", flyer="#F2E05A", spiky="#8A84A8", plank="#A88A6A", plank_style="wood",
        spike="#FFE98A", stripe="#4A4763", flyer_kind="bee", topper="bolt",
        sky=["#4A4763", "#77728F", "#B5AEC6"], far="#8A85A6", mid="#6A6585", near="#4E4A68",
        fills=("#A29DBA", "#7C7796", "#3F3B57")),
    "temple": dict(
        body="#DDAE3C", body_d="#C2912A", body_l="#F2CC66", cap="#2FC9A8", cap_l="#8AF0D8",
        cap_d="#1A9A80", outline="#5E3A12", cap_style="crenel", tex="brick", capdeco="gems",
        slime="#3FD0C0", flyer="#4FB8E8", spiky="#B8683A", plank="#F2E2B0", plank_style="stone",
        spike="#FFF3C4", stripe="#F2C744", flyer_kind="bee", topper="gem",
        sky=["#5B3F8C", "#D9737A", "#FFD27A"], far="#A8648A", mid="#C97A55", near="#8A4A3A",
        fills=("#C07F96", "#D99670", "#73392D")),
    "aurora": dict(
        body="#5FCFC4", body_d="#45B5AC", body_l="#8FE8DC", cap="#FFFFFF", cap_l="#FFFFFF",
        cap_d="#F3C9EE", outline="#1F4F66", cap_style="round", tex="snow", capdeco="snow",
        slime="#9B8CFF", flyer="#FF9EDB", spiky="#6FA8E8", plank="#A8F0E8", plank_style="snow",
        spike="#FFFFFF", stripe="#7A4FBF", flyer_kind="bee", topper="crystal",
        sky=["#0A1238", "#122B5C", "#1E6A72"], far="#35558F", mid="#6C9CCB", near="#A9D8F0",
        fills=("#4F74AB", "#93BDE3", "#D3ECF9")),
    "swamp": dict(
        body="#7A6444", body_d="#655034", body_l="#94805A", cap="#9FD43A", cap_l="#D4F27A",
        cap_d="#6FA82A", outline="#2E2414", cap_style="drip", tex="pebble", capdeco="slime",
        slime="#8A6FD9", flyer="#6FD0A0", spiky="#5A8A4A", plank="#A89060", plank_style="wood",
        spike="#E8F2B0", stripe="#2E5A44", flyer_kind="bat", topper="sprout",
        sky=["#0F2418", "#24402A", "#56683A"], far="#2A4A30", mid="#1F3A28", near="#142A1C",
        fills=("#335638", "#1A3122", "#0D1D13")),
    "castle": dict(
        body="#666A80", body_d="#54586C", body_l="#8085A0", cap="#D9423A", cap_l="#FF7A6B",
        cap_d="#A82A2A", outline="#1F2030", cap_style="fringe", tex="brick", capdeco="gold",
        slime="#C9D2F0", flyer="#B0566E", spiky="#7A7F99", plank="#9A7450", plank_style="wood",
        spike="#E8ECF5", stripe="#1F2030", flyer_kind="bat", topper="flame",
        sky=["#1F2233", "#2E3247", "#4A3F55"], far="#3A3E55", mid="#2E3145", near="#23263A",
        fills=("#33374D", "#282B3D", "#171927")),
    "rainbow": dict(
        body="#F6F0FF", body_d="#DCCFF7", body_l="#FFFFFF", cap="#FF9ECF", cap_l="#8CCBFF",
        cap_d="#62B4F5", outline="#7A6BB8", cap_style="rainbow", tex="cloud", capdeco="rainbow",
        slime="#A0E8FF", flyer="#FFE27A", spiky="#C9A8FF", plank="#FFE08A", plank_style="candy",
        spike="#FFF6B0", stripe="#FF8FC7", flyer_kind="bee", topper="star",
        sky=["#7FB8FF", "#C9B8FF", "#FFD6EC"], far="#E6DBFF", mid="#FFD0E8", near="#BFE6FF",
        fills=("#F1EAFF", "#FFE3F1", "#DDF1FF")),
    "space": dict(
        body="#A8A4CC", body_d="#8E89B5", body_l="#C6C2E6", cap="#7DEBFF", cap_l="#D9FAFF",
        cap_d="#3FBFE8", outline="#2A2550", cap_style="round", tex="crater", capdeco="glow",
        slime="#C6FF6B", flyer="#FF7AC8", spiky="#2FB8A8", plank="#8F9BFF", plank_style="metal",
        spike="#FFE98A", stripe="#6A2A8A", flyer_kind="bee", topper="antenna",
        sky=["#05030F", "#140A2E", "#2B1450"], far="#3A1F6B", mid="#3B3470", near="#17123A",
        fills=("#2A1650", "#2A2456", "#0D0A24")),
}


def save(svg, name):
    svg.save(OUT, name)


def star_points(cx, cy, R, r, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        a = math.radians(rot + i * 180.0 / n)
        rr = R if i % 2 == 0 else r
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return pts


def pstr(pts):
    return " L ".join("%s %s" % (f(x), f(y)) for x, y in pts)


# ------------------------------------------------------------ tile looks ----
TILE_TEX = ("sand", "pores", "rock", "brick", "cloud", "crater")
CAP_DECO = ("foam", "blades", "leaves", "glow", "lava", "petals", "gems", "slime", "gold", "rainbow")


def tile_texture(tex, pal, rnd, U, top_free):
    """Detail drawn inside the body of a terrain tile. Must stay inside the tile
    (or be periodic) so neighbouring tiles join without seams."""
    g = []
    bd, bl = pal["body_d"], pal["body_l"]
    if tex == "sand":
        for i in range(8):
            x, y = rnd.uniform(12, 116), rnd.uniform(top_free, 116)
            g.append(circle(x, y, rnd.uniform(1.8, 3.4), bl if i % 3 == 0 else bd, op=0.85))
        x, y = rnd.uniform(26, 102), rnd.uniform(top_free + 8, 106)
        g.append(path("M %s %s a 8 8 0 0 1 16 0 Z" % (f(x - 8), f(y)), "#FFF6E6", bd, 2.5))
        g.append(path("M %s %s l -4 -6 M %s %s l 0 -7 M %s %s l 4 -6" % (
            f(x - 1), f(y - 1), f(x), f(y - 1), f(x + 1), f(y - 1)), None, bd, 1.6))
    elif tex == "pores":
        for i in range(5):
            x, y = rnd.uniform(18, 110), rnd.uniform(top_free + 4, 110)
            r = rnd.uniform(4.5, 9)
            g.append(circle(x, y, r, bd, op=0.85))
            g.append(circle(x + r * 0.2, y + r * 0.25, r * 0.6, dark(bd, 0.16), op=0.7))
        for i in range(3):
            x, y = rnd.uniform(14, 114), rnd.uniform(top_free, 114)
            g.append(circle(x, y, rnd.uniform(2, 3.2), bl, op=0.8))
        if pal.get("glow"):
            for i in range(3):
                x, y = rnd.uniform(16, 112), rnd.uniform(top_free, 112)
                g.append(circle(x, y, 8, pal["glow"], op=0.22))
                g.append(circle(x, y, 3, pal["glow"], op=0.95))
    elif tex == "rock":
        crack = pal.get("glow") or dark(bd, 0.2)
        for i in range(2):
            x, y = rnd.uniform(22, 84), rnd.uniform(top_free + 4, 78)
            pts = [(x, y)]
            for k in range(3):
                x += rnd.uniform(8, 16) * (1 if k % 2 == 0 else -0.5)
                y += rnd.uniform(9, 15)
                pts.append((min(112, x), min(116, y)))
            if pal.get("glow"):
                g.append(line(pts, dark(bd, 0.3), 6.5, op=0.8))
            g.append(line(pts, crack, 3, op=0.9 if pal.get("glow") else 0.7))
        for i in range(3):
            x, y = rnd.uniform(18, 100), rnd.uniform(top_free, 104)
            w = rnd.uniform(12, 22)
            g.append(poly([(x, y + w * 0.5), (x + w * 0.5, y), (x + w, y + w * 0.45), (x + w * 0.45, y + w * 0.8)],
                          bl if i else bd, op=0.5))
    elif tex == "brick":
        mortar = dark(bd, 0.14)
        for r in range(4):
            y0 = r * 32
            g.append(line([(0, y0), (T, y0)], mortar, 3.5, op=0.7))
            for x in ((0, 64, 128) if r % 2 == 0 else (32, 96)):
                g.append(line([(x, y0), (x, y0 + 32)], mortar, 3.5, op=0.7))
        g.append(line([(0, T), (T, T)], mortar, 3.5, op=0.7))
        for i in range(3):
            r = rnd.randrange(4)
            x0 = rnd.choice((0, 64)) if r % 2 == 0 else 32
            g.append(rect(x0 + 3, r * 32 + 3, 58, 26, 3, bl if i % 2 == 0 else bd, op=0.45))
        x, y = rnd.uniform(20, 100), rnd.uniform(top_free + 6, 100)
        g.append(line([(x, y), (x + 7, y + 8), (x + 3, y + 15)], mortar, 2.5, op=0.7))
    elif tex == "cloud":
        for i in range(3):
            x, y = rnd.uniform(30, 98), rnd.uniform(top_free + 12, 100)
            r = rnd.uniform(14, 22)
            g.append(circle(x, y, r, bd, op=0.5))
            g.append(circle(x - r * 0.12, y - r * 0.16, r * 0.92, pal["body"]))
    elif tex == "crater":
        for i in range(3):
            x, y = rnd.uniform(24, 104), rnd.uniform(top_free + 8, 106)
            rx = rnd.uniform(8, 15)
            g.append(ellipse(x, y, rx, rx * 0.62, bd))
            g.append(ellipse(x, y + rx * 0.14, rx * 0.8, rx * 0.42, dark(bd, 0.14)))
            g.append(path("M %s %s a %s %s 0 0 0 %s 0" % (f(x - rx), f(y + 1), f(rx), f(rx * 0.62), f(rx * 2)),
                          None, bl, 2.5, op=0.9))
        for i in range(4):
            x, y = rnd.uniform(14, 114), rnd.uniform(top_free, 114)
            g.append(circle(x, y, rnd.uniform(1.6, 3), bl, op=0.85))
    return g


def cap_edge_extra(style_name, cap_h):
    """More lower edges for the tile cap (see gen_art.cap_edge); drawn right-to-left, period divides 128."""
    d = ""
    if style_name == "crenel":
        p = T / 4.0
        for i in range(4):
            x = T - i * p
            d += " L %s %s L %s %s L %s %s L %s %s" % (
                f(x), f(cap_h + 13), f(x - p / 2), f(cap_h + 13), f(x - p / 2), f(cap_h), f(x - p), f(cap_h))
    elif style_name == "crystal":
        p = T / 4.0
        for i in range(4):
            x = T - i * p
            dep = (26, 12, 20, 9)[i]
            skew = (0.3, 0.62, 0.42, 0.7)[i]
            d += " L %s %s L %s %s" % (f(x - p * skew), f(cap_h + dep), f(x - p), f(cap_h))
    elif style_name == "fringe":
        p = T / 8.0
        for i in range(8):
            x = T - i * p
            d += " Q %s %s %s %s" % (f(x - p / 2), f(cap_h + 13), f(x - p), f(cap_h))
    elif style_name == "rainbow":
        p = T / 4.0
        for i in range(4):
            x = T - i * p
            d += " Q %s %s %s %s" % (f(x - p / 2), f(cap_h + (16, 22, 14, 20)[i]), f(x - p), f(cap_h))
    else:
        raise KeyError(style_name)
    return d


def cap_deco(kind, pal, rnd, cap_h):
    """Little details sprinkled on the tile cap."""
    g = []
    if kind == "foam":
        for i in range(4):
            x, y = rnd.uniform(14, 114), rnd.uniform(16, 32)
            g.append(circle(x, y, rnd.uniform(2.5, 5), pal["cap_d"], op=0.9))
    elif kind == "blades":
        for i in range(3):
            x = rnd.uniform(12, 116)
            g.append(line([(x, 30), (x + 3, 18)], pal["cap_d"], 3, op=0.6))
    elif kind == "leaves":
        for i in range(5):
            x, y = rnd.uniform(10, 118), rnd.uniform(15, 33)
            col = rnd.choice(["#FFE27A", "#D9381E", "#FFD23F", "#B8421A"])
            g.append(ellipse(x, y, 6, 3.2, col, rot=rnd.uniform(0, 180)))
    elif kind == "glow":
        for i in range(4):
            x, y = rnd.uniform(12, 116), rnd.uniform(15, 31)
            g.append(circle(x, y, rnd.uniform(1.8, 3.4), WHITE, op=0.85))
    elif kind == "lava":
        for i in range(3):
            x, y = rnd.uniform(16, 112), rnd.uniform(17, 30)
            g.append(ellipse(x, y, rnd.uniform(6, 10), rnd.uniform(3, 4.5), "#FFF2A0", op=0.85))
    elif kind == "petals":
        for i in range(6):
            x, y = rnd.uniform(10, 118), rnd.uniform(14, 34)
            col = rnd.choice(["#FF6FA8", "#FFFFFF", "#FF8FBE"])
            g.append(ellipse(x, y, 5.5, 3.2, col, rot=rnd.uniform(0, 180), op=0.95))
    elif kind == "gems":
        for x in (32, 96):
            g.append(poly([(x, 14), (x + 8, 22), (x, 30), (x - 8, 22)], "#FFE27A", pal["cap_d"], 2.5))
    elif kind == "slime":
        for i in range(3):
            x, y = rnd.uniform(14, 114), rnd.uniform(17, 31)
            r = rnd.uniform(3, 5.5)
            g.append(circle(x, y, r, pal["cap_d"], op=0.8))
            g.append(circle(x - r * 0.3, y - r * 0.3, r * 0.35, WHITE, op=0.8))
    elif kind == "gold":
        g.append(rect(0, cap_h - 9, T, 5, 0, "#FFD23F"))
        g.append(rect(0, cap_h - 4, T, 2, 0, "#B8860B", op=0.6))
    elif kind == "rainbow":
        g.append(rect(0, 0, T, 31, 0, "#8FE8B0"))
        g.append(rect(0, 0, T, 23, 0, "#FFE680"))
        g.append(rect(0, 0, T, 15, 0, "#FF9ECF"))
    return g


PLANK_STYLES = ("bamboo", "stone", "shell", "metal")


def gen_planks_extra(theme, c, style_name):
    """One-way platforms for the looks gen_art.gen_planks does not know."""
    dk = dark(c, 0.48)
    for name, (tl, tr) in (("l", (16, 0)), ("m", (0, 0)), ("r", (0, 16)), ("s", (16, 16))):
        s = Svg(128, 48)
        shape = rrect_path(0, 2, 128, 40, tl, tr, tr, tl)
        cp = s.clip(path(shape))
        inner = [rect(0, 0, 128, 48, 0, s.lin([light(c, 0.3), c, dark(c, 0.12)])),
                 rect(0, 2, 128, 9, 0, WHITE, op=0.3),
                 rect(0, 32, 128, 12, 0, "#000000", op=0.12)]
        if style_name == "bamboo":
            for x in (32, 96):
                inner.append(line([(x, 4), (x, 44)], dk, 4, op=0.5))
                inner.append(line([(x + 5, 6), (x + 5, 42)], WHITE, 2.5, op=0.35))
            inner.append(line([(0, 22), (128, 22)], dk, 2, op=0.25))
        elif style_name == "stone":
            inner.append(line([(64, 4), (64, 44)], dk, 3, op=0.4))
            inner.append(line([(22, 14), (30, 24), (24, 34)], dk, 2.5, op=0.4))
            inner.append(line([(98, 12), (92, 22), (100, 30)], dk, 2.5, op=0.4))
        elif style_name == "shell":
            for x in range(0, 128, 32):
                inner.append(path("M %d 44 Q %d 8 %d 44" % (x, x + 16, x + 32), None, dk, 3, op=0.4))
        elif style_name == "metal":
            inner.append(line([(64, 4), (64, 44)], dk, 3, op=0.45))
            for x in (16, 48, 80, 112):
                inner.append(circle(x, 22, 4.5, "#D9FAFF", dk, 2, op=0.95))
        inner.append(line([(0, 2), (128, 2)], dk, 9))
        inner.append(line([(0, 42), (128, 42)], dk, 9))
        s.add(group(inner, extra=cp))
        if tl or tr:
            s.add(group([path(shape, None, dk, 9)], extra=cp))
        save(s, "tiles/%s_plank_%s.svg" % (theme, name))


# -------------------------------------------------------------- recolour ----
HEX_RE = re.compile(r"#[0-9A-Fa-f]{6}")


def hsv(c):
    r, g, b = hex2rgb(c)
    return colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)


def from_hsv(h, s, v):
    r, g, b = colorsys.hsv_to_rgb(h % 1.0, max(0.0, min(1.0, s)), max(0.0, min(1.0, v)))
    return rgb2hex((r * 255, g * 255, b * 255))


def hue_map(rules, keep=()):
    """Colour-mapping function for recolor(). rules: [(hue_lo, hue_hi, new_hue, sat_mul, val_mul)] in
    degrees; a colour whose hue falls in a range moves to new_hue (keeping its relative offset inside
    the range, squeezed). Greys and colours listed in `keep` are left alone."""
    keep = set(k.upper() for k in keep)

    def fn(c):
        if c.upper() in keep:
            return c
        h, s, v = hsv(c)
        if s < 0.08:
            return c
        deg = h * 360.0
        for lo, hi, new, sm, vm in rules:
            if lo <= deg <= hi:
                off = (deg - (lo + hi) / 2.0) * 0.35
                return from_hsv((new + off) / 360.0, s * sm, v * vm)
        return c
    return fn


def recolor_file(src, dst, fn):
    """Writes a copy of an already generated SVG with every colour passed through fn."""
    with open(os.path.join(OUT, src)) as fh:
        text = fh.read()
    text = HEX_RE.sub(lambda m: fn(m.group(0)), text)
    p = os.path.join(OUT, dst)
    with open(p, "w") as fh:
        fh.write(text)


# ------------------------------------------------------------ backgrounds ----
profile, prof_y, hill, pine, round_tree, blob = A2.profile, A2.prof_y, A2.hill, A2.pine, A2.round_tree, A2.blob


def spots(rnd, n, lo=0.15, hi=0.85):
    """n x positions spread over the strip, never touching its ends (so nothing is cut at the seam)."""
    return [(i + rnd.uniform(lo, hi)) * BW / float(n) for i in range(n)]


def jag(rnd, base, amp, n):
    """Jagged skyline with n peaks that starts and ends at the same height."""
    pts = [(0, base)]
    for i in range(n):
        cell = BW / float(n)
        pts.append((i * cell + rnd.uniform(0.3, 0.7) * cell, base - rnd.uniform(0.45, 1.0) * amp))
        pts.append(((i + 1) * cell, base - (rnd.uniform(0, 0.25) * amp if i < n - 1 else 0)))
    return pts


def ridge(s, pts, h, top, bottom):
    return path("M 0 %s L %s L %s %s Z" % (f(h), pstr(pts), f(BW), f(h)), s.lin([top, bottom]))


def ridge_y(pts, x):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x0 <= x <= x1:
            return y0 + (y1 - y0) * (x - x0) / max(1e-6, x1 - x0)
    return pts[-1][1]


def palm_sil(x, y, h, trunk, leaf, lean=1):
    tx, ty = x + lean * h * 0.18, y - h
    out = [path("M %s %s Q %s %s %s %s" % (f(x), f(y), f(x - lean * h * 0.1), f(y - h * 0.5), f(tx), f(ty)),
                None, trunk, h * 0.075)]
    for a, ln in ((-165, 0.44), (-125, 0.4), (-55, 0.4), (-15, 0.44), (-198, 0.32), (18, 0.32)):
        ar = math.radians(a)
        ex, ey = tx + math.cos(ar) * h * ln, ty + math.sin(ar) * h * ln * 0.7 + h * 0.13
        mx, my = tx + math.cos(ar) * h * ln * 0.55, ty + math.sin(ar) * h * ln * 0.9 - h * 0.09
        out.append(path("M %s %s Q %s %s %s %s Q %s %s %s %s Z" % (
            f(tx), f(ty), f(mx), f(my), f(ex), f(ey), f(mx + 2), f(my + h * 0.11), f(tx), f(ty)), leaf))
    return out


def weed(x, y, h, c, w=10, sway=1):
    """Wavy ribbon of seaweed growing up from (x, y)."""
    seg, a = h / 3.0, 15 * sway
    d = "M %s %s q %s %s 0 %s q %s %s 0 %s q %s %s 0 %s" % (
        f(x), f(y), f(a), f(-seg / 2), f(-seg), f(-a), f(-seg / 2), f(-seg), f(a), f(-seg / 2), f(-seg))
    return [path(d, None, c, w)]


def coral_sil(x, y, h, c, w=None):
    w = w or h * 0.15
    d = ("M %s %s L %s %s M %s %s Q %s %s %s %s M %s %s Q %s %s %s %s M %s %s L %s %s" % (
        f(x), f(y), f(x), f(y - h * 0.55),
        f(x), f(y - h * 0.3), f(x - h * 0.3), f(y - h * 0.35), f(x - h * 0.32), f(y - h * 0.75),
        f(x), f(y - h * 0.45), f(x + h * 0.28), f(y - h * 0.5), f(x + h * 0.3), f(y - h * 0.95),
        f(x), f(y - h * 0.55), f(x - h * 0.04), f(y - h)))
    return [path(d, None, c, w)]


def crystal(x, y, h, w, c, tilt=0, lit=0.35):
    """Pointed prism standing on (x, y)."""
    pts = [(x - w / 2, y), (x - w / 2, y - h * 0.68), (x, y - h), (x + w / 2, y - h * 0.68), (x + w / 2, y)]
    out = [poly(pts, c),
           poly([(x - w / 2, y), (x - w / 2, y - h * 0.68), (x, y - h), (x - w * 0.08, y)], light(c, lit), op=0.9)]
    if tilt:
        return [group(out, transform="rotate(%s %s %s)" % (f(tilt), f(x), f(y)))]
    return out


def stalagmite(x, y, h, w, c):
    return [path("M %s %s Q %s %s %s %s Q %s %s %s %s Z" % (
        f(x - w / 2), f(y), f(x - w * 0.1), f(y - h * 0.45), f(x), f(y - h),
        f(x + w * 0.1), f(y - h * 0.45), f(x + w / 2), f(y)), c)]


def dead_tree(x, y, h, c, w=None, flip=1):
    w = w or h * 0.085
    k = flip
    d = ("M %s %s Q %s %s %s %s M %s %s L %s %s M %s %s L %s %s M %s %s L %s %s" % (
        f(x), f(y), f(x - k * h * 0.08), f(y - h * 0.5), f(x + k * h * 0.05), f(y - h),
        f(x - k * h * 0.03), f(y - h * 0.45), f(x - k * h * 0.3), f(y - h * 0.78),
        f(x + k * h * 0.0), f(y - h * 0.62), f(x + k * h * 0.3), f(y - h * 0.88),
        f(x - k * h * 0.18), f(y - h * 0.63), f(x - k * h * 0.2), f(y - h * 0.94)))
    return [path(d, None, c, w)]


def column(x, y, h, w, c, broken=False, shade=None):
    shade = shade or dark(c, 0.12)
    out = [rect(x - w / 2, y - h, w, h, 0, c),
           rect(x + w * 0.12, y - h, w * 0.38, h, 0, shade, op=0.6),
           rect(x - w * 0.75, y - w * 0.32, w * 1.5, w * 0.34, 0, c)]
    if broken:
        out.append(poly([(x - w / 2, y - h), (x - w * 0.15, y - h - w * 0.4), (x + w * 0.1, y - h - w * 0.1),
                         (x + w / 2, y - h - w * 0.3), (x + w / 2, y - h + 1), (x - w / 2, y - h + 1)], c))
    else:
        out.append(rect(x - w * 0.8, y - h - w * 0.3, w * 1.6, w * 0.32, 0, c))
        out.append(rect(x - w * 0.62, y - h - w * 0.05, w * 1.24, w * 0.2, 0, c))
    return out


def tower(x, y, w, h, c, roof, win=None):
    out = [rect(x - w / 2, y - h, w, h + 2, 0, c),
           rect(x + w * 0.1, y - h, w * 0.4, h + 2, 0, dark(c, 0.08), op=0.7),
           poly([(x - w * 0.72, y - h + 2), (x, y - h - w * 1.35), (x + w * 0.72, y - h + 2)], roof)]
    if win:
        out.append(path("M %s %s v %s a %s %s 0 0 1 %s 0 v %s Z" % (
            f(x - w * 0.16), f(y - h * 0.62), f(-w * 0.22), f(w * 0.16), f(w * 0.16), f(w * 0.32), f(w * 0.22)), win))
    return out


def cloud_row(rnd, base, n, rmin, rmax, c):
    """A seam-safe row of cloud puffs sitting on y = base."""
    out, first = [], None
    for i in range(n + 1):
        r = rnd.uniform(rmin, rmax)
        dy = rnd.uniform(-0.25, 0.2) * r
        if i == 0:
            first = (r, dy)
        if i == n:
            r, dy = first
        out.append(circle(i * BW / float(n), base + dy, r, c))
    return out


def planet(s, cx, cy, r, c1, c2, ring=None, tilt=-18):
    out = []
    if ring:
        out.append(group([ellipse(cx, cy, r * 1.75, r * 0.42, None, ring, r * 0.13)],
                         transform="rotate(%s %s %s)" % (f(tilt), f(cx), f(cy))))
    cp = s.clip(circle(cx, cy, r))
    out.append(circle(cx, cy, r, s.lin([c1, c2], 0, 0, 1, 1)))
    out.append(group([ellipse(cx, cy - r * 0.35, r * 1.2, r * 0.13, light(c1, 0.25), op=0.55, rot=-10),
                      ellipse(cx, cy + r * 0.25, r * 1.2, r * 0.17, dark(c2, 0.15), op=0.5, rot=-10)], extra=cp))
    out.append(ellipse(cx - r * 0.35, cy - r * 0.45, r * 0.3, r * 0.16, WHITE, op=0.3, rot=-30))
    if ring:
        out.append(group([path("M %s %s A %s %s 0 0 0 %s %s" % (
            f(cx - r * 1.75), f(cy), f(r * 1.75), f(r * 0.42), f(cx + r * 1.75), f(cy)), None, ring, r * 0.13)],
            transform="rotate(%s %s %s)" % (f(tilt), f(cx), f(cy))))
    return out


def aurora_band(s, y0, amp, k, ph, thick, col, op=0.7):
    top = profile(y0, [(amp, k, ph), (amp * 0.4, k * 2 + 1, ph * 1.7)])
    d = "M " + pstr(top) + " L " + pstr([(x, y + thick) for x, y in reversed(top)]) + " Z"
    return path(d, s.lin([(0, col, 0.0), (0.3, col, op), (1, col, 0.0)]))


def glow_dot(s, x, y, r, col, core=WHITE, halo=3.2, op=0.5):
    return [circle(x, y, r * halo, s.rad([(0, col, op), (1, col, 0)])), circle(x, y, r, core if core else col)]


def torii(x, y, h, c):
    w = h * 0.9
    return [rect(x - w * 0.36, y - h * 0.92, h * 0.08, h * 0.94, 0, c),
            rect(x + w * 0.36 - h * 0.08, y - h * 0.92, h * 0.08, h * 0.94, 0, c),
            path("M %s %s Q %s %s %s %s L %s %s Q %s %s %s %s Z" % (
                f(x - w * 0.6), f(y - h * 1.02), f(x), f(y - h * 0.9), f(x + w * 0.6), f(y - h * 1.02),
                f(x + w * 0.56), f(y - h * 0.9), f(x), f(y - h * 0.8), f(x - w * 0.56), f(y - h * 0.9)), c),
            rect(x - w * 0.44, y - h * 0.72, w * 0.88, h * 0.07, 0, c)]


def ziggurat(cx, by, hw, hh, c, steps=4):
    out = []
    sh = hh / float(steps)
    for i in range(steps):
        w = hw * (1.0 - i * 0.78 / steps)
        y = by - (i + 1) * sh
        out.append(rect(cx - w, y, w * 2, sh + 1, 0, c))
        out.append(rect(cx + w * 0.25, y, w * 0.75, sh + 1, 0, dark(c, 0.1), op=0.7))
        out.append(rect(cx - w, y, w * 2, 5, 0, light(c, 0.2), op=0.6))
    out.append(rect(cx - hw * 0.07, by - hh - sh * 0.5, hw * 0.14, sh * 0.5 + 1, 0, c))
    return out


def gen_backgrounds(themes):
    rnd = random.Random(20)

    # ---- beach: sea on the horizon, dunes with palms
    pal = themes["beach"]
    F = pal["fills"]
    s = Svg(BW, 512)
    hz = 262
    for cx, w, hgt in ((430, 170, 62), (1520, 240, 88)):
        s.add(path("M %s %s Q %s %s %s %s Q %s %s %s %s Z" % (
            f(cx - w), f(hz + 4), f(cx - w * 0.4), f(hz - hgt * 1.25), f(cx), f(hz - hgt),
            f(cx + w * 0.5), f(hz - hgt * 0.9), f(cx + w), f(hz + 4)), "#63CDB0"))
        s.add(palm_sil(cx - w * 0.12, hz - hgt * 0.92, 86, "#4FB79C", "#46B596"))
        s.add(palm_sil(cx + w * 0.2, hz - hgt * 0.8, 62, "#4FB79C", "#46B596", -1))
    s.add(rect(0, hz, BW, 512 - hz, 0, s.lin([pal["far"], F[0]])))
    s.add(rect(0, hz, BW, 5, 0, WHITE, op=0.5))
    for i in range(40):
        x, y = rnd.uniform(40, BW - 110), rnd.uniform(hz + 20, 505)
        w = rnd.uniform(26, 60)
        s.add(path("M %s %s q %s -7 %s 0 q %s 7 %s 0" % (f(x), f(y), f(w / 4), f(w / 2), f(w / 4), f(w / 2)),
                   None, WHITE, 3.5, op=rnd.uniform(0.3, 0.65)))
    for x, k in ((860, 1.0), (1210, 0.7), (1890, 0.85), (150, 0.6)):
        y = hz + 26 * k
        s.add(poly([(x - 30 * k, y), (x + 30 * k, y), (x + 20 * k, y + 13 * k), (x - 20 * k, y + 13 * k)], "#F2795C"))
        s.add(poly([(x - 2 * k, y - 5 * k), (x - 2 * k, y - 58 * k), (x - 30 * k, y - 5 * k)], WHITE))
        s.add(poly([(x + 3 * k, y - 5 * k), (x + 3 * k, y - 46 * k), (x + 24 * k, y - 5 * k)], "#FFE9A8"))
    save(s, "bg/beach_far.svg")
    s = Svg(BW, 512)
    p = profile(300, [(40, 2, 1.0), (14, 5, 2.0)])
    for i, x in enumerate(spots(rnd, 7, 0.25, 0.75)):
        s.add(palm_sil(x, prof_y(p, x) + 14, rnd.uniform(130, 190), "#C9A470", "#7CCB8A", 1 if i % 2 else -1))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    save(s, "bg/beach_mid.svg")
    s = Svg(BW, 400)
    p = profile(214, [(30, 3, 0.4), (12, 8, 2.6)])
    for x in spots(rnd, 16, 0.1, 0.9):
        y = prof_y(p, x) + 8
        for dx, tx, hh in ((-10, -24, 34), (-3, -6, 48), (4, 12, 42), (10, 28, 30)):
            s.add(path("M %s %s Q %s %s %s %s" % (f(x + dx), f(y), f(x + dx), f(y - hh * 0.6), f(x + tx), f(y - hh)),
                       None, "#C9C27A", 5))
    s.add(hill(s, p, 400, pal["near"], F[2]))
    for x in spots(rnd, 9, 0.1, 0.9):
        y = prof_y(p, x) + rnd.uniform(40, 150)
        s.add(poly(star_points(x, y, 15, 7, 5, rnd.uniform(0, 72)), "#FF9A7A", "#FF9A7A", 5, op=0.75))
    save(s, "bg/beach_near.svg")

    # ---- jungle: misty mountains, big trees with vines, giant leaves
    pal = themes["jungle"]
    F = pal["fills"]
    s = Svg(BW, 512)
    p0 = profile(210, [(84, 3, 0.5), (30, 7, 2.0)])
    s.add(hill(s, p0, 512, mix(pal["far"], pal["sky"][1], 0.45), mix(F[0], pal["sky"][1], 0.3)))
    s.add(cloud_row(rnd, 372, 22, 50, 84, pal["far"]))
    s.add(rect(0, 372, BW, 140, 0, s.lin([pal["far"], F[0]])))
    save(s, "bg/jungle_far.svg")
    s = Svg(BW, 512)
    p = profile(300, [(44, 3, 2.2), (16, 7, 0.9)])
    tc, lc = dark(pal["mid"], 0.35), dark(pal["mid"], 0.14)
    for x in spots(rnd, 9, 0.25, 0.75):
        y = prof_y(p, x) + 14
        hh = rnd.uniform(150, 230)
        r = rnd.uniform(52, 72)
        s.add(path("M %s %s Q %s %s %s %s" % (f(x), f(y), f(x - 14), f(y - hh * 0.5), f(x + 6), f(y - hh)),
                   None, tc, 20))
        s.add(blob([(x + 6, y - hh - r * 0.3, r), (x - r * 0.9, y - hh + r * 0.15, r * 0.66),
                    (x + r * 1.0, y - hh + r * 0.1, r * 0.7)], lc))
        s.add(circle(x - r * 0.25, y - hh - r * 0.6, r * 0.4, light(lc, 0.12)))
        for k in range(4):
            vx = x - r * 1.2 + k * r * 0.8 + rnd.uniform(-8, 8)
            vl = rnd.uniform(40, 110)
            s.add(path("M %s %s q 8 %s 0 %s" % (f(vx), f(y - hh + r * 0.4), f(vl / 2), f(vl)), None, lc, 5))
            s.add(circle(vx, y - hh + r * 0.4 + vl, 6, light(lc, 0.1)))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    save(s, "bg/jungle_mid.svg")
    s = Svg(BW, 400)
    p = profile(220, [(32, 4, 1.3), (12, 9, 0.2)])
    for x in spots(rnd, 13, 0.2, 0.8):
        y = prof_y(p, x) + 16
        col = rnd.choice([dark(pal["near"], 0.18), light(pal["near"], 0.08), dark(pal["near"], 0.3)])
        for a in (-150, -120, -90, -60, -30):
            ar = math.radians(a + rnd.uniform(-8, 8))
            ln = rnd.uniform(70, 120)
            ex, ey = x + math.cos(ar) * ln, y + math.sin(ar) * ln
            nx, ny = -math.sin(ar) * ln * 0.2, math.cos(ar) * ln * 0.2
            s.add(path("M %s %s Q %s %s %s %s Q %s %s %s %s Z" % (
                f(x), f(y), f((x + ex) / 2 + nx), f((y + ey) / 2 + ny), f(ex), f(ey),
                f((x + ex) / 2 - nx), f((y + ey) / 2 - ny), f(x), f(y)), col))
    s.add(hill(s, p, 400, pal["near"], F[2]))
    save(s, "bg/jungle_near.svg")

    # ---- ocean (underwater): light rays, kelp forest, coral
    pal = themes["ocean"]
    F = pal["fills"]
    s = Svg(BW, 512)
    for x in spots(rnd, 7, 0.3, 0.7):
        w = rnd.uniform(50, 110)
        s.add(poly([(x, 0), (x + w, 0), (x + w - 150, 470), (x - 150 - w * 0.6, 470)], WHITE, op=rnd.uniform(0.05, 0.1)))
    p = profile(350, [(46, 2, 0.8), (22, 6, 2.4)])
    for x in spots(rnd, 9, 0.25, 0.75):
        s.add(stalagmite(x, prof_y(p, x) + 20, rnd.uniform(90, 200), rnd.uniform(90, 150), pal["far"]))
    s.add(hill(s, p, 512, pal["far"], F[0]))
    save(s, "bg/ocean_far.svg")
    s = Svg(BW, 512)
    p = profile(320, [(40, 3, 1.9), (14, 7, 0.5)])
    kc = mix(pal["mid"], "#1FB89A", 0.55)
    for x in spots(rnd, 26, 0.1, 0.9):
        s.add(weed(x, prof_y(p, x) + 14, rnd.uniform(90, 220), rnd.choice([kc, dark(kc, 0.12), light(kc, 0.1)]),
                   rnd.uniform(9, 14), rnd.choice((-1, 1))))
    for x in spots(rnd, 8, 0.2, 0.8):
        s.add(coral_sil(x, prof_y(p, x) + 12, rnd.uniform(70, 120),
                        mix(pal["mid"], rnd.choice(["#FF8FA8", "#FFB36B", "#C79BFF"]), 0.6)))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    save(s, "bg/ocean_mid.svg")
    s = Svg(BW, 400)
    p = profile(226, [(30, 3, 0.2), (12, 8, 1.6)])
    for x in spots(rnd, 12, 0.15, 0.85):
        y = prof_y(p, x) + 12
        s.add(coral_sil(x, y, rnd.uniform(50, 86), mix(pal["near"], rnd.choice(["#FF8FA8", "#FFC46B"]), 0.5)))
    for x in spots(rnd, 12, 0.1, 0.9):
        s.add(weed(x, prof_y(p, x) + 12, rnd.uniform(50, 100), dark(pal["near"], 0.18), 9, rnd.choice((-1, 1))))
    s.add(hill(s, p, 400, pal["near"], F[2]))
    for x in spots(rnd, 14, 0.1, 0.9):
        s.add(circle(x, rnd.uniform(40, 200), rnd.uniform(5, 11), None, WHITE, 2.5, op=0.35))
    save(s, "bg/ocean_near.svg")

    # ---- autumn: warm forest in orange, red and gold
    pal = themes["autumn"]
    F = pal["fills"]
    s = Svg(BW, 512)
    p = profile(220, [(60, 2, 1.3), (22, 5, 0.4)])
    for x in spots(rnd, 20, 0.15, 0.85):
        s.add(round_tree(x, prof_y(p, x) + 10, rnd.uniform(18, 30), dark(pal["far"], 0.1), dark(pal["far"], 0.2)))
    s.add(hill(s, p, 512, pal["far"], F[0]))
    save(s, "bg/autumn_far.svg")
    s = Svg(BW, 512)
    p = profile(262, [(50, 3, 0.6), (18, 7, 2.5)])
    for x in spots(rnd, 16, 0.15, 0.85):
        col = rnd.choice(["#E8622A", "#F2A02E", "#D9442A", "#F2C23E", "#C9381E"])
        s.add(round_tree(x, prof_y(p, x) + 12, rnd.uniform(30, 50), col, "#7A4526"))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    save(s, "bg/autumn_mid.svg")
    s = Svg(BW, 400)
    p = profile(196, [(38, 4, 2.0), (14, 9, 0.7)])
    for x in spots(rnd, 18, 0.1, 0.9):
        y = prof_y(p, x) + 10
        r = rnd.uniform(20, 34)
        s.add(blob([(x - r * 0.8, y, r * 0.7), (x, y - r * 0.4, r), (x + r * 0.9, y, r * 0.75)],
                   rnd.choice(["#D9582A", "#C9401E", "#E8862A"])))
    s.add(hill(s, p, 400, pal["near"], F[2]))
    save(s, "bg/autumn_near.svg")

    # ---- cave: rock pillars and glowing crystals
    pal = themes["cave"]
    F = pal["fills"]
    s = Svg(BW, 512)
    p = profile(380, [(30, 2, 0.3), (14, 5, 1.2)])
    rc = light(pal["far"], 0.07)
    for x in spots(rnd, 11, 0.25, 0.75):
        s.add(stalagmite(x, 400, rnd.uniform(200, 390), rnd.uniform(110, 190), rc))
    for x in spots(rnd, 6, 0.3, 0.7):
        col = rnd.choice(["#2FB8AE", "#8A62D0"])
        y = prof_y(p, x) + 10
        s.add(circle(x, y - 70, 120, s.rad([(0, col, 0.3), (1, col, 0)])))
        s.add(group(crystal(x, y, rnd.uniform(110, 170), 46, col, rnd.uniform(-14, 14)) +
                    crystal(x + 36, y, rnd.uniform(60, 100), 34, dark(col, 0.12), 22) +
                    crystal(x - 34, y, rnd.uniform(60, 100), 32, dark(col, 0.2), -24), op=0.7))
    s.add(hill(s, p, 512, pal["far"], F[0]))
    save(s, "bg/cave_far.svg")
    s = Svg(BW, 512)
    p = profile(310, [(36, 3, 1.5), (16, 7, 0.2)])
    for i, x in enumerate(spots(rnd, 10, 0.25, 0.75)):
        col = ("#45E0D0", "#B77DFF")[i % 2]
        y = prof_y(p, x) + 12
        s.add(circle(x, y - 40, 90, s.rad([(0, col, 0.42), (1, col, 0)])))
        s.add(crystal(x - 26, y, rnd.uniform(40, 70), 26, dark(col, 0.15), -22))
        s.add(crystal(x + 28, y, rnd.uniform(46, 80), 28, dark(col, 0.08), 20))
        s.add(crystal(x, y, rnd.uniform(80, 130), 36, col, rnd.uniform(-8, 8)))
    for x in spots(rnd, 7, 0.2, 0.8):
        s.add(stalagmite(x, prof_y(p, x) + 16, rnd.uniform(80, 150), rnd.uniform(60, 90), pal["mid"]))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    save(s, "bg/cave_mid.svg")
    s = Svg(BW, 400)
    pts = jag(rnd, 250, 110, 14)
    for x in spots(rnd, 9, 0.3, 0.7):
        col = rnd.choice(["#45E0D0", "#C99BFF"])
        y = ridge_y(pts, x) + 8
        s.add(crystal(x, y, rnd.uniform(34, 56), 20, col, rnd.uniform(-25, 25)))
    s.add(ridge(s, pts, 400, pal["near"], F[2]))
    save(s, "bg/cave_near.svg")

    # ---- volcano: smoking cones, lava streams, black rocks
    pal = themes["volcano"]
    F = pal["fills"]
    lava = "#FF8A2A"
    s = Svg(BW, 512)
    for cx, hw, hh in ((420, 330, 270), (1130, 250, 190), (1680, 300, 240)):
        by, tw = 400, hw * 0.2
        ty = by - hh
        for k in range(4):
            s.add(circle(cx + 20 + k * 34, ty - 34 - k * 34, 34 + k * 9, "#1E0E18", op=0.4 - k * 0.07))
        s.add(circle(cx, ty, hw * 0.55, s.rad([(0, "#FFB03B", 0.75), (1, "#FF5A1A", 0)])))
        s.add(poly([(cx - hw, by), (cx - tw, ty), (cx - tw * 0.3, ty + 14), (cx + tw * 0.4, ty + 9), (cx + tw, ty),
                    (cx + hw, by)], light(pal["far"], 0.06)))
        s.add(poly([(cx + tw, ty), (cx + hw, by), (cx + hw * 0.3, by)], dark(pal["far"], 0.18), op=0.7))
        s.add(path("M %s %s q -10 %s %s %s" % (f(cx - tw * 0.5), f(ty + 10), f(hh * 0.2), f(-hw * 0.2), f(hh * 0.5)),
                   None, lava, hw * 0.045))
        s.add(path("M %s %s q 14 %s %s %s" % (f(cx + tw * 0.4), f(ty + 10), f(hh * 0.15), f(hw * 0.1), f(hh * 0.36)),
                   None, "#FFC24A", hw * 0.035))
    s.add(rect(0, 398, BW, 114, 0, s.lin([pal["far"], F[0]])))
    save(s, "bg/volcano_far.svg")
    s = Svg(BW, 512)
    pts = jag(rnd, 330, 130, 9)
    for x in spots(rnd, 8, 0.3, 0.7):
        s.add(dead_tree(x, ridge_y(pts, x) + 10, rnd.uniform(70, 120), dark(pal["mid"], 0.25), None, rnd.choice((-1, 1))))
    s.add(ridge(s, pts, 512, pal["mid"], F[1]))
    for i in range(1, len(pts) - 1, 4):
        x, y = pts[i]
        s.add(path("M %s %s q 8 40 -16 80 q -18 30 4 %s" % (f(x), f(y + 6), f(500 - y)), None, "#C2401A", 13))
        s.add(path("M %s %s q 8 40 -16 80 q -18 30 4 %s" % (f(x), f(y + 6), f(500 - y)), None, lava, 6))
    save(s, "bg/volcano_mid.svg")
    s = Svg(BW, 400)
    pts = jag(rnd, 250, 90, 16)
    s.add(ridge(s, pts, 400, pal["near"], F[2]))
    for i in range(34):
        x, y = rnd.uniform(20, BW - 20), rnd.uniform(150, 390)
        s.add(circle(x, y, rnd.uniform(2.5, 5), rnd.choice(["#FFB03B", "#FF7A1A", "#FFE066"]), op=rnd.uniform(0.4, 0.9)))
    save(s, "bg/volcano_near.svg")

    # ---- sakura: snow-capped mountain, blossom trees, gates
    pal = themes["sakura"]
    F = pal["fills"]
    s = Svg(BW, 512)
    cx, top = 1320, 70
    mc = light(pal["far"], 0.12)
    s.add(path("M %s 420 Q %s 250 %s %s L %s %s Q %s 250 %s 420 Z" % (
        f(cx - 560), f(cx - 220), f(cx - 60), f(top), f(cx + 60), f(top), f(cx + 220), f(cx + 560)), mc))
    s.add(path("M %s %s L %s %s L %s %s L %s %s L %s %s L %s %s L %s %s L %s %s Z" % (
        f(cx - 60), f(top), f(cx + 60), f(top), f(cx + 128), f(top + 96), f(cx + 78), f(top + 76), f(cx + 30), f(top + 112),
        f(cx - 12), f(top + 78), f(cx - 70), f(top + 110), f(cx - 122), f(top + 90)), WHITE))
    p = profile(330, [(40, 2, 2.6), (16, 5, 0.9)])
    s.add(hill(s, p, 512, pal["far"], F[0]))
    save(s, "bg/sakura_far.svg")
    s = Svg(BW, 512)
    p = profile(280, [(46, 3, 1.1), (16, 7, 2.9)])
    for x in spots(rnd, 3, 0.3, 0.7):
        s.add(torii(x, prof_y(p, x) + 16, 110, "#E8644A"))
    for x in spots(rnd, 14, 0.15, 0.85):
        s.add(round_tree(x, prof_y(p, x) + 12, rnd.uniform(32, 54), rnd.choice(["#FF9EC4", "#FFB8D6", "#F986B4"]), "#8A5A66"))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    save(s, "bg/sakura_mid.svg")
    s = Svg(BW, 400)
    p = profile(206, [(34, 4, 0.5), (12, 9, 1.9)])
    for x in spots(rnd, 16, 0.1, 0.9):
        y = prof_y(p, x) + 10
        r = rnd.uniform(22, 36)
        s.add(blob([(x - r * 0.8, y, r * 0.7), (x, y - r * 0.4, r), (x + r * 0.9, y, r * 0.75)],
                   rnd.choice(["#F58FB8", "#FFA6CA", "#EE7FAE"])))
    s.add(hill(s, p, 400, pal["near"], F[2]))
    for i in range(40):
        x, y = rnd.uniform(10, BW - 10), rnd.uniform(240, 396)
        s.add(ellipse(x, y, 7, 4, rnd.choice([WHITE, "#FF8FBE"]), op=0.7, rot=rnd.uniform(0, 180)))
    save(s, "bg/sakura_near.svg")

    # ---- deepsea: dark rock, glowing plants
    pal = themes["deepsea"]
    F = pal["fills"]
    glows = ["#5FF2E8", "#FF6FD8", "#B8FF6A"]
    s = Svg(BW, 512)
    p = profile(370, [(36, 2, 1.7), (16, 5, 0.3)])
    for x in spots(rnd, 6, 0.3, 0.7):
        s.add(circle(x, rnd.uniform(120, 260), rnd.uniform(90, 150), s.rad([(0, "#2F7FD0", 0.28), (1, "#2F7FD0", 0)])))
    for x in spots(rnd, 10, 0.25, 0.75):
        s.add(stalagmite(x, 400, rnd.uniform(150, 330), rnd.uniform(100, 170), light(pal["far"], 0.04)))
    s.add(hill(s, p, 512, pal["far"], F[0]))
    for i in range(46):
        x, y = rnd.uniform(10, BW - 10), rnd.uniform(20, 500)
        s.add(circle(x, y, rnd.uniform(1.5, 3.5), rnd.choice(glows), op=rnd.uniform(0.3, 0.8)))
    save(s, "bg/deepsea_far.svg")
    s = Svg(BW, 512)
    p = profile(320, [(38, 3, 0.9), (14, 7, 2.2)])
    stalk = light(pal["mid"], 0.14)
    for i, x in enumerate(spots(rnd, 17, 0.2, 0.8)):
        y = prof_y(p, x) + 14
        hh = rnd.uniform(80, 210)
        col = glows[i % 3]
        sway = rnd.choice((-1, 1))
        s.add(weed(x, y, hh, stalk, 9, sway))
        s.add(glow_dot(s, x + 15 * sway, y - hh - 6, rnd.uniform(9, 14), col, light(col, 0.6), 3.4, 0.55))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    save(s, "bg/deepsea_mid.svg")
    s = Svg(BW, 400)
    p = profile(230, [(28, 3, 2.4), (12, 8, 0.6)])
    for x in spots(rnd, 10, 0.2, 0.8):
        y = prof_y(p, x) + 10
        s.add(coral_sil(x, y, rnd.uniform(50, 90), light(pal["near"], 0.1)))
    s.add(hill(s, p, 400, pal["near"], F[2]))
    for x in spots(rnd, 30, 0.1, 0.9):
        y = prof_y(p, x) + rnd.uniform(-60, 120)
        s.add(glow_dot(s, x, y, rnd.uniform(2.5, 5), rnd.choice(glows), WHITE, 3.0, 0.45))
    save(s, "bg/deepsea_near.svg")

    # ---- storm: thunder clouds, bolts, jagged peaks
    pal = themes["storm"]
    F = pal["fills"]
    s = Svg(BW, 512)
    for cx in spots(rnd, 4, 0.35, 0.65):
        cy = rnd.uniform(70, 110)
        bx = cx + rnd.uniform(-60, 60)
        s.add(poly([(bx, cy + 30), (bx + 30, cy + 30), (bx + 6, cy + 110), (bx + 34, cy + 110), (bx - 24, cy + 230),
                    (bx - 6, cy + 136), (bx - 30, cy + 136)], "#FFF2A0", op=0.9))
        s.add(blob([(cx - 130, cy + 14, 46), (cx - 70, cy - 10, 62), (cx, cy - 22, 72), (cx + 76, cy - 6, 60),
                    (cx + 136, cy + 16, 44)], "#45425E"))
        s.add(blob([(cx - 70, cy - 22, 44), (cx, cy - 36, 52), (cx + 70, cy - 20, 42)], "#5A5775"))
    pts = jag(rnd, 400, 250, 7)
    s.add(ridge(s, pts, 512, pal["far"], F[0]))
    for i in range(1, len(pts) - 1, 2):
        x, y = pts[i]
        s.add(poly([(x, y), (x + 34, y + 50), (x + 12, y + 40), (x, y + 60), (x - 16, y + 38), (x - 34, y + 50)],
                   "#DAD6EA", op=0.9))
    save(s, "bg/storm_far.svg")
    s = Svg(BW, 512)
    pts = jag(rnd, 360, 150, 10)
    for x in spots(rnd, 14, 0.2, 0.8):
        s.add(pine(x, ridge_y(pts, x) + 16, rnd.uniform(80, 140), rnd.uniform(50, 70), dark(pal["mid"], 0.22)))
    s.add(ridge(s, pts, 512, pal["mid"], F[1]))
    save(s, "bg/storm_mid.svg")
    s = Svg(BW, 400)
    pts = jag(rnd, 250, 80, 15)
    for x in spots(rnd, 14, 0.2, 0.8):
        y = ridge_y(pts, x) + 8
        for dx, tx, hh in ((-8, -22, 30), (-2, -4, 42), (5, 14, 36)):
            s.add(path("M %s %s Q %s %s %s %s" % (f(x + dx), f(y), f(x + dx), f(y - hh * 0.6), f(x + tx), f(y - hh)),
                       None, "#B89A52", 5))
    s.add(ridge(s, pts, 400, pal["near"], F[2]))
    save(s, "bg/storm_near.svg")

    # ---- temple: stepped pyramids, columns, ruined walls
    pal = themes["temple"]
    F = pal["fills"]
    s = Svg(BW, 512)
    for cx, hw, hh in ((330, 250, 230), (760, 150, 130), (1330, 300, 280), (1800, 170, 150)):
        s.add(ziggurat(cx, 404, hw, hh, light(pal["far"], 0.1), 5 if hw > 200 else 4))
    s.add(rect(0, 400, BW, 112, 0, s.lin([pal["far"], F[0]])))
    save(s, "bg/temple_far.svg")
    s = Svg(BW, 512)
    p = profile(330, [(26, 2, 0.7), (10, 5, 2.1)])
    cc = light(pal["mid"], 0.16)
    for i, x in enumerate(spots(rnd, 11, 0.3, 0.7)):
        y = prof_y(p, x) + 14
        if i % 4 == 1:
            hh = rnd.uniform(150, 190)
            s.add(column(x - 46, y, hh, 28, cc))
            s.add(column(x + 46, y, hh, 28, cc))
            s.add(rect(x - 76, y - hh - 34, 152, 30, 0, cc))
            s.add(poly([(x - 84, y - hh - 32), (x, y - hh - 78), (x + 84, y - hh - 32)], cc))
        else:
            s.add(column(x, y, rnd.uniform(90, 200), 30, cc, broken=(i % 2 == 0)))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    save(s, "bg/temple_mid.svg")
    s = Svg(BW, 400)
    d = "M 0 400 L 0 260"
    x = 0
    y = 260
    while x < BW:
        w = rnd.choice((64, 64, 96, 128))
        if x + w >= BW:
            w = BW - x
            ny = 260
        else:
            ny = 260 - rnd.choice((0, 24, 48, 72, 24))
        d += " L %s %s L %s %s" % (f(x), f(ny), f(x + w), f(ny))
        if ny < 250 and w >= 96:
            s.add(path("M %s %s q 10 30 -6 62" % (f(x + w * 0.5), f(ny - 2)), None, "#5E9A4A", 6))
        x += w
        y = ny
    d += " L %s 260 L %s 400 Z" % (f(BW), f(BW))
    s.body.insert(0, path(d, s.lin([pal["near"], F[2]])))
    for x in spots(rnd, 12, 0.2, 0.8):
        s.add(rect(x, rnd.uniform(290, 370), 54, 22, 3, light(pal["near"], 0.12), op=0.5))
    save(s, "bg/temple_near.svg")

    # ---- aurora: ribbons of light over icy peaks
    pal = themes["aurora"]
    F = pal["fills"]
    s = Svg(BW, 512)
    s.add(aurora_band(s, 96, 30, 2, 0.4, 190, "#5FFFB0", 0.75))
    s.add(aurora_band(s, 44, 18, 3, 2.1, 120, "#5FD8FF", 0.55))
    s.add(aurora_band(s, 170, 24, 2, 3.6, 150, "#FF7AE0", 0.5))
    peaks = [(0, 400), (160, 250), (300, 370), (480, 200), (660, 380), (830, 270), (1000, 390), (1190, 220),
             (1370, 380), (1540, 290), (1710, 400), (1880, 240), (2048, 400)]
    s.add(ridge(s, peaks, 512, pal["far"], F[0]))
    for i in range(1, len(peaks) - 1, 2):
        x, y = peaks[i]
        s.add(poly([(x, y), (x + 46, y + 56), (x + 18, y + 44), (x, y + 66), (x - 20, y + 42), (x - 44, y + 54)],
                   "#DFF6FF", op=0.95))
    save(s, "bg/aurora_far.svg")
    s = Svg(BW, 512)
    p = profile(300, [(46, 3, 0.2), (16, 7, 1.4)])
    for x in spots(rnd, 15, 0.15, 0.85):
        s.add(pine(x, prof_y(p, x) + 14, rnd.uniform(90, 150), rnd.uniform(60, 84), "#2F5F8A", "#E9F7FF"))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    save(s, "bg/aurora_mid.svg")
    s = Svg(BW, 400)
    p = profile(210, [(32, 4, 1.8), (12, 9, 2.7)])
    for i, x in enumerate(spots(rnd, 12, 0.2, 0.8)):
        y = prof_y(p, x) + 10
        col = ("#8FF0E8", "#C9B8FF", "#9FE0FF")[i % 3]
        s.add(crystal(x - 16, y, rnd.uniform(30, 50), 18, dark(col, 0.1), -20))
        s.add(crystal(x + 4, y, rnd.uniform(50, 80), 22, col, 8))
    s.add(hill(s, p, 400, pal["near"], F[2]))
    save(s, "bg/aurora_near.svg")

    # ---- swamp: drooping trees, dead trunks, reeds and will-o'-the-wisps
    pal = themes["swamp"]
    F = pal["fills"]
    s = Svg(BW, 512)
    p = profile(300, [(30, 2, 2.9), (12, 5, 0.8)])
    tc = light(pal["far"], 0.05)
    for x in spots(rnd, 12, 0.2, 0.8):
        y = prof_y(p, x) + 12
        r = rnd.uniform(46, 70)
        hh = rnd.uniform(130, 200)
        s.add(rect(x - 9, y - hh, 18, hh, 0, tc))
        s.add(blob([(x, y - hh, r), (x - r * 0.9, y - hh + r * 0.3, r * 0.6), (x + r * 0.9, y - hh + r * 0.3, r * 0.6)], tc))
        for k in range(5):
            vx = x - r * 1.2 + k * r * 0.6
            s.add(line([(vx, y - hh + r * 0.5), (vx, y - hh + r * 0.5 + rnd.uniform(40, 90))], tc, 6))
    s.add(hill(s, p, 512, pal["far"], F[0]))
    save(s, "bg/swamp_far.svg")
    s = Svg(BW, 512)
    p = profile(320, [(26, 3, 0.4), (12, 7, 1.9)])
    for x in spots(rnd, 9, 0.25, 0.75):
        s.add(dead_tree(x, prof_y(p, x) + 14, rnd.uniform(140, 230), pal["mid"], None, rnd.choice((-1, 1))))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    for x in spots(rnd, 16, 0.1, 0.9):
        s.add(glow_dot(s, x, rnd.uniform(180, 470), rnd.uniform(4, 7), "#D8FF6A", "#F4FFC0", 4.0, 0.5))
    save(s, "bg/swamp_mid.svg")
    s = Svg(BW, 400)
    p = profile(236, [(18, 3, 1.2), (8, 8, 0.1)])
    rc = light(pal["near"], 0.1)
    for x in spots(rnd, 22, 0.1, 0.9):
        y = prof_y(p, x) + 10
        hh = rnd.uniform(60, 120)
        lean = rnd.uniform(-10, 10)
        s.add(line([(x, y), (x + lean, y - hh)], rc, 5))
        s.add(ellipse(x + lean * 0.86, y - hh * 0.86, 7, 18, "#5A4630", rot=math.degrees(math.atan2(lean, hh))))
        s.add(path("M %s %s q %s %s %s %s" % (f(x + 6), f(y), f(10), f(-hh * 0.4), f(26), f(-hh * 0.55)), None, rc, 5))
    s.add(hill(s, p, 400, pal["near"], F[2]))
    for x in spots(rnd, 10, 0.15, 0.85):
        y = prof_y(p, x) + rnd.uniform(50, 140)
        s.add(ellipse(x, y, 34, 11, "#3F7A3A", op=0.8))
        s.add(poly([(x, y), (x + 34, y - 6), (x + 34, y + 6)], F[2], op=0.9))
    save(s, "bg/swamp_near.svg")

    # ---- castle: great hall wall, pillars with banners, battlements
    pal = themes["castle"]
    F = pal["fills"]
    s = Svg(BW, 512)
    d = "M 0 512 L 0 150"
    for x in range(0, BW, 128):
        d += " L %d 118 L %d 118 L %d 150 L %d 150" % (x, x + 64, x + 64, x + 128)
    d += " L %d 512 Z" % BW
    s.add(path(d, s.lin([light(pal["far"], 0.05), F[0]])))
    for y in range(190, 512, 64):
        s.add(line([(0, y), (BW, y)], dark(pal["far"], 0.2), 3, op=0.5))
    for i, x in enumerate(spots(rnd, 8, 0.4, 0.6)):
        w, hh, y = 44, 110, 380
        s.add(circle(x, y - 80, 150, s.rad([(0, "#FF8A2A", 0.3), (1, "#FF8A2A", 0)])))
        s.add(path("M %s %s L %s %s A %s %s 0 0 1 %s %s L %s %s Z" % (
            f(x - w), f(y), f(x - w), f(y - hh), f(w), f(w), f(x + w), f(y - hh), f(x + w), f(y)),
            s.lin(["#FFD27A", "#F2622A"]), dark(pal["far"], 0.35), 8))
        s.add(line([(x, y - hh - w), (x, y)], dark(pal["far"], 0.35), 6))
        s.add(line([(x - w, y - hh * 0.5), (x + w, y - hh * 0.5)], dark(pal["far"], 0.35), 6))
    save(s, "bg/castle_far.svg")
    s = Svg(BW, 512)
    s.add(rect(0, 400, BW, 112, 0, s.lin([pal["mid"], F[1]])))
    for i, x in enumerate(spots(rnd, 8, 0.35, 0.65)):
        hh = 300
        s.add(rect(x - 30, 410 - hh, 60, hh, 0, pal["mid"]))
        s.add(rect(x + 8, 410 - hh, 22, hh, 0, dark(pal["mid"], 0.2), op=0.7))
        s.add(rect(x - 44, 410 - hh - 22, 88, 26, 4, light(pal["mid"], 0.08)))
        s.add(rect(x - 42, 384, 84, 26, 4, light(pal["mid"], 0.08)))
        bx = x + 96
        bc = ("#B8322E", "#8A2A4A")[i % 2]
        s.add(line([(bx - 44, 150), (bx + 44, 150)], "#C9A23F", 7))
        s.add(poly([(bx - 36, 152), (bx + 36, 152), (bx + 36, 300), (bx, 268), (bx - 36, 300)], bc))
        s.add(poly(star_points(bx, 206, 17, 8), "#FFD23F", op=0.9))
        tx = x - 78
        s.add(circle(tx, 262, 60, s.rad([(0, "#FFB03B", 0.5), (1, "#FFB03B", 0)])))
        s.add(rect(tx - 5, 276, 10, 44, 3, "#1A1C2A"))
        s.add(path("M %s 280 q -18 -26 0 -52 q 18 26 0 52 Z" % f(tx), "#FF8A2A"))
        s.add(path("M %s 280 q -9 -14 0 -30 q 9 16 0 30 Z" % f(tx), "#FFE066"))
    save(s, "bg/castle_mid.svg")
    s = Svg(BW, 400)
    for x in spots(rnd, 10, 0.2, 0.8):
        s.add(circle(x, 330, rnd.uniform(110, 170), s.rad([(0, "#FF5A2A", 0.42), (1, "#FF5A2A", 0)])))
    d = "M 0 400 L 0 262"
    for x in range(0, BW, 96):
        d += " L %d 236 L %d 236 L %d 262 L %d 262" % (x, x + 48, x + 48, x + 96)
    d += " L %d 262 L %d 400 Z" % (BW, BW)
    s.add(path(d, s.lin([pal["near"], F[2]])))
    for y in (300, 350):
        s.add(line([(0, y), (BW, y)], light(pal["near"], 0.1), 3, op=0.5))
    save(s, "bg/castle_near.svg")

    # ---- rainbow: cloud kingdom with pastel towers and rainbows
    pal = themes["rainbow"]
    F = pal["fills"]
    pastel = ["#FFB3D9", "#FFE08A", "#A8F0C6", "#A0D8FF", "#C9B0FF"]
    s = Svg(BW, 512)
    for cx, r0 in ((560, 300), (1560, 240)):
        for i, c in enumerate(["#FF9FB8", "#FFC78A", "#FFF09A", "#A8F0B0", "#9FD0FF", "#C4A8FF"]):
            r = r0 - i * 17
            s.add(path("M %s 400 A %s %s 0 0 1 %s 400" % (f(cx - r), f(r), f(r), f(cx + r)), None, c, 17.5, op=0.75,
                       extra='stroke-linecap="butt"'))
    for i, x in enumerate(spots(rnd, 7, 0.3, 0.7)):
        s.add(tower(x, 380, rnd.uniform(40, 58), rnd.uniform(90, 190), "#F7F0FF", pastel[i % 5], "#C9B0FF"))
    s.add(cloud_row(rnd, 380, 18, 56, 92, pal["far"]))
    s.add(rect(0, 380, BW, 132, 0, s.lin([pal["far"], F[0]])))
    save(s, "bg/rainbow_far.svg")
    s = Svg(BW, 512)
    for i, x in enumerate(spots(rnd, 8, 0.3, 0.7)):
        w, hh = rnd.uniform(46, 64), rnd.uniform(110, 210)
        s.add(tower(x, 330, w, hh, WHITE, pastel[(i * 2 + 1) % 5], "#FFB3D9"))
        s.add(line([(x, 330 - hh - w * 1.3), (x, 330 - hh - w * 1.3 - 30)], "#B79CE8", 3))
        s.add(poly([(x, 330 - hh - w * 1.3 - 30), (x + 24, 330 - hh - w * 1.3 - 22), (x, 330 - hh - w * 1.3 - 14)],
                   pastel[(i * 2 + 3) % 5]))
    s.add(cloud_row(rnd, 330, 20, 50, 82, pal["mid"]))
    s.add(rect(0, 330, BW, 182, 0, s.lin([pal["mid"], F[1]])))
    for x in spots(rnd, 14, 0.1, 0.9):
        s.add(poly(star_points(x, rnd.uniform(340, 490), rnd.uniform(9, 15), 5), "#FFF3A8", op=0.9))
    save(s, "bg/rainbow_mid.svg")
    s = Svg(BW, 400)
    s.add(cloud_row(rnd, 252, 24, 44, 70, WHITE))
    s.add(cloud_row(rnd, 270, 19, 50, 76, pal["near"]))
    s.add(rect(0, 270, BW, 130, 0, s.lin([pal["near"], F[2]])))
    save(s, "bg/rainbow_near.svg")

    # ---- space: stars, planets, a moonscape with domes
    pal = themes["space"]
    F = pal["fills"]
    s = Svg(BW, 512)
    for x, y, r, c in ((300, 236, 230, "#C040D0"), (1050, 262, 250, "#4060E0"), (1700, 260, 220, "#D0407A")):
        s.add(circle(x, y, r, s.rad([(0, c, 0.34), (1, c, 0)])))
    for i in range(150):
        x, y = rnd.uniform(6, BW - 6), rnd.uniform(6, 410)
        r = rnd.uniform(0.9, 2.6)
        s.add(circle(x, y, r, rnd.choice([WHITE, WHITE, "#FFF2B8", "#BFE9FF"]), op=rnd.uniform(0.45, 1.0)))
    for x in spots(rnd, 7, 0.2, 0.8):
        s.add(poly(star_points(x, rnd.uniform(30, 300), rnd.uniform(8, 13), 2.5, 4), WHITE, op=0.9))
    s.add(planet(s, 560, 190, 104, "#FFB37A", "#D9507A", ring="#FFE3B0"))
    s.add(planet(s, 1420, 120, 50, "#7DE8D8", "#3F7FD0"))
    s.add(planet(s, 1840, 250, 34, "#D9B8FF", "#7A5FD0"))
    s.add(planet(s, 1010, 300, 22, "#FFE27A", "#F28A4A"))
    p = profile(420, [(26, 2, 1.0), (12, 6, 2.4)])
    s.add(hill(s, p, 512, pal["far"], F[0]))
    save(s, "bg/space_far.svg")
    s = Svg(BW, 512)
    p = profile(320, [(50, 3, 2.7), (22, 7, 0.4)])
    for i, x in enumerate(spots(rnd, 5, 0.3, 0.7)):
        y = prof_y(p, x) + 16
        r = rnd.uniform(40, 60)
        dc = light(pal["mid"], 0.14)
        s.add(path("M %s %s a %s %s 0 0 1 %s 0 Z" % (f(x - r), f(y), f(r), f(r), f(r * 2)), dc))
        for k in (-1, 0, 1):
            s.add(circle(x + k * r * 0.48, y - r * 0.38, r * 0.13, "#7DEBFF", op=0.9))
        s.add(line([(x + r * 0.5, y - r * 0.8), (x + r * 0.5, y - r * 1.9)], dc, 5))
        s.add(glow_dot(s, x + r * 0.5, y - r * 1.9, 5, "#FF7AC8", "#FFD0EC", 3.5, 0.6))
    s.add(hill(s, p, 512, pal["mid"], F[1]))
    for x in spots(rnd, 16, 0.1, 0.9):
        y = prof_y(p, x) + rnd.uniform(40, 170)
        rx = rnd.uniform(18, 40)
        s.add(ellipse(x, y, rx, rx * 0.36, dark(pal["mid"], 0.22), op=0.9))
        s.add(path("M %s %s a %s %s 0 0 0 %s 0" % (f(x - rx), f(y), f(rx), f(rx * 0.36), f(rx * 2)),
                   None, light(pal["mid"], 0.16), 3, op=0.9))
    save(s, "bg/space_mid.svg")
    s = Svg(BW, 400)
    pts = jag(rnd, 256, 86, 15)
    for i, x in enumerate(spots(rnd, 9, 0.3, 0.7)):
        col = ("#7DEBFF", "#FF8AD8", "#B8A0FF")[i % 3]
        y = ridge_y(pts, x) + 8
        s.add(circle(x, y - 20, 50, s.rad([(0, col, 0.4), (1, col, 0)])))
        s.add(crystal(x, y, rnd.uniform(36, 60), 20, col, rnd.uniform(-22, 22)))
    s.add(ridge(s, pts, 400, pal["near"], F[2]))
    save(s, "bg/space_near.svg")


# ------------------------------------------------------------ decorations ----
flower, tuft, mushroom = A2.flower, A2.tuft, A2.mushroom


def stroke2(d, c, w, o=None, ow=4.5):
    """A fat line with an outline (drawn as two strokes)."""
    return [path(d, None, o or dark(c, 0.45), w + ow * 2), path(d, None, c, w)]


def flame_d(cx, base, w, h):
    return ("M %s %s C %s %s %s %s %s %s C %s %s %s %s %s %s C %s %s %s %s %s %s C %s %s %s %s %s %s Z" % (
        f(cx), f(base),
        f(cx - w * 0.62), f(base), f(cx - w * 0.6), f(base - h * 0.45), f(cx - w * 0.18), f(base - h * 0.62),
        f(cx - w * 0.2), f(base - h * 0.8), f(cx - w * 0.02), f(base - h * 0.92), f(cx + w * 0.08), f(base - h),
        f(cx + w * 0.12), f(base - h * 0.78), f(cx + w * 0.6), f(base - h * 0.5), f(cx + w * 0.5), f(base - h * 0.22),
        f(cx + w * 0.45), f(base - h * 0.06), f(cx + w * 0.3), f(base), f(cx), f(base)))


def flame(cx, base, w, h, sw=4, outer="#FF8A2A", inner="#FFE066", o="#B3261E"):
    return [path(flame_d(cx, base, w, h), outer, o, sw),
            path(flame_d(cx + w * 0.02, base - h * 0.04, w * 0.52, h * 0.55), inner)]


def gem(x, y, h, w, c, tilt=0, sw=4):
    """Outlined crystal standing on (x, y).
    Note for gradient fills in general: ThorVG sizes a gradient from a path's anchor points only, so a
    curved shape whose anchors all share one x (or y) gets a zero-size gradient and is not drawn."""
    o = dark(c, 0.5)
    pts = [(x - w / 2, y), (x - w / 2, y - h * 0.66), (x, y - h), (x + w / 2, y - h * 0.66), (x + w / 2, y)]
    out = [poly(pts, c, o, sw),
           poly([(x - w / 2, y), (x - w / 2, y - h * 0.66), (x, y - h), (x - w * 0.06, y)], light(c, 0.42)),
           poly([(x + w * 0.2, y), (x + w * 0.2, y - h * 0.7), (x + w / 2, y - h * 0.66), (x + w / 2, y)], dark(c, 0.14)),
           poly(pts, None, o, sw),
           line([(x - w * 0.24, y - h * 0.58), (x - w * 0.24, y - h * 0.2)], WHITE, max(2.0, w * 0.09), op=0.8)]
    if tilt:
        return [group(out, transform="rotate(%s %s %s)" % (f(tilt), f(x), f(y)))]
    return out


def rock(s, x, y, w, h, c, sw=4.5):
    d = "M %s %s L %s %s L %s %s L %s %s L %s %s L %s %s Z" % (
        f(x - w / 2), f(y), f(x - w * 0.42), f(y - h * 0.58), f(x - w * 0.12), f(y - h), f(x + w * 0.24), f(y - h * 0.9),
        f(x + w * 0.46), f(y - h * 0.45), f(x + w / 2), f(y))
    return [path(d, s.lin([light(c, 0.2), c, dark(c, 0.12)]), dark(c, 0.5), sw),
            path("M %s %s L %s %s L %s %s" % (f(x - w * 0.34), f(y - h * 0.56), f(x - w * 0.1), f(y - h * 0.86),
                                              f(x + w * 0.16), f(y - h * 0.78)), None, light(c, 0.5), sw * 0.9, op=0.8)]


def shell(s, cx, base, w, c):
    """Scallop shell sitting on (cx, base)."""
    h = w * 0.8
    d = "M %s %s C %s %s %s %s %s %s C %s %s %s %s %s %s Z" % (
        f(cx - w * 0.16), f(base), f(cx - w * 0.72), f(base - h * 0.3), f(cx - w * 0.5), f(base - h * 1.05), f(cx), f(base - h),
        f(cx + w * 0.5), f(base - h * 1.05), f(cx + w * 0.72), f(base - h * 0.3), f(cx + w * 0.16), f(base))
    out = [path(d, s.lin([light(c, 0.45), c]), dark(c, 0.45), 4)]
    for a in (-52, -27, 0, 27, 52):
        ar = math.radians(a - 90)
        out.append(line([(cx + math.cos(ar) * h * 0.2, base - h * 0.08 + math.sin(ar) * h * 0.1),
                         (cx + math.cos(ar) * h * 0.78, base - h * 0.1 + math.sin(ar) * h * 0.78)], dark(c, 0.3), 3, op=0.7))
    out.append(rect(cx - w * 0.2, base - 9, w * 0.4, 9, 4, c, dark(c, 0.45), 3.5))
    return out


def starfish(cx, cy, r, c, rot=-90):
    pts = star_points(cx, cy, r, r * 0.5, 5, rot)
    out = [poly(pts, dark(c, 0.42), dark(c, 0.42), r * 0.6), poly(pts, c, c, r * 0.28)]
    for i in range(5):
        a = math.radians(rot + i * 72)
        out.append(circle(cx + math.cos(a) * r * 0.55, cy + math.sin(a) * r * 0.55, r * 0.07, light(c, 0.55)))
    out.append(circle(cx, cy, r * 0.1, light(c, 0.55)))
    return out


def kelp(x, y, h, c, w=14, sway=1, o=None):
    seg, a = h / 3.0, 16 * sway
    d = "M %s %s q %s %s 0 %s q %s %s 0 %s q %s %s 0 %s" % (
        f(x), f(y), f(a), f(-seg / 2), f(-seg), f(-a), f(-seg / 2), f(-seg), f(a), f(-seg / 2), f(-seg))
    return stroke2(d, c, w, o, 4) + [path(d, None, light(c, 0.35), w * 0.22, op=0.7)]


def coral(x, y, h, c, w=None):
    w = w or h * 0.13
    d = ("M %s %s L %s %s M %s %s Q %s %s %s %s M %s %s Q %s %s %s %s M %s %s L %s %s M %s %s Q %s %s %s %s" % (
        f(x), f(y), f(x), f(y - h * 0.55),
        f(x), f(y - h * 0.26), f(x - h * 0.3), f(y - h * 0.3), f(x - h * 0.32), f(y - h * 0.72),
        f(x), f(y - h * 0.42), f(x + h * 0.28), f(y - h * 0.46), f(x + h * 0.3), f(y - h * 0.9),
        f(x), f(y - h * 0.55), f(x - h * 0.04), f(y - h * 0.97),
        f(x - h * 0.31), f(y - h * 0.5), f(x - h * 0.46), f(y - h * 0.52), f(x - h * 0.5), f(y - h * 0.8)))
    out = stroke2(d, c, w, None, 4)
    for tx, ty in ((-0.32, 0.72), (0.3, 0.9), (-0.04, 0.97), (-0.5, 0.8)):
        out.append(circle(x + tx * h, y - ty * h, w * 0.3, light(c, 0.5)))
    return out


def tubes(s, cx, base, c, n=3, hole="#5E2A4A"):
    out = []
    for i, (dx, hh, w) in enumerate(((-26, 52, 24), (2, 78, 28), (30, 44, 22))[:n]):
        x = cx + dx
        out.append(rect(x - w / 2, base - hh, w, hh + 6, w * 0.3, s.lin([light(c, 0.3), c], 0, 0, 1, 0), dark(c, 0.45), 4))
        out.append(ellipse(x, base - hh + 2, w * 0.5, w * 0.24, light(c, 0.3), dark(c, 0.45), 3.5))
        out.append(ellipse(x, base - hh + 2, w * 0.3, w * 0.12, hole))
    return out


def anemone(s, cx, base, w, c, tip):
    out = []
    n = 7
    for i in range(n):
        t = i / float(n - 1) - 0.5
        ex, ey = cx + t * w * 1.25, base - w * 0.95 + abs(t) * w * 0.55
        d = "M %s %s Q %s %s %s %s" % (f(cx + t * w * 0.6), f(base - w * 0.3), f(cx + t * w * 0.7), f(base - w * 0.7), f(ex), f(ey))
        out += stroke2(d, c, w * 0.11, None, 3)
        out.append(circle(ex, ey, w * 0.075, tip, dark(c, 0.45), 2.5))
    out.append(path("M %s %s a %s %s 0 0 1 %s 0 Z" % (f(cx - w * 0.42), f(base), f(w * 0.42), f(w * 0.4), f(w * 0.84)),
                    s.lin([light(c, 0.2), dark(c, 0.1)]), dark(c, 0.45), 4))
    return out


def recolor_set(base_theme, theme, names, fn):
    for src, dst in names:
        recolor_file("deco/%s_%s.svg" % (base_theme, src), "deco/%s_%s.svg" % (theme, dst), fn)


def gen_deco(themes):
    # ---------------- beach
    recolor_set("desert", "beach", [("b0", "b0")], hue_map([(80, 160, 150, 0.95, 1.08), (15, 45, 32, 0.8, 1.08)]))
    s = Svg(250, 330)
    s.add(line([(132, 330), (118, 96)], "#8A6A4A", 15), line([(132, 330), (118, 96)], "#F4E6CF", 8))
    dome = "M 10 150 C 14 60 70 22 124 22 C 178 22 236 60 240 150 Q 211 128 182 150 Q 153 128 124 150 Q 95 128 66 150 Q 38 128 10 150 Z"
    cp = s.clip(path(dome))
    gores = [path(dome, "#FFFFFF")]
    for x0, x1 in ((10, 66), (124, 182)):
        gores.append(path("M 124 14 L %d 160 L %d 160 Z" % (x0, x1), "#FF7A6B"))
    gores.append(path("M 124 14 L 182 160 L 240 160 Z", "#FFD24A"))
    gores.append(path("M 124 14 L 66 160 L 124 160 Z", "#4FD6C8"))
    gores.append(ellipse(86, 62, 26, 13, WHITE, op=0.35, rot=-30))
    s.add(group(gores, extra=cp))
    s.add(path(dome, None, "#8A4A3A", 5))
    s.add(circle(124, 20, 9, "#FFD24A", "#8A4A3A", 4))
    save(s, "deco/beach_b1.svg")
    s = Svg(84, 76)
    s.add(starfish(42, 42, 27, "#FF8A6B"))
    save(s, "deco/beach_s0.svg")
    s = Svg(84, 70)
    s.add(shell(s, 42, 68, 70, "#FFB3C7"))
    save(s, "deco/beach_s1.svg")
    s = Svg(120, 104)
    sand, so = "#E3B25E", "#8A6030"
    s.add(path("M 6 102 Q 60 78 114 102 Z", light(sand, 0.2), so, 4))
    for x, w, top in ((18, 26, 46), (76, 26, 46), (40, 40, 26)):
        s.add(path("M %d 98 L %d %d h %s v -10 h %s v 10 h %s v -10 h %s v 10 h %s v -10 h %s L %d 98 Z" % (
            x, x, top + 10, f(w * 0.2), f(w * 0.2), f(w * 0.2), f(w * 0.2), f(w * 0.2), f(w * 0.2), x + w),
            s.lin([light(sand, 0.25), sand]), so, 4))
    s.add(path("M 52 98 v -18 a 8 8 0 0 1 16 0 v 18 Z", "#8A6030"))
    s.add(line([(60, 26), (60, 4)], so, 3.5), poly([(60, 4), (80, 10), (60, 17)], "#FF6B6B", "#A8272E", 2.5))
    save(s, "deco/beach_s2.svg")
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#9CCB6A", "#C2DD7A", "#7FB85A"]))
    save(s, "deco/beach_s3.svg")

    # ---------------- jungle
    recolor_set("night", "jungle", [("b0", "b0")],
                hue_map([(225, 290, 26, 0.95, 0.95), (165, 205, 138, 1.0, 0.95), (40, 60, 12, 1.3, 1.0)]))
    s = Svg(250, 300)
    lg = "#2FA85A"
    for a, ln, c in ((-160, 150, dark(lg, 0.12)), (-20, 150, dark(lg, 0.12)), (-128, 200, lg), (-52, 200, lg),
                     (-90, 250, light(lg, 0.12))):
        ar = math.radians(a)
        ex, ey = 125 + math.cos(ar) * ln * 0.62 + 4, 298 + math.sin(ar) * ln   # (+4: see note in gem())
        nx, ny = -math.sin(ar) * ln * 0.3, math.cos(ar) * ln * 0.3 * 0.6
        mx, my = (125 + ex) / 2, (298 + ey) / 2 - ln * 0.08
        d = "M 125 298 Q %s %s %s %s Q %s %s 125 298 Z" % (f(mx + nx), f(my + ny), f(ex), f(ey), f(mx - nx), f(my - ny))
        s.add(path(d, s.lin([light(c, 0.18), c]), "#14572E", 4.5))
        s.add(path("M 125 298 Q %s %s %s %s" % (f(mx), f(my), f(ex), f(ey)), None, "#14572E", 3, op=0.55))
        for t in (0.35, 0.55, 0.75):
            px, py = 125 + (ex - 125) * t, 298 + (ey - 298) * t - ln * 0.05
            s.add(line([(px + nx * 0.5, py + ny * 0.5), (px, py), (px - nx * 0.5, py - ny * 0.5)], "#14572E", 2.5, op=0.4))
    save(s, "deco/jungle_b1.svg")
    s = Svg(120, 84)
    s.add(tuft(60, 84, ["#2FA85A", "#57C96E", "#1F8A45"], n=7, hgt=70, spread=30))
    save(s, "deco/jungle_s0.svg")
    s = Svg(84, 110)
    s.add(flower(s, 42, 34, "#FF5A3A", "#FFD23F", stem="#1F8A45", h=110))
    for i in range(5):
        a = math.radians(-90 + i * 72 + 36)
        s.add(circle(42 + math.cos(a) * 21, 34 + math.sin(a) * 21, 5, "#FFB03B", "#B3401E", 2))
    save(s, "deco/jungle_s1.svg")
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#1F9A4A", "#46C068", "#157A38"]))
    save(s, "deco/jungle_s2.svg")
    recolor_set("meadow", "jungle", [("s3", "s3")], hue_map([(90, 150, 150, 1.0, 0.8), (330, 360, 42, 1.0, 1.1)]))

    # ---------------- ocean
    s = Svg(200, 330)
    for x, hh, c, sw, w in ((54, 220, "#1FA890", -1, 16), (150, 250, "#2FBF8A", 1, 16), (100, 310, "#35C7A4", 1, 20),
                            (128, 150, "#57D9A8", -1, 13), (76, 120, "#57D9A8", 1, 13)):
        s.add(kelp(x, 334, hh, c, w, sw, "#0F5F5A"))
    save(s, "deco/ocean_b0.svg")
    s = Svg(240, 300)
    s.add(coral(92, 304, 270, "#FF8FA8", 26))
    s.add(coral(182, 304, 150, "#FFB36B", 17))
    save(s, "deco/ocean_b1.svg")
    s = Svg(100, 96)
    s.add(tubes(s, 48, 92, "#FFC24A"))
    save(s, "deco/ocean_s0.svg")
    s = Svg(84, 70)
    s.add(shell(s, 42, 68, 70, "#C9A8FF"))
    save(s, "deco/ocean_s1.svg")
    s = Svg(90, 110)
    for x, hh, c, sw in ((26, 70, "#2FBF8A", 1), (62, 84, "#1FA890", -1), (44, 104, "#46D3A0", 1)):
        s.add(kelp(x, 114, hh, c, 11, sw * 0.6, "#0F5F5A"))
    save(s, "deco/ocean_s2.svg")
    s = Svg(110, 90)
    s.add(anemone(s, 55, 88, 70, "#B58CFF", "#FFE38A"))
    save(s, "deco/ocean_s3.svg")

    # ---------------- autumn
    recolor_set("meadow", "autumn", [("b0", "b0")], hue_map([(80, 160, 26, 1.15, 1.2)]))
    recolor_set("meadow", "autumn", [("b1", "b1")], hue_map([(80, 160, 6, 1.1, 1.18)]))
    recolor_set("meadow", "autumn", [("s3", "s3")], hue_map([(80, 160, 40, 1.1, 1.2)]))
    s = Svg(110, 92)
    pc, po = "#F58A1F", "#9A4A12"
    s.add(path("M 55 28 Q 52 12 62 6", None, "#5E7A2A", 9), ellipse(74, 14, 13, 7, "#7FB03A", "#3F6A1F", 3, rot=-20))
    for cx, rx in ((27, 21), (83, 21), (41, 22), (69, 22), (55, 20)):
        s.add(ellipse(cx, 58, rx, 31, s.lin([light(pc, 0.25), pc, dark(pc, 0.12)]), po, 4))
    s.add(ellipse(42, 40, 9, 5, WHITE, op=0.4, rot=-25))
    save(s, "deco/autumn_s0.svg")
    s = Svg(130, 66)
    rl = random.Random(81)
    s.add(path("M 8 64 Q 64 0 122 64 Z", "#C9641E", "#7A3A12", 4))
    for i in range(16):
        x = rl.uniform(22, 108)
        y = rl.uniform(64 - 46 * (1 - abs(x - 65) / 60.0) + 6, 60)
        c = rl.choice(["#F2A02E", "#D9442A", "#FFD23F", "#E8622A"])
        s.add(ellipse(x, y, 11, 6, c, dark(c, 0.4), 2.5, rot=rl.uniform(-60, 60)))
    save(s, "deco/autumn_s1.svg")
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#D9A441", "#EBC46A", "#B8842E"]))
    save(s, "deco/autumn_s2.svg")

    # ---------------- cave
    s = Svg(240, 300)
    s.add(circle(120, 170, 120, s.rad([(0, "#5FF2E0", 0.5), (1, "#5FF2E0", 0)])))
    tc = "#3FD8CC"
    s.add(gem(74, 290, 150, 44, dark(tc, 0.1), -18), gem(166, 290, 164, 46, dark(tc, 0.05), 17))
    s.add(gem(120, 292, 270, 66, tc, 2), gem(88, 294, 110, 36, light(tc, 0.15), -10), gem(156, 294, 96, 34, light(tc, 0.1), 12))
    s.add(rock(s, 120, 300, 200, 40, "#6B5A58"))
    save(s, "deco/cave_b0.svg")
    s = Svg(200, 330)
    rc = "#7A6A68"
    s.add(path("M 30 328 Q 82 190 100 14 Q 118 190 170 328 Z", s.lin([light(rc, 0.2), rc, dark(rc, 0.15)], 0, 0, 1, 0), dark(rc, 0.5), 5))
    for y, w in ((110, 20), (180, 42), (250, 66)):
        s.add(path("M %d %d q %d 12 %d 0" % (100 - w, y, w, w * 2), None, dark(rc, 0.3), 3.5, op=0.6))
    s.add(path("M 92 60 Q 84 150 70 230", None, light(rc, 0.45), 5, op=0.6))
    s.add(gem(46, 328, 92, 30, "#B77DFF", -18), gem(160, 328, 74, 28, "#9B6BF0", 20), gem(74, 330, 56, 24, "#D0A8FF", -4))
    save(s, "deco/cave_b1.svg")
    for i, c in enumerate(("#B77DFF", "#3FD8CC")):
        s = Svg(96, 96)
        s.add(circle(48, 62, 46, s.rad([(0, light(c, 0.2), 0.45), (1, c, 0)])))
        s.add(gem(26, 94, 48, 20, dark(c, 0.12), -22), gem(70, 94, 56, 22, dark(c, 0.06), 20), gem(48, 95, 84, 28, c, 3))
        save(s, "deco/cave_s%d.svg" % i)
    s = Svg(124, 70)
    s.add(rock(s, 84, 68, 70, 46, "#6F6470"), rock(s, 40, 68, 66, 60, "#807480"))
    save(s, "deco/cave_s2.svg")
    s = Svg(130, 100)
    s.add(circle(60, 56, 48, s.rad([(0, "#7DFFE0", 0.5), (1, "#7DFFE0", 0)])))
    s.add(mushroom(44, 98, 46, 46, "#4FE8C8"), mushroom(88, 98, 36, 34, "#B79CFF"))
    save(s, "deco/cave_s3.svg")

    # ---------------- volcano
    s = Svg(250, 320)
    tk, to = "#4A3A40", "#1E1418"
    d = ("M 122 320 Q 106 230 128 140 Q 134 100 120 40 M 124 200 Q 80 170 58 110 M 70 140 L 40 132 "
         "M 128 150 Q 170 130 196 70 M 180 104 L 214 110 M 122 96 Q 100 80 92 44")
    s.add(path(d, None, to, 30), path(d, None, tk, 20))
    s.add(path("M 122 320 Q 106 230 128 140", None, to, 40), path("M 122 320 Q 106 230 128 140", None, tk, 30))
    s.add(path("M 114 300 Q 104 240 118 170", None, "#6A565C", 5, op=0.7))
    for x, y in ((120, 36), (58, 106), (38, 130), (196, 66), (216, 110), (92, 40)):
        s.add(circle(x, y, 20, s.rad([(0, "#FF8A2A", 0.6), (1, "#FF8A2A", 0)])), circle(x, y, 6.5, "#FFD23F", "#E0521A", 3))
    save(s, "deco/volcano_b0.svg")
    s = Svg(250, 260)
    rc = "#5A4A50"
    s.add(circle(125, 62, 60, s.rad([(0, "#FFB03B", 0.7), (1, "#FF5A1A", 0)])))
    cone = "M 10 258 L 88 56 L 108 68 L 128 54 L 146 66 L 164 54 L 240 258 Z"
    s.add(path(cone, s.lin([light(rc, 0.12), rc, dark(rc, 0.2)], 0, 0, 1, 0), "#241A1E", 5))
    lava = ("M 88 56 L 108 68 L 128 54 L 146 66 L 164 54 L 172 76 Q 176 120 164 122 Q 154 122 154 96 Q 150 84 140 96 "
            "Q 138 190 126 190 Q 114 190 116 110 Q 110 92 102 104 Q 100 142 90 142 Q 80 142 82 76 Z")
    s.add(path(lava, s.lin(["#FFE066", "#FF7A1A"]), "#B3261E", 4))
    for x, y in ((60, 200), (190, 190), (90, 232), (166, 236)):
        s.add(line([(x - 10, y - 8), (x, y), (x + 12, y - 6)], "#241A1E", 3.5, op=0.6))
    save(s, "deco/volcano_b1.svg")
    s = Svg(120, 76)
    s.add(rock(s, 60, 74, 108, 64, "#5E4E55"))
    s.add(line([(36, 44), (50, 54), (46, 68)], "#FF8A2A", 4), line([(66, 22), (76, 40), (70, 52), (84, 66)], "#FFB03B", 4))
    save(s, "deco/volcano_s0.svg")
    s = Svg(84, 110)
    s.add(circle(42, 60, 42, s.rad([(0, "#FFB03B", 0.5), (1, "#FF7A1A", 0)])))
    s.add(flame(42, 98, 52, 88))
    s.add(path("M 8 108 L 16 90 L 34 96 L 50 90 L 70 96 L 76 108 Z", "#4A3C43", "#241A1E", 4))
    save(s, "deco/volcano_s1.svg")
    s = Svg(104, 96)
    oc = "#3A3048"
    s.add(gem(28, 94, 52, 22, oc, -20), gem(76, 94, 60, 24, oc, 18), gem(52, 95, 88, 28, light(oc, 0.08), -2))
    save(s, "deco/volcano_s2.svg")
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#8A4A3A", "#B8603A", "#5E3A30"]))
    save(s, "deco/volcano_s3.svg")

    # ---------------- sakura
    recolor_set("meadow", "sakura", [("b0", "b0")], hue_map([(80, 160, 338, 0.52, 1.32)]))
    recolor_set("meadow", "sakura", [("b1", "b1")], hue_map([(80, 160, 325, 0.5, 1.3)]))
    s = Svg(72, 96)
    s.add(flower(s, 36, 30, "#FFA6CC", "#FFE27A"))
    save(s, "deco/sakura_s0.svg")
    s = Svg(96, 140)
    st, so = "#B9B4C4", "#5E5870"
    g = s.lin([light(st, 0.2), st, dark(st, 0.12)], 0, 0, 1, 0)
    s.add(circle(48, 62, 46, s.rad([(0, "#FFE38A", 0.5), (1, "#FFE38A", 0)])))
    s.add(rect(26, 124, 44, 14, 4, g, so, 4), rect(40, 84, 16, 44, 3, g, so, 4))
    s.add(rect(26, 48, 44, 40, 5, g, so, 4), rect(36, 56, 24, 24, 4, s.lin(["#FFF6C9", "#FFC94A"]), so, 3))
    s.add(path("M 6 50 Q 30 44 48 22 Q 66 44 90 50 Q 70 56 48 54 Q 26 56 6 50 Z", g, so, 4))
    s.add(circle(48, 16, 8, g, so, 4))
    save(s, "deco/sakura_s1.svg")
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#7CCB5A", "#A8E06A", "#5FB04A"]))
    save(s, "deco/sakura_s2.svg")
    s = Svg(150, 90)
    s.add(blob([(40, 62, 30), (76, 46, 38), (112, 62, 30)], "#FF9EC4", "#C2477A", 4))
    s.add(circle(64, 34, 9, "#FFD0E4", op=0.8))
    for x, y in ((50, 60), (88, 48), (108, 66), (72, 70), (34, 70)):
        for k in range(5):
            a = math.radians(k * 72 - 90)
            s.add(circle(x + math.cos(a) * 5, y + math.sin(a) * 5, 4, WHITE))
        s.add(circle(x, y, 3, "#FFD23F"))
    save(s, "deco/sakura_s3.svg")

    # ---------------- deepsea
    s = Svg(200, 330)
    kc = "#1F6F8A"
    spots_ = []
    for x, hh, c, sw, w in ((54, 220, dark(kc, 0.1), -1, 16), (150, 250, kc, 1, 16), (100, 310, light(kc, 0.08), 1, 20)):
        s.add(kelp(x, 334, hh, c, w, sw, "#06283A"))
        for k in range(1, 4):
            spots_.append((x + (8 if k % 2 else -8) * sw, 334 - hh * k / 3.2))
    for i, (x, y) in enumerate(spots_):
        s.add(glow_dot(s, x, y, 6, ("#5FF2E8", "#B8FF6A", "#FF8AE0")[i % 3], WHITE, 3.4, 0.6))
    save(s, "deco/deepsea_b0.svg")
    s = Svg(230, 320)
    s.add(stroke2("M 110 320 Q 80 220 120 156 Q 150 110 124 84", "#2A7F96", 16, "#06283A"))
    s.add(stroke2("M 108 250 Q 60 230 48 180", "#2A7F96", 11, "#06283A"))
    s.add(stroke2("M 118 190 Q 170 180 184 140", "#2A7F96", 11, "#06283A"))
    for x, y, r, c in ((124, 68, 30, "#5FF2E8"), (48, 168, 20, "#FF8AE0"), (184, 128, 20, "#B8FF6A")):
        s.add(circle(x, y, r * 2.2, s.rad([(0, c, 0.6), (1, c, 0)])))
        s.add(circle(x, y, r, s.rad([(0, WHITE), (1, c)]), dark(c, 0.45), 4))
        s.add(ellipse(x - r * 0.35, y - r * 0.4, r * 0.25, r * 0.14, WHITE, op=0.9, rot=-30))
    save(s, "deco/deepsea_b1.svg")
    s = Svg(120, 96)
    s.add(circle(60, 46, 46, s.rad([(0, "#FF8AE0", 0.45), (1, "#FF8AE0", 0)])))
    s.add(anemone(s, 60, 94, 72, "#D94FC0", "#C9FFF4"))
    save(s, "deco/deepsea_s0.svg")
    s = Svg(120, 92)
    cc, co = "#6C7FE0", "#27306E"
    s.add(circle(60, 50, 44, s.rad([(0, "#C9FFF4", 0.6), (1, "#C9FFF4", 0)])))
    s.add(path("M 12 56 Q 20 8 60 8 Q 100 8 108 56 Q 60 44 12 56 Z", s.lin([light(cc, 0.3), cc]), co, 4))
    for x in (36, 60, 84):
        s.add(line([(x, 14 + abs(x - 60) * 0.25), (x + (x - 60) * 0.35, 46)], co, 3, op=0.5))
    s.add(path("M 12 60 Q 60 48 108 60 Q 104 90 60 90 Q 16 90 12 60 Z", s.lin([cc, dark(cc, 0.2)]), co, 4))
    s.add(circle(60, 58, 13, s.rad([(0, WHITE), (1, "#D9F7FF")]), "#7A9AC8", 3), circle(56, 54, 4, WHITE))
    save(s, "deco/deepsea_s1.svg")
    s = Svg(90, 110)
    for x, hh, c, sw in ((26, 70, "#1F6F8A", 1), (62, 84, "#185A78", -1), (44, 104, "#2A8AA0", 1)):
        s.add(kelp(x, 114, hh, c, 11, sw * 0.6, "#06283A"))
    s.add(glow_dot(s, 46, 12, 5, "#B8FF6A", WHITE, 3.2, 0.6))
    save(s, "deco/deepsea_s2.svg")
    s = Svg(100, 96)
    s.add(circle(50, 48, 46, s.rad([(0, "#5FF2E8", 0.4), (1, "#5FF2E8", 0)])))
    s.add(tubes(s, 48, 92, "#3FA8D8", hole="#C9FFF4"))
    save(s, "deco/deepsea_s3.svg")

    # ---------------- storm
    s = Svg(270, 330)
    tk, to = "#6A5A66", "#2E2630"
    d = ("M 104 330 Q 96 250 124 180 Q 150 120 210 96 M 124 180 Q 170 170 232 180 M 150 132 Q 160 90 206 48 "
         "M 190 104 L 250 110 M 112 220 Q 70 190 60 150")
    s.add(path(d, None, to, 28), path(d, None, tk, 18))
    s.add(path("M 104 330 Q 96 250 124 180", None, to, 40), path("M 104 330 Q 96 250 124 180", None, tk, 30))
    s.add(path("M 96 310 Q 92 250 112 196", None, "#8A7884", 5, op=0.7))
    for x, y, a in ((214, 92, 20), (236, 178, 10), (208, 44, -30), (252, 108, 0), (58, 146, 60)):
        s.add(ellipse(x, y, 13, 7, "#D9B45A", "#7A5A1E", 3, rot=a))
    save(s, "deco/storm_b0.svg")
    recolor_set("snow", "storm", [("b0", "b1")], hue_map([(150, 190, 250, 0.45, 0.72), (15, 45, 300, 0.3, 0.8)]))
    s = Svg(110, 70)
    s.add(rock(s, 55, 68, 100, 62, "#7A7590"))
    save(s, "deco/storm_s0.svg")
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#C9A24A", "#E3C46E", "#A8822E"]))
    save(s, "deco/storm_s1.svg")
    s = Svg(76, 108)
    s.add(path("M 38 108 Q 32 70 38 40", None, "#5E8A4A", 5))
    s.add(path("M 36 86 L 14 70 M 38 74 L 60 58", None, "#5E8A4A", 5))
    for a in range(-150, -20, 20):
        ar = math.radians(a)
        s.add(line([(38, 30), (38 + math.cos(ar) * 26, 30 + math.sin(ar) * 26)], "#A070E0", 5))
    s.add(ellipse(38, 38, 13, 12, "#6FA85A", "#3A5E2E", 3))
    save(s, "deco/storm_s2.svg")
    s = Svg(90, 104)
    for y, w, hh, c in ((84, 76, 34, "#6F6A85"), (56, 58, 28, "#8A85A0"), (32, 42, 24, "#7A7590"), (13, 26, 18, "#9A95B0")):
        s.add(ellipse(45, y, w / 2, hh / 2, s.lin([light(c, 0.25), c]), "#2E2A40", 4))
    save(s, "deco/storm_s3.svg")

    # ---------------- temple
    gold, go = "#E3B84A", "#6E4A14"
    s = Svg(160, 330)
    gcol = s.lin([light(gold, 0.3), gold, dark(gold, 0.18)], 0, 0, 1, 0)
    s.add(rect(44, 58, 72, 250, 0, gcol, go, 5))
    for x in (62, 80, 98):
        s.add(line([(x, 66), (x, 300)], go, 3, op=0.4))
    s.add(rect(26, 300, 108, 28, 5, gcol, go, 5), rect(34, 284, 92, 20, 5, gcol, go, 5))
    s.add(rect(16, 14, 128, 26, 5, gcol, go, 5), rect(30, 38, 100, 22, 5, gcol, go, 5))
    s.add(path("M 44 120 q 30 20 6 50 q -20 30 10 60", None, "#3FA85A", 6), ellipse(60, 150, 9, 5, "#57C96E", "#1F6A35", 2.5, rot=30))
    s.add(ellipse(46, 200, 9, 5, "#57C96E", "#1F6A35", 2.5, rot=-30))
    save(s, "deco/temple_b0.svg")
    s = Svg(250, 250)
    gcol = s.lin([light(gold, 0.3), gold, dark(gold, 0.18)], 0, 0, 1, 0)
    s.add(path("M 44 228 L 44 96 L 62 74 L 78 98 L 96 66 L 116 92 L 116 228 Z", gcol, go, 5))
    for x in (62, 80, 98):
        s.add(line([(x, 112), (x, 222)], go, 3, op=0.4))
    s.add(rect(26, 222, 108, 26, 5, gcol, go, 5))
    s.add(group([rect(140, 190, 96, 58, 6, gcol, go, 5),
                 path("M 170 221 A 18 18 0 0 1 206 221 A 13.5 13.5 0 0 1 179 221 A 9 9 0 0 1 197 221 A 4.5 4.5 0 0 1 188 221",
                      None, go, 4, op=0.7)],
                transform="rotate(-8 188 248)"))
    save(s, "deco/temple_b1.svg")
    recolor_set("desert", "temple", [("s3", "s0")], hue_map([(0, 40, 45, 1.0, 1.15)]))
    s = Svg(100, 84)
    s.add(rect(6, 8, 88, 74, 8, s.lin([light(gold, 0.3), gold]), go, 5))
    s.add(circle(50, 45, 15, None, go, 4, op=0.7))
    for a in range(0, 360, 45):
        ar = math.radians(a)
        s.add(line([(50 + math.cos(ar) * 21, 45 + math.sin(ar) * 21), (50 + math.cos(ar) * 28, 45 + math.sin(ar) * 28)], go, 4, op=0.7))
    save(s, "deco/temple_s1.svg")
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#3FA85A", "#6FD07A", "#2A8A45"]))
    save(s, "deco/temple_s2.svg")
    s = Svg(96, 128)
    s.add(circle(48, 44, 43, s.rad([(0, "#FFB03B", 0.5), (1, "#FF7A1A", 0)])))
    s.add(flame(48, 70, 44, 66))
    s.add(path("M 12 62 L 84 62 Q 80 92 48 92 Q 16 92 12 62 Z", s.lin([light(gold, 0.3), gold]), go, 4.5))
    s.add(rect(42, 90, 12, 24, 0, gold, go, 4), rect(26, 112, 44, 14, 5, gold, go, 4.5))
    save(s, "deco/temple_s3.svg")

    # ---------------- aurora
    fn = hue_map([(150, 190, 208, 0.9, 0.82)])
    recolor_set("snow", "aurora", [("b0", "b0"), ("b1", "b1")], fn)
    s = Svg(110, 104)
    s.add(circle(55, 60, 50, s.rad([(0, "#B9FFE8", 0.45), (1, "#B9FFE8", 0)])))
    s.add(gem(28, 102, 54, 22, "#C9B8FF", -22), gem(82, 102, 62, 24, "#FFB8E8", 20), gem(54, 103, 92, 30, "#9FF0E8", 3))
    save(s, "deco/aurora_s0.svg")
    s = Svg(120, 56)
    s.add(blob([(30, 44, 22), (60, 34, 28), (92, 44, 22)], WHITE, "#8FB8D8", 3))
    s.add(poly(star_points(58, 30, 9, 2.6, 4), "#9FF0E8"), poly(star_points(88, 42, 6, 2, 4), "#FFB8E8"))
    save(s, "deco/aurora_s1.svg")
    s = Svg(140, 96)
    dome = "M 8 94 C 8 40 40 8 70 8 C 100 8 132 40 132 94 Z"
    cp = s.clip(path(dome))
    s.add(path(dome, s.lin([WHITE, "#CFE8F7"])))
    lines_ = [line([(0, y), (140, y)], "#8FB8D8", 3, op=0.7) for y in (36, 64)]
    lines_ += [line([(x, y0), (x, y1)], "#8FB8D8", 3, op=0.7) for x, y0, y1 in
               ((70, 8, 36), (38, 36, 64), (102, 36, 64), (22, 64, 94), (118, 64, 94))]
    s.add(group(lines_, extra=cp))
    s.add(path(dome, None, "#5B8AB8", 4.5))
    s.add(path("M 48 94 v -22 a 22 22 0 0 1 44 0 v 22 Z", "#27456E", "#5B8AB8", 4.5))
    save(s, "deco/aurora_s2.svg")
    s = Svg(80, 108)
    s.add(circle(40, 34, 33, s.rad([(0, "#B9FFE8", 0.5), (1, "#B9FFE8", 0)])))
    s.add(path("M 40 108 Q 36 78 40 50", None, "#7FC8E0", 5))
    s.add(ellipse(28, 84, 11, 5, "#A8E6F0", "#5B9BC8", 2.5, rot=30), ellipse(52, 74, 11, 5, "#A8E6F0", "#5B9BC8", 2.5, rot=-30))
    for i in range(6):
        ar = math.radians(i * 60 - 90)
        s.add(gem(40, 34, 26, 11, "#BFF3FF", i * 60, 3))
    s.add(circle(40, 34, 7, WHITE, "#5B9BC8", 3))
    save(s, "deco/aurora_s3.svg")

    # ---------------- swamp
    recolor_set("night", "swamp", [("b0", "b0")],
                hue_map([(225, 290, 40, 0.75, 0.7), (165, 205, 96, 0.85, 0.72), (40, 60, 80, 0.9, 1.0)]))
    recolor_set("night", "swamp", [("b1", "b1")],
                hue_map([(225, 290, 32, 0.7, 0.62), (165, 205, 124, 0.7, 0.66), (40, 60, 80, 0.9, 1.0)]))
    s = Svg(100, 140)
    for x, top, lean in ((30, 34, -6), (52, 10, 2), (74, 46, 8)):
        s.add(line([(x, 140), (x + lean, top)], "#5E7A3A", 5))
        s.add(rect(x + lean * 0.8 - 7, top + 10, 14, 40, 7, s.lin(["#8A6A44", "#5E4630"], 0, 0, 1, 0), "#2E2414", 3.5))
    s.add(path("M 44 140 Q 30 100 8 88 Q 30 112 36 140 Z", "#6F9A45", "#2E4A1F", 3))
    s.add(path("M 60 140 Q 76 104 96 96 Q 80 118 70 140 Z", "#6F9A45", "#2E4A1F", 3))
    save(s, "deco/swamp_s0.svg")
    s = Svg(124, 76)
    s.add(path("M 62 58 L 116 50 A 56 15 0 1 0 116 66 Z", s.lin(["#7FB84A", "#4F8A32"]), "#2E4A1F", 4))
    s.add(path("M 20 58 Q 40 50 56 56 M 40 68 Q 52 64 60 60", None, "#2E4A1F", 2.5, op=0.45))
    for a in (-60, 60, -30, 30, 0):
        s.add(ellipse(54, 30, 9, 20, "#FFA6CC" if abs(a) != 30 else "#FFD0E4", "#B8477A", 3,
                      extra='transform="rotate(%d 54 52)"' % a))
    s.add(circle(54, 48, 6, "#FFE27A", "#B8860B", 2.5))
    save(s, "deco/swamp_s1.svg")
    s = Svg(130, 100)
    s.add(circle(60, 56, 48, s.rad([(0, "#C6FF6B", 0.5), (1, "#C6FF6B", 0)])))
    s.add(mushroom(44, 98, 46, 46, "#9FE85A"), mushroom(88, 98, 36, 34, "#D8C24A"))
    save(s, "deco/swamp_s2.svg")
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#5E8A3A", "#8AB04A", "#3F6A2A"]))
    save(s, "deco/swamp_s3.svg")

    # ---------------- castle
    stc, sto = "#8085A0", "#1F2030"
    s = Svg(240, 330)
    g = s.lin([light(stc, 0.22), stc, dark(stc, 0.2)], 0, 0, 1, 0)
    s.add(circle(150, 150, 84, s.rad([(0, "#FFB03B", 0.5), (1, "#FF7A1A", 0)])))
    s.add(rect(34, 40, 64, 268, 0, g, sto, 5))
    for y in (96, 152, 208, 264):
        s.add(line([(36, y), (96, y)], sto, 3, op=0.45))
    s.add(rect(16, 300, 100, 28, 5, g, sto, 5), rect(16, 12, 100, 30, 5, g, sto, 5))
    s.add(path("M 98 190 L 150 190 L 150 172", None, sto, 9))
    s.add(flame(150, 172, 40, 62))
    s.add(path("M 134 166 L 166 166 L 160 186 L 140 186 Z", "#3A3E55", sto, 4))
    save(s, "deco/castle_b0.svg")
    s = Svg(210, 330)
    s.add(rect(30, 20, 10, 310, 4, "#3A3E55", sto, 4), rect(14, 316, 42, 14, 5, "#3A3E55", sto, 4))
    s.add(line([(26, 44), (186, 44)], sto, 13), line([(26, 44), (186, 44)], "#D9B040", 6))
    s.add(circle(35, 16, 11, "#FFD23F", "#8A5A00", 4))
    ban = "M 56 48 L 180 48 L 180 250 L 118 204 L 56 250 Z"
    s.add(path(ban, s.lin(["#E0483E", "#A82A2A"]), "#5E1418", 5))
    s.add(path("M 68 56 L 68 222 M 168 56 L 168 222", None, "#FFD23F", 4, op=0.9))
    s.add(poly(star_points(118, 124, 34, 15), "#FFD23F", "#8A5A00", 4))
    save(s, "deco/castle_b1.svg")
    s = Svg(72, 136)
    s.add(circle(36, 40, 36, s.rad([(0, "#FFB03B", 0.5), (1, "#FF7A1A", 0)])))
    s.add(flame(36, 62, 36, 56))
    s.add(path("M 18 56 L 54 56 L 46 78 L 26 78 Z", "#4A4E66", sto, 4))
    s.add(rect(31, 76, 10, 50, 0, "#4A4E66", sto, 4), path("M 14 134 L 36 118 L 58 134 Z", "#4A4E66", sto, 4))
    save(s, "deco/castle_s0.svg")
    s = Svg(130, 70)
    for x, y, w, hh, a, c in ((14, 36, 56, 32, 0, "#757A94"), (64, 42, 52, 26, 0, "#8B90A8"), (38, 10, 50, 28, -12, "#9499B2")):
        s.add(rect(x, y, w, hh, 5, s.lin([light(c, 0.2), c]), sto, 4, extra='transform="rotate(%d %d %d)"' % (a, x + w / 2, y + hh / 2)))
    save(s, "deco/castle_s1.svg")
    s = Svg(90, 104)
    sh = "M 10 10 Q 45 22 80 10 L 80 52 Q 80 86 45 100 Q 10 86 10 52 Z"
    s.add(path(sh, s.lin(["#5B7BD0", "#34489A"]), sto, 5))
    s.add(path("M 20 22 Q 45 30 70 22 L 70 52 Q 70 78 45 89 Q 20 78 20 52 Z", None, "#C9D2F0", 3.5, op=0.8))
    s.add(poly(star_points(45, 52, 17, 7.5), "#FFD23F", "#8A5A00", 3))
    save(s, "deco/castle_s2.svg")
    s = Svg(96, 128)
    s.add(circle(48, 34, 33, s.rad([(0, "#FFD27A", 0.5), (1, "#FFB03B", 0)])))
    s.add(path("M 18 62 Q 18 84 48 84 Q 78 84 78 62", None, sto, 11), path("M 18 62 Q 18 84 48 84 Q 78 84 78 62", None, "#D9B040", 5))
    s.add(rect(43, 60, 10, 54, 0, "#D9B040", sto, 3.5), path("M 26 126 L 48 108 L 70 126 Z", "#D9B040", sto, 4))
    for x, y in ((18, 60), (48, 46), (78, 60)):
        s.add(rect(x - 7, y - 22, 14, 24, 3, "#FFF6E3", sto, 3.5))
        s.add(flame(x, y - 22, 14, 22, 2.5))
    save(s, "deco/castle_s3.svg")

    # ---------------- rainbow
    pastel = ["#FF9ECF", "#FFE680", "#8FE8B0", "#8CCBFF", "#C9B0FF"]
    s = Svg(250, 330)
    s.add(rect(113, 180, 24, 150, 8, s.lin([WHITE, "#E6DBFF"], 0, 0, 1, 0), "#9A8AD0", 4))
    s.add(blob([(125, 100, 86), (58, 146, 50), (192, 146, 52), (92, 58, 44), (164, 62, 42)], WHITE, "#9A8AD0", 5))
    s.add(circle(90, 66, 26, "#F1EAFF", op=0.9), circle(170, 140, 30, "#F1EAFF", op=0.9))
    for i, (x, y) in enumerate(((66, 150), (110, 96), (158, 130), (186, 164), (128, 172), (96, 46), (168, 70))):
        s.add(poly(star_points(x, y, 15, 7), pastel[i % 5], dark(pastel[i % 5], 0.3), 2.5))
    save(s, "deco/rainbow_b0.svg")
    s = Svg(270, 200)
    for i, c in enumerate(["#FF8FB8", "#FFC27A", "#FFE680", "#8FE8B0", "#8CCBFF", "#C9B0FF"]):
        r = 112 - i * 12
        s.add(path("M %d 176 A %d %d 0 0 1 %d 176" % (135 - r, r, r, 135 + r), None, c, 12.5, extra='stroke-linecap="butt"'))
    s.add(path("M 17 176 A 118 118 0 0 1 253 176", None, "#9A8AD0", 4), path("M 95 176 A 40 40 0 0 1 175 176", None, "#9A8AD0", 4))
    for cx in (54, 216):
        s.add(blob([(cx - 26, 180, 20), (cx, 168, 28), (cx + 28, 180, 20)], WHITE, "#9A8AD0", 4))
        s.add(rect(cx - 44, 180, 90, 22, 0, WHITE))
    save(s, "deco/rainbow_b1.svg")
    s = Svg(76, 104)
    s.add(path("M 38 104 Q 32 74 38 48", None, "#6FD0A0", 5))
    s.add(ellipse(27, 80, 10, 5, "#8FE8B0", "#3FA878", 2.5, rot=30), ellipse(49, 70, 10, 5, "#8FE8B0", "#3FA878", 2.5, rot=-30))
    s.add(poly(star_points(38, 30, 26, 12), s.lin(["#FFF6B0", "#FFD23F"]), "#D99A00", 4))
    save(s, "deco/rainbow_s0.svg")
    s = Svg(130, 62)
    s.add(blob([(30, 44, 20), (62, 34, 28), (98, 44, 22)], WHITE, "#9A8AD0", 3.5))
    s.add(rect(12, 46, 106, 18, 0, WHITE), circle(54, 26, 8, "#F1EAFF"))
    save(s, "deco/rainbow_s1.svg")
    s = Svg(96, 52)
    s.add(tuft(48, 52, ["#8FE8B0", "#C9F7DC", "#6FD0A0"]))
    save(s, "deco/rainbow_s2.svg")
    s = Svg(72, 96)
    s.add(flower(s, 36, 30, "#C9B0FF", "#FFE680", stem="#6FD0A0"))
    save(s, "deco/rainbow_s3.svg")

    # ---------------- space
    s = Svg(200, 330)
    ro = "#27305E"
    for sx in (-1, 1):
        s.add(path("M %d 220 Q %d 240 %d 322 L %d 322 L %d 270 Z" % (100 + sx * 44, 100 + sx * 86, 100 + sx * 88, 100 + sx * 56, 100 + sx * 40),
                   s.lin(["#FF8A5B", "#E0523A"]), ro, 5))
    s.add(path("M 78 286 L 122 286 L 132 318 L 68 318 Z", "#5E6788", ro, 5))
    body = "M 100 10 C 150 60 152 190 140 290 L 60 290 C 48 190 50 60 100 10 Z"
    cp = s.clip(path(body))
    s.add(path(body, s.lin(["#FFFFFF", "#F1F4FF", "#C9D2F0"], 0, 0, 1, 0)))
    s.add(group([rect(0, 0, 200, 86, 0, "#FF7A5C"), rect(0, 236, 200, 14, 0, "#4FD6C8"),
                 rect(56, 0, 14, 300, 0, WHITE, op=0.35)], extra=cp))
    s.add(path(body, None, ro, 5))
    s.add(circle(100, 144, 28, "#D9FAFF", ro, 5))
    s.add(circle(100, 144, 19, s.lin(["#7DEBFF", "#3F8FE0"])), ellipse(93, 136, 7, 4, WHITE, op=0.8, rot=-30))
    s.add(poly(star_points(100, 206, 12, 5.5), "#FFD23F", "#B8860B", 2.5))
    save(s, "deco/space_b0.svg")
    s = Svg(230, 310)
    mc = "#8F9BC8"
    s.add(path("M 115 150 L 70 306 M 115 150 L 160 306 M 84 260 L 146 260 M 96 214 L 134 214", None, ro, 15))
    s.add(path("M 115 150 L 70 306 M 115 150 L 160 306 M 84 260 L 146 260 M 96 214 L 134 214", None, mc, 7))
    s.add(group([path("M 30 96 A 86 86 0 0 0 200 96 Z", s.lin([light(mc, 0.45), mc]), ro, 5),
                 ellipse(115, 96, 85, 20, "#D9E0FF", ro, 5),
                 line([(115, 96), (115, 40)], ro, 6), circle(115, 36, 13, s.rad([(0, WHITE), (1, "#FF7AC8")]), ro, 4)],
                transform="rotate(-24 115 130)"))
    s.add(circle(92, 30, 29, s.rad([(0, "#FF7AC8", 0.6), (1, "#FF7AC8", 0)])))
    s.add(rect(52, 296, 126, 14, 6, mc, ro, 4.5))
    save(s, "deco/space_b1.svg")
    s = Svg(124, 70)
    sc_ = "#9A96C0"
    s.add(rock(s, 62, 68, 112, 60, sc_))
    s.add(ellipse(48, 46, 13, 7, dark(sc_, 0.25), dark(sc_, 0.5), 3), ellipse(84, 54, 9, 5, dark(sc_, 0.25), dark(sc_, 0.5), 3))
    save(s, "deco/space_s0.svg")
    s = Svg(100, 108)
    for x, top, c, bend in ((28, 48, "#7DEBFF", -10), (52, 28, "#C6FF6B", 4), (76, 56, "#FF8AD8", 10)):
        s.add(circle(x + bend, top, 26, s.rad([(0, c, 0.55), (1, c, 0)])))
        s.add(stroke2("M %d 108 Q %d %d %d %d" % (x, x - bend, (108 + top) // 2, x + bend, top), "#7A6FD0", 5, "#2A2550", 3))
        s.add(circle(x + bend, top, 11, s.rad([(0, WHITE), (1, c)]), dark(c, 0.5), 3.5))
    save(s, "deco/space_s1.svg")
    s = Svg(100, 96)
    s.add(circle(50, 60, 46, s.rad([(0, "#B8A0FF", 0.5), (1, "#B8A0FF", 0)])))
    s.add(gem(26, 94, 46, 20, "#FF8AD8", -24), gem(74, 94, 56, 22, "#7DEBFF", 20), gem(50, 95, 82, 28, "#B8A0FF", 2))
    save(s, "deco/space_s2.svg")
    s = Svg(96, 130)
    s.add(rect(26, 10, 8, 118, 4, "#D9E0FF", ro, 3.5), ellipse(30, 126, 22, 6, "#8E89B5", ro, 3))
    s.add(path("M 34 16 Q 54 8 70 18 Q 82 26 92 18 L 92 58 Q 82 66 70 58 Q 54 48 34 56 Z", s.lin(["#FF8A7A", "#E0486A"]), ro, 4))
    s.add(poly(star_points(60, 37, 13, 6), "#FFE680", "#B8860B", 2.5))
    save(s, "deco/space_s3.svg")


# --------------------------------------------------- enemies of the themes ----
def slime_topper(kind, c):
    """Small ornament for a slime's head, so each world's slime has its own character."""
    o = dark(c, 0.45)

    def draw(s):
        if kind == "shell":
            return starfish(38, 30, 11, "#FF9A7A", -80)
        if kind == "sprout":
            return [path("M 64 16 Q 62 10 64 5", None, "#2E8A3F", 4),
                    ellipse(54, 6, 10, 5, "#6FD07A", "#2E8A3F", 2.5, rot=20),
                    ellipse(75, 5, 10, 5, "#8FE08A", "#2E8A3F", 2.5, rot=-22)]
        if kind == "bubbles":
            return [circle(102, 20, 6.5, None, WHITE, 2.5, op=0.9),
                    circle(113, 8, 4, None, WHITE, 2.2, op=0.9), circle(92, 6, 3, None, WHITE, 2, op=0.9)]
        if kind == "leaf":
            return [ellipse(58, 13, 15, 7.5, "#FFC24A", "#B8601A", 2.5, rot=-18),
                    line([(45, 17), (72, 9)], "#B8601A", 2, op=0.7), line([(72, 9), (79, 6)], "#B8601A", 3)]
        if kind == "crystal":
            return gem(52, 22, 21, 12, "#9FF0E8", -16, 3) + gem(68, 20, 17, 10, "#C9B8FF", 14, 3)
        if kind == "flame":
            return flame(64, 19, 22, 18, 2.5)
        if kind == "petal":
            out = [circle(40 + math.cos(math.radians(k * 72 - 90)) * 6.5, 28 + math.sin(math.radians(k * 72 - 90)) * 6.5,
                          5.2, "#FFB3D1", "#C2477A", 2) for k in range(5)]
            return out + [circle(40, 28, 3.6, "#FFE27A")]
        if kind == "lure":
            return [path("M 62 14 Q 66 2 84 6", None, o, 4),
                    circle(88, 8, 15, s.rad([(0, "#FFF6B0", 0.7), (1, "#FFF6B0", 0)])),
                    circle(88, 8, 5.5, "#FFFBD8", "#D9A441", 2)]
        if kind == "bolt":
            return [poly([(62, 1), (74, 1), (67, 10), (75, 10), (58, 24), (63, 13), (56, 13)], "#FFE14A", "#B8860B", 2.5)]
        if kind == "gem":
            return [poly([(64, 16), (73, 26), (64, 36), (55, 26)], "#FFD23F", "#8A5A00", 2.5),
                    poly([(64, 20), (69, 26), (64, 32), (59, 26)], "#FFF2A0")]
        if kind == "star":
            return [poly(star_points(40, 28, 11, 5), "#FFE680", "#D99A00", 2.5)]
        if kind == "antenna":
            return [line([(50, 17), (42, 5)], o, 3.5), line([(78, 17), (86, 5)], o, 3.5),
                    circle(42, 5, 4.5, "#FF7AC8", o, 2), circle(86, 5, 4.5, "#FF7AC8", o, 2)]
        return []
    return draw


def gen_fish_flyer(theme, c, stripe):
    """Flyer for the underwater worlds: a round fish; its 'wings' are two little back fins."""
    s = Svg(120, 104)
    dk = dark(c, 0.5)
    s.add(poly([(26, 56), (4, 34), (10, 56), (4, 78)], light(c, 0.15), dk, 4.5))
    body = ellipse(62, 56, 44, 37)
    cp = s.clip(body)
    s.add(ellipse(62, 56, 44, 37, s.lin([(0, light(c, 0.35)), (0.6, c), (1, dark(c, 0.15))])))
    s.add(group([rect(28, 10, 11, 90, 0, stripe, op=0.9), rect(48, 10, 11, 90, 0, stripe, op=0.9),
                 ellipse(70, 88, 40, 14, WHITE, op=0.35)], extra=cp))
    s.add(ellipse(62, 56, 44, 37, None, dk, 5))
    s.add(GA.face(80, 52, 14, r=9.5))
    s.add(ellipse(56, 74, 11, 6, light(c, 0.3), dk, 3, rot=25))
    save(s, "enemies/flyer_%s.svg" % theme)
    w = Svg(72, 72, centered=True)   # same pivot as the bee wing: root at the canvas centre
    w.add(path("M -11 2 Q -17 -32 3 -47 Q 15 -24 12 2 Z", light(c, 0.3), dk, 3.5, op=0.92))
    w.add(path("M -4 -4 Q -6 -24 2 -36 M 4 -4 Q 5 -18 7 -26", None, dk, 2, op=0.45))
    save(w, "enemies/wing_%s.svg" % theme)


def gen_bat_flyer(theme, c):
    """Bat for the dark worlds. Uses the bee wing rig (72x72 wing, root at the centre) so the game
    code can treat every extra world the same way."""
    s = Svg(120, 104)
    dk = dark(c, 0.5)
    for ex in (38, 86):
        s.add(poly([(ex - 15, 34), (ex, 4), (ex + 15, 34)], c, dk, 5))
        s.add(poly([(ex - 6, 30), (ex, 16), (ex + 6, 30)], "#FF9EB5"))
    s.add(ellipse(62, 58, 42, 37, s.lin([(0, light(c, 0.3)), (0.6, c), (1, dark(c, 0.2))]), dk, 5))
    s.add(GA.face(68, 54, 15, r=10, mouth=False))
    s.add(path("M 58 74 Q 68 82 78 74", None, EYE, 3))
    s.add(poly([(61, 76), (65, 76), (63, 83)], WHITE))
    s.add(poly([(71, 76), (75, 76), (73, 83)], WHITE))
    save(s, "enemies/flyer_%s.svg" % theme)
    w = Svg(72, 72, centered=True)
    w.add(path("M -8 3 L -19 -34 Q -9 -27 0 -34 Q 9 -27 19 -34 L 8 3 Z", dark(c, 0.18), dk, 3.5))
    w.add(path("M 0 -2 L 0 -30 M -5 -2 L -12 -28 M 5 -2 L 12 -28", None, dk, 2, op=0.5))
    save(w, "enemies/wing_%s.svg" % theme)


def gen_theme_enemies(themes):
    for theme in WORLD_ORDER:
        if theme not in NEW_THEMES:
            continue
        pal = themes[theme]
        GA.gen_slime(theme, pal["slime"], slime_topper(pal["topper"], pal["slime"]))
        GA.gen_spiky(theme, pal["spiky"], pal["spike"])
        kind = pal["flyer_kind"]
        if kind == "fish":
            gen_fish_flyer(theme, pal["flyer"], pal["stripe"])
        elif kind == "bat":
            gen_bat_flyer(theme, pal["flyer"])
        else:
            wing = ("#EAF7FF", "#9CC9E8")
            if theme in ("volcano", "castle"):
                wing = ("#FFE3B0", "#D98A3A")
            elif theme in ("rainbow", "space", "aurora"):
                wing = ("#F3E6FF", "#B79CE8")
            GA.gen_bee(theme, pal["flyer"], pal["stripe"], wing)


# ------------------------------------------------------- items, fx and ui ----
def gen_items():
    # "big" mushroom (makes the panda grow): golden cap with a swirl and a leaf sprout
    s = Svg(112, 104)
    s.add(path("M 38 62 Q 33 84 38 96 Q 56 103 74 96 Q 79 84 74 62 Z", s.lin(["#FFF6E3", "#F1DDB8"]), "#9A6A3A", 5))
    s.add(path("M 56 24 Q 54 16 56 9", None, "#2E8A3F", 5))
    s.add(ellipse(45, 9, 11, 5.5, "#6FD07A", "#2E8A3F", 3, rot=24), ellipse(68, 8, 12, 6, "#8FE08A", "#2E8A3F", 3, rot=-24))
    cap = "M 8 62 C 6 36 30 20 56 20 C 82 20 106 36 104 62 C 104 74 86 78 56 78 C 26 78 8 74 8 62 Z"
    cp = s.clip(path(cap))
    s.add(path(cap, s.lin(["#FFD95A", "#FF9A2E"])))
    s.add(group([ellipse(56, 76, 52, 9, "#FFF0B8", op=0.9),
                 path("M 56 49 A 3 3 0 0 1 62 49 A 7 7 0 0 1 48 49 A 10.5 10.5 0 0 1 69 49 A 14.5 14.5 0 0 1 40 49",
                      None, "#FFF6CC", 6),
                 ellipse(30, 38, 12, 5, WHITE, op=0.5, rot=-32)], extra=cp))
    s.add(path(cap, None, "#A8521A", 5))
    save(s, "items/mushroom_big.svg")

    # "shoot" mushroom (rice-ball thrower): pointed violet cap with stars
    s = Svg(112, 104)
    s.add(path("M 40 66 Q 35 86 40 96 Q 56 103 72 96 Q 77 86 72 66 Z", s.lin(["#FBF8FF", "#DCCFF7"]), "#4A3F9A", 5))
    cap = ("M 8 68 C 8 50 30 44 40 30 C 46 20 50 8 62 4 C 60 16 66 24 74 32 C 86 44 104 50 104 68 "
           "C 104 78 84 80 56 80 C 28 80 8 78 8 68 Z")
    cp = s.clip(path(cap))
    s.add(path(cap, s.lin(["#9C8CFF", "#5B4FD8"])))
    s.add(group([ellipse(56, 79, 52, 8, "#C9BEFF", op=0.9), ellipse(40, 40, 6, 13, WHITE, op=0.3, rot=32)], extra=cp))
    for x, y, r in ((32, 62, 9), (59, 46, 10), (84, 63, 8)):
        s.add(poly(star_points(x, y, r, r * 0.46), "#FFE680", "#D99A00", 2))
    s.add(path(cap, None, "#3A2F8A", 5))
    save(s, "items/mushroom_shoot.svg")

    # leaf power-up and the leaf as a glider
    s = Svg(104, 104)
    leaf = ("M 52 97 C 30 88 13 68 15 46 C 17 26 36 13 52 6 C 68 13 87 26 89 46 C 91 68 74 88 52 97 Z")
    g = [path(leaf, s.lin(["#9BE85A", "#3FAE3A"]), "#1F6A2A", 5),
         path("M 52 96 L 52 16", None, "#1F6A2A", 3.5, op=0.6),
         path("M 52 76 L 30 58 M 52 76 L 74 58 M 52 54 L 32 38 M 52 54 L 72 38 M 52 34 L 40 25 M 52 34 L 64 25",
              None, "#1F6A2A", 3, op=0.45),
         ellipse(34, 40, 7, 16, WHITE, op=0.35, rot=24),
         path("M 52 96 L 52 103", None, "#1F6A2A", 6)]
    s.add(group(g, transform="rotate(32 52 52)"))
    save(s, "items/leaf.svg")
    s = Svg(220, 100, centered=True)
    can = ("M -105 14 C -92 -24 -44 -45 0 -45 C 44 -45 92 -24 105 14 Q 80 -8 54 8 Q 28 -10 0 5 "
           "Q -28 -10 -54 8 Q -80 -8 -105 14 Z")
    s.add(path("M 0 2 L 0 44", None, "#1F6A2A", 11), path("M 0 2 L 0 44", None, "#5EC04A", 5))
    s.add(path(can, s.lin(["#9BE85A", "#3FAE3A"]), "#1F6A2A", 5))
    s.add(path("M 0 -43 L 0 3 M 0 -43 Q 34 -28 54 6 M 0 -43 Q -34 -28 -54 6 M 0 -43 Q 66 -36 100 10 M 0 -43 Q -66 -36 -100 10",
               None, "#1F6A2A", 3, op=0.45))
    s.add(ellipse(-46, -24, 26, 7, WHITE, op=0.35, rot=-22))
    save(s, "items/leaf_glide.svg")

    # breakable block and its debris
    c, o = "#D98A5A", "#6E3520"
    s = Svg(128, 128)
    s.add(rect(4, 4, 120, 120, 16, s.lin([light(c, 0.22), c, dark(c, 0.12)]), o, 8))
    s.add(rect(13, 13, 102, 102, 10, None, light(c, 0.5), 4, op=0.7))
    s.add(path("M 12 46 L 116 46 M 12 84 L 116 84 M 64 12 L 64 46 M 36 46 L 36 84 M 92 46 L 92 84 M 64 84 L 64 116",
               None, o, 4, op=0.4))
    s.add(path("M 76 8 L 66 26 L 78 40 L 70 58 L 80 70 M 78 40 L 96 46 M 30 122 L 38 104 L 28 94", None, o, 4.5))
    s.add(poly([(8, 30), (8, 10), (26, 8)], dark(c, 0.3), op=0.6), poly([(120, 100), (120, 120), (102, 121)], dark(c, 0.3), op=0.6))
    save(s, "items/brick.svg")
    s = Svg(40, 40)
    s.add(poly([(6, 14), (18, 4), (34, 10), (36, 26), (22, 36), (8, 30)], s.lin([light(c, 0.22), dark(c, 0.05)]), o, 4))
    s.add(line([(13, 14), (20, 9)], light(c, 0.55), 3, op=0.8))
    save(s, "fx/brick_bit.svg")

    # the panda's bullet: a little rice ball
    s = Svg(48, 48)
    s.add(circle(24, 24, 17.5, s.rad([(0, WHITE), (0.65, WHITE), (1, "#DCE4F2")], 0.42, 0.38, 0.62), "#5E6880", 4))
    s.add(ellipse(18, 17, 5.5, 3.2, WHITE, rot=-35))
    s.add(path("M 15 31 Q 24 38 33 31", None, "#C3CEE2", 3, op=0.9))
    save(s, "items/bullet.svg")

    # treasure chest
    s = Svg(150, 130)
    wood, wo, gold, go = "#C98B4E", "#5E3414", "#FFD23F", "#9A6A00"
    lid = "M 12 66 L 12 48 C 12 20 42 8 75 8 C 108 8 138 20 138 48 L 138 66 Z"
    cp = s.clip(path(lid))
    s.add(rect(12, 60, 126, 64, 8, s.lin([wood, dark(wood, 0.18)]), wo, 6))
    for y in (86, 104):
        s.add(line([(16, y), (134, y)], wo, 3, op=0.35))
    for x in (28, 108):
        s.add(rect(x, 62, 14, 60, 0, s.lin([light(gold, 0.3), gold]), go, 3.5))
    s.add(path(lid, s.lin([light(wood, 0.25), wood])))
    s.add(group([rect(28, 0, 14, 70, 0, s.lin([light(gold, 0.4), gold]), go, 3.5),
                 rect(108, 0, 14, 70, 0, s.lin([light(gold, 0.4), gold]), go, 3.5),
                 ellipse(60, 22, 34, 7, WHITE, op=0.25, rot=-8)], extra=cp))
    s.add(path(lid, None, wo, 6))
    s.add(rect(8, 58, 134, 12, 5, s.lin([light(gold, 0.4), gold]), go, 4))
    s.add(rect(62, 54, 26, 32, 7, s.lin([light(gold, 0.45), gold]), go, 4))
    s.add(circle(75, 67, 5, wo), rect(72.5, 67, 5, 12, 2, wo))
    s.add(poly(star_points(124, 20, 12, 3.4, 4), WHITE), poly(star_points(20, 30, 8, 2.4, 4), "#FFF2A0"))
    save(s, "items/chest.svg")

    # water bubble
    s = Svg(48, 48)
    s.add(circle(24, 24, 19, WHITE, op=0.14), circle(24, 24, 19, None, WHITE, 3.5, op=0.9))
    s.add(path("M 12.5 21 A 12 12 0 0 1 21 12.5", None, WHITE, 3.5, op=0.95), circle(31, 32, 2.5, WHITE, op=0.7))
    save(s, "fx/bubble.svg")


def gen_ui():
    fire = [circle(62, 48, 21, WHITE), path("M 10 30 L 32 30 M 2 48 L 28 48 M 10 66 L 32 66", None, WHITE, 10)]
    for state, op in (("", 0.42), ("_down", 0.7)):
        s = Svg(300, 300)
        s.add(circle(150, 150, 138, "#1B2A4A", op=0.18 if state == "" else 0.1))
        s.add(circle(150, 150, 138, "#FFA63B", op=op))
        s.add(circle(150, 150, 138, None, WHITE, 8, op=0.8))
        s.add(group(fire, transform="translate(54 54) scale(2)", op=0.95))
        save(s, "ui/touch_fire%s.svg" % state)
    s = Svg(96, 96)
    s.add(rect(9, 32, 78, 17, 5, WHITE), rect(15, 53, 27, 35, 4, WHITE), rect(54, 53, 27, 35, 4, WHITE))
    s.add(path("M 48 30 C 38 4 14 12 30 28 M 48 30 C 58 4 82 12 66 28", None, WHITE, 8))
    save(s, "ui/icon_bonus.svg")


# ------------------------------------------------------ new enemy sprites ----
def gen_new_enemies():
    # cloud rider: a grumpy little storm imp; only its top half shows above the cloud
    c = "#7C8CF0"
    dk = dark(c, 0.5)
    s = Svg(130, 120, centered=True)
    s.add(path("M -22 24 Q -44 22 -48 36", None, dk, 19), path("M -22 24 Q -44 22 -48 36", None, c, 10))
    s.add(rect(-27, 6, 54, 60, 20, s.lin([c, dark(c, 0.15)]), dk, 5))
    s.add(ellipse(4, 32, 16, 18, light(c, 0.5), op=0.8))
    s.add(poly([(2, 20), (11, 20), (6, 29), (13, 29), (0, 46), (4, 34), (-3, 34)], "#FFE14A", "#B8860B", 2.2))
    for sx in (-1, 1):
        s.add(path("M %d -40 Q %d -58 %d -56 Q %d -46 %d -34 Z" % (sx * 14, sx * 22, sx * 36, sx * 30, sx * 28),
                   "#FFF3D6", "#9A7A4A", 3.5))
    s.add(circle(0, -18, 35, s.lin([(0, light(c, 0.3)), (0.6, c), (1, dark(c, 0.12))]), dk, 5))
    s.add(ellipse(-14, -38, 11, 5, WHITE, op=0.45, rot=-28))
    s.add(beyes(7, -18, 13, 9.5, 3, "angry", bw=4))
    s.add(path("M 0 2 Q 8 -4 16 2", None, EYE, 3), poly([(11, 0), (15, 1), (13, 6)], WHITE))
    s.add(ellipse(-16, -4, 6, 4, "#FF8FA3", op=0.6), ellipse(28, -4, 5, 4, "#FF8FA3", op=0.6))
    s.add(path("M 24 22 Q 44 18 50 -2", None, dk, 19), path("M 24 22 Q 44 18 50 -2", None, c, 10))
    s.add(circle(51, -6, 9, light(c, 0.15), dk, 4))
    save(s, "enemies/rider.svg")

    # the cloud it rides: back (whole cloud) and front (lower puffs, drawn over the passenger)
    back = [(-72, 16, 32), (80, 16, 30), (-36, -8, 40), (52, -4, 38), (8, -14, 44), (-40, 24, 32), (44, 24, 32), (0, 14, 44)]
    front = [(-72, 16, 32), (80, 16, 30), (-40, 24, 32), (44, 24, 32), (0, 20, 38)]
    co, cs = "#7A86C4", "#D3DBF7"
    for name, cs_list in (("cloud_ride", back), ("cloud_ride_front", front)):
        s = Svg(230, 120, centered=True)
        s.add(blob(cs_list, cs, co, 5))
        s.add([circle(x, y - 6, r - 7, WHITE) for x, y, r in cs_list])
        if name == "cloud_ride":
            s.add(ellipse(4, -22, 46, 13, "#B4BFEC", op=0.9))
        else:
            s.add(path("M -84 22 q 8 10 18 4 M -30 34 q 12 10 24 2 M 50 32 q 10 8 20 0", None, "#A9B5E8", 4, op=0.9))
        save(s, "enemies/%s.svg" % name)

    # what the rider throws: a prickly hailstone
    s = Svg(56, 56)
    ic, io = "#BFE9FF", "#4F86B8"
    for i in range(8):
        a = math.radians(i * 45 + 10)
        b0, b1 = a - 0.32, a + 0.32
        s.add(poly([(28 + math.cos(b0) * 14, 28 + math.sin(b0) * 14), (28 + math.cos(a) * 25, 28 + math.sin(a) * 25),
                    (28 + math.cos(b1) * 14, 28 + math.sin(b1) * 14)], WHITE, io, 3))
    s.add(circle(28, 28, 16, s.rad([(0, WHITE), (1, ic)], 0.4, 0.38, 0.65), io, 3.5))
    s.add(ellipse(23, 22, 5, 3, WHITE, rot=-35))
    save(s, "enemies/shot_rider.svg")

    # boss goo ball (flies to the right; drips trail behind)
    s = Svg(64, 64)
    gc = "#9B5CF0"
    go = dark(gc, 0.5)
    s.add(circle(10, 36, 5.5, gc, go, 3), circle(20, 24, 7, gc, go, 3.5))
    s.add(path("M 18 32 C 18 16 30 10 40 10 C 52 10 60 20 60 32 C 60 46 50 54 40 54 C 28 54 18 46 18 32 Z",
               s.rad([(0, light(gc, 0.45)), (1, gc)], 0.42, 0.36, 0.7), go, 4))
    s.add(ellipse(34, 22, 8, 4.5, WHITE, op=0.7, rot=-30), circle(46, 40, 4, light(gc, 0.4), op=0.8))
    save(s, "enemies/shot_boss.svg")

    # fish (swims to the right)
    s = Svg(120, 96, centered=True)
    c = "#F2605A"
    dk = dark(c, 0.5)
    fin = "#FFD24A"
    s.add(poly([(-30, 0), (-56, -24), (-48, 0), (-56, 24)], fin, dk, 4.5))
    s.add(path("M -14 -24 Q 0 -46 22 -26 Z", fin, dk, 4.5))
    body = ellipse(6, 0, 42, 30)
    cp = s.clip(body)
    s.add(ellipse(6, 0, 42, 30, s.lin([(0, light(c, 0.35)), (0.6, c), (1, dark(c, 0.12))])))
    s.add(group([ellipse(10, 32, 44, 16, "#FFE3C4", op=0.85)] +
                [path("M %d %d q 8 6 0 14" % (x, y), None, dark(c, 0.3), 3, op=0.6) for x, y in ((-22, -8), (-10, -16), (-8, 2), (4, -8))],
                extra=cp))
    s.add(ellipse(6, 0, 42, 30, None, dk, 5))
    s.add(ellipse(27, -6, 10.5, 12, WHITE), circle(30, -5, 6, EYE), circle(32, -8, 2.3, WHITE))
    s.add(line([(16, -22), (36, -15)], EYE, 4))
    s.add(path("M 38 12 Q 43 8 47 11", None, EYE, 3))
    s.add(ellipse(4, 12, 11, 6, fin, dk, 3, rot=24))
    save(s, "enemies/fish.svg")

    # jellyfish
    s = Svg(104, 128, centered=True)
    c = "#FF9EDB"
    dk = "#B8478A"
    for x, ln, sw in ((-27, 44, 1), (-9, 54, -1), (9, 50, 1), (27, 42, -1)):
        d = "M %d 4 q %d %s 0 %s q %d %s 0 %s" % (x, 9 * sw, f(ln / 4.0), f(ln / 2.0), -9 * sw, f(ln / 4.0), f(ln / 2.0))
        s.add(path(d, None, dk, 12), path(d, None, light(c, 0.2), 5.5))
    dome = ("M -43 6 C -44 -32 -24 -57 0 -57 C 24 -57 44 -32 43 6 Q 32 14 21.5 6 Q 11 14 0 6 Q -11 14 -21.5 6 "
            "Q -32 14 -43 6 Z")
    s.add(path(dome, s.lin([(0, light(c, 0.45)), (0.6, c), (1, dark(c, 0.1))]), dk, 5))
    s.add(ellipse(-18, -38, 13, 6, WHITE, op=0.55, rot=-30), circle(-2, -46, 3.5, WHITE, op=0.5))
    s.add(GA.face(2, -16, 14, look=1.5, r=9.5))
    s.add(ellipse(-25, -4, 6.5, 4.5, "#FF6FA8", op=0.6), ellipse(29, -4, 6.5, 4.5, "#FF6FA8", op=0.6))
    save(s, "enemies/jelly.svg")

    # ember: a little flame that leaps out of lava
    s = Svg(96, 112, centered=True)
    s.add(path(flame_d(-1, 50, 82, 102), s.lin(["#FFD23F", "#FF8A2A", "#F2501E"]), "#A8261E", 5))
    s.add(path(flame_d(0, 46, 50, 62), s.lin(["#FFF6B0", "#FFD23F"])))
    s.add(GA.face(2, 20, 12, look=2, r=8.5, angry=True, mouth=False))
    s.add(path("M -3 36 Q 3 41 9 36", None, EYE, 3))
    save(s, "enemies/ember.svg")

    # shock wave that a boss sends along the floor (travels to the right)
    s = Svg(96, 96)
    s.add(circle(20, 84, 12, "#FFF6DC", op=0.85), circle(40, 88, 9, "#FFF6DC", op=0.7))
    wv = "M 6 95 C 8 52 32 18 66 10 C 86 6 94 24 84 34 C 80 26 72 26 66 32 C 56 46 66 70 90 95 Z"
    s.add(path(wv, s.lin(["#FFFFFF", "#FFE9A8", "#FFC24A"]), "#D98A1E", 5))
    s.add(path("M 26 90 C 26 62 38 38 58 26", None, WHITE, 6, op=0.9))
    s.add(path("M 48 90 C 44 74 46 58 52 48", None, "#FFF6DC", 5, op=0.85))
    save(s, "enemies/wave.svg")


# ----------------------------------------------------------------- bosses ----
# One "king" per world, 360x300, standing on the bottom edge and facing right
# (same canvas as the original Jelly King, which stays boss.svg / boss_11.svg).
GOLD, GOLD_D = "#FFD23F", "#D99A00"


def dome(cx, half, top, bot=284):
    """The Jelly King's blob outline, rescaled: centre x, half width, top y, bottom y."""
    def X(x):
        return f(cx + (x - 180) * half / 150.0)

    def Y(y):
        return f(bot - (284 - y) * (bot - top) / 228.0)
    return ("M %s %s C %s %s %s %s %s %s C %s %s %s %s %s %s C %s %s %s %s %s %s C %s %s %s %s %s %s Z" % (
        X(30), Y(284), X(6), Y(284), X(10), Y(210), X(30), Y(164), X(60), Y(92), X(126), Y(56), X(180), Y(56),
        X(234), Y(56), X(300), Y(92), X(330), Y(164), X(350), Y(210), X(354), Y(284), X(330), Y(284)))


def flipx(items, w=360):
    return group(items, transform="translate(%d 0) scale(-1 1)" % w)


def both(items):
    """The shapes plus their mirror image (for horns, wings, claws...)."""
    return [group(items), flipx(items)]


def beyes(cx, cy, gap, r, look=5, brow="angry", iris=EYE, white=WHITE, ink=EYE, bw=None):
    out = []
    for sx in (-1, 1):
        ex = cx + sx * gap
        out.append(ellipse(ex, cy, r, r * 1.16, white))
        out.append(circle(ex + look, cy + r * 0.12, r * 0.56, iris))
        out.append(circle(ex + look + r * 0.2, cy - r * 0.14, r * 0.21, WHITE))
        if brow == "angry":         # inner end low: properly cross
            out.append(line([(ex - sx * r * 1.2, cy - r * 0.62), (ex + sx * r * 1.05, cy - r * 1.62)], ink, bw or r * 0.3))
        elif brow == "pout":        # the Jelly King's worried-grumpy look
            out.append(line([(ex - sx * r * 1.1, cy - r * 1.75), (ex + sx * r * 0.9, cy - r * 0.95)], ink, bw or r * 0.2))
    return out


def crown(cx, base, w, h, s, gems="#FF5A5F"):
    pts = [(cx - w * 0.5, base), (cx - w * 0.62, base - h * 0.82), (cx - w * 0.24, base - h * 0.4), (cx, base - h),
           (cx + w * 0.24, base - h * 0.4), (cx + w * 0.62, base - h * 0.82), (cx + w * 0.5, base)]
    out = [poly(pts, s.lin([light(GOLD, 0.3), GOLD]), GOLD_D, 6)]
    for i in (1, 3, 5):
        out.append(circle(pts[i][0], pts[i][1], w * 0.065, gems, GOLD_D, 4))
    return out


def body_grad(s, c, lt=0.35, dk=0.16):
    return s.lin([(0, light(c, lt)), (0.55, c), (1, dark(c, dk))])


def cheeks(cx, y, gap, c="#FF5A8A", rx=20, ry=12):
    return [ellipse(cx - gap, y, rx, ry, c, op=0.5), ellipse(cx + gap, y, rx, ry, c, op=0.5)]


def gen_bosses():
    def done(s, n):
        save(s, "enemies/boss_%02d.svg" % n)

    # 01 meadow: Sprout King
    c = "#8FDB5A"
    s = Svg(360, 300)
    lf, lo = "#5BC24F", "#2E7D32"
    s.add(path("M 180 132 Q 174 104 182 80", None, lo, 16), path("M 180 132 Q 174 104 182 80", None, "#7BD24B", 8))
    s.add(path("M 182 82 C 150 80 114 62 100 30 C 138 26 172 44 182 82 Z", s.lin([light(lf, 0.25), lf]), lo, 6))
    s.add(path("M 182 82 C 196 48 228 28 266 30 C 256 62 218 82 182 82 Z", s.lin([light(lf, 0.35), lf]), lo, 6))
    s.add(path("M 176 76 Q 140 62 112 36 M 188 76 Q 222 58 254 36", None, lo, 3.5, op=0.5))
    s.add(crown(180, 136, 70, 40, s))
    s.add(path(dome(180, 112, 118), body_grad(s, c), dark(c, 0.5), 8))
    s.add(ellipse(126, 160, 30, 15, WHITE, op=0.5, rot=-28), circle(166, 142, 7, WHITE, op=0.5))
    s.add(beyes(190, 198, 36, 21, 5, "pout"))
    s.add(path("M 174 246 Q 190 236 206 246", None, EYE, 6))
    s.add(cheeks(190, 234, 70))
    done(s, 1)

    # 02 beach: Crab King
    c = "#FF7A5C"
    dk = dark(c, 0.5)
    s = Svg(360, 300)
    legs = []
    for d in ("M 74 236 L 40 258 L 30 286", "M 84 252 L 58 270 L 54 288", "M 66 216 L 26 232 L 10 268"):
        legs += [path(d, None, dk, 19), path(d, None, c, 9)]
    claw = [path("M 70 196 Q 30 180 42 134", None, dk, 28), path("M 70 196 Q 30 180 42 134", None, c, 16),
            path("M 46 140 C 12 132 4 86 34 66 L 46 96 L 66 64 C 92 88 78 132 46 140 Z", s.lin([light(c, 0.3), c]), dk, 7),
            ellipse(30, 104, 6, 12, WHITE, op=0.4, rot=10)]
    s.add(both(legs + claw))
    s.add(crown(180, 146, 76, 46, s, "#4FD6C8"))
    s.add(path(dome(180, 126, 126, 274), body_grad(s, c), dk, 8))
    cp = s.clip(path(dome(180, 126, 126, 274)))
    s.add(group([ellipse(180, 268, 96, 26, light(c, 0.55), op=0.7)], extra=cp))
    for x, y, r in ((110, 164, 9), (134, 146, 6), (250, 160, 8), (228, 144, 5)):
        s.add(circle(x, y, r, light(c, 0.4), op=0.7))
    s.add(beyes(190, 200, 38, 22, 5, "pout"))
    s.add(path("M 168 248 L 179 240 L 190 248 L 201 240 L 212 248", None, EYE, 6))
    s.add(cheeks(190, 238, 74, "#E0421A"))
    done(s, 2)

    # 03 desert: Cactus King
    c = "#6FBF5A"
    dk = dark(c, 0.5)
    s = Svg(360, 300)
    for d in ("M 96 214 L 46 214 L 46 150", "M 264 232 L 316 232 L 316 160"):
        s.add(path(d, None, dk, 52), path(d, None, c, 37))
    for x, y in ((46, 128), (316, 138)):
        s.add(line([(x, y), (x, y - 14)], "#F7F3D0", 5), line([(x - 14, y + 6), (x - 24, y - 2)], "#F7F3D0", 5),
              line([(x + 14, y + 6), (x + 24, y - 2)], "#F7F3D0", 5))
    s.add(path(dome(180, 102, 66), s.lin([light(c, 0.3), c, dark(c, 0.14)]), dk, 8))
    s.add(path("M 132 104 Q 108 190 114 280 M 180 72 L 180 150 M 228 104 Q 252 190 246 280", None, dark(c, 0.3), 4, op=0.5))
    for x, y, a in ((82, 190, 200), (80, 240, 180), (278, 190, -20), (280, 240, 0), (104, 130, 220), (256, 130, -40)):
        ar = math.radians(a)
        s.add(line([(x, y), (x + math.cos(ar) * 15, y + math.sin(ar) * 15)], "#F7F3D0", 5))
    for k in range(6):
        ar = math.radians(k * 60)
        s.add(circle(180 + math.cos(ar) * 21, 60 + math.sin(ar) * 17, 16, "#FF8FB8", "#C2477A", 4))
    s.add(circle(180, 60, 13, "#FFE066", "#D99A00", 4))
    s.add(beyes(190, 170, 34, 20, 5, "pout"))
    mo = "#5B3A20"
    s.add(both([path("M 180 214 Q 152 200 126 222 Q 120 232 110 226 Q 124 252 156 236 Q 172 230 180 222 Z", mo)]),
          path("M 176 240 Q 190 232 204 240", None, EYE, 5))
    s.add(cheeks(190, 204, 70, "#FF8FA3", 16, 10))
    done(s, 3)

    # 04 jungle: Petal-mane King
    c = "#3FBF6A"
    dk = dark(c, 0.5)
    s = Svg(360, 300)
    for i, a in enumerate(range(-200, 21, 20)):
        ar = math.radians(a)
        pc = "#FF6B4A" if i % 2 == 0 else "#FF9A3D"
        s.add(ellipse(180 + math.cos(ar) * 106, 182 + math.sin(ar) * 106, 46, 25, s.lin([light(pc, 0.25), pc]), dark(pc, 0.45), 6,
                      rot=a))
    s.add(path(dome(180, 106, 96), body_grad(s, c), dk, 8))
    for x, y, rx in ((120, 150, 13), (146, 126, 9), (238, 142, 11), (104, 190, 8)):
        s.add(ellipse(x, y, rx, rx * 0.7, dark(c, 0.22), op=0.6, rot=-20))
    s.add(beyes(190, 190, 37, 22, 5, "angry"))
    s.add(poly([(178, 222), (202, 222), (190, 234)], dark(c, 0.55)))
    s.add(path("M 158 250 Q 190 236 222 250", None, EYE, 6.5))
    s.add(poly([(166, 247), (178, 243), (173, 230)], WHITE, EYE, 3), poly([(214, 247), (202, 243), (207, 230)], WHITE, EYE, 3))
    s.add(cheeks(190, 232, 74, "#1F8A45", 18, 11))
    done(s, 4)

    # 05 snow: Yeti King
    s = Svg(360, 300)
    ic, io = "#9ADBFF", "#3F7FB8"
    s.add(both([path("M 112 112 C 82 104 60 70 72 26 C 94 52 120 66 140 92 Z", s.lin([light(ic, 0.5), ic]), io, 7),
                path("M 82 54 Q 96 70 112 80", None, WHITE, 4, op=0.7)]))
    s.add(gem(180, 88, 62, 30, "#BFE9FF", 0, 5), gem(150, 96, 44, 22, "#A8DDFF", -20, 5), gem(210, 96, 44, 22, "#A8DDFF", 20, 5))
    fur = [(180, 204, 100), (98, 240, 54), (262, 240, 54), (112, 170, 54), (248, 170, 54), (180, 136, 64),
           (146, 152, 52), (214, 152, 52)]
    cp = s.clip(rect(0, 0, 360, 285))
    s.add(group(blob(fur, WHITE, "#6C97CC", 7) + [ellipse(180, 276, 130, 30, "#D3E7FA")], extra=cp))
    s.add(line([(52, 284), (308, 284)], "#6C97CC", 7))
    s.add(ellipse(190, 202, 82, 62, s.lin(["#CFEBFF", "#A9D4F5"])))
    s.add(beyes(190, 190, 36, 21, 5, "angry"))
    s.add(path("M 160 240 Q 190 228 220 240", None, EYE, 6.5))
    s.add(poly([(166, 238), (180, 234), (174, 218)], WHITE, EYE, 3.5), poly([(214, 238), (200, 234), (206, 218)], WHITE, EYE, 3.5))
    s.add(cheeks(190, 224, 62, "#FF8FB8", 14, 9))
    done(s, 5)

    # 06 ocean: Puffer King
    c = "#FFC94A"
    dk = dark(c, 0.55)
    fin = "#FF9F45"
    s = Svg(360, 300)
    s.add(poly([(74, 178), (14, 132), (30, 178), (14, 226)], s.lin([light(fin, 0.2), fin]), dk, 7))
    for a in (118, 140, 162, 184, 206, 228):
        ar = math.radians(a)
        cx, cy = 186 + math.cos(ar) * 104, 176 - math.sin(ar) * 104
        s.add(poly([(cx - math.sin(ar) * 13, cy - math.cos(ar) * 13), (186 + math.cos(ar) * 132, 176 - math.sin(ar) * 132),
                    (cx + math.sin(ar) * 13, cy + math.cos(ar) * 13)], "#FFF3D6", dk, 5))
    s.add(group(crown(186, 82, 72, 44, s, "#4FD6C8"), transform="rotate(-6 186 82)"))
    body = circle(186, 176, 106)
    cp = s.clip(body)
    s.add(circle(186, 176, 106, body_grad(s, c, 0.4, 0.12)))
    s.add(group([ellipse(202, 252, 96, 60, WHITE, op=0.85)] +
                [circle(x, y, r, dark(c, 0.2), op=0.55) for x, y, r in ((112, 124, 10), (136, 100, 7), (100, 160, 7), (150, 132, 5))],
                extra=cp))
    s.add(circle(186, 176, 106, None, dk, 8))
    s.add(ellipse(132, 112, 30, 14, WHITE, op=0.45, rot=-34))
    s.add(ellipse(130, 222, 32, 17, s.lin([light(fin, 0.25), fin]), dk, 6, rot=28))
    s.add(beyes(206, 162, 40, 24, 5, "angry"))
    s.add(ellipse(212, 226, 22, 15, "#FF6B6B", "#A8272E", 5), ellipse(214, 226, 9, 6, "#7A1420"))
    s.add(cheeks(204, 206, 64, "#FF7A5C", 15, 10))
    done(s, 6)

    # 07 night: Bat King
    c = "#7A5FD0"
    dk = dark(c, 0.5)
    s = Svg(360, 300)
    s.add(both([path("M 104 168 L 6 92 Q 26 136 10 178 Q 36 168 46 204 Q 68 188 82 220 Q 94 206 110 218 Z",
                     dark(c, 0.22), dk, 7),
                path("M 100 172 L 14 106 M 98 180 L 44 200 M 100 176 L 26 160", None, dk, 3.5, op=0.5),
                poly([(110, 124), (98, 30), (170, 94)], c, dk, 8), poly([(118, 104), (110, 56), (150, 92)], "#FF9EB5")]))
    s.add(path(dome(180, 102, 84), body_grad(s, c, 0.3, 0.2), dk, 8))
    s.add(ellipse(186, 262, 62, 26, light(c, 0.45), op=0.6))
    s.add(circle(184, 120, 15, "#FFE38A", "#B8860B", 3.5), circle(191, 115, 12, light(c, 0.2)))
    s.add(beyes(190, 180, 36, 22, 5, "angry", white="#FFF6C9"))
    s.add(path("M 158 232 Q 190 254 222 232", None, EYE, 6.5))
    s.add(poly([(168, 238), (182, 244), (176, 260)], WHITE, EYE, 3.5), poly([(212, 238), (198, 244), (204, 260)], WHITE, EYE, 3.5))
    s.add(cheeks(190, 222, 72, "#FF7AB8", 16, 10))
    done(s, 7)

    # 08 autumn: Pumpkin King
    c = "#F58A1F"
    dk = "#8A4210"
    s = Svg(360, 300)
    s.add(path("M 180 110 Q 172 72 198 50", None, "#4A3A1A", 30), path("M 180 110 Q 172 72 198 50", None, "#7FA03A", 19))
    s.add(path("M 204 54 q 34 -22 48 6 q 6 20 -14 18", None, "#3F6A1F", 6))
    s.add(ellipse(134, 70, 38, 19, s.lin(["#8FCB4A", "#5E9A2E"]), "#2E5A14", 6, rot=-18),
          path("M 104 80 L 164 60", None, "#2E5A14", 3.5, op=0.6))
    s.add(crown(180, 122, 78, 42, s))
    for cx, rx, ry in ((84, 58, 80), (276, 58, 80), (130, 62, 86), (230, 62, 86), (180, 60, 87)):
        s.add(ellipse(cx, 196, rx, ry, s.lin([light(c, 0.3), c, dark(c, 0.16)]), dk, 7))
    s.add(ellipse(110, 144, 16, 30, WHITE, op=0.3, rot=24))
    s.add(beyes(190, 184, 40, 23, 5, "angry"))
    s.add(path("M 146 232 Q 190 262 234 232 Q 190 244 146 232 Z", "#5E1F10", EYE, 5))
    s.add(rect(180, 236, 18, 13, 3, WHITE, EYE, 3))
    s.add(cheeks(190, 226, 84, "#E0421A", 18, 11))
    done(s, 8)

    # 09 cave: Crystal Golem King
    c = "#8088A6"
    dk = "#2A2D45"
    s = Svg(360, 300)
    s.add(gem(84, 176, 70, 34, "#3FD8CC", -52, 5), gem(276, 176, 70, 34, "#3FD8CC", 52, 5))
    s.add(gem(126, 128, 88, 40, "#B77DFF", -24, 5), gem(234, 128, 88, 40, "#B77DFF", 24, 5), gem(180, 116, 108, 48, "#3FD8CC", 0, 5))
    pts = [(40, 284), (30, 214), (58, 144), (114, 100), (180, 88), (246, 100), (302, 144), (330, 214), (320, 284)]
    s.add(poly(pts, s.lin([light(c, 0.25), c, dark(c, 0.2)]), dk, 9))
    s.add(poly([(64, 152), (118, 108), (176, 98), (128, 146)], WHITE, op=0.25),
          poly([(302, 150), (324, 214), (316, 278), (270, 278), (286, 200)], "#000000", op=0.12))
    s.add(path("M 70 230 L 92 244 L 86 266 M 288 236 L 268 250 L 276 270 M 150 104 L 160 122", None, dk, 4, op=0.6))
    s.add(beyes(190, 194, 40, 19, 4, None, iris="#0F5F5A", white="#B9FFF2"))
    s.add(poly([(100, 152), (280, 152), (270, 178), (190, 190), (110, 178)], dark(c, 0.3), dk, 7))
    s.add(path("M 138 238 L 242 238 L 234 266 L 146 266 Z", "#3A3E58", dk, 6))
    for x in (150, 176, 202):
        s.add(rect(x, 244, 20, 22, 3, "#E6EAF5", dk, 4))
    done(s, 9)

    # 10 volcano: Magma King
    s = Svg(360, 300)
    rk, ro = "#54444C", "#1E1418"
    s.add(both([path("M 108 118 C 76 108 54 76 62 34 C 86 56 118 68 138 94 Z", s.lin([light(rk, 0.2), rk]), ro, 7)]))
    s.add(flame(138, 112, 52, 58, 5), flame(222, 112, 52, 58, 5), flame(180, 104, 78, 94, 6))
    bd = dome(180, 124, 84)
    cp = s.clip(path(bd))
    s.add(path(bd, s.lin(["#FFD23F", "#FF7A1A", "#D9341A"])))
    s.add(group(both([path("M 40 290 C 44 250 62 224 86 210 L 112 238 L 98 262 L 126 290 Z", rk, ro, 6),
                      path("M 70 250 L 84 262 L 78 278", None, "#FFB03B", 4)]) +
                [circle(118, 140, 10, "#FFF2A0", op=0.7), circle(250, 150, 7, "#FFF2A0", op=0.7), circle(232, 124, 5, "#FFF2A0", op=0.7)],
                extra=cp))
    s.add(path(bd, None, "#7A1A14", 8))
    s.add(ellipse(124, 126, 30, 13, WHITE, op=0.4, rot=-30))
    s.add(beyes(190, 182, 39, 23, 5, "angry", white="#FFF8C9"))
    s.add(path("M 146 232 Q 190 270 234 232 Q 190 242 146 232 Z", "#5E1410", EYE, 5))
    s.add(poly([(160, 237), (176, 240), (169, 254)], WHITE), poly([(220, 237), (204, 240), (211, 254)], WHITE))
    done(s, 10)

    # 12 sakura: Mochi King
    c = "#FFC2DA"
    dk = "#B8477A"
    s = Svg(360, 300)
    s.add(both([ellipse(58, 150, 40, 20, s.lin(["#FFA6CC", "#F986B4"]), dk, 6, rot=-42)]))
    bd = dome(180, 142, 100)
    cp = s.clip(path(bd))
    s.add(path(bd, body_grad(s, c, 0.5, 0.1)))
    s.add(group([path("M 30 246 Q 180 206 330 246 L 340 300 L 20 300 Z", s.lin(["#8FCB5A", "#5E9A3A"]), "#3F6A1F", 6),
                 path("M 90 232 L 96 290 M 150 222 L 152 290 M 210 222 L 208 290 M 270 232 L 264 290", None, "#3F6A1F", 3.5, op=0.45)],
                extra=cp))
    s.add(path(bd, None, dk, 8))
    s.add(ellipse(108, 144, 34, 15, WHITE, op=0.6, rot=-26))
    for k in range(5):
        ar = math.radians(k * 72 - 90)
        s.add(circle(180 + math.cos(ar) * 25, 80 + math.sin(ar) * 25, 21, s.lin(["#FFB3D1", "#FF7FB4"]), dk, 5))
    s.add(circle(180, 80, 13, "#FFE27A", "#D99A00", 4))
    s.add(beyes(190, 178, 42, 22, 5, "angry", bw=9))
    s.add(path("M 174 218 Q 190 208 206 218", None, EYE, 6.5))
    s.add(cheeks(190, 208, 82, "#FF6FA8", 20, 12))
    done(s, 12)

    # 13 deepsea: Angler King
    c = "#3A4FA8"
    dk = "#101A44"
    s = Svg(360, 300)
    s.add(poly([(58, 190), (8, 146), (24, 192), (8, 240)], s.lin(["#6F8AF0", "#4A63C8"]), dk, 7))
    for x, y, a in ((92, 132, -38), (124, 106, -22), (160, 92, -8)):
        s.add(group([poly([(x - 16, y + 12), (x, y - 34), (x + 16, y + 12)], "#6F8AF0", dk, 6)],
                    transform="rotate(%d %d %d)" % (a, x, y)))
    s.add(circle(296, 52, 48, s.rad([(0, "#FFF6B0", 0.75), (1, "#FFF6B0", 0)])))
    s.add(path("M 204 96 C 204 44 254 22 290 46", None, dk, 15), path("M 204 96 C 204 44 254 22 290 46", None, "#5F7BE0", 7))
    s.add(circle(296, 52, 17, s.rad([(0, WHITE), (1, "#FFE66B")]), "#B8860B", 4))
    bd = dome(174, 126, 84)
    cp = s.clip(path(bd))
    s.add(path(bd, body_grad(s, c, 0.3, 0.3)))
    s.add(group([ellipse(190, 290, 120, 44, light(c, 0.35), op=0.7)], extra=cp))
    s.add(path(bd, None, dk, 8))
    for x, y in ((74, 206), (92, 172), (118, 144), (72, 244)):
        s.add(circle(x, y, 15, s.rad([(0, "#7DF9E0", 0.6), (1, "#7DF9E0", 0)])), circle(x, y, 5.5, "#C9FFF4"))
    s.add(beyes(196, 166, 38, 22, 5, "angry", white="#FFF8C9"))
    s.add(path("M 122 220 Q 192 246 262 218 Q 258 268 192 272 Q 128 268 122 220 Z", "#0D1230", dk, 6))
    for x in (146, 170, 194, 218, 242):
        y = 229 + 10 * (1 - ((x - 192) / 70.0) ** 2)
        s.add(poly([(x - 9, y - 1), (x + 9, y - 1), (x, y + 19)], WHITE))
    for x in (158, 182, 206, 230):
        s.add(poly([(x - 8, 268), (x + 8, 268), (x, 252)], WHITE))
    s.add(ellipse(104, 250, 30, 15, s.lin(["#6F8AF0", "#4A63C8"]), dk, 6, rot=30))
    done(s, 13)

    # 14 storm: Thunder King
    c = "#6A6788"
    dk = "#2A2840"
    s = Svg(360, 300)
    bolt = [(118, 116), (90, 66), (112, 68), (86, 14), (146, 74), (122, 72), (146, 112)]
    s.add(both([poly(bolt, s.lin(["#FFF6A0", "#FFD23F"]), "#B8860B", 6)]))
    s.add(both([poly([(30, 150), (48, 150), (38, 170), (52, 170), (26, 204), (34, 178), (22, 178)], "#FFE98A", "#B8860B", 3.5)]))
    puffs = [(180, 204, 100), (96, 238, 56), (264, 238, 56), (110, 170, 56), (250, 170, 56), (180, 134, 66),
             (144, 152, 52), (216, 152, 52)]
    cp = s.clip(rect(0, 0, 360, 285))
    s.add(group(blob(puffs, c, dk, 8) + [circle(x - 5, y - 9, r * 0.78, light(c, 0.16)) for x, y, r in puffs[3:]] +
                [ellipse(180, 282, 130, 26, dark(c, 0.25), op=0.8)], extra=cp))
    s.add(line([(50, 284), (310, 284)], dk, 8))
    s.add(beyes(190, 190, 39, 23, 5, "angry", white="#FFF2A0", bw=9))
    s.add(rect(152, 234, 76, 26, 9, WHITE, EYE, 5))
    s.add(path("M 171 236 L 171 258 M 190 236 L 190 258 M 209 236 L 209 258 M 154 247 L 226 247", None, EYE, 3.5))
    done(s, 14)

    # 15 temple: Golden Idol King
    c = "#F2C744"
    dk = "#6E4A10"
    jade = "#2FC9A8"
    s = Svg(360, 300)
    for i, a in enumerate(range(-160, -19, 20)):
        ar = math.radians(a)
        fc = (jade, "#E0523A")[i % 2]
        s.add(ellipse(180 + math.cos(ar) * 82, 132 + math.sin(ar) * 82, 40, 16, s.lin([light(fc, 0.3), fc]), dark(fc, 0.5), 6, rot=a))
    s.add(both([circle(44, 196, 26, s.lin([light(c, 0.4), c]), dk, 7), circle(44, 196, 10, jade, dk, 4)]))
    bd = rrect_path(52, 106, 256, 178, 54, 54, 16, 16)
    s.add(path(bd, s.lin([light(c, 0.4), c, dark(c, 0.2)]), dk, 8))
    s.add(path("M 66 142 L 86 128 L 106 142 L 126 128 L 146 142 M 214 142 L 234 128 L 254 142 L 274 128 L 294 142",
               None, dk, 4.5, op=0.55))
    s.add(poly([(180, 116), (196, 134), (180, 152), (164, 134)], jade, dk, 5), poly([(180, 123), (188, 134), (180, 144)], light(jade, 0.5)))
    s.add(ellipse(96, 126, 22, 9, WHITE, op=0.4, rot=-24))
    s.add(beyes(190, 196, 44, 22, 5, None, iris="#0F5F4E"))
    for sx in (-1, 1):
        s.add(ellipse(190 + sx * 44, 196, 22, 25.5, None, dk, 5))
    s.add(path("M 118 166 L 172 176", None, dk, 11), flipx([path("M 118 166 L 172 176", None, dk, 11)], 380))
    s.add(rect(138, 236, 104, 34, 10, WHITE, dk, 6))
    s.add(path("M 164 238 L 164 268 M 190 238 L 190 268 M 216 238 L 216 268 M 140 253 L 240 253", None, dk, 4))
    s.add(both([path("M 78 240 a 12 12 0 1 1 12 12", None, dk, 4.5, op=0.5)]))
    done(s, 15)

    # 16 aurora: Glacier King
    c = "#8FE0E8"
    dk = "#235E86"
    s = Svg(360, 300)
    s.add(path("M 74 214 C 40 150 86 100 58 34 C 112 72 116 140 138 190 Z", s.lin(["#5FFFB0", "#3FD8C0"]), None, None, op=0.8))
    s.add(path("M 286 214 C 320 150 274 100 302 34 C 248 72 244 140 222 190 Z", s.lin(["#7DD8FF", "#5F9BFF"]), None, None, op=0.8))
    s.add(path("M 146 160 C 124 98 196 62 176 6 C 226 50 236 104 216 160 Z", s.lin(["#FF9AE8", "#C77DFF"]), None, None, op=0.85))
    s.add(gem(142, 124, 56, 26, "#DDF8FF", -22, 5), gem(218, 124, 56, 26, "#DDF8FF", 22, 5), gem(180, 116, 78, 34, "#F1FDFF", 0, 5))
    pts = [(44, 284), (30, 216), (64, 142), (122, 102), (180, 92), (238, 102), (296, 142), (330, 216), (316, 284)]
    s.add(poly(pts, s.lin(["#E3FCFF", c, "#5FB4D9"]), dk, 8))
    s.add(poly([(64, 142), (122, 102), (152, 154), (98, 190)], WHITE, op=0.5),
          poly([(238, 102), (296, 142), (272, 198), (224, 152)], "#2F7FB0", op=0.14),
          poly([(30, 216), (98, 190), (120, 284), (44, 284)], WHITE, op=0.22),
          poly([(330, 216), (272, 198), (250, 284), (316, 284)], "#2F7FB0", op=0.16))
    s.add(path("M 122 102 L 152 154 L 98 190 M 238 102 L 224 152 L 272 198 M 152 154 L 180 92 L 224 152", None, WHITE, 3.5, op=0.6))
    s.add(beyes(190, 196, 40, 22, 5, "angry", iris="#1F6FA8"))
    s.add(path("M 160 240 Q 190 228 220 240", None, EYE, 6.5))
    s.add(poly([(160, 238), (176, 236), (170, 278)], WHITE, dk, 4), poly([(220, 238), (204, 236), (210, 278)], WHITE, dk, 4))
    s.add(poly(star_points(84, 232, 13, 3.6, 4), WHITE), poly(star_points(286, 170, 9, 2.6, 4), WHITE))
    done(s, 16)

    # 17 swamp: Toad King
    c = "#7FB03A"
    dk = "#2E4A14"
    s = Svg(360, 300)
    s.add(crown(180, 130, 66, 56, s, "#B58CFF"))
    for x in (112, 248):
        s.add(circle(x, 124, 48, s.lin([light(c, 0.3), c]), dk, 8))
    bd = dome(180, 152, 122)
    cp = s.clip(path(bd))
    s.add(path(bd, body_grad(s, c, 0.3, 0.2)))
    s.add(group([ellipse(184, 290, 124, 50, "#E8F2B0", op=0.9)] +
                [circle(x, y, r, dark(c, 0.25), op=0.7) for x, y, r in
                 ((60, 210, 11), (84, 176, 8), (296, 204, 12), (276, 172, 7), (180, 150, 9), (150, 166, 6), (46, 250, 7), (316, 246, 8))],
                extra=cp))
    s.add(path(bd, None, dk, 8))
    for x in (116, 252):
        s.add(circle(x, 120, 30, "#FFE98A", dk, 5), ellipse(x + 5, 124, 15, 11, EYE), circle(x + 10, 119, 4, WHITE))
        s.add(path("M %d 108 A 31 31 0 0 1 %d 108 Z" % (x - 29, x + 29), dark(c, 0.1), dk, 5))
    s.add(circle(168, 196, 4.5, dk), circle(204, 196, 4.5, dk))
    s.add(path("M 64 222 Q 184 262 304 222", None, EYE, 7.5), path("M 64 222 l -8 12 M 304 222 l 8 12", None, EYE, 6))
    s.add(cheeks(184, 222, 132, "#FF8FA3", 16, 10))
    for x in (104, 264):
        s.add(blob([(x - 22, 280, 13), (x, 276, 15), (x + 22, 280, 13)], light(c, 0.12), dk, 5))
    done(s, 17)

    # 18 castle: Iron King
    c = "#6A7090"
    dk = "#16172A"
    s = Svg(360, 300)
    s.add(both([path("M 100 136 C 52 130 20 88 30 28 C 58 66 104 80 134 104 Z", s.lin(["#FFF8E6", "#D9C9A4"]), "#5E5030", 7),
                path("M 44 66 Q 66 92 96 106", None, "#5E5030", 3.5, op=0.4)]))
    s.add(path("M 178 100 C 146 66 158 22 204 6 C 192 32 220 52 206 100 Z", s.lin(["#FF6B5E", "#B8322E"]), "#5E1418", 7))
    s.add(both([poly([(28, 250), (4, 206), (52, 216)], "#C9D2F0", dk, 6), poly([(50, 212), (40, 164), (82, 196)], "#C9D2F0", dk, 6),
                circle(62, 244, 42, s.lin([light(c, 0.2), dark(c, 0.2)]), dk, 8)]))
    bd = dome(180, 120, 86)
    cp = s.clip(path(bd))
    s.add(path(bd, s.lin([light(c, 0.45), c, dark(c, 0.3)])))
    s.add(group([rect(0, 116, 360, 24, 0, s.lin([light(GOLD, 0.3), GOLD]), GOLD_D, 5),
                 ellipse(180, 300, 150, 40, s.rad([(0, "#FF8A2A", 0.8), (1, "#FF8A2A", 0)])),
                 rect(172, 60, 16, 90, 0, light(c, 0.3), dk, 4)], extra=cp))
    s.add(path(bd, None, dk, 8))
    for x in (120, 150, 210, 240):
        s.add(circle(x, 128, 6.5, "#FF5A5F", GOLD_D, 3))
    s.add(circle(180, 128, 10, "#FF5A5F", GOLD_D, 4))
    s.add(rect(100, 158, 180, 56, 26, "#0E0F1A", dk, 7))
    for sx in (-1, 1):
        s.add(circle(190 + sx * 40, 188, 34, s.rad([(0, "#FF8A2A", 0.55), (1, "#FF8A2A", 0)])))
    s.add(poly([(126, 176), (172, 190), (168, 204), (132, 200)], "#FFB03B"), poly([(254, 176), (208, 190), (212, 204), (248, 200)], "#FFB03B"))
    s.add(poly([(140, 186), (166, 193), (164, 200), (142, 197)], "#FFF6B0"), poly([(240, 186), (214, 193), (216, 200), (238, 197)], "#FFF6B0"))
    s.add(rect(146, 228, 88, 42, 12, dark(c, 0.3), dk, 6))
    for x in (162, 176, 190, 204, 218):
        s.add(line([(x, 234), (x, 264)], "#0E0F1A", 6))
    for x, y in ((84, 226), (296, 226), (72, 262), (308, 262)):
        s.add(circle(x, y, 5.5, light(c, 0.5), dk, 3))
    done(s, 18)

    # 19 rainbow: Prism King
    s = Svg(360, 300)
    lo = "#7A6BB8"
    for i, col in enumerate(["#FF7FB0", "#FFB56B", "#FFE66B", "#7FE0A0", "#7FC8FF", "#B79CFF"]):
        r = 152 - i * 11
        s.add(path("M %d 196 A %d %d 0 0 1 %d 196" % (180 - r, r, r, 180 + r), None, col, 11.5, extra='stroke-linecap="butt"'))
    s.add(path("M 22 196 A 158 158 0 0 1 338 196", None, lo, 5))
    s.add(both([ellipse(62, 232, 46, 17, WHITE, lo, 6, rot=14), ellipse(52, 204, 50, 18, WHITE, lo, 6, rot=-8),
                ellipse(62, 176, 52, 19, s.lin([WHITE, "#F1EAFF"]), lo, 6, rot=-30)]))
    pts = [(128, 122), (112, 48), (152, 82), (180, 30), (208, 82), (248, 48), (232, 122)]
    s.add(poly(pts, s.lin([light(GOLD, 0.4), GOLD]), GOLD_D, 6))
    for (x, y), col in zip((pts[1], pts[5]), ("#FF7FB0", "#7FC8FF")):
        s.add(circle(x, y, 9, col, GOLD_D, 4))
    s.add(poly(star_points(180, 30, 22, 10), s.lin(["#FFFBD8", "#FFE066"]), GOLD_D, 4))
    bd = dome(180, 110, 98)
    cp = s.clip(path(bd))
    s.add(path(bd, s.lin(["#FFFFFF", "#F6EEFF", "#D9C9F7"])))
    band = []
    for i, col in enumerate(["#FF9ECF", "#FFE680", "#8FE8B0", "#8CCBFF"]):
        band.append(path("M 60 %d Q 180 %d 300 %d" % (252 + i * 11, 232 + i * 11, 252 + i * 11), None, col, 11.5))
    s.add(group(band, extra=cp))
    s.add(path(bd, None, lo, 8))
    s.add(ellipse(126, 142, 30, 14, WHITE, op=0.9, rot=-28))
    s.add(beyes(190, 186, 38, 22, 5, "angry", iris="#6A3FC8", bw=7))
    s.add(path("M 172 230 Q 192 220 208 232", None, EYE, 6))
    s.add(cheeks(190, 218, 72, "#FF8FC7", 17, 11))
    s.add(poly(star_points(110, 212, 10, 4.5), "#FFE066", GOLD_D, 2.5))
    done(s, 19)

    # 20 space: the Shadow King, final boss
    s = Svg(360, 300)
    dk = "#07051A"
    aura = []
    for i in range(26):
        a = math.radians(-205 + i * 230 / 25.0)
        r = 172 if i % 2 == 0 else 138
        aura.append((180 + math.cos(a) * r * 1.0, 200 + math.sin(a) * r * 1.02))
    cpa = s.clip(rect(0, 0, 360, 286))
    s.add(group([poly(aura, s.lin(["#5A2AA8", "#22124A"]), "#D04FE0", 5, op=0.95)], extra=cpa))
    s.add(both([path("M 96 126 C 36 124 2 70 18 8 C 44 56 102 68 142 92 Z", s.lin(["#C9B8FF", "#5A4AA8", "#2A1F66"]), dk, 8),
                path("M 34 50 Q 62 86 104 102", None, "#E3D9FF", 4, op=0.45)]))
    cpts = [(122, 114), (108, 44), (146, 74), (180, 26), (214, 74), (252, 44), (238, 114)]
    s.add(poly(cpts, s.lin(["#FFE27A", "#D98A1E"]), "#6E3A00", 7))
    s.add(circle(180, 34, 30, s.rad([(0, "#FF5FD2", 0.8), (1, "#FF5FD2", 0)])))
    s.add(poly([(180, 14), (194, 34), (180, 56), (166, 34)], s.lin(["#FFB8F0", "#FF4FC8"]), "#7A1466", 4.5))
    for x, y in (cpts[1], cpts[5]):
        s.add(circle(x, y, 9, "#7DEBFF", "#6E3A00", 4))
    bd = dome(180, 140, 88)
    cp = s.clip(path(bd))
    s.add(path(bd, s.lin(["#5444B0", "#2A1F66", "#120C30"])))
    inner = [ellipse(96, 262, 110, 42, s.rad([(0, "#C040D0", 0.5), (1, "#C040D0", 0)])),
             ellipse(290, 250, 90, 50, s.rad([(0, "#4060E0", 0.5), (1, "#4060E0", 0)]))]
    rs = random.Random(2020)
    for i in range(26):
        x, y = rs.uniform(40, 320), rs.uniform(112, 280)
        if 96 < x < 284 and 150 < y < 270:
            continue
        inner.append(circle(x, y, rs.uniform(1.6, 3.4), rs.choice([WHITE, "#FFF2B8", "#BFE9FF"]), op=rs.uniform(0.6, 1.0)))
    inner.append(poly(star_points(70, 208, 10, 2.8, 4), WHITE, op=0.9))
    inner.append(poly(star_points(300, 180, 8, 2.4, 4), WHITE, op=0.9))
    s.add(group(inner, extra=cp))
    s.add(path(bd, None, dk, 9))
    s.add(ellipse(120, 126, 34, 12, WHITE, op=0.22, rot=-26))
    for sx in (-1, 1):
        s.add(circle(190 + sx * 46, 184, 46, s.rad([(0, "#7DEBFF", 0.6), (1, "#7DEBFF", 0)])))
    eye = [path("M 100 166 Q 142 150 176 190 Q 140 212 108 200 Z", s.lin(["#FFFFFF", "#9FF3FF"]), dk, 5),
           ellipse(142, 186, 7, 15, dk, rot=-18), circle(138, 178, 4, WHITE)]
    s.add(group(eye), flipx(eye, 380))
    s.add(path("M 110 226 Q 190 258 270 226 Q 262 284 190 284 Q 118 284 110 226 Z", "#0A0618", dk, 6))
    for i, x in enumerate(range(128, 260, 21)):
        y = 233 + 12 * (1 - ((x + 8 - 190) / 78.0) ** 2)
        s.add(poly([(x, y - 2), (x + 17, y - 2), (x + 8.5, y + 18)], WHITE))
    for x in range(140, 240, 21):
        s.add(poly([(x, 281), (x + 16, 281), (x + 8, 265)], "#E6ECFF"))
    for x, y, r, col in ((26, 150, 9, "#FF5FD2"), (336, 138, 8, "#7DEBFF"), (40, 96, 6, "#7DEBFF"), (322, 84, 6, "#FF5FD2")):
        s.add(poly([(x, y - r * 1.5), (x + r, y), (x, y + r * 1.5), (x - r, y)], col, dk, 3))
    done(s, 20)

    # the storm cloud the Shadow King rides in his last phase
    s = Svg(420, 160, centered=True)
    cl = [(-140, 20, 46), (156, 24, 40), (-84, -6, 58), (108, 0, 54), (-20, -12, 64), (48, -8, 60),
          (-70, 30, 46), (70, 30, 46), (0, 22, 54)]
    s.add(blob(cl, "#3A2F6B", "#0D0A24", 6))
    s.add([circle(x - 4, y - 9, r - 12, "#5A4FA0") for x, y, r in cl[:6]])
    s.add([circle(x, y + 4, r - 9, "#3A2F6B") for x, y, r in cl[6:]])
    s.add(ellipse(0, 52, 150, 22, s.rad([(0, "#C040D0", 0.55), (1, "#C040D0", 0)])))
    for x, y in ((-120, 14), (-52, -30), (16, -44), (92, -22), (140, 22), (-90, 44), (60, 46)):
        s.add(circle(x, y, 2.6, WHITE, op=0.9))
    for x, k in ((-96, 1), (104, -1)):
        s.add(poly([(x, 36), (x + 13 * k, 36), (x + 4 * k, 52), (x + 15 * k, 52), (x - 8 * k, 76), (x - 1 * k, 58), (x - 10 * k, 58)],
                   "#7DEBFF", "#0D0A24", 3))
    save(s, "enemies/boss_20_cloud.svg")


# @@NEXT@@


def main(out_dir):
    global OUT, GA
    OUT = out_dir
    import gen_art
    GA = gen_art
    themes = GA.THEMES
    gen_backgrounds(themes)
    gen_deco(themes)
    gen_theme_enemies(themes)
    gen_items()
    gen_ui()
    gen_new_enemies()
    gen_bosses()
