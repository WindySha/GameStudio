#!/usr/bin/env python3
"""Builds every level and writes them to scripts/level_data.gd.

    python3 tools/gen_levels.py            # write level_data.gd and print a report
    python3 tools/gen_levels.py --dump=N   # also print level N (1-based) as text

The game has 20 worlds of 5 levels (the 5th is always a boss fight) plus one
bonus stage per world. Worlds 1, 3, 5, 7 and 11 use the hand-written recipes
from version 1.0; everything else is assembled from the same building blocks
by a seeded random generator whose choices get nastier from world to world.
Every level is checked by a reachability search (see `validate`), and a level
that fails is simply rebuilt with the next seed.

The blocks only produce jumps the panda can make with a SINGLE jump (steps up
to 2 tiles, pits up to 3 tiles). From world 12 on ("hard" levels) a few spots
need the double jump: pits of 4 tiles and walls of 3.

Map legend (same as scripts/level.gd):
  # ground   = thin platform   ~ crumbling block   ^ spikes   S bouncy mushroom
  B brick (a big panda breaks it from below)
  o star     G gem             H heart             P start    C checkpoint   E goal
  M grow mushroom   F throw mushroom   L glide leaf   T treasure chest (bonus stages)
  s slime    x spiky           b / v flyers        K boss     1-9 signs
  c cloud rider   n empty cloud to ride   f fish   j jellyfish   u lava ember
"""
import os
import random
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "scripts", "level_data.gd")
SURFACE = "=#~B"         # things you stand on: "^n" means n tiles above the ground surface
HEADROOM = 7             # empty rows kept above the highest thing in a level
CEIL = 9                 # sea caves: the ceiling is this many tiles above the starting floor
TILE = 64

# theme, name, music track, features
WORLDS = [
    ("meadow", "青青草原", 1, {}),
    ("beach", "阳光海滩", 5, {"pools": 1}),
    ("desert", "阳光沙漠", 2, {}),
    ("jungle", "翠绿丛林", 1, {"riders": 2}),
    ("snow", "冰雪王国", 3, {}),
    ("ocean", "蔚蓝海底", 5, {"under": 1}),
    ("night", "萤火森林", 4, {}),
    ("autumn", "枫叶山谷", 1, {"riders": 1}),
    ("cave", "水晶洞穴", 4, {"bricks": 1}),
    ("volcano", "火山熔岩", 2, {"lava": 1}),
    ("candy", "糖果云端", 5, {}),
    ("sakura", "樱花花园", 1, {"pools": 1, "riders": 1}),
    ("deepsea", "深海遗迹", 4, {"under": 1}),
    ("storm", "风暴之巅", 3, {"riders": 3}),
    ("temple", "黄金神殿", 2, {"bricks": 1}),
    ("aurora", "极光冰原", 3, {"pools": 1, "riders": 1}),
    ("swamp", "迷雾沼泽", 4, {"pools": 1}),
    ("castle", "熔岩城堡", 2, {"lava": 1, "riders": 1}),
    ("rainbow", "彩虹天空", 5, {"riders": 2}),
    ("space", "星空王座", 4, {"riders": 2}),
]
BOSS_NAMES = ["草原大王", "沙滩大王", "沙漠大王", "丛林大王", "冰雪大王", "海底大王", "森林大王",
              "枫叶大王", "水晶大王", "岩浆大王", "果冻大王", "樱花大王", "深海大王", "雷云大王",
              "黄金大王", "极光大王", "沼泽大王", "城堡大王", "彩虹大王", "暗影大王"]
HARD_FROM = 11           # world index from which double-jump-only spots may appear


def boss_hp(tier):
    """Stomps needed; must match scripts/boss.gd."""
    return 9 if tier >= 20 else min(3 + (tier - 1) // 4, 7)


class B:
    """Level builder. A cursor walks from left to right laying down ground."""

    def __init__(self, name, world, k=0):
        self.name = name
        self.world = world
        self.k = k
        self.theme = WORLDS[world][0]
        self.flags = WORLDS[world][3]
        self.music = "world%d" % WORLDS[world][2]
        self.x = 0
        self.g = 0                # row of the ground surface at the cursor (smaller = higher)
        self.ground = {}          # column -> surface row
        self.cells = {}           # (x, y) -> char
        self.movers = []
        self.signs = []
        self.boss = 0             # boss tier (1..20) for boss levels
        self.bonus = False
        self.hard = world >= HARD_FROM
        self.liquid = ""          # "", "water" or "lava"
        self.water_row = 0        # water: row whose top is (just above) the surface
        self.under = False        # sea cave: water everywhere, with a ceiling
        self.ceil = 0
        self.under_end = None     # column where the cave ends and you climb out
        self.walls = []           # (column, first free row, last free row)
        self.item_n = world + k
        if self.flags.get("pools"):
            self.liquid = "water"
        elif self.flags.get("lava"):
            self.liquid = "lava"
        elif self.flags.get("under"):
            self.liquid = "water"
            self.under = True
            self.ceil = -CEIL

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

    def next_item(self):
        """Power-ups come round in turn; the later ones appear from worlds 2 and 3 on."""
        kinds = "M" if self.world == 0 else ("MF" if self.world == 1 else "MFL")
        self.item_n += 1
        return kinds[self.item_n % len(kinds)]

    # ---- building blocks ---------------------------------------------------
    def start(self):
        return self.f(5, "P1")

    def pit(self, w):
        """A pit with an arc of stars showing the jump."""
        assert 1 <= w <= 4
        return self.gap(w, {1: "o0^1", 2: "o0^1 o1^1", 3: "o0^1 o1^2 o2^1", 4: "o0^1 o1^2 o2^2 o3^1"}[w])

    def hill(self, h, w, text=""):
        return self.u(h).f(w, text).d(h)

    def dip(self, h, w, text=""):
        return self.d(h).f(w, text).u(h)

    def pool(self, w, depth=2, text=""):
        """A pond: only does something sensible in levels that have water."""
        return self.d(depth).f(w, text).u(depth)

    def stairs(self, steps, w=2, direction=1, stars=True):
        for _ in range(steps):
            if direction > 0:
                self.u(1)
            else:
                self.d(1)
            self.f(w, "o%d" % (w // 2) if stars else "")
        return self

    def cp(self, item=True):
        if item:
            return self.f(5, "C2 %s4" % self.next_item())
        return self.f(4, "C2")

    def fin(self):
        if self.boss:
            return self.arena()
        return self.f(10, "o1-3 E6")

    def arena(self):
        """Flag, hearts, a warning sign, the boss in its arena, then the balloon."""
        t = self.boss
        self.cp()
        self.f(5, "H1^1 H3^1")
        self.sign(1, "%s来了！踩它的头 %d 次！" % (BOSS_NAMES[t - 1], boss_hp(t))).f(4)
        w = 15 + (2 if t >= 10 else 0) + (4 if t >= 20 else 0)
        extra = "=3-5^2 =%d-%d^2 F1" % (w - 6, w - 4) if t >= 20 else ""
        if self.liquid and not self.under:
            # Where the low ground is flooded (or lava), the arena is a raised stage instead.
            self.u(1).f(w, "K%d %s" % (w - 5, extra)).d(1)
        else:
            self.d(1).f(w, "K%d %s" % (w - 5, extra)).u(1)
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

    def ember(self, lx):
        """A lava ember that leaps out of the pit at column lx (relative to the cursor)."""
        self.put(self.x + lx, self.g, "u")
        return self

    def wall(self, thick, lo, hi, prize="o"):
        """Sea caves: rock from floor to ceiling with a window lo..hi tiles above the floor."""
        for i in range(thick):
            x = self.x + i
            self.ground[x] = self.g
            self.walls.append((x, self.g - 1 - hi, self.g - 1 - lo))
        self.put(self.x + thick // 2, self.g - 2 - lo, prize)
        self.x += thick
        return self

    def room(self):
        """Free rows between the floor and the cave ceiling at the cursor."""
        return self.g - 1 - self.ceil

    def surface(self):
        """The sea cave ends: stairs climb out of the water onto dry land."""
        self.under_end = self.x
        while self.g > self.ceil - 1:
            self.u(1).f(2, "o0")
        return self

    # ---- output ------------------------------------------------------------
    def build(self):
        tops = list(self.ground.values()) + [y for (_, y) in self.cells]
        for m in self.movers:
            tops += [m[1], m[1] + m[3]]
        top = min(tops) - HEADROOM
        if self.under:
            top = self.ceil - 1 if self.under_end is None else min(top, self.ceil - 1)
        bottom = max(self.ground.values()) + 2          # lowest ground is two tiles thick
        if bottom - top < 12:
            top = bottom - 12
        rows = bottom - top
        cols = self.x
        grid = [[" "] * cols for _ in range(rows)]
        for x, g in self.ground.items():
            for y in range(g, bottom):
                grid[y - top][x] = "#"
        if self.under:
            for x in range(cols if self.under_end is None else self.under_end):
                for y in range(top, self.ceil + 1):
                    grid[y - top][x] = "#"
            for x, y0, y1 in self.walls:
                for y in range(self.ceil + 1, self.ground[x]):
                    if y < y0 or y > y1:
                        grid[y - top][x] = "#"
        for (x, y), ch in self.cells.items():
            if not (0 <= x < cols and top <= y < bottom):
                raise ValueError("%s: %r at (%d,%d) is outside the level" % (self.name, ch, x, y))
            if grid[y - top][x] == "#" and ch != "#":
                raise ValueError("%s: %r at column %d is buried in the ground" % (self.name, ch, x))
            grid[y - top][x] = ch
        movers = [[m[0], m[1] - top, m[2], m[3], m[4], m[5]] for m in self.movers]
        liquid_y = 0
        if self.under:
            liquid_y = (self.ceil + 1 - top) * TILE
        elif self.liquid == "water":
            liquid_y = (self.water_row - top) * TILE + 24
        elif self.liquid == "lava":
            liquid_y = (bottom - 2 - top) * TILE + 28       # just below the lowest ground
        return {"name": self.name, "theme": self.theme, "music": self.music, "world": self.world,
                "map": ["".join(r) for r in grid], "movers": movers, "signs": self.signs,
                "liquid": self.liquid, "liquid_y": liquid_y, "ceiling": self.under,
                "boss": self.boss, "bonus": self.bonus, "hard": self.hard,
                "reward": "MFL"[self.world % 3] if self.bonus else ""}


# ======================================================= hand-made recipes ====
# Worlds 1, 3, 5, 7 and 11 (the five worlds of version 1.0).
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
    b.start()
    b.sign(1, "吃掉大力菇会变大，被怪物碰到也不怕！").f(6, "M3 o4-5")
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
    b.start()
    b.sign(1, "变大以后，跳起来顶碎砖块，里面有星星！").f(9, "M2 B4-6^3")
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
    b.start()
    b.sign(1, "拿到叶子，在空中按住 [跳] 就能慢慢飘！").f(6, "L3 o4-5")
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
    b.fin()


OLD = {
    0: [("初次冒险", w1_1), ("小山坡", w1_2), ("蘑菇弹弹", w1_3), ("嗡嗡蜜蜂", w1_4), ("草原尽头", w1_5)],
    2: [("金色沙丘", w2_1), ("会动的平台", w2_2), ("刺刺球", w2_3), ("沙漠电梯", w2_4), ("金字塔之路", w2_5)],
    4: [("初雪", w3_1), ("冰上漂流", w3_2), ("雪山攀登", w3_3), ("风雪小径", w3_4), ("冰雪城堡", w3_5)],
    6: [("萤火之夜", w4_1), ("蘑菇森林", w4_2), ("月光小路", w4_3), ("树顶冒险", w4_4), ("森林深处", w4_5)],
    10: [("云上群岛", w5_1), ("棉花糖电梯", w5_2), ("彩虹桥", w5_3), ("糖果山", w5_4), ("果冻大王", w5_5)],
}

# ======================================================= generated levels ====
NAMES = {
    "beach": ["贝壳沙滩", "浪花朵朵", "椰子树下", "小鱼池塘", "沙滩大王"],
    "jungle": ["藤蔓小路", "云朵怪来了", "树屋探险", "丛林深处", "丛林大王"],
    "ocean": ["第一次潜水", "珊瑚花园", "水母舞会", "海底隧道", "海底大王"],
    "autumn": ["落叶纷飞", "栗子山坡", "枫林小道", "丰收田野", "枫叶大王"],
    "cave": ["洞口微光", "水晶走廊", "地下瀑布", "闪闪矿道", "水晶大王"],
    "volcano": ["烫脚石头", "火苗跳跳", "岩浆河", "火山口", "岩浆大王"],
    "sakura": ["花瓣雨", "小桥流水", "樱花树梢", "春日池塘", "樱花大王"],
    "deepsea": ["沉船之谜", "发光的鱼", "深海峡谷", "遗迹迷宫", "深海大王"],
    "storm": ["乌云密布", "闪电山脊", "狂风之路", "云海之上", "雷云大王"],
    "temple": ["神殿大门", "黄金阶梯", "机关走廊", "宝藏密室", "黄金大王"],
    "aurora": ["极光之夜", "冰湖滑行", "冰川裂缝", "雪原尽头", "极光大王"],
    "swamp": ["迷雾小径", "咕嘟泥潭", "萤光芦苇", "沼泽深处", "沼泽大王"],
    "castle": ["城堡吊桥", "熔岩地窖", "火焰回廊", "高塔之巅", "城堡大王"],
    "rainbow": ["彩虹起点", "云上漫步", "七色阶梯", "天空花园", "彩虹大王"],
    "space": ["星光大道", "流星雨", "银河漂流", "王座之门", "暗影大王"],
}
# Levels whose first seed gave something the test bot (or a person) did not like.
RESEED = {}


def diff(world, k):
    """0 (first level) .. 1 (last level)."""
    return (world + k * 0.2) / 20.0


def ground_foe(b, d, r):
    if b.world >= 2 and r.random() < min(0.5, 0.12 + d * 0.5):
        return "x"
    return "s"


def spots(n, count, r, lo=3):
    slots = list(range(lo, n - 1, 3))
    r.shuffle(slots)
    return sorted(slots[:count])


# ---- land segments ---------------------------------------------------------
def s_run(b, d, r):
    n = r.randint(7, 10)
    t = ["o1-2"]
    for c in spots(n, 1 + (d > 0.25) + (d > 0.6 and r.random() < 0.6), r):
        t.append("%s%d" % (ground_foe(b, d, r), c))
    if d > 0.1 and r.random() < 0.3 + d * 0.5:
        t.append("%s%d^2" % (r.choice("bv"), r.randint(3, n - 3)))
    b.f(n, " ".join(t))


def s_pit(b, d, r):
    b.f(3, "o1")
    if b.flags.get("pools") and r.random() < 0.65:
        w = r.randint(5, 7)
        dep = r.choice([2, 3])
        t = "o1-%d^%d" % (w - 2, dep - 1)
        if d > 0.08:
            t += " f%d" % (w // 2)
        b.pool(w, dep, t)
    else:
        if d < 0.35:
            w = r.choice([2, 2, 3])
        elif d < 0.6 or not b.hard:
            w = r.choice([2, 3, 3])
        else:
            w = r.choice([3, 3, 4])
        b.pit(w)
        if b.liquid == "lava" and r.random() < 0.35 + d * 0.4:
            b.ember(-w + w // 2)
    n = r.randint(4, 6)
    b.f(n, "o1-2" + (" %s%d" % (ground_foe(b, d, r), n - 2) if r.random() < 0.3 + d * 0.5 else ""))


def s_hill(b, d, r):
    h = r.choice([1, 2])
    w = r.randint(4, 6)
    t = "o1-%d" % (w - 2)
    if w >= 5 and r.random() < 0.3 + d * 0.5:
        t += " %s%d" % (ground_foe(b, d, r), w - 2)
    b.f(2)
    b.hill(h, w, t)
    b.f(2)


def s_stairs(b, d, r):
    n = r.choice([2, 3])
    w = r.choice([2, 3])
    b.f(2)
    b.stairs(n, w)
    b.f(3, "o1")
    if r.random() < 0.5:
        b.stairs(n, w, -1)
        b.f(2)
    else:
        b.pit(2)
        b.d(n)
        b.f(4, "o1-2")


def s_islands(b, d, r):
    cnt = r.randint(2, 3 + (d > 0.5))
    w = 3 if d < 0.7 else r.choice([2, 3])
    rise = 1 if r.random() < 0.3 else 0
    b.f(3)
    b.islands(cnt, w, r.choice([2, 2, 3]), rise)
    b.gap(2, "o0^1 o1^1")
    b.d(cnt * rise)
    b.f(5, "o1-2")


def s_spikes(b, d, r):
    b.spikes(r.choice([1, 2]), 2, 2)
    if d > 0.45 and r.random() < 0.6:
        b.spikes(2, 1, 2)


def s_mover(b, d, r):
    b.f(3, "o1")
    b.mover_gap(r.randint(6, min(11, 7 + int(d * 5))), r.choice([0.0, 0.3, 0.5, 0.7]),
                "b4^2" if d > 0.5 and r.random() < 0.5 else "")
    b.f(4, "o1-2")


def s_elev(b, d, r):
    h = r.randint(3, 5)
    b.f(2)
    b.elevator(h, 5, "o1-3" + (" s3" if r.random() < 0.5 else ""))
    b.pit(2)
    b.f(4, "o1-2")
    b.d(h)
    b.f(3)


def s_crumble(b, d, r):
    b.f(3, "o1")
    b.crumble(r.randint(4, 4 + int(d * 3)))
    b.f(4, "o1-2")


def s_spring(b, d, r):
    h = r.choice([4, 5])
    b.f(2)
    b.spring(h, 5, "o1-3")
    b.pit(2)
    b.f(4, "o1-2")
    b.d(h)
    b.f(3)


def s_rider(b, d, r):
    n = r.randint(10, 12)
    b.f(n, "c%d^3 o2-4%s" % (n // 2, " %s%d" % (ground_foe(b, d, r), n - 3) if d > 0.3 else ""))


def s_bricks(b, d, r):
    n = r.choice([3, 4])
    b.f(n + 4, "B2-%d^3 o2-%d^3" % (n + 1, n + 1))


def s_wall3(b, d, r):
    """Hard levels only: a wall that needs the double jump."""
    b.f(3, "o1^1 o1^2 o1^3")
    b.u(3)
    b.f(4, "o1-2")
    b.d(3)
    b.f(3)


# ---- land segments that carry a gem ---------------------------------------
def g_bridge(b, d, r):
    b.f(8, "=2-4^2 o2^2 G3^2 o4^2 %s6" % ground_foe(b, d, r))


def g_tower(b, d, r):
    b.tower()


def g_high(b, d, r):
    b.f(6, "o3^2 o3^3 G3^4")


def g_hill(b, d, r):
    b.f(2)
    b.hill(2, 5, "o1-3 G2^3")
    b.f(2)


def g_spring(b, d, r):
    b.f(4, "S1 o1^2 o1^3 o1^4 o1^5 G1^6")
    b.f(3, "o1")


def g_pit(b, d, r):
    b.f(3)
    b.gap(3, "o0^1 G1^2 o2^1")
    b.f(4)


def g_block(b, d, r):
    b.f(6, "#2-3^2 G2^2 o3^2")


def g_rider(b, d, r):
    b.f(10, "c5^3 G5^1 o3-4 o6-7")


def g_pool(b, d, r):
    b.f(3)
    b.pool(6, 3, "G3 f3^1 o1-4^2")
    b.f(3)


def weighted(pool, r):
    total = sum(w for _, w in pool)
    at = r.random() * total
    for fn, w in pool:
        at -= w
        if at <= 0:
            return fn
    return pool[-1][0]


def intro(b):
    """The first level of a world explains what is new there."""
    key = (b.world, b.k)
    if key == (1, 0):
        b.sign(1, "掉进水里别怕，按 [跳] 就能游泳！").f(3)
        b.pool(6, 2, "o1-4^1")
        b.sign(1, "吃了弹弹菇，按 [发射] 可以丢汤圆！").f(9, "F2 s6")
    elif key == (3, 0):
        b.sign(1, "踩掉云朵怪，就能坐上它的云飞一会儿！").f(6, "o3-4")
        b.f(12, "c7^3 o3-5")
    elif key == (5, 0):
        b.sign(1, "在水里一直按 [跳] 往上游！").f(5, "o2^1 o3^2 o4^3")
    elif key == (9, 0):
        b.sign(1, "小心岩浆，还有跳出来的小火苗！").f(3)
        b.pit(2)
        b.ember(-1)
        b.f(4, "o1-2")


def gen_land(b, r):
    d = diff(b.world, b.k)
    w = b.world
    b.start()
    intro(b)
    b.f(4, "%s2 o0-1" % b.next_item())
    riders = b.flags.get("riders", 0)
    pool = [(s_run, 3), (s_pit, 3), (s_hill, 2), (s_stairs, 2), (s_islands, 2), (s_spring, 1),
            (s_spikes, 1 + (d > 0.4)), (s_mover, 2), (s_bricks, 1 + 2 * b.flags.get("bricks", 0))]
    if w >= 3:
        pool.append((s_elev, 1))
    if w >= 4:
        pool.append((s_crumble, 1 + (d > 0.5)))
    if riders or w >= 8:
        pool.append((s_rider, 2 * riders or 1))
    if b.hard:
        pool.append((s_wall3, 1))
    gems = [g_bridge, g_tower, g_high, g_hill, g_spring, g_pit, g_block]
    if riders:
        gems.append(g_rider)
    if b.flags.get("pools"):
        gems += [g_pool, g_pool]
    r.shuffle(gems)
    n_seg = 3
    sections = 3
    if b.boss:
        sections = 2
        n_seg -= 1
    last = None
    for sec in range(sections):
        picks = []
        while len(picks) < n_seg:
            fn = weighted(pool, r)
            if fn is last or fn in picks:
                continue
            picks.append(fn)
            last = fn
        if (b.liquid or riders >= 2) and sec != 1:
            must = s_rider if riders >= 2 else s_pit
            if must not in picks:
                picks[0] = must
        picks.insert(r.randint(1, len(picks)), gems[sec])
        if b.boss and sec == 1:
            picks.insert(1, gems[2])
        for fn in picks:
            fn(b, d, r)
        if sec == 1 and d > 0.25:
            b.f(4, "H2^1")
        if sec < sections - 1:
            b.cp()
    b.fin()


# ---- sea caves -------------------------------------------------------------
def u_flat(b, d, r):
    n = r.randint(7, 10)
    room = b.room()
    t = ["o1-%d^%d" % (n - 2, r.randint(1, min(3, room - 2)))]
    for c in r.sample(range(2, n - 1), 1 + (d > 0.3) + (d > 0.6)):
        ch = r.choice("ffj")
        t.append("%s%d^%d" % (ch, c, r.randint(1, min(4, room - 2)) if ch == "f" else min(3, room - 3)))
    b.f(n, " ".join(t))


def u_wall(b, d, r):
    b.f(3, "o1^1")
    lo = r.randint(0, max(0, min(3, b.room() - 4)))
    b.wall(r.choice([2, 2, 3]), lo, lo + 2)
    b.f(3, "o1^1")


def u_step(b, d, r):
    ok = [h for h in (-2, -1, 1, 2) if -3 <= b.g + h <= 2]
    b.g += r.choice(ok)
    b.f(r.randint(4, 6), "o1-2^1")


def u_urchin(b, d, r):
    n = r.randint(2, 3 + int(d * 3))
    b.f(n + 4, "^2-%d o2-%d^2" % (n + 1, n + 1))


def ug_window(b, d, r):
    b.f(3)
    lo = r.randint(1, max(1, min(4, b.room() - 4)))
    b.wall(2, lo, lo + 2, "G")
    b.f(3, "o1^1")


def ug_nook(b, d, r):
    b.f(3, "o1^1")
    b.d(2)
    b.f(3, "G1")
    b.u(2)
    b.f(3, "o1^1")


def ug_top(b, d, r):
    h = b.room() - 1
    b.f(7, "G3^%d o3^%d o3^%d" % (h, h - 1, h - 2))


def gen_under(b, r):
    d = diff(b.world, b.k)
    b.start()
    intro(b)
    b.f(4, "%s2 o0-1" % b.next_item())
    pool = [(u_flat, 3), (u_wall, 3), (u_step, 2), (u_urchin, 1 + (d > 0.3))]
    gems = [ug_window, ug_nook, ug_top]
    r.shuffle(gems)
    n_seg = 4 + (d > 0.5)
    sections = 2 if b.boss else 3
    last = None
    for sec in range(sections):
        picks = []
        while len(picks) < n_seg:
            fn = weighted(pool, r)
            if fn is last:
                continue
            picks.append(fn)
            last = fn
        picks.insert(r.randint(1, len(picks)), gems[sec])
        if b.boss and sec == 1:
            picks.insert(1, gems[2])
        for fn in picks:
            fn(b, d, r)
        if sec < sections - 1:
            b.cp()
    if b.boss:
        b.g = min(b.g, 0)
        b.f(3)
        b.surface()
    b.fin()


# ---- bonus stages ----------------------------------------------------------
def gen_bonus(b, r):
    """No enemies and nothing to fall into: stars everywhere, a cloud to fly and a treasure chest."""
    b.bonus = True
    kind = "MFL"[b.world % 3]
    b.f(5, "P1")
    if b.under:
        for i in range(4):
            h = r.randint(1, 3)
            b.f(9, "o1-7^%d o2-6^%d o3-5^%d" % (h, h + 1, h + 2))
            if i == 1:
                b.f(4, "%s2" % kind)
    else:
        b.f(8, "o1-6 o2-5^1 o3-4^2")
        b.f(5, "S2 o2^2 o2^3 o2^4 o2^5 o2^6")
        b.f(9, "=1-3^2 =5-7^4 o1-3^2 o5-7^4 o1-7")
        b.f(4, "%s2" % kind)
        b.f(4, "n2")
        for _ in range(3):
            h = r.randint(3, 5)
            b.f(8, "o0-7^%d o1-6^%d o2-5^%d" % (h, h + 1, h + 2))
        b.f(6, "o1-4")
    b.f(6, "T3 o1 o5")
    b.f(8, "E4")


def make_level(world, k, bump=0):
    """k = 0..4 for the normal levels, 5 for the bonus stage."""
    if k == 5:
        b = B("奖励关", world, k)
        gen_bonus(b, random.Random(500 + world))
        return b.build()
    if world in OLD:
        name, recipe = OLD[world][k]
    else:
        name, recipe = NAMES[WORLDS[world][0]][k], None
    b = B(name, world, k)
    if k == 4:
        b.boss = world + 1
    if recipe:
        recipe(b)
    else:
        r = random.Random(7000 + world * 97 + k * 13 + bump * 1009)
        (gen_under if b.under else gen_land)(b, r)
    return b.build()


# ============================================================ validation ====
def validate(level):
    """Reachability search with deliberately conservative jump limits.
    Returns (errors, warnings)."""
    grid = level["map"]
    rows, cols = len(grid), len(grid[0])
    errors, warnings = [], []
    hard = level.get("hard", False)
    watery = level.get("liquid") == "water"
    liquid_y = level.get("liquid_y", 0)

    def cell(x, y):
        return grid[y][x] if 0 <= x < cols and 0 <= y < rows else " "

    def solid(x, y):
        return cell(x, y) in "#B"

    def water(x, y):
        return watery and 0 <= x < cols and 0 <= y < rows and not solid(x, y) and y * TILE + TILE // 2 > liquid_y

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
        return cell(x, y) in "#=~B"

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
        if water(x, y):
            # Swimming: any neighbouring cell that is water or a place to stand.
            for ax, ay in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= ax < cols and 0 <= ay < rows and (water(ax, ay) or (free(ax, ay) and stand(ax, ay))):
                    nxt.append((ax, ay))
            if not water(x, y - 1) and free(x, y - 1):
                # At the surface: a leap out of the water reaches two tiles up.
                for sx in (-2, -1, 0, 1, 2):
                    for ty in (y - 1, y - 2):
                        if stand(x + sx, ty) and column_free(x, ty, y) and column_free(x + sx, ty, ty):
                            nxt.append((x + sx, ty))
            for c in nxt:
                if c not in seen:
                    seen.add(c)
                    todo.append(c)
            continue
        on_spring = cell(x, y) == "S"
        for sx in (-1, 1):
            # walk / drop off an edge
            if free(x + sx, y):
                if stand(x + sx, y) or water(x + sx, y):
                    nxt.append((x + sx, y))
                else:
                    for yy in range(y + 1, rows):
                        if solid(x + sx, yy):
                            break
                        if stand(x + sx, yy) or water(x + sx, yy):
                            nxt.append((x + sx, yy))
                            break
            # jump: up to 2 tiles up, across at most a 3-tile pit; landing lower is easier.
            # Hard levels may also ask for the double jump: 3 tiles up, or a 4-tile pit.
            for dist in range(1, 6 if hard else 5):
                tx = x + sx * dist
                between = [x + sx * k for k in range(1, dist)]
                for rise in (3, 2, 1, 0, -1, -2, -3, -4, -5, -6):
                    if rise == 3 and (not hard or dist > 2):
                        continue
                    if rise == 2 and dist > 3:
                        continue
                    if rise > 0 and dist > 4:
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
            if ch in "ECT" and (x, y) not in seen:
                errors.append("%r at column %d cannot be reached" % (ch, x))
            elif ch == "G":
                gems += 1
                if not (reach_near(x, y, 2, 4) or above_spring(x, y)):
                    errors.append("gem at column %d cannot be reached" % x)
            elif ch == "o":
                if not (reach_near(x, y, 3, 4) or above_spring(x, y)):
                    warnings.append("star at column %d row %d may be out of reach" % (x, y))
            elif ch in "sxK":
                if not floor(x, y + 1):
                    errors.append("walker at column %d has no ground under it" % x)
                elif not (floor(x - 1, y + 1) and floor(x + 1, y + 1)):
                    warnings.append("walker at column %d has very little room" % x)
            if ch in "S^CMFLT" and not floor(x, y + 1):
                errors.append("%r at column %d is floating" % (ch, x))
            if ch in "MFL" and not reach_near(x, y, 1, 1):
                errors.append("power-up at column %d cannot be reached" % x)
            if ch in "bv":
                span = [(x + k, y) for k in (-2, -1, 1, 2)] if ch == "b" else [(x, y + k) for k in (-2, -1, 1, 2)]
                if any(solid(cx, cy) for cx, cy in span):
                    warnings.append("flyer at column %d flies through the ground" % x)
            if ch in "fj" and not water(x, y):
                errors.append("fish at column %d is out of the water" % x)
            if ch == "u" and level.get("liquid") != "lava":
                errors.append("ember at column %d has no lava" % x)
    want = 0 if level.get("bonus") else 3
    if gems != want:
        errors.append("has %d gems instead of %d" % (gems, want))
    if "E" not in "".join(grid):
        errors.append("no goal (E)")
    if cols > 200 and level.get("world") not in OLD:
        errors.append("is %d columns long" % cols)
    return errors, warnings


# ================================================================ output ====
def gd_string(s):
    return '"%s"' % s.replace("\\", "\\\\").replace('"', '\\"')


def write_gd(levels):
    out = ["class_name LevelData", "extends RefCounted",
           "## The levels, generated by tools/gen_levels.py - edit the recipes there and re-run it.",
           "## LEVELS holds %d story levels (5 per world, the 5th is the boss fight) followed by" % (len(WORLDS) * 5),
           "## one bonus stage per world. The map legend is in scripts/level.gd.", "",
           "const WORLDS: Array[Dictionary] = ["]
    for theme, name, _music, _flags in WORLDS:
        out.append('\t{"name": %s, "theme": %s, "boss": %s},' % (
            gd_string(name), gd_string(theme), gd_string(BOSS_NAMES[len(out) - 7])))
    out += ["]", "", "const LEVELS: Array[Dictionary] = ["]
    for lv in levels:
        out.append("\t{")
        out.append('\t\t"name": %s,' % gd_string(lv["name"]))
        out.append('\t\t"theme": %s,' % gd_string(lv["theme"]))
        out.append('\t\t"music": %s,' % gd_string(lv["music"]))
        out.append('\t\t"world": %d,' % lv["world"])
        if lv["liquid"]:
            out.append('\t\t"liquid": %s,' % gd_string(lv["liquid"]))
            out.append('\t\t"liquid_y": %d,' % lv["liquid_y"])
        if lv["ceiling"]:
            out.append('\t\t"ceiling": true,')
        if lv["boss"]:
            out.append('\t\t"boss": %d,' % lv["boss"])
        if lv["bonus"]:
            out.append('\t\t"bonus": true,')
            out.append('\t\t"reward": %s,' % gd_string(lv["reward"]))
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
    dump = next((int(a.split("=")[1]) for a in sys.argv if a.startswith("--dump=")), 0)
    order = [(w, k) for w in range(len(WORLDS)) for k in range(5)] + [(w, 5) for w in range(len(WORLDS))]
    for i, (w, k) in enumerate(order):
        lv, errors, warnings, bump = None, ["not built"], [], RESEED.get((w, k), 0)
        for attempt in range(40):
            try:
                lv = make_level(w, k, bump + attempt)
                errors, warnings = validate(lv)
            except ValueError as err:
                lv, errors = None, ["recipe error: %s" % err]
            if not errors or w in OLD or k == 5:
                break
        if lv is None:
            failed = True
            print("%3d %d-%d  ** %s" % (i + 1, w + 1, k + 1, errors[0]))
            continue
        levels.append(lv)
        counts = {c: sum(row.count(c) for row in lv["map"]) for c in "oGsxbvC^S~HcfjuMFLB"}
        foes = sum(counts[c] for c in "sxbvcfju")
        print("%3d %2d-%s %-6s %3dx%-2d stars=%-3d foes=%-2d flags=%d items=%d movers=%d%s%s" % (
            i + 1, w + 1, "B" if k == 5 else str(k + 1), lv["name"], len(lv["map"][0]), len(lv["map"]),
            counts["o"], foes, counts["C"], counts["M"] + counts["F"] + counts["L"], len(lv["movers"]),
            "  seed+%d" % attempt if attempt else "", "  ** %d ERRORS" % len(errors) if errors else ""))
        for e in errors:
            failed = True
            print("      ERROR:", e)
        if "--warn" in sys.argv:
            for wn in warnings:
                print("      warning:", wn)
        if dump == i + 1:
            print("\n".join("      |" + row + "|" for row in lv["map"]))
    write_gd(levels)
    print("wrote %s (%d levels)" % (os.path.relpath(OUT, ROOT), len(levels)))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
