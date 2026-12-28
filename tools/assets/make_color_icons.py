#!/usr/bin/env python3
"""The full-colour icons of the UI (2026-12-24): goods, sections, gear and signs in the look of the logo: a dark
outline, flat colours, one light spot. Original art, drawn here as SVG.
    python3 tools/assets/make_color_icons.py      writes assets/ui/icons/color/*.svg
"""
import math
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "icons", "color")
INK = "#22352e"
O = f'stroke="{INK}" stroke-width="3.2" stroke-linejoin="round" stroke-linecap="round"'


def p(d, fill="none", line=O):
    return f'<path d="{d}" fill="{fill}" {line}/>'


def flat(d, fill):
    return f'<path d="{d}" fill="{fill}"/>'


def stroke(d, color, width):
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>'


def c(x, y, r, fill, line=O):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" {line}/>'


def dot(x, y, r, fill):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}"/>'


def e(x, y, rx, ry, fill, line=O):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}" {line}/>'


def r(x, y, w, h, fill, rx=4, line=O):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" {line}/>'


def bar(x, y, w, h, fill, rx=0):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}"/>'


def turn(angle, body, x=32, y=32):
    return f'<g transform="rotate({angle} {x} {y})">{body}</g>'


def thick(d, fill, width):
    """A bar along a path: outline first, colour on top."""
    return stroke(d, INK, width + 6) + stroke(d, fill, width)


def gear(x, y, outer, inner, teeth, fill, hole=None):
    pts = []
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        w = math.pi / teeth
        for off, rad in ((-0.62, inner), (-0.38, outer), (0.38, outer), (0.62, inner)):
            pts.append(f"{x + rad * math.cos(a + off * w):.1f} {y + rad * math.sin(a + off * w):.1f}")
    s = p("M" + " L".join(pts) + " Z", fill)
    return s + (c(x, y, hole, "#fff1cf") if hole else "")


def star(x, y, outer, inner, fill, n=5):
    pts = []
    for i in range(n * 2):
        a = -math.pi / 2 + math.pi * i / n
        rad = outer if i % 2 == 0 else inner
        pts.append(f"{x + rad * math.cos(a):.1f} {y + rad * math.sin(a):.1f}")
    return p("M" + " L".join(pts) + " Z", fill)


def log(x, y):
    return c(x, y, 10.5, "#e9b978") + f'<circle cx="{x}" cy="{y}" r="5.4" fill="none" stroke="#a9683a" stroke-width="2.2"/>' + dot(x, y, 1.6, "#a9683a")


def person(x, y, skin, coat, s=1.0):
    return (p(f"M{x - 13 * s} {y + 31 * s} C{x - 13 * s} {y + 17 * s} {x - 8 * s} {y + 13 * s} {x} {y + 13 * s} C{x + 8 * s} {y + 13 * s} {x + 13 * s} {y + 17 * s} {x + 13 * s} {y + 31 * s} Z", coat)
            + c(x, y, 9.5 * s, skin))


HAFT = "#b87a45"
STEEL = "#cfdbe2"
STEEL_D = "#93a9b6"
GOLD = "#ffc53d"
RED = "#ee5a45"
BLUE = "#3f9be8"
GREEN = "#55b86a"
CREAM = "#fff1cf"

I = {}
# --- goods ----------------------------------------------------------------------------------------
I["wood"] = log(32, 18) + log(19, 41) + log(45, 41)
I["planks"] = turn(-14, r(7, 38, 50, 12, "#d99a55", 3) + r(7, 25, 50, 12, "#ecb46e", 3) + r(7, 12, 50, 12, "#f5c988", 3)
                   + stroke("M15 18 H34 M41 18 H48 M14 31 H25 M33 31 H49 M16 44 H40", "#b87a45", 2.2))
I["fuel"] = (p("M14 20 L24 9 H46 A4 4 0 0 1 50 13 V52 A4 4 0 0 1 46 56 H18 A4 4 0 0 1 14 52 Z", RED) + r(28, 14, 16, 7, CREAM, 3)
             + r(13, 8, 9, 9, GOLD, 2) + flat("M32 27 C39 34 41 38 41 42 A9 9 0 0 1 23 42 C23 38 26 36 27 32 C29 33 30 35 30 36 C32 33 32 30 32 27 Z", GOLD))
I["scrap"] = (p("M6 47 L12 37 L30 35 L40 43 L58 41 L55 53 L10 55 Z", "#c98f5f") + turn(12, gear(28, 26, 19, 14, 8, "#a9bac4", 6), 28, 26)
              + thick("M47 13 L51 34", "#dbe5ea", 5))
I["metal"] = (p("M10 50 L16 34 H48 L54 50 Z", "#b7c8d2") + p("M16 34 L22 24 H42 L48 34 Z", "#e6eef2")
              + flat("M20 38 H34 L33 41.5 H18.6 Z", "#eef5f8") + stroke("M50 13 L53 19 M57 21 L51 21 M44 12 L45 17", GOLD, 3))
I["steel"] = (p("M8 12 H56 V23 H39 V41 H56 V52 H8 V41 H25 V23 H8 Z", "#7fa4c4") + flat("M11 15 H53 V17.6 H11 Z M11 44 H53 V46.6 H11 Z", "#c5dcef"))
I["tools"] = (turn(45, r(28, 24, 8, 34, HAFT, 3) + p("M18 9 H42 L48 16 L42 23 H18 Z", STEEL))
              + turn(-45, r(28.4, 24, 7.2, 34, "#5fa7d8", 3.5) + p("M23 6 V15 A9.4 9.4 0 1 0 41 15 V6 L36 10 V16 H28 V10 Z", STEEL)))
I["water"] = (p("M32 6 C44 21 51 30 51 40 A19 19 0 0 1 13 40 C13 30 20 21 32 6 Z", "#4db7f0")
              + stroke("M21 40 A11.5 11.5 0 0 0 30 50.5", "#d6f2ff", 4))
I["food"] = (p("M32 21 C22 13 9 19 9 34 C9 47 19 58 26 57 C29 56.6 30 55.6 32 55.6 C34 55.6 35 56.6 38 57 C45 58 55 47 55 34 C55 19 42 13 32 21 Z", RED)
             + stroke("M32 20 C32 14 33 10 36 7", INK, 3.6) + p("M36 15 C38 8 45 6 51 7 C50 14 44 17 36 15 Z", GREEN)
             + stroke("M16 34 C16 28 19 25 23 24.5", "#ffb3a2", 4))
I["bread"] = (p("M8 36 C4 22 16 13 32 13 C48 13 60 22 56 36 C55 40 53 41 53 44 V49 A4 4 0 0 1 49 53 H15 A4 4 0 0 1 11 49 V44 C11 41 9 40 8 36 Z", "#e9a24a")
              + stroke("M22 21 L18 32 M34 20 L30 32 M46 22 L42 33", "#fbdc9d", 4.4))
I["medicine"] = (r(20, 7, 24, 11, CREAM, 3) + p("M17 18 H47 C50 21 51 24 51 28 V52 A5 5 0 0 1 46 57 H18 A5 5 0 0 1 13 52 V28 C13 24 14 21 17 18 Z", "#5cc9a7")
                 + r(17, 29, 30, 20, "#ffffff", 3, "") + flat("M29 31.5 H35 V36 H39.5 V42 H35 V46.5 H29 V42 H24.5 V36 H29 Z", RED))
I["components"] = ("".join(stroke(f"M{x} 6 V58", "#e0b04c", 3.6) for x in (22, 32, 42)) + "".join(stroke(f"M6 {y} H58", "#e0b04c", 3.6) for y in (22, 32, 42))
                   + r(13, 13, 38, 38, "#3f8f6c", 5) + r(22, 22, 20, 20, "#2b4a40", 3) + dot(27, 27, 2.4, "#a9f0cd"))
I["sulphur"] = (p("M8 50 L14 31 L25 24 L33 37 L31 54 H12 Z", "#e8c53a") + p("M26 54 L29 27 L38 11 L48 20 L50 42 L46 54 Z", "#f4d956") + p("M44 54 L46 40 L54 35 L59 47 L57 54 Z", "#d9ae2a") + flat("M34 26 L38 16 L42 20 L38 33 Z", "#fff3ae") + flat("M15 45 L18 34 L23 30 L21 45 Z", "#fbe98c"))
I["powder"] = (p("M15 20 C11 32 11 44 15 55 H45 C49 44 49 32 45 20 Z", "#b87a45") + p("M12.6 29 H47.4 L47.9 36 H12.1 Z", "#e8c53a") + stroke("M24 22 C22.6 33 22.6 43 24 53 M36 22 C37.4 33 37.4 43 36 53", "#8e5a30", 2.4) + e(30, 20, 15, 6, "#3c4146") + stroke("M34 19 C38 10 44 14 47 9", "#e9dcb8", 3.6) + star(51, 9, 8.5, 3.8, "#ff9b3d", 6))
I["salt"] = (p("M5 52 C10 42 17 31 25 22 C29 17 35 17 39 22 C47 31 54 42 59 52 C60 56 56 57 32 57 C8 57 4 56 5 52 Z", "#f7f4ea") + flat("M32 20 C38 27 47 41 55 53 C48 55 40 55 35 55 C38 43 36 30 32 20 Z", "#cfdbe2") + r(17, 41, 8, 8, "#ffffff", 1.5) + turn(22, r(37, 36, 7, 7, "#ffffff", 1.5), 40, 39) + turn(-14, r(28, 47, 6, 6, "#ffffff", 1.5), 31, 50))
I["salted_fish"] = (stroke("M8 10 H56", INK, 8) + stroke("M8 10 H56", "#b57f4c", 3.6) + stroke("M32 10 V18", INK, 3) + p("M32 58 L22 50 C25 47 27 45 28 42 C17 35 18 22 32 15 C46 22 47 35 36 42 C37 45 39 47 42 50 Z", "#6fa9c4") + flat("M32 18 C24 23 21 31 28 38 C30 40 31 41 32 42 Z", "#a9d2e2") + dot(27, 24, 2.6, INK) + stroke("M36 24 C39 27 39 31 36 34", "#3f7590", 2.4) + dot(47, 48, 2.2, "#ffffff") + dot(16, 38, 2.2, "#ffffff"))
I["stone"] = (p("M7 47 C6 36 13 27 23 27 C32 27 38 35 39 47 C39 52 36 54 32 54 H13 C9 54 7 51 7 47 Z", "#a9b2b5")
              + p("M26 48 C24 30 32 15 43 15 C53 15 59 30 58 47 C58 52 55 54 51 54 H32 C28 54 26.4 52 26 48 Z", "#c9d1d2")
              + stroke("M36 32 C37 27 40 24 43 23.5", "#f1f5f4", 4))
I["bricks"] = (r(20, 11, 25, 14, "#ef8a62", 2) + r(6, 26, 25, 14, "#e27650", 2) + r(33, 26, 25, 14, "#d9663f", 2)
               + r(6, 41, 16, 13, "#d9663f", 2) + r(24, 41, 18, 13, "#ef8a62", 2) + r(44, 41, 14, 13, "#e27650", 2))
I["flax"] = (stroke("M32 58 V30 M32 48 C24 47 20 42 18 36 M32 44 C40 43 44 39 46 33", INK, 6.4) + stroke("M32 58 V30 M32 48 C24 47 20 42 18 36 M32 44 C40 43 44 39 46 33", GREEN, 3)
             + "".join(e(32 + 9 * math.cos(math.radians(a)), 19 + 9 * math.sin(math.radians(a)), 6.4, 6.4, "#7c9bf2") for a in (-90, -18, 54, 126, 198))
             + c(32, 19, 4.6, GOLD) + c(16, 33, 5, "#7c9bf2") + c(48, 30, 5, "#7c9bf2"))
I["cloth"] = (p("M12 17 H46 C52 17 55 22 55 27 V46 H20 C14 46 12 42 12 37 Z", "#b58be0") + p("M12 37 C12 31 24 31 24 37 C24 41 22 46 18 46 C14 46 12 42 12 37 Z", "#8f64c2")
              + p("M24 46 H55 V53 H28 C25 53 24 50 24 46 Z", "#d3b5f0") + stroke("M22 24 H46", "#dcc6f4", 3))
I["clothes"] = (p("M22 9 L6 18 L12 31 L18 28 V55 H46 V28 L52 31 L58 18 L42 9 C40 16 24 16 22 9 Z", BLUE) + stroke("M24 37 H40", "#c7e4ff", 3.4) + stroke("M24 45 H35", "#c7e4ff", 3.4))
I["furniture"] = (p("M16 7 H24 V57 H16 Z", "#c98144") + p("M40 7 H48 V57 H40 Z", "#c98144") + r(20, 11, 24, 7, "#e9a968", 2) + r(20, 22, 24, 7, "#e9a968", 2)
                  + r(11, 34, 42, 10, "#ee7a55", 4))
def bullet(x, y):
    return p(f"M{x - 6} {y + 16} V{y + 6} C{x - 6} {y - 3} {x - 2} {y - 9} {x} {y - 11} C{x + 2} {y - 9} {x + 6} {y - 3} {x + 6} {y + 6} V{y + 16} Z", "#e07a45") + r(x - 6.5, y + 13, 13, 22, GOLD, 2)
I["slugs"] = "".join(bullet(x, 20).replace("#e07a45", "#c9d6e0").replace("#ffc53d", "#5f7f9c") for x in (15, 49, 32))
I["ammo"] = bullet(15, 20) + bullet(49, 20) + bullet(32, 20)
I["gun_parts"] = (thick("M9 23 H54", "#8fa6b4", 8) + thick("M18 26 L14 45", HAFT, 8) + gear(41, 43, 14.5, 10.5, 8, GOLD, 4.6))

# --- the five sections and what else has a page -----------------------------------------------------
I["people"] = person(46, 25, "#c98b5e", "#f0a63c", 0.86) + person(18, 25, "#f6cfa3", "#4fb07a", 0.86) + person(32, 21, "#f2bd8c", BLUE, 1.12)
I["build"] = turn(42, r(27.5, 22, 9, 37, HAFT, 4) + p("M14 7 H40 C47 7 51 12 52 18 L44 19 L41 24 H14 Z", STEEL) + flat("M17 10 H39 V13 H17 Z", "#f4f9fb"))
I["trade"] = (p("M7 29 V21 H36 V11 L57 25 L36 39 V29 Z", "#33b795") + p("M57 45 V37 H28 V27 L7 41 L28 55 V45 Z", GOLD))
I["skills"] = star(32, 34, 27, 12.5, GOLD) + stroke("M24 32 L29.5 21", "#fff0b8", 3.6)
I["town"] = (p("M13 29 V55 H51 V29 Z", CREAM) + p("M5 32 L32 8 L59 32 L52 34 L32 17 L12 34 Z", RED) + p("M26 55 V41 A6 6 0 0 1 38 41 V55 Z", "#b87a45") + r(42, 9, 7, 11, "#d9663f", 1)
             + p("M5 32 L32 8 L59 32 L52 34 L32 17 L12 34 Z", RED))
I["gear"] = (p("M32 6 L54 13 V31 C54 45 44 54 32 59 C20 54 10 45 10 31 V13 Z", "#5f8fd6") + flat("M32 11 L15 16.4 V31 C15 42 23 49.4 32 53.6 Z", "#8fb8f0")
             + star(32, 32, 12, 5.4, GOLD))
I["trips"] = c(32, 32, 25, CREAM) + c(32, 32, 18, "#7ccbe8", "") + p("M44 20 L36.5 36.5 L20 44 L27.5 27.5 Z", RED) + flat("M20 44 L27.5 27.5 L36.5 36.5 Z", "#ffffff") + dot(32, 32, 2.8, INK)
I["map"] = (p("M6 16 L23 9 V48 L6 55 Z", "#8fd08a") + p("M23 9 L41 16 V55 L23 48 Z", "#d3eeb8") + p("M41 16 L58 9 V48 L41 55 Z", "#8fd08a")
            + '<path d="M13 41 C18 33 27 41 31 33 S42 27 45 24" fill="none" stroke="#ee5a45" stroke-width="3.4" stroke-dasharray="4.5 5" stroke-linecap="round"/>' + dot(48, 21, 4, RED))
I["package"] = (p("M7 21 L32 9 L57 21 V46 L32 58 L7 46 Z", "#e0a05a") + p("M7 21 L32 33 L57 21 L32 9 Z", "#f4c98b") + stroke("M32 33 V58", INK, 3.2)
                + p("M19 15.4 L44 27.2 V36 L38 33 V30 L13 18.2 Z", CREAM))
I["backpack"] = (p("M23 14 C23 4 41 4 41 14", "none", f'stroke="{INK}" stroke-width="4.4"') + p("M12 30 C12 17 20 12 32 12 C44 12 52 17 52 30 V51 A6 6 0 0 1 46 57 H18 A6 6 0 0 1 12 51 Z", "#e2743f")
                 + p("M12 30 C12 17 20 12 32 12 C44 12 52 17 52 30 C46 34 18 34 12 30 Z", "#f59a63") + r(20, 38, 24, 14, "#ffc78f", 4) + r(29, 29, 6, 10, GOLD, 2))
I["cog"] = gear(32, 32, 27, 20, 8, "#a9bac4", 8.5)
I["circle-help"] = c(32, 32, 25, BLUE) + stroke("M24.5 25.5 A7.6 7.6 0 1 1 34 33 C32.4 33.8 32 35 32 37.4", "#ffffff", 5.4) + dot(32, 45.6, 3.3, "#ffffff")

# --- signs ----------------------------------------------------------------------------------------
I["coins"] = c(24, 40, 17, "#eda72b") + c(37, 26, 19.5, GOLD) + '<circle cx="37" cy="26" r="13" fill="none" stroke="#d98f1c" stroke-width="3"/>' + star(37, 26.6, 8, 3.6, "#fff0b8").replace(O, "")
HEART = "M32 56 C10 42 6 31 7 23 C8 11 24 7 32 20 C40 7 56 11 57 23 C58 31 54 42 32 56 Z"
I["heart"] = p(HEART, "#f0576b") + stroke("M16 25 C16 20.5 18.5 18 22 18", "#ffc0c6", 4.4)
I["heart-empty"] = p(HEART, "#eadcbd")
I["star"] = I["skills"]
I["house"] = I["town"]
I["users"] = I["people"]
I["hammer"] = I["build"]
I["compass"] = I["trips"]
I["shield"] = I["gear"]
I["shield-plus"] = (p("M32 6 L54 13 V31 C54 45 44 54 32 59 C20 54 10 45 10 31 V13 Z", "#5f8fd6") + flat("M28 20 H36 V27.5 H43.5 V35.5 H36 V43 H28 V35.5 H20.5 V27.5 H28 Z", "#ffffff"))
I["handshake"] = (thick("M13 21 L28 32", "#f2bd8c", 12) + thick("M51 21 L34 36 L26 42", "#c98b5e", 12) + thick("M38 40 L31 47", "#f2bd8c", 7)
                  + turn(38, r(2, 12, 13, 16, BLUE, 3), 9, 20) + turn(-40, r(49, 12, 13, 16, GREEN, 3), 55, 20))
I["skull"] = (p("M32 6 C16 6 7 17 7 30 C7 38 11 43 17 46 V54 A3.4 3.4 0 0 0 20.4 57.4 H43.6 A3.4 3.4 0 0 0 47 54 V46 C53 43 57 38 57 30 C57 17 48 6 32 6 Z", "#fbf3df")
              + e(21.5, 31, 6.6, 7.4, INK, "") + e(42.5, 31, 6.6, 7.4, INK, "") + flat("M32 38 L28.6 44 H35.4 Z", INK) + stroke("M27 50.5 V56 M37 50.5 V56", INK, 3))
I["triangle-alert"] = p("M28 10 C30 6.4 34 6.4 36 10 L58 48 C60 52 58 56 53.6 56 H10.4 C6 56 4 52 6 48 Z", GOLD) + stroke("M32 24 V37", INK, 6) + dot(32, 46.6, 3.5, INK)
I["bed"] = (r(5, 13, 8, 42, HAFT, 3) + r(51, 27, 8, 28, HAFT, 3) + r(9, 36, 46, 12, "#5fa7e8", 2) + r(14, 26, 15, 12, "#ffffff", 5) + p("M30 38 C30 30 34 28 40 28 H51 V38 Z", RED))
I["swords"] = (turn(45, p("M28 6 L32 1 L36 6 V40 H28 Z", STEEL) + r(20, 38, 24, 6, GOLD, 3) + r(28.6, 44, 6.8, 13, HAFT, 3))
               + turn(-45, p("M28 6 L32 1 L36 6 V40 H28 Z", "#e8f0f4") + r(20, 38, 24, 6, GOLD, 3) + r(28.6, 44, 6.8, 13, HAFT, 3)))
I["sword"] = turn(45, p("M26.6 6 L32 -1 L37.4 6 V40 H26.6 Z", "#e8f0f4") + flat("M32 3 L35.6 7 V38 H32 Z", STEEL_D) + r(18, 38, 28, 7, GOLD, 3) + r(28, 45, 8, 14, HAFT, 3.5))
I["footprints"] = (p("M12 9 H31 V33 C38 36 49 37 54 43 C56 46 56 49 56 51 H12 Z", "#b87a45") + r(9, 49, 48, 8, "#5b4636", 3) + r(12, 9, 19, 8, "#f4c98b", 2) + stroke("M31 26 H25 M32 33 H26", CREAM, 3))
I["flag"] = r(12, 6, 6, 53, HAFT, 3) + p("M18 10 C28 4 36 17 53 10 V34 C36 41 28 28 18 34 Z", RED)
I["lock"] = p("M20 30 V20 A12 12 0 0 1 44 20 V30", "none", f'stroke="{INK}" stroke-width="10.5"') + stroke("M20 30 V20 A12 12 0 0 1 44 20 V30", STEEL, 4.6) + r(12, 28, 40, 29, GOLD, 6) + dot(32, 40, 4.2, INK) + stroke("M32 41 V48", INK, 4)
I["clock"] = c(32, 32, 25, "#ffffff") + stroke("M32 17 V32 L42 38", INK, 4.6) + dot(32, 32, 3.4, RED)
I["hourglass"] = p("M16 12 H48 C48 25 36 28 36 32 C36 36 48 39 48 52 H16 C16 39 28 36 28 32 C28 28 16 25 16 12 Z", "#e2f3fa") + flat("M22 20 H42 C40 25 34 27 32 30 C30 27 24 25 22 20 Z M19 50 C20 44 28 42 32 38 C36 42 44 44 45 50 Z", GOLD) + r(11, 6, 42, 8, HAFT, 3) + r(11, 50, 42, 8, HAFT, 3)
I["trash-2"] = p("M14 20 H50 L46 54 A4 4 0 0 1 42 57.6 H22 A4 4 0 0 1 18 54 Z", "#ef7a66") + r(9, 12, 46, 9, "#d9533f", 3) + r(24, 6, 16, 8, "#d9533f", 3) + stroke("M26 29 L27.4 48 M38 29 L36.6 48", CREAM, 3.6)
I["tent"] = p("M32 9 L60 54 H4 Z", "#4fb07a") + p("M32 9 L46 54 H18 Z", "#8ad8a4") + p("M32 27 L41 54 H23 Z", "#2b4a40")
I["axe"] = turn(38, r(28, 6, 8, 53, HAFT, 4) + p("M35 9 C44 6 52 9 55 17 C55 25 50 31 42 33 C41 28 39 25 35 25 Z", STEEL) + p("M29 11 H22 V23 H29 Z", STEEL_D))
I["crosshair"] = c(32, 32, 21, "#fff") + c(32, 32, 13, RED) + c(32, 32, 5, "#fff", "") + stroke("M32 4 V13 M32 51 V60 M4 32 H13 M51 32 H60", INK, 5)
I["target"] = c(32, 32, 26, "#ffffff") + c(32, 32, 17.5, RED) + c(32, 32, 8.5, "#ffffff")
I["shirt"] = I["clothes"]
I["biohazard"] = (e(32, 40, 25, 17, "#9a5fd0") + c(20, 27, 9, "#b98be6") + c(42, 23, 11, "#b98be6") + c(33, 39, 8, "#d8f06a") + dot(33, 39, 3, INK) + dot(17, 24, 2.6, "#ecdcff") + dot(39, 19, 3, "#ecdcff"))
I["search"] = thick("M42 42 L55 55", HAFT, 7) + c(27, 27, 19, "#bfe8f8") + stroke("M16.5 25 C17.5 20 21 17 25 16.4", "#ffffff", 4)
I["flame"] = p("M34 5 C38 17 54 25 54 40 A22 19 0 0 1 10 40 C10 30 18 27 19 16 C25 18 27 22 28 26 C33 21 35 13 34 5 Z", "#f77b3a") + flat("M33 29 C36 35 43 38 43 46 A11 9.6 0 0 1 21 46 C21 40 26 38 27 34 C29 35 30 37 30.4 39 C32.6 36 33.4 33 33 29 Z", GOLD)
I["wrench"] = turn(45, r(27.4, 22, 9.2, 37, "#5fa7d8", 4.5) + p("M20 3 V14 A12 12 0 1 0 44 14 V3 L37.4 8 V16 H26.6 V8 Z", STEEL))
I["truck"] = (r(4, 16, 34, 28, "#f59a63", 3) + p("M38 24 H50 L59 35 V44 H38 Z", BLUE) + p("M44 28.6 H48.6 L53.4 35 H44 Z", "#d6f2ff") + c(17, 46, 7.4, "#3a4a44") + c(47, 46, 7.4, "#3a4a44") + dot(17, 46, 2.8, CREAM) + dot(47, 46, 2.8, CREAM))
I["brick-wall"] = I["bricks"]
I["tower"] = (p("M20 26 L15 58 H49 L44 26 Z", "#d99a55") + stroke("M21 54 L42 31 M43 54 L22 31", INK, 3.2) + r(13, 20, 38, 9, "#b87a45", 2) + p("M10 20 L32 4 L54 20 Z", RED))
I["sun"] = "".join(stroke(f"M{32 + 21 * math.cos(a):.1f} {32 + 21 * math.sin(a):.1f} L{32 + 27 * math.cos(a):.1f} {32 + 27 * math.sin(a):.1f}", INK, 8) for a in [i * math.pi / 4 for i in range(8)]) + "".join(stroke(f"M{32 + 21 * math.cos(a):.1f} {32 + 21 * math.sin(a):.1f} L{32 + 27 * math.cos(a):.1f} {32 + 27 * math.sin(a):.1f}", GOLD, 4) for a in [i * math.pi / 4 for i in range(8)]) + c(32, 32, 14, GOLD)
I["moon"] = p("M42 7 A26 26 0 1 0 57 41 A21 21 0 0 1 42 7 Z", "#a9c6f5") + star(48, 18, 7, 3, GOLD).replace("3.2", "2.4")
I["castle"] = p("M9 24 V12 H17 V18 H27 V12 H37 V18 H47 V12 H55 V24 L51 30 V56 H13 V30 Z", "#b9c4c8") + p("M25 56 V44 A7 7 0 0 1 39 44 V56 Z", HAFT)
I["sprout"] = I["sprout_"] = stroke("M32 57 V30", INK, 7) + stroke("M32 57 V30", GREEN, 3.4) + p("M32 32 C16 34 9 24 8 12 C23 11 32 18 32 32 Z", "#7ed08a") + p("M32 26 C33 14 42 8 56 9 C56 22 47 29 32 26 Z", GREEN)
del I["sprout_"]

# --- weapons --------------------------------------------------------------------------------------
I["machete"] = turn(45, p("M25 40 V9 C25 4 31 1 38 0 C41 6 40 12 40 40 Z", "#e0eaef") + flat("M36 6 C38 12 37 24 37 37 H34 V8 Z", STEEL_D) + r(27, 39, 11, 20, HAFT, 4) + stroke("M30 46 H35 M30 52 H35", INK, 2.4))
I["spear"] = turn(45, r(29, 14, 6, 50, HAFT, 3) + p("M32 -8 L41 8 L32 18 L23 8 Z", "#e8f0f4") + r(27, 15, 10, 5, RED, 2))
I["war-hammer"] = turn(40, r(28, 20, 8, 39, HAFT, 4) + r(16, 8, 32, 16, "#9fb2bd", 4) + r(16, 8, 7, 16, "#d5e0e6", 3) + r(41, 8, 7, 16, "#d5e0e6", 3))
I["rifle"] = turn(-24, p("M3 35 L20 27 H40 V36 H24 L8 45 Z", HAFT) + r(26, 24, 35, 7, "#71848f", 2) + p("M30 34 L28 46 H36 L38 34 Z", "#4d5d66") + r(54, 19, 4, 7, "#4d5d66", 1))
I["shotgun"] = turn(-24, p("M2 36 L18 27 H31 V37 H22 L7 46 Z", HAFT) + r(25, 23, 37, 6, "#71848f", 2) + r(25, 29, 37, 6, "#8fa1ab", 2) + r(36, 32, 14, 8, "#d99a55", 3))
I["long-rifle"] = turn(-24, p("M1 37 L18 30 H35 V38 H22 L6 46 Z", HAFT) + r(22, 27, 42, 6, "#71848f", 2) + r(24, 17, 20, 7, "#33434b", 3) + dot(42, 20.5, 2.2, "#7ccbe8") + p("M27 36 L25 46 H32 L34 36 Z", "#4d5d66"))
I["cannon"] = p("M8 31 L46 13 L55 30 L20 47 Z", "#5f7480") + c(24, 46, 12, HAFT) + dot(24, 46, 4, INK) + e(50.6, 21.4, 5, 9.6, "#33434b").replace("<ellipse", '<ellipse transform="rotate(-26 50.6 21.4)"')

# --- jobs -----------------------------------------------------------------------------------------
I["unassigned"] = person(32, 22, "#f2bd8c", "#c9bfa6", 1.12) + c(50, 14, 10, GOLD) + stroke("M47 12 A3.2 3.2 0 1 1 50 16", INK, 2.8) + dot(50, 19.6, 1.7, INK)
I["gatherer"] = p("M16 30 C16 6 48 6 48 30", "none", f'stroke="{INK}" stroke-width="8"') + stroke("M16 30 C16 6 48 6 48 30", HAFT, 3) + c(23, 29, 7, RED) + c(38, 27, 8, GREEN) + p("M7 31 H57 L51 55 A4 4 0 0 1 47 58 H17 A4 4 0 0 1 13 55 Z", "#e9b978") + stroke("M14 40 H50 M16 49 H48 M24 34 L26 55 M40 34 L38 55", "#b87a45", 2.6)
I["hauler"] = c(24, 50, 8.4, "#3a4a44") + dot(24, 50, 3, CREAM) + p("M12 17 L36 9 L46 35 L22 43 Z", "#e0a05a") + stroke("M22 14 L32 40", CREAM, 4.6) + thick("M50 8 L58 6", "#a9bac4", 3.6) + thick("M50 9 L32 52", "#a9bac4", 3.6)
I["maker"] = turn(0, I["cog"]) .replace("#fff1cf", "#fff1cf") + turn(45, r(37, 25, 7, 31, HAFT, 3) + r(29, 17, 23, 12, "#e8f0f4", 3), 40, 38)
I["trader"] = person(24, 21, "#c98b5e", "#33b795", 1.05) + c(48, 43, 14, GOLD) + star(48, 43.6, 6, 2.8, "#fff0b8").replace(O, "")

os.makedirs(OUT, exist_ok=True)
for name, body in I.items():
    with open(os.path.join(OUT, name + ".svg"), "w") as f:
        f.write('<!-- Original Project Outpost art (tools/assets/make_color_icons.py). -->\n<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 64 64">' + body + "</svg>\n")
print(len(I), "icons")
