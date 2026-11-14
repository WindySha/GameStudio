"""Tiny helper library for writing SVG art by code.

Only uses SVG features that Godot's built-in SVG rasteriser (ThorVG) supports:
basic shapes, paths, linear/radial gradients, clip paths, transforms, opacity.
"""
import os


def f(v):
    """Compact number formatting."""
    s = "%.2f" % v
    if "." in s:
        s = s.rstrip("0").rstrip(".")
    return s if s not in ("-0", "") else "0"


def hex2rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgb2hex(c):
    return "#%02X%02X%02X" % tuple(max(0, min(255, int(round(v)))) for v in c)


def mix(a, b, t):
    A, B = hex2rgb(a), hex2rgb(b)
    return rgb2hex([A[i] + (B[i] - A[i]) * t for i in range(3)])


def dark(c, t=0.25):
    return mix(c, "#000000", t)


def light(c, t=0.25):
    return mix(c, "#FFFFFF", t)


def style(fill=None, stroke=None, sw=None, op=None, extra=""):
    s = ' fill="%s"' % (fill if fill else "none")
    if stroke:
        s += ' stroke="%s" stroke-width="%s" stroke-linejoin="round" stroke-linecap="round"' % (stroke, f(sw or 1))
    if op is not None and op != 1:
        s += ' opacity="%s"' % f(op)
    if extra:
        s += " " + extra
    return s


def circle(cx, cy, r, fill=None, stroke=None, sw=None, op=None, extra=""):
    return '<circle cx="%s" cy="%s" r="%s"%s/>' % (f(cx), f(cy), f(r), style(fill, stroke, sw, op, extra))


def ellipse(cx, cy, rx, ry, fill=None, stroke=None, sw=None, op=None, rot=0, extra=""):
    if rot:
        extra = (extra + ' transform="rotate(%s %s %s)"' % (f(rot), f(cx), f(cy))).strip()
    return '<ellipse cx="%s" cy="%s" rx="%s" ry="%s"%s/>' % (
        f(cx), f(cy), f(rx), f(ry), style(fill, stroke, sw, op, extra))


def rect(x, y, w, h, r=0, fill=None, stroke=None, sw=None, op=None, extra=""):
    rr = ' rx="%s" ry="%s"' % (f(r), f(r)) if r else ""
    return '<rect x="%s" y="%s" width="%s" height="%s"%s%s/>' % (
        f(x), f(y), f(w), f(h), rr, style(fill, stroke, sw, op, extra))


def path(d, fill=None, stroke=None, sw=None, op=None, extra=""):
    return '<path d="%s"%s/>' % (d, style(fill, stroke, sw, op, extra))


def poly(pts, fill=None, stroke=None, sw=None, op=None, extra=""):
    d = "M " + " L ".join("%s %s" % (f(x), f(y)) for x, y in pts) + " Z"
    return path(d, fill, stroke, sw, op, extra)


def line(pts, stroke, sw, op=None, extra=""):
    d = "M " + " L ".join("%s %s" % (f(x), f(y)) for x, y in pts)
    return path(d, None, stroke, sw, op, extra)


def group(children, transform=None, op=None, extra=""):
    a = ""
    if transform:
        a += ' transform="%s"' % transform
    if op is not None and op != 1:
        a += ' opacity="%s"' % f(op)
    if extra:
        a += " " + extra
    return "<g%s>%s</g>" % (a, "".join(children))


def rrect_path(x, y, w, h, tl=0, tr=0, br=0, bl=0):
    """Rounded rectangle path with an individual radius per corner."""
    d = "M %s %s" % (f(x + tl), f(y))
    d += " L %s %s" % (f(x + w - tr), f(y))
    if tr:
        d += " A %s %s 0 0 1 %s %s" % (f(tr), f(tr), f(x + w), f(y + tr))
    d += " L %s %s" % (f(x + w), f(y + h - br))
    if br:
        d += " A %s %s 0 0 1 %s %s" % (f(br), f(br), f(x + w - br), f(y + h))
    d += " L %s %s" % (f(x + bl), f(y + h))
    if bl:
        d += " A %s %s 0 0 1 %s %s" % (f(bl), f(bl), f(x), f(y + h - bl))
    d += " L %s %s" % (f(x), f(y + tl))
    if tl:
        d += " A %s %s 0 0 1 %s %s" % (f(tl), f(tl), f(x + tl), f(y))
    return d + " Z"


class Svg:
    """One SVG document. (ox, oy) is the top-left of the viewBox, so a canvas
    built with centered=True has its origin in the middle of the texture."""

    def __init__(self, w, h, centered=False):
        self.w, self.h = w, h
        self.ox, self.oy = (-w / 2.0, -h / 2.0) if centered else (0, 0)
        self.defs = []
        self.body = []
        self._n = 0

    def _uid(self, p):
        self._n += 1
        return "%s%d" % (p, self._n)

    def lin(self, stops, x1=0, y1=0, x2=0, y2=1):
        """Linear gradient in bounding-box units. stops: [(offset, color[, opacity])] or [c1, c2]."""
        gid = self._uid("lg")
        self.defs.append('<linearGradient id="%s" x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient>' % (
            gid, f(x1), f(y1), f(x2), f(y2), self._stops(stops)))
        return "url(#%s)" % gid

    def rad(self, stops, cx=0.5, cy=0.5, r=0.5):
        gid = self._uid("rg")
        self.defs.append('<radialGradient id="%s" cx="%s" cy="%s" r="%s">%s</radialGradient>' % (
            gid, f(cx), f(cy), f(r), self._stops(stops)))
        return "url(#%s)" % gid

    @staticmethod
    def _stops(stops):
        if stops and isinstance(stops[0], str):
            n = len(stops)
            stops = [(i / float(n - 1), c) for i, c in enumerate(stops)]
        out = ""
        for s in stops:
            op = ' stop-opacity="%s"' % f(s[2]) if len(s) > 2 else ""
            out += '<stop offset="%s" stop-color="%s"%s/>' % (f(s[0]), s[1], op)
        return out

    def clip(self, inner):
        cid = self._uid("cp")
        self.defs.append('<clipPath id="%s">%s</clipPath>' % (cid, inner))
        return 'clip-path="url(#%s)"' % cid

    def add(self, *items):
        for it in items:
            if isinstance(it, (list, tuple)):
                self.add(*it)
            elif it:
                self.body.append(it)
        return self

    def text(self):
        defs = "<defs>%s</defs>" % "".join(self.defs) if self.defs else ""
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="%s %s %s %s">%s%s</svg>\n' % (
            f(self.w), f(self.h), f(self.ox), f(self.oy), f(self.w), f(self.h), defs, "".join(self.body)))

    def save(self, root, name):
        p = os.path.join(root, name)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as fh:
            fh.write(self.text())
        return p
