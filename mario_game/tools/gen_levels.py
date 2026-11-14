#!/usr/bin/env python3
"""Builds the 25 levels and writes them to scripts/level_data.gd.

    python3 tools/gen_levels.py            # write level_data.gd and print a report
    python3 tools/gen_levels.py --dump     # also print every level as text

Each level is described as a short recipe made of building blocks (a flat run,
a pit, a staircase, a moving platform...). The blocks only ever produce jumps
that are comfortably within what the panda can do with a SINGLE jump:
  - steps up are at most 2 tiles high
  - pits are at most 3 tiles wide
The double jump is therefore always a safety net, never a requirement, except
for some of the optional gems. After building, every level is checked by a
reachability search (see `validate`).

Map legend (same as scripts/level.gd):
  # ground   = thin platform   ~ crumbling block   ^ spikes   S bouncy mushroom
  o star     G gem             H heart             P start    C checkpoint   E goal
  s slime    x spiky           b / v flyers        K boss     1-9 signs
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "scripts", "level_data.gd")
SURFACE = "=#~"          # things you stand on: "^n" means n tiles above the ground surface
HEADROOM = 7             # empty rows kept above the highest thing in a level
THEMES = ["meadow", "desert", "snow", "night", "candy"]


class B:
    """Level builder. A cursor walks from left to right laying down ground."""

    def __init__(self, name, world):
        self.name = name
        self.theme = THEMES[world]
        self.music = "world%d" % (world + 1)
        self.x = 0
        self.g = 0                # row of the ground surface at the cursor (smaller = higher)
        self.ground = {}          # column -> surface row
        self.cells = {}           # (x, y) -> char
        self.movers = []
        self.signs = []

    # ---- primitives --------------------------------------------------------
    def put(self, x, y, ch):
        old = self.cells.get((x, y))
        if old is not None and old != ch:
            if ch == "o":
                return                      # a star never replaces something else...
            if old != "o":                  # ...but anything may replace a star
                raise ValueError("%s: cell (%d,%d) already holds %r, cannot put %r" % (self.name, x, y, old, ch))
        self.cells[(x, y)] = ch

    def spec(self, text):
        """Places things relative to the cursor. Tokens look like  o2  o2-5  G3^4  =1-3^2
        (char, column or column range, optional height). Height counts tiles above the
        standing level for items, and above the ground surface for platforms."""
        for tok in text.split():
            m = re.fullmatch(r"(.)(\d+)(?:-(\d+))?(?:\^(\d+))?", tok)
            if not m:
                raise ValueError("bad token %r in %s" % (tok, self.name))
            ch, x0 = m.group(1), int(m.group(2))
            x1 = int(m.group(3)) if m.group(3) else x0
            h = int(m.group(4)) if m.group(4) else 0
            for lx in range(x0, x1 + 1):
                row = self.g - h if ch in SURFACE else self.g - 1 - h
                self.put(self.x + lx, row, ch)
        return self

    def f(self, n, text=""):
        """Flat ground for n columns."""
        for i in range(n):
            self.ground[self.x + i] = self.g
        self.spec(text)
        self.x += n
        return self

    def gap(self, n, text=""):
        """n columns with no ground at all."""
        self.spec(text)
        self.x += n
        return self

    def u(self, h=1):
        self.g -= h
        return self

    def d(self, h=1):
        self.g += h
        return self

    def sign(self, lx, text):
        self.signs.append(text)
        self.put(self.x + lx, self.g - 1, str(len(self.signs)))
        return self

    def mover(self, lx, up, dx, dy, secs=None, phase=0.0):
        dist = abs(dx) + abs(dy)
        self.movers.append([self.x + lx, self.g - up, dx, dy, secs or round(max(4.0, dist * 1.5), 1), phase])
        return self

    # ---- building blocks ---------------------------------------------------
    def start(self):
        return self.f(5, "P1")

    def pit(self, w):
        """A pit with an arc of stars showing the jump."""
        assert 1 <= w <= 3
        return self.gap(w, {1: "o0^1", 2: "o0^1 o1^1", 3: "o0^1 o1^2 o2^1"}[w])

    def hill(self, h, w, text=""):
        return self.u(h).f(w, text).d(h)

    def dip(self, h, w, text=""):
        return self.d(h).f(w, text).u(h)

    def stairs(self, steps, w=2, direction=1, stars=True):
        for _ in range(steps):
            if direction > 0:
                self.u(1)
            else:
                self.d(1)
            self.f(w, "o%d" % (w // 2) if stars else "")
        return self

    def cp(self):
        return self.f(4, "C2")

    def fin(self):
        return self.f(10, "o1-3 E6")

    def bridge(self, n, up=2, w=3, text=""):
        """Flat run with a thin platform floating above it, topped with stars."""
        at = (n - w) // 2
        return self.f(n, "=%d-%d^%d o%d-%d^%d %s" % (at, at + w - 1, up, at, at + w - 1, up, text))

    def tower(self, gem=True):
        """Two stacked platforms; the gem waits on the top one."""
        return self.f(8, "=1-3^2 =4-6^4 o1-3^2 o4^4 o6^4 %s" % ("G5^4" if gem else "o5^4"))

    def islands(self, count, w=3, space=2, rise=0, foe=""):
        """Floating islands across one long pit. Leaves the cursor after the last island."""
        for i in range(count):
            self.gap(space, "o0^1" if space == 1 else ("o0^1 o1^1" if space == 2 else "o0^1 o1^2 o2^1"))
            self.u(rise)
            for lx in range(w):
                self.put(self.x + lx, self.g, "#")
                self.put(self.x + lx, self.g + 1, "#")
            if w >= 3:
                self.spec("o%d" % (w // 2))
            if foe and i == count - 1 and w >= 4:
                self.spec("%s%d" % (foe, w - 2))
            self.x += w
        return self

    def spring(self, h=4, w=6, text=""):
        """A bouncy mushroom in front of a ledge too tall to jump."""
        assert 3 <= h <= 5
        self.f(3, "S1 " + " ".join("o1^%d" % k for k in range(2, h + 2)))
        return self.u(h).f(w, text)

    def spikes(self, n=2, lead=2, tail=2):
        assert 1 <= n <= 2
        arc = "o%d^2 o%d^2" % (lead, lead + n - 1) if n == 2 else "o%d^2" % lead
        return self.f(lead + n + tail, "^%d-%d %s" % (lead, lead + n - 1, arc))

    def mover_gap(self, w, phase=0.0, foe=""):
        """A wide pit crossed on a platform that glides from side to side."""
        assert 6 <= w <= 11
        self.mover(0, 0, w - 3, 0, phase=phase)
        return self.gap(w, "o2-%d^1 %s" % (w - 3, foe))

    def elevator(self, h, w=5, text=""):
        """A platform that goes up and down next to a tall ledge."""
        assert 3 <= h <= 6
        self.mover(0, 1, 0, -(h - 1))
        self.f(3, " ".join("o1^%d" % k for k in range(2, h + 1)))
        return self.u(h).f(w, text)

    def crumble(self, n):
        """A pit bridged by cracked blocks that fall away after you step on them."""
        return self.gap(n, "~0-%d o1-%d^1" % (n - 1, n - 2))

    # ---- output ------------------------------------------------------------
    def build(self):
        tops = list(self.ground.values()) + [y for (_, y) in self.cells]
        for m in self.movers:
            tops += [m[1], m[1] + m[3]]
        top = min(tops) - HEADROOM
        bottom = max(self.ground.values()) + 2          # lowest ground is two tiles thick
        if bottom - top < 12:
            top = bottom - 12
        rows = bottom - top
        cols = self.x
        grid = [[" "] * cols for _ in range(rows)]
        for x, g in self.ground.items():
            for y in range(g, bottom):
                grid[y - top][x] = "#"
        for (x, y), ch in self.cells.items():
            if not (0 <= x < cols and top <= y < bottom):
                raise ValueError("%s: %r at (%d,%d) is outside the level" % (self.name, ch, x, y))
            if grid[y - top][x] == "#" and ch != "#":
                raise ValueError("%s: %r at column %d is buried in the ground" % (self.name, ch, x))
            grid[y - top][x] = ch
        movers = [[m[0], m[1] - top, m[2], m[3], m[4], m[5]] for m in self.movers]
        return {"name": self.name, "theme": self.theme, "music": self.music,
                "map": ["".join(r) for r in grid], "movers": movers, "signs": self.signs}


# =============================================================== recipes ====
def w1_1(b):
    b.f(6, "P1").sign(1, "按 [移动] 向前走！").f(7, "o2-5")
    b.sign(1, "按 [跳] 跳起来，吃星星！").f(7, "o3^1 o4^2 o5^1")
    b.u(1).f(4, "o1-2").u(1).f(4, "o1-2").d(2)
    b.sign(1, "看到坑要跳过去哦！").f(4).pit(2).f(5, "o1-3")
    b.sign(1, "跳到果冻怪头上，踩扁它！").f(9, "s6")
    b.cp()
    b.f(7, "=2-4^2 o2^2 G3^2 o4^2")
    b.pit(2).f(7, "o1-2 s5")
    b.sign(1, "在空中再按一次跳，能跳得更高！").f(7, "o4^2 o4^3 G4^4")
    b.pit(2).f(8, "=3-5^2 o3-5^2 s6")
    b.f(5, "#2-3^2 G2^2 o3^2")
    b.fin()


def w1_2(b):
    b.start().f(5, "o1-3")
    b.stairs(3, 3).f(3, "o1")
    b.stairs(3, 2, -1).f(6, "s4")
    b.pit(2).hill(1, 5, "o1-3").pit(3)
    b.f(7, "=2-4^2 o2-4^2 s5")
    b.cp()
    b.tower()
    b.pit(2).f(7, "s5 o1-2")
    b.hill(2, 5, "o1-3 G2^4").f(3)
    b.pit(3).f(6, "s4")
    b.f(8, "s6 =2-4^2 G3^2 o2^2 o4^2")
    b.fin()


def w1_3(b):
    b.start().f(5, "o1-3")
    b.sign(0, "踩上红蘑菇，会弹得很高！").spring(4, 6, "o1-4")
    b.stairs(2, 3, -1).d(2).f(6, "s4")
    b.pit(2).f(4, "o1-2")
    b.spring(4, 5, "o1-3").pit(2).f(5, "G2^3 o1 o3")
    b.d(4).f(6, "s4 o1-2")
    b.cp()
    b.bridge(7, 2, 3, "s5").pit(3)
    b.f(4, "S1 o1^2 o1^3 o1^4 o1^5 G1^6").f(5, "o1-3")
    b.pit(2).f(6, "s4")
    b.spring(5, 5, "o1-3").pit(2).f(4, "o1-2").d(5)
    b.f(7, "=1-2^2 =4-5^3 G5^3 o1-2^2 o4^3")
    b.fin()


def w1_4(b):
    b.start().f(6, "o1-4")
    b.sign(1, "蜜蜂也可以踩哦！").f(9, "b5^1 o3-7^3")
    b.pit(2).f(6, "s4 o1-2")
    b.hill(2, 6, "o1-4 b3^2").pit(2)
    b.f(8, "=3-5^2 o3-5^2 G4^4 b6^3")
    b.cp()
    b.pit(3).f(5, "o1-3").gap(3, "o0^1 o1^2 o2^1 b1^4").f(6, "s4")
    b.hill(1, 5, "b2^2 o1-3")
    b.f(7, "s3 G4^4 s5")
    b.cp()
    b.spring(4, 6, "o1-4 b3^2").pit(2).f(4, "o1-2").d(4)
    b.f(8, "b4^1 o2-6^3 s6")
    b.pit(2).f(6, "=1-3^2 o1-3^2 G2^4")
    b.fin()


def w1_5(b):
    b.start().f(6, "o1-4 s4")
    b.sign(1, "吃到爱心可以恢复体力！").f(5, "H3^1")
    b.islands(3, 3, 2).gap(2, "o0^1 o1^1").f(6, "s4")
    b.hill(1, 5, "b2^2 o1-3").pit(3).f(4, "o1-2")
    b.cp()
    b.tower().pit(2)
    b.spring(4, 5, "o1-3").islands(2, 4, 3, 0, "s").gap(2, "o0^1 o1^1").f(5, "H2^1 o1").d(4)
    b.cp()
    b.f(8, "=1-3^2 =5-7^2 o1-3^2 o5-7^2 G4^4 s6")
    b.pit(3).f(4, "o1-2").islands(2, 3, 2, 1).gap(2, "o0^1 o1^1").f(6, "G3^3 o2 o4").d(2)
    b.fin()


def w2_1(b):
    b.start().f(5, "o1-3")
    b.sign(1, "尖刺很危险，跳过去！").spikes(1, 3, 3)
    b.f(6, "s4 o1-2").spikes(2)
    b.hill(1, 5, "o1-3").pit(2).f(5, "s3")
    b.cp()
    b.f(8, "^4 =2-6^2 o2-6^2 G4^4")
    b.pit(3).f(4, "o1-2").spikes(2).f(5, "s3")
    b.stairs(2, 3).spikes(1, 2, 2).pit(2).f(4, "o1-2").d(2)
    b.cp()
    b.f(6, "H2^1 s4")
    b.spring(4, 5, "o1-3").pit(2).f(5, "G2^3 o1 o3").d(4)
    b.pit(2).f(6, "=2-4^3 G3^3 o2^3 o4^3 #0^1")
    b.fin()


def w2_2(b):
    b.start().f(4, "o1-2")
    b.sign(1, "站到会动的平台上，它会带你过去！").f(3)
    b.mover_gap(7).f(6, "s4 o1-2")
    b.hill(1, 5, "o1-3").mover_gap(8, 0.5).f(4, "o1-2")
    b.cp()
    b.f(7, "=2-4^2 o2-4^2 G3^4 s5")
    b.pit(3).f(4).mover_gap(9).f(6, "H2^1 s4")
    b.spikes(2).stairs(2, 3)
    b.cp()
    b.mover_gap(8, 0.3, "b4^2").f(5, "o1-3 G2^4")
    b.pit(2).f(4, "o1-2").mover_gap(10, 0.6).f(3)
    b.f(5, "#1-2^2 G1^2 o2^2")
    b.fin()


def w2_3(b):
    b.start().f(5, "o1-3")
    b.sign(1, "带刺的怪物不能踩，要跳过去！").f(9, "x6")
    b.pit(2).f(7, "x4 o1-2")
    b.hill(2, 6, "s4 o1-2").spikes(1, 2, 2)
    b.cp()
    b.f(9, "x2 =3-5^2 o3-5^2 G4^2 x7")
    b.mover_gap(7).f(7, "x4 o1-2")
    b.spring(4, 6, "x4 o1-2").pit(2).f(4, "o1-2").d(4)
    b.cp()
    b.f(5, "H2^1").f(8, "s3 x6 b5^2")
    b.islands(2, 3, 2).gap(2, "o0^1 o1^1").f(7, "x5 G2^4")
    b.spikes(2).pit(2)
    b.f(8, "x3 =4-6^2 G5^2 o4^2 o6^2")
    b.fin()


def w2_4(b):
    b.start().f(5, "o1-3")
    b.sign(0, "这个平台会上下动，站上去等一等！").elevator(4, 6, "o1-4 s4")
    b.pit(2).f(5, "o1-3").d(4).f(6, "x4")
    b.elevator(5, 5, "o1-3").mover_gap(7).f(4, "G1^3")
    b.d(5).f(6, "s4")
    b.cp()
    b.stairs(3, 2).f(5, "^2 o2^2").pit(3).f(4, "o1-2").d(3)
    b.spring(5, 5, "o1-3").elevator(3, 5, "b2^2 o1-3").pit(2)
    b.f(5, "H2^1").d(8)
    b.cp()
    b.f(8, "x3 s6 =3-5^2 o3-5^2")
    b.elevator(4, 4, "o1-2").islands(2, 3, 2).gap(2, "o0^1 o1^1").f(6, "G3^4 x4")
    b.d(4).spikes(2)
    b.f(8, "=2-4^2 =5-6^4 G6^4 o2-4^2")
    b.fin()


def w2_5(b):
    b.start().f(6, "o1-4 s4")
    b.spikes(2).mover_gap(8).f(6, "x4 o1-2")
    b.stairs(3, 3).pit(3).f(5, "o1-3 H2^1")
    b.cp()
    b.elevator(4, 6, "x4 o1-2").mover_gap(7, 0.4).f(5, "G2^3 o1 o3")
    b.d(7).f(7, "s3 s5")
    b.cp()
    b.spring(4, 5, "o1-3").pit(3).f(4, "o1-2").d(4)
    b.f(9, "x3 b7^3 =2-4^2 G3^4 o2-4^2")
    b.mover_gap(9, 0.2, "b4^2").f(5, "H2^1")
    b.cp()
    b.spikes(2).pit(2)
    b.f(9, "x4 =5-7^3 #2-3^1 G6^3 o5^3 o7^3")
    b.fin()


def w3_1(b):
    b.start().f(5, "o1-3")
    b.sign(1, "裂开的石板会掉下去，快快走过去！").f(3)
    b.crumble(4).f(6, "s4 o1-2")
    b.hill(1, 5, "o1-3").crumble(5).f(5, "o1-3")
    b.cp()
    b.f(8, "=3-5^2 o3-5^2 G4^4 s6")
    b.pit(2).f(4).crumble(4).f(3, "o1").crumble(4).f(6, "x4")
    b.stairs(2, 3).pit(3).f(5, "H2^1").d(2)
    b.cp()
    b.spring(4, 5, "o1-3").crumble(5).f(5, "G2^3 s3").d(4)
    b.f(7, "b4^1 o2-5^3")
    b.spikes(2).crumble(6).f(4, "o1-2")
    b.f(7, "#2-3^2 ~4-5^2 G5^2 o2-3^2")
    b.fin()


def w3_2(b):
    b.start().f(6, "o1-4 s4")
    b.mover_gap(8).f(4, "o1-2").crumble(4).f(6, "x4")
    b.stairs(3, 2).f(4, "b2^2").mover_gap(7, 0.5).f(5, "o1-3")
    b.d(3).cp()
    b.f(9, "=2-4^2 ~5-6^4 G6^4 o2-4^2 s7")
    b.crumble(5).f(4, "H2^1").mover_gap(9, 0.3, "b4^2").f(6, "s4")
    b.spikes(2).elevator(4, 5, "o1-3").crumble(4).f(5, "G2^3")
    b.d(4).cp()
    b.f(6, "x4").mover_gap(10, 0.7).f(5, "o1-3")
    b.f(8, "=1-3^2 =5-7^2 G6^2 o1-3^2 o5^2 o7^2")
    b.fin()


def w3_3(b):
    b.start().f(5, "o1-3")
    b.spring(4, 5, "o1-3").elevator(4, 5, "s3 o1-2").stairs(2, 3)
    b.pit(2).f(5, "o1-3 G2^4")
    b.cp()
    b.spring(5, 6, "x4 o1-2").crumble(4).f(4, "o1-2")
    b.elevator(5, 6, "b3^2 o1-4").pit(3).f(5, "H2^1")
    b.stairs(3, 2).f(5, "s3")
    b.cp()
    b.mover_gap(8).f(6, "G3^3 x4")
    b.stairs(3, 3, -1).f(4, "o1-2").d(3).f(6, "s4")
    b.stairs(2, 3, -1).pit(2).f(5, "o1-3").d(4).f(6, "x4")
    b.d(4).f(7, "o1-5 b3^2")
    b.d(3).f(8, "=2-4^2 G3^2 o2^2 o4^2 s6")
    b.fin()


def w3_4(b):
    b.start().f(5, "o1-3")
    b.sign(1, "等它飞走再过去，不着急！").f(8, "v4^2 o2 o6")
    b.pit(2).f(7, "x5 o1-3").spikes(2)
    b.gap(3, "o0^1 o1^2 o2^1").f(8, "v2^2 v6^2 o4")
    b.cp()
    b.crumble(5).f(5, "G2^4 o1-3").mover_gap(8, 0.2, "v4^3").f(5, "H2^1")
    b.hill(2, 6, "s4 b3^2").spikes(1, 2, 2).pit(3).f(4, "o1-2")
    b.cp()
    b.f(10, "v2^2 v8^2 =4-6^2 G5^4 o4-6^2")
    b.elevator(4, 5, "x3").crumble(4).f(4, "o1-2").d(4)
    b.f(8, "s3 x6 b5^2")
    b.islands(2, 3, 2).gap(2, "o0^1 o1^1").f(7, "v3^2 G5^3 o1 o5")
    b.fin()


def w3_5(b):
    b.start().f(6, "o1-4 s4")
    b.crumble(4).f(4, "o1-2").mover_gap(8, 0.4).f(6, "x4")
    b.spring(4, 6, "o1-4 v3^2").pit(3).f(5, "H2^1")
    b.cp()
    b.spikes(2).crumble(5).f(5, "G2^3 s3")
    b.elevator(4, 5, "b2^2 o1-3").mover_gap(9, 0.6, "v4^3").f(4, "o1-2")
    b.d(8).f(7, "x3 s5")
    b.cp()
    b.f(9, "=1-3^2 ~4-5^4 =6-8^2 G5^4 o1-3^2 o6-8^2")
    b.f(6, "v3^2 o1 o5 H2^1").spikes(2)
    b.crumble(4).f(3, "o1").crumble(4).f(6, "x4")
    b.spring(5, 6, "s4 o1-2").pit(2).f(6, "G3^4 o2 o4").d(5)
    b.fin()


def w4_1(b):
    b.start().f(5, "o1-3")
    b.sign(1, "夜里的小蝙蝠，踩它或者躲开它！").f(9, "b5^1 o3-6^3")
    b.pit(2).f(6, "s4 o1-2")
    b.f(4, "S1 o1^2 o1^3 o1^4").gap(3, "o0^3 o1^3 o2^3").f(4, "S1 o1^2 o1^3 o1^4").gap(3, "o0^3 o1^3 o2^3").f(6, "o1-3 s4")
    b.cp()
    b.f(9, "=3-5^2 o3-5^2 G4^4 b7^3 x7")
    b.pit(2).hill(1, 5, "b2^2 o1-3").mover_gap(7).f(5, "H2^1")
    b.spikes(2).stairs(2, 3)
    b.cp()
    b.f(8, "v3^2 x6").crumble(4).f(5, "o1-3 G2^3")
    b.d(2).f(8, "s3 s6 b5^2")
    b.spring(4, 6, "o1-4").pit(2).f(4, "o1-2").d(4)
    b.f(8, "=2-3^2 =5-6^4 G6^4 o2-3^2 x4")
    b.fin()


def w4_2(b):
    b.start().f(5, "o1-3")
    for _ in range(3):
        b.f(4, "S1 o1^2 o1^3 o1^4").gap(3, "o0^3 o1^4 o2^3")
    b.f(7, "s5 o1-3")
    b.spring(5, 6, "o1-4 b3^2").pit(2).f(5, "G2^4 o1 o3")
    b.cp()
    b.d(5).f(7, "x3 s5")
    b.f(4, "S1 o1^2 o1^3 o1^4 o1^5 G1^6").f(5, "o1-3 H2^1").spikes(2)
    b.cp()
    b.spring(4, 5, "o1-3").f(3, "S1 o1^2 o1^3 o1^4").u(4).f(6, "x4 o1-2")
    b.mover_gap(8, 0.5, "b4^2").f(5, "o1-3")
    b.stairs(4, 2, -1).d(4).f(7, "s3 s5")
    b.crumble(4).f(8, "=1-3^2 =4-6^4 G5^4 o1-3^2")
    b.fin()


def w4_3(b):
    b.start().f(6, "o1-4 s4")
    b.mover_gap(7).f(3, "o1").mover_gap(7, 0.5).f(6, "x4")
    b.hill(2, 6, "b3^2 o1-4").spikes(2).pit(3).f(5, "H2^1")
    b.cp()
    b.elevator(4, 4, "o1-2").mover_gap(8, 0.3).f(5, "G2^4 o1 o3")
    b.d(4).f(9, "x2 x7 =3-5^2 o3-5^2")
    b.crumble(5).f(5, "s3").stairs(2, 3)
    b.cp()
    b.mover_gap(9, 0.2, "v4^3").f(4, "o1-2").mover_gap(8, 0.7, "b4^2").f(6, "x4")
    b.d(2).f(8, "v3^2 G5^3 o1 o6")
    b.f(8, "s2 x6 #3-4^2 G3^2 o4^2")
    b.fin()


def w4_4(b):
    b.start().f(5, "o1-3")
    b.spring(4, 4, "o1-2").elevator(4, 4, "o1-2").spring(4, 6, "s4 o1-2")
    b.pit(2).f(6, "=2-4^2 o2-4^2 G3^4")
    b.cp()
    b.crumble(4).f(4, "o1-2").mover_gap(8).f(6, "x4 H1^1")
    b.cp()
    b.f(9, "v3^2 v6^2 x8")
    b.stairs(3, 3, -1).f(6, "s4 G2^4").d(3)
    b.f(5, "o1-3").stairs(3, 3, -1).f(6, "x4").d(3)
    b.cp()
    b.crumble(5).f(4, "o1-2").d(3).f(8, "s2 b4^2 s6")
    b.f(8, "=1-2^2 =4-5^3 G5^3 o1-2^2 o4^3")
    b.fin()


def w4_5(b):
    b.start().f(6, "o1-4 s4")
    b.f(4, "S1 o1^2 o1^3 o1^4").gap(3, "o0^3 o1^4 o2^3").f(6, "x4 o1-2")
    b.mover_gap(8, 0.3, "b4^2").f(5, "H2^1").spikes(2)
    b.cp()
    b.elevator(5, 5, "v3^2 o1").crumble(5).f(5, "G2^3 s3")
    b.stairs(3, 2, -1).d(2).f(8, "x2 b4^2 x6")
    b.cp()
    b.spring(4, 6, "x4 o1-2").mover_gap(9, 0.6, "v4^3").f(5, "o1-3 H2^1")
    b.d(4).f(9, "s2 =3-5^2 G4^4 o3-5^2 s7")
    b.crumble(4).f(3, "o1").crumble(4).f(6, "x4")
    b.cp()
    b.f(9, "x2 #4-5^2 =6-7^4 G7^4 o4-5^2")
    b.fin()


def w5_1(b):
    b.start().f(5, "o1-3")
    b.islands(3, 3, 2).gap(2, "o0^1 o1^1").f(6, "s4 o1-2")
    b.mover_gap(8).f(4, "o1-2").islands(2, 4, 3, 0, "s").gap(2, "o0^1 o1^1").f(5, "H2^1")
    b.cp()
    b.f(8, "=2-4^2 o2-4^2 G3^4 b6^2")
    b.mover_gap(7, 0.5).f(5, "x3")
    b.cp()
    b.spring(4, 5, "o1-3").islands(2, 3, 2).gap(2, "o0^1 o1^1").f(5, "G2^3 o1 o3")
    b.d(4).f(7, "s2 b4^2 s5")
    b.crumble(5).f(4, "o1-2").islands(2, 3, 3).gap(2, "o0^1 o1^1")
    b.f(8, "=2-3^2 =5-6^4 G6^4 o2-3^2")
    b.fin()


def w5_2(b):
    b.start().f(5, "o1-3")
    b.elevator(4, 4, "o1-2").crumble(4).f(3, "o1").elevator(4, 5, "s3")
    b.pit(3).f(5, "G2^4 o1-3")
    b.cp()
    b.crumble(5).f(4, "o1-2").elevator(5, 5, "b2^2 o1-3").mover_gap(8, 0.4).f(5, "H2^1")
    b.stairs(3, 2, -1).f(5, "x3").d(4)
    b.cp()
    b.f(9, "=1-3^2 ~4-5^4 =6-8^2 G5^4 o1-3^2 o6-8^2")
    b.d(3).f(7, "s3 x5")
    b.cp()
    b.elevator(4, 4, "o1-2").crumble(5).f(6, "G3^3 s4")
    b.stairs(4, 2, -1).f(5, "o1-3")
    b.fin()


def w5_3(b):
    b.start().f(5, "o1-3")
    b.sign(1, "踩到蜜蜂会弹起来哦！").f(4)
    b.mover_gap(9, 0.0, "b4^2").f(4, "o1-2").mover_gap(10, 0.5, "b5^2").f(6, "s4")
    b.hill(2, 5, "o1-3").mover_gap(8, 0.3).f(5, "G2^4 H3^1")
    b.cp()
    b.mover_gap(11, 0.6, "b3^2 b7^2").f(6, "x4")
    b.spring(4, 6, "o1-4 v3^2").pit(3).f(4, "o1-2")
    b.cp()
    b.mover_gap(9, 0.2, "v4^3").f(3, "o1").mover_gap(9, 0.7, "v4^3").f(6, "G3^4 s4")
    b.d(4).f(7, "x2 b4^2 x5")
    b.crumble(5).f(4, "o1-2")
    b.f(8, "=2-4^3 #0^1 G3^3 o2^3 o4^3")
    b.fin()


def w5_4(b):
    b.start().f(6, "o1-4 s4")
    b.spikes(2).mover_gap(8, 0.3).f(5, "H2^1")
    b.cp()
    b.elevator(5, 5, "v3^2 o1").crumble(5).f(4, "o1-2").spring(4, 6, "s4 G2^4")
    b.pit(3).f(5, "o1-3").d(9).f(7, "x3 s5")
    b.cp()
    b.mover_gap(10, 0.5, "b3^2 v6^3").f(5, "o1-3")
    b.cp()
    b.f(9, "=1-3^2 ~4-5^4 =6-8^2 G5^4 o1-3^2 o6-8^2 x7")
    b.crumble(4).f(5, "H2^1")
    b.spikes(2).elevator(4, 5, "b2^2 o1-3").mover_gap(9, 0.1, "v4^3").f(6, "G3^3 x4")
    b.stairs(4, 2, -1).f(4, "o1-2")
    b.fin()


def w5_5(b):
    b.start().f(6, "o1-4")
    b.islands(3, 3, 2).gap(2, "o0^1 o1^1").f(6, "s4 G2^4")
    b.mover_gap(8, 0.2).f(5, "x3").spring(4, 6, "o1-4").pit(2).f(6, "G3^3 o1-2")
    b.d(4).crumble(4).f(6, "s4 o1-2")
    b.f(8, "=2-4^2 G3^4 o2-4^2")
    b.cp()
    b.f(5, "H1^1 H3^1")
    b.sign(1, "果冻大王来了！踩它的头三次！").f(4)
    b.d(1).f(15, "K10").u(1)
    b.f(10, "o1-3 E6")


RECIPES = [
    ("初次冒险", w1_1), ("小山坡", w1_2), ("蘑菇弹弹", w1_3), ("嗡嗡蜜蜂", w1_4), ("草原尽头", w1_5),
    ("金色沙丘", w2_1), ("会动的平台", w2_2), ("刺刺球", w2_3), ("沙漠电梯", w2_4), ("金字塔之路", w2_5),
    ("初雪", w3_1), ("冰上漂流", w3_2), ("雪山攀登", w3_3), ("风雪小径", w3_4), ("冰雪城堡", w3_5),
    ("萤火之夜", w4_1), ("蘑菇森林", w4_2), ("月光小路", w4_3), ("树顶冒险", w4_4), ("森林深处", w4_5),
    ("云上群岛", w5_1), ("棉花糖电梯", w5_2), ("彩虹桥", w5_3), ("糖果山", w5_4), ("果冻大王", w5_5),
]


# ============================================================ validation ====
def validate(level):
    """Reachability search with deliberately conservative jump limits.
    Returns (errors, warnings)."""
    grid = level["map"]
    rows, cols = len(grid), len(grid[0])
    errors, warnings = [], []

    def cell(x, y):
        return grid[y][x] if 0 <= x < cols and 0 <= y < rows else " "

    def solid(x, y):
        return cell(x, y) == "#"

    # Standing cells created by moving platforms (anywhere along their path).
    mover_cells = {}
    for i, (mx, my, dx, dy, _secs, _ph) in enumerate(level["movers"]):
        steps = max(abs(dx), abs(dy))
        for k in range(steps + 1):
            px = mx + (dx * k // steps if steps else 0)
            py = my + (dy * k // steps if steps else 0)
            for j in range(3):
                mover_cells.setdefault((px + j, py - 1), set()).add(i)

    def floor(x, y):
        return cell(x, y) in "#=~"

    def stand(x, y):
        if not (0 <= x < cols and 0 <= y < rows) or solid(x, y):
            return False
        return floor(x, y + 1) or (x, y) in mover_cells

    def free(x, y):
        return not solid(x, y)

    def column_free(x, y0, y1):
        return all(free(x, y) for y in range(min(y0, y1), max(y0, y1) + 1))

    start = None
    for y in range(rows):
        for x in range(cols):
            if grid[y][x] == "P":
                start = (x, y)
    if start is None:
        return ["no start (P)"], []
    if not stand(*start):
        return ["start is not on the ground"], []

    seen = {start}
    todo = [start]
    while todo:
        x, y = todo.pop()
        nxt = []
        on_spring = cell(x, y) == "S"
        for sx in (-1, 1):
            # walk / drop off an edge
            if free(x + sx, y):
                if stand(x + sx, y):
                    nxt.append((x + sx, y))
                else:
                    for yy in range(y + 1, rows):
                        if solid(x + sx, yy):
                            break
                        if stand(x + sx, yy):
                            nxt.append((x + sx, yy))
                            break
            # jump: up to 2 tiles up, across at most a 3-tile pit; landing lower is easier
            for dist in range(1, 5):
                tx = x + sx * dist
                between = [x + sx * k for k in range(1, dist)]
                for rise in (2, 1, 0, -1, -2, -3, -4, -5, -6):
                    if rise == 2 and dist > 3:
                        continue
                    ty = y - rise
                    if not stand(tx, ty):
                        continue
                    apex = y - max(rise, 0) - 1
                    if not column_free(x, apex, y):
                        continue
                    if any(not column_free(c, apex, min(y, ty)) for c in between):
                        continue
                    if not column_free(tx, apex, ty):
                        continue
                    nxt.append((tx, ty))
            # bouncy mushroom: about 6 tiles up
            if on_spring:
                for dist in range(0, 4):
                    for rise in range(1, 6):
                        tx, ty = x + sx * dist, y - rise
                        if stand(tx, ty) and column_free(x, ty - 1, y) and column_free(tx, ty - 1, ty):
                            nxt.append((tx, ty))
        # riding a moving platform to any other spot on its path
        for i in mover_cells.get((x, y), ()):
            nxt += [c for c, ids in mover_cells.items() if i in ids]
        for c in nxt:
            if c not in seen:
                seen.add(c)
                todo.append(c)

    def reach_near(x, y, dx_max, up_max):
        """Is there a reachable standing cell from which (x, y) can be touched?"""
        for sx in range(-dx_max, dx_max + 1):
            for up in range(-1, up_max + 1):
                if (x + sx, y + up) in seen:
                    return True
        return False

    def above_spring(x, y):
        return any(cell(x + sx, y + k) == "S" and (x + sx, y + k) in seen for sx in (-1, 0, 1) for k in range(1, 8))

    gems = 0
    for y in range(rows):
        for x in range(cols):
            ch = grid[y][x]
            if ch in "EC" and (x, y) not in seen:
                errors.append("%s at column %d cannot be reached" % ("goal" if ch == "E" else "checkpoint", x))
            elif ch == "G":
                gems += 1
                if not (reach_near(x, y, 2, 4) or above_spring(x, y)):
                    errors.append("gem at column %d cannot be reached" % x)
            elif ch == "o":
                if not (reach_near(x, y, 3, 4) or above_spring(x, y)):
                    warnings.append("star at column %d row %d may be out of reach" % (x, y))
            elif ch in "sx":
                if not floor(x, y + 1):
                    errors.append("walker at column %d has no ground under it" % x)
                elif not (floor(x - 1, y + 1) and floor(x + 1, y + 1)):
                    warnings.append("walker at column %d has very little room" % x)
            elif ch in "S^C" and not floor(x, y + 1):
                errors.append("%r at column %d is floating" % (ch, x))
            elif ch in "bv":
                span = [(x + k, y) for k in (-2, -1, 1, 2)] if ch == "b" else [(x, y + k) for k in (-2, -1, 1, 2)]
                if any(solid(cx, cy) for cx, cy in span):
                    warnings.append("flyer at column %d flies through the ground" % x)
    if gems != 3:
        errors.append("has %d gems instead of 3" % gems)
    if "E" not in "".join(grid):
        errors.append("no goal (E)")
    return errors, warnings


# ================================================================ output ====
def gd_string(s):
    return '"%s"' % s.replace("\\", "\\\\").replace('"', '\\"')


def write_gd(levels):
    out = ["class_name LevelData", "extends RefCounted",
           "## The levels, generated by tools/gen_levels.py - edit the recipes there and re-run it",
           "## (or tweak a map below by hand; the legend is in scripts/level.gd).", "",
           "const LEVELS: Array[Dictionary] = ["]
    for lv in levels:
        out.append("\t{")
        out.append('\t\t"name": %s,' % gd_string(lv["name"]))
        out.append('\t\t"theme": %s,' % gd_string(lv["theme"]))
        out.append('\t\t"music": %s,' % gd_string(lv["music"]))
        out.append('\t\t"signs": [%s],' % ", ".join(gd_string(s) for s in lv["signs"]))
        out.append('\t\t"movers": [%s],' % ", ".join("[%d, %d, %d, %d, %s, %s]" % tuple(m) for m in lv["movers"]))
        out.append('\t\t"map": [')
        for row in lv["map"]:
            out.append("\t\t\t%s," % gd_string(row))
        out.append("\t\t],")
        out.append("\t},")
    out.append("]")
    with open(OUT, "w") as fh:
        fh.write("\n".join(out) + "\n")


def main():
    levels, failed = [], False
    for i, (name, recipe) in enumerate(RECIPES):
        b = B(name, i // 5)
        try:
            recipe(b)
            lv = b.build()
        except ValueError as err:
            failed = True
            print("%2d %-6s  ** RECIPE ERROR: %s" % (i + 1, name, err))
            continue
        levels.append(lv)
        errors, warnings = validate(lv)
        counts = {c: sum(r.count(c) for r in lv["map"]) for c in "oGsxbvC^S~H"}
        print("%2d %d-%d %-6s %3dx%-2d stars=%-3d foes=%-2d flags=%d movers=%d%s" % (
            i + 1, i // 5 + 1, i % 5 + 1, name, len(lv["map"][0]), len(lv["map"]), counts["o"],
            counts["s"] + counts["x"] + counts["b"] + counts["v"], counts["C"], len(lv["movers"]),
            "  ** %d ERRORS" % len(errors) if errors else ""))
        for e in errors:
            failed = True
            print("      ERROR:", e)
        for w in warnings:
            print("      warning:", w)
        if "--dump" in sys.argv:
            print("\n".join("      |" + r + "|" for r in lv["map"]))
    write_gd(levels)
    print("wrote %s (%d levels)" % (os.path.relpath(OUT, ROOT), len(levels)))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
