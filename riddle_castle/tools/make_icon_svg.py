#!/usr/bin/env python3
"""Writes the app icon SVGs (the owl 咕咕 on a night sky). Then render the PNGs with:
    godot --headless --path . -s tools/make_icons.gd
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
INK = "#2a2340"


def owl(cx: float, cy: float, s: float) -> str:
    def p(x, y):
        return f"{cx + x * s:.1f},{cy + y * s:.1f}"

    def ell(x, y, rx, ry, fill, w=3.0):
        return (f'<ellipse cx="{cx + x * s:.1f}" cy="{cy + y * s:.1f}" rx="{rx * s:.1f}" ry="{ry * s:.1f}" '
                f'fill="{fill}" stroke="{INK}" stroke-width="{w * s:.1f}"/>')

    def tri(a, b, c, fill, w=3.0):
        return (f'<polygon points="{p(*a)} {p(*b)} {p(*c)}" fill="{fill}" stroke="{INK}" '
                f'stroke-width="{w * s:.1f}" stroke-linejoin="round"/>')

    body, dark, belly, brass, orange = "#46b5bd", "#2f8f9d", "#fbeccb", "#e8ac3a", "#ff9f43"
    out = [
        f'<line x1="{cx:.1f}" y1="{cy - 40 * s:.1f}" x2="{cx:.1f}" y2="{cy - 56 * s:.1f}" stroke="{INK}" stroke-width="{4 * s:.1f}"/>',
        ell(0, -59, 6, 6, "#ffc93c", 2.5),
        ell(-14, 43, 10, 6, orange, 2.5), ell(14, 43, 10, 6, orange, 2.5),
        tri((-34, -22), (-30, -50), (-10, -36), dark), tri((34, -22), (30, -50), (10, -36), dark),
        ell(-37, 8, 11, 22, dark), ell(37, 8, 11, 22, dark),
        ell(0, 0, 38, 42, body), ell(0, 16, 23, 22, belly, 2.5),
    ]
    for i in range(3):
        x = -10 + i * 10
        out.append(f'<path d="M {p(x - 5, 14)} A {5 * s:.1f} {5 * s:.1f} 0 0 0 {p(x + 5, 14)}" fill="none" '
                   f'stroke="{dark}" stroke-width="{2 * s:.1f}" stroke-linecap="round"/>')
    for side in (-1, 1):
        ex = 16 * side
        out += [ell(ex, -14, 17, 17, brass), ell(ex, -14, 12.5, 12.5, "#ffffff", 2.0),
                f'<circle cx="{cx + (ex + 1) * s:.1f}" cy="{cy - 13 * s:.1f}" r="{6.8 * s:.1f}" fill="{INK}"/>',
                f'<circle cx="{cx + (ex - 1.2) * s:.1f}" cy="{cy - 15.8 * s:.1f}" r="{2.3 * s:.1f}" fill="#ffffff"/>']
    out.append(tri((-6, -2), (6, -2), (0, 9), orange, 2.5))
    return "\n".join(out)


def sky(size: int, radius: int) -> str:
    stars = [(0.16, 0.2, 9), (0.82, 0.16, 12), (0.9, 0.5, 7), (0.1, 0.62, 8), (0.28, 0.1, 6), (0.72, 0.84, 7), (0.2, 0.86, 6)]
    out = [
        '<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1b1640"/>'
        '<stop offset="1" stop-color="#5a3f8f"/></linearGradient></defs>',
        f'<rect width="{size}" height="{size}" rx="{radius}" fill="url(#g)"/>',
    ]
    for fx, fy, r in stars:
        x, y, k = fx * size, fy * size, r * size / 512
        out.append(f'<polygon points="{x:.1f},{y - k:.1f} {x + k * 0.28:.1f},{y - k * 0.28:.1f} {x + k:.1f},{y:.1f} '
                   f'{x + k * 0.28:.1f},{y + k * 0.28:.1f} {x:.1f},{y + k:.1f} {x - k * 0.28:.1f},{y + k * 0.28:.1f} '
                   f'{x - k:.1f},{y:.1f} {x - k * 0.28:.1f},{y - k * 0.28:.1f}" fill="#fff6c9"/>')
    return "\n".join(out)


def svg(size: int, body: str) -> str:
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">\n{body}\n</svg>\n'


(ROOT / "icon.svg").write_text(svg(512, sky(512, 112) + "\n" + owl(256, 278, 4.0)))
(ROOT / "assets/icons").mkdir(parents=True, exist_ok=True)
(ROOT / "assets/icons/adaptive_bg.svg").write_text(svg(432, sky(432, 0)))
(ROOT / "assets/icons/adaptive_fg.svg").write_text(svg(432, owl(216, 228, 2.25)))
print("icon SVGs written")
