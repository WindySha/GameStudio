#!/usr/bin/env python3
"""Writes the app icon SVGs (栗子 the fox with its lantern under a starry sky). Then render
the PNGs with:
    godot --headless --path . -s tools/make_icons.gd
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FUR, DARK, CREAM, SCARF = "#f08a3c", "#5a3a2e", "#fff1d8", "#2fb8ac"


def fox(cx: float, cy: float, s: float) -> str:
    def p(x, y):
        return f"{cx + x * s:.1f},{cy + y * s:.1f}"

    def ell(x, y, rx, ry, fill, extra=""):
        return (f'<ellipse cx="{cx + x * s:.1f}" cy="{cy + y * s:.1f}" rx="{rx * s:.1f}" ry="{ry * s:.1f}" '
                f'fill="{fill}" {extra}/>')

    def poly(points, fill):
        return f'<polygon points="{" ".join(p(*q) for q in points)}" fill="{fill}" stroke="{fill}" stroke-width="{2 * s:.1f}" stroke-linejoin="round"/>'

    out = []
    # Lantern light behind everything.
    out.append(f'<circle cx="{cx + 66 * s:.1f}" cy="{cy + 62 * s:.1f}" r="{74 * s:.1f}" fill="url(#glow)"/>')
    for side in (-1, 1):
        out.append(poly([(side * 30, -52), (side * 62, -112), (side * 86, -34)], FUR))
        out.append(poly([(side * 56, -98), (side * 62, -112), (side * 72, -90)], DARK))
        out.append(poly([(side * 44, -52), (side * 61, -90), (side * 74, -42)], CREAM))
    # Scarf under the chin.
    out.append(f'<path d="M {p(-58, 58)} Q {p(0, 96)} {p(58, 58)} L {p(52, 84)} Q {p(0, 116)} {p(-52, 84)} Z" fill="{SCARF}"/>')
    out.append(ell(0, 0, 88, 74, FUR))
    for side in (-1, 1):
        out.append(poly([(side * 70, 6), (side * 112, 26), (side * 66, 46)], CREAM))
        out.append(ell(side * 46, 30, 42, 34, CREAM))
    out.append(ell(0, 34, 38, 30, CREAM))
    for side in (-1, 1):
        out.append(ell(side * 34, -8, 11.5, 15, "#2a2230"))
        out.append(ell(side * 34 + 4, -14, 4.2, 4.6, "#ffffff"))
        out.append(ell(side * 58, 18, 11, 6.5, "#ffb0a8", 'opacity="0.75"'))
    out.append(ell(0, 22, 10, 7.5, "#2a2230"))
    out.append(f'<path d="M {p(-10, 36)} Q {p(0, 46)} {p(10, 36)}" fill="none" stroke="#2a2230" stroke-width="{3.2 * s:.1f}" stroke-linecap="round"/>')
    # The lantern in front, bottom right.
    lx, ly = 70, 70
    out.append(poly([(lx - 16, ly - 20), (lx, ly - 36), (lx + 16, ly - 20)], "#4a4258"))
    out.append(f'<rect x="{cx + (lx - 13) * s:.1f}" y="{cy + (ly - 20) * s:.1f}" width="{26 * s:.1f}" height="{30 * s:.1f}" rx="{4 * s:.1f}" fill="#fff0b8"/>')
    out.append(f'<rect x="{cx + (lx - 17) * s:.1f}" y="{cy + (ly + 10) * s:.1f}" width="{34 * s:.1f}" height="{7 * s:.1f}" rx="{3 * s:.1f}" fill="#4a4258"/>')
    out.append(ell(lx, ly - 4, 6, 8, "#ffffff"))
    return "\n".join(out)


def sky(size: int, radius: int) -> str:
    stars = [(0.14, 0.2, 9), (0.84, 0.15, 12), (0.9, 0.45, 6), (0.1, 0.58, 7), (0.3, 0.09, 6), (0.62, 0.1, 5), (0.2, 0.88, 6), (0.5, 0.92, 5)]
    out = [
        '<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#18204a"/>'
        '<stop offset="0.62" stop-color="#2e4f93"/><stop offset="1" stop-color="#4f86b8"/></linearGradient>'
        '<radialGradient id="glow"><stop offset="0" stop-color="#ffd880" stop-opacity="0.95"/>'
        '<stop offset="0.45" stop-color="#ffc45a" stop-opacity="0.4"/><stop offset="1" stop-color="#ffc45a" stop-opacity="0"/></radialGradient></defs>',
        f'<rect width="{size}" height="{size}" rx="{radius}" fill="url(#g)"/>',
    ]
    for fx, fy, r in stars:
        x, y, k = fx * size, fy * size, r * size / 512
        out.append(f'<polygon points="{x:.1f},{y - k:.1f} {x + k * 0.28:.1f},{y - k * 0.28:.1f} {x + k:.1f},{y:.1f} '
                   f'{x + k * 0.28:.1f},{y + k * 0.28:.1f} {x:.1f},{y + k:.1f} {x - k * 0.28:.1f},{y + k * 0.28:.1f} '
                   f'{x - k:.1f},{y:.1f} {x - k * 0.28:.1f},{y - k * 0.28:.1f}" fill="#fff6c9"/>')
    return "\n".join(out)


def glow_defs() -> str:
    return ('<defs><radialGradient id="glow"><stop offset="0" stop-color="#ffd880" stop-opacity="0.95"/>'
            '<stop offset="0.45" stop-color="#ffc45a" stop-opacity="0.4"/><stop offset="1" stop-color="#ffc45a" stop-opacity="0"/></radialGradient></defs>')


def svg(size: int, body: str) -> str:
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">\n{body}\n</svg>\n'


(ROOT / "icon.svg").write_text(svg(512, sky(512, 112) + "\n" + fox(250, 270, 1.75)))
(ROOT / "assets/icons").mkdir(parents=True, exist_ok=True)
(ROOT / "assets/icons/adaptive_bg.svg").write_text(svg(432, sky(432, 0)))
(ROOT / "assets/icons/adaptive_fg.svg").write_text(svg(432, glow_defs() + "\n" + fox(212, 226, 1.02)))
print("icon SVGs written")
