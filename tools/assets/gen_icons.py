"""UI icons (ASSET_BRIEF §7): 64x64 viewBox, flat, 2 px rounded #2B2B28 outline, palette fills (base + derived
shades), no text, legible at 24 px. Writes only the icons listed here (hand-written earlier icons are kept).
Run: python3 tools/assets/gen_icons.py <repo_root>
"""
import os, sys

OUT = '<g stroke="#2B2B28" stroke-width="2" stroke-linejoin="round" stroke-linecap="round">'
C = {"wood": "#8B5E3C", "wood_dk": "#6F4B30", "wood_light": "#A9774F", "wood_dark": "#5C3D26", "rust": "#B5562B",
     "rust_dk": "#914522", "rust_light": "#C9733A", "concrete": "#8C8C86", "concrete_dk": "#70706B",
     "concrete_light": "#B4B2A9", "concrete_dark": "#5E5E5A", "cream": "#E8DFC8", "cream_dk": "#BAB2A0",
     "leaf": "#7E9A4E", "leaf_dk": "#657B3E", "sage": "#8A9A5B", "olive": "#6B7B4B", "olive_dark": "#4A5638",
     "red": "#A8463A", "red_dk": "#86382E", "blue": "#5F7482", "blue_dk": "#4C5D68", "water": "#4E8FA3",
     "yellow": "#F2C14E", "military": "#5B6B3A", "military_dk": "#49562E", "ink": "#2B2B28"}

ICONS = {
    # ---------------- goods (wood, scrap, food, water exist already)
    "goods/planks": f'''
    <path d="M8 40 L44 22 L56 28 L20 46 Z" fill="{C['wood_light']}"/>
    <path d="M8 40 L20 46 L20 52 L8 46 Z" fill="{C['wood_dk']}"/>
    <path d="M20 46 L56 28 L56 34 L20 52 Z" fill="{C['wood']}"/>
    <path d="M8 30 L44 12 L56 18 L20 36 Z" fill="{C['wood_light']}"/>
    <path d="M8 30 L20 36 L20 42 L8 36 Z" fill="{C['wood_dk']}"/>
    <path d="M20 36 L56 18 L56 24 L20 42 Z" fill="{C['wood']}"/>
    <path d="M26 22 L38 16 M30 32 L42 26" fill="none" stroke="{C['wood_dk']}"/>''',
    "goods/fuel": f'''
    <path d="M14 20 L40 20 L50 30 L50 58 L14 58 Z" fill="{C['rust']}"/>
    <path d="M14 42 L50 42 L50 58 L14 58 Z" fill="{C['rust_dk']}" stroke="none"/>
    <path d="M14 20 L40 20 L50 30 L50 58 L14 58 Z" fill="none"/>
    <path d="M20 10 L34 10 L34 20 L20 20 Z" fill="{C['concrete_dark']}"/>
    <path d="M40 20 L48 10 L54 14 L50 30" fill="{C['concrete']}"/>
    <path d="M20 30 L44 50 M44 30 L20 50" fill="none" stroke="{C['rust_light']}" stroke-width="4"/>''',
    "goods/metal": f'''
    <path d="M10 44 L18 34 L46 34 L54 44 Z" fill="{C['concrete_light']}"/>
    <path d="M10 44 L54 44 L54 52 L10 52 Z" fill="{C['concrete']}"/>
    <path d="M18 26 L26 16 L50 16 L56 26 Z" fill="{C['concrete_light']}"/>
    <path d="M18 26 L56 26 L56 33 L18 33 Z" fill="{C['concrete_dk']}"/>
    <path d="M24 20 H44" fill="none" stroke="#FFFFFF" stroke-opacity="0"/>''',
    "goods/tools": f'''
    <path d="M14 52 L40 26" fill="none" stroke="{C['ink']}" stroke-width="9"/>
    <path d="M14 52 L40 26" fill="none" stroke="{C['wood_light']}" stroke-width="5"/>
    <path d="M34 14 L50 30 L44 36 L28 20 Z" fill="{C['concrete']}"/>
    <path d="M50 52 L26 28" fill="none" stroke="{C['ink']}" stroke-width="9"/>
    <path d="M50 52 L26 28" fill="none" stroke="{C['concrete_light']}" stroke-width="5"/>
    <path d="M14 20 A9 9 0 1 0 26 30 L22 24 L18 26 L14 20 Z" fill="{C['concrete_light']}"/>''',
    "goods/medicine": f'''
    <rect x="10" y="18" width="44" height="36" rx="6" fill="{C['cream']}"/>
    <path d="M10 42 H54 V48 A6 6 0 0 1 48 54 H16 A6 6 0 0 1 10 48 Z" fill="{C['cream_dk']}" stroke="none"/>
    <rect x="10" y="18" width="44" height="36" rx="6" fill="none"/>
    <path d="M24 18 V12 H40 V18" fill="none"/>
    <path d="M28 26 H36 V32 H42 V40 H36 V46 H28 V40 H22 V32 H28 Z" fill="{C['red']}"/>''',
    "goods/components": f'''
    <rect x="10" y="14" width="44" height="36" rx="3" fill="{C['leaf']}"/>
    <rect x="22" y="22" width="20" height="20" rx="2" fill="{C['ink']}"/>
    <path d="M26 14 V8 M32 14 V8 M38 14 V8 M26 50 V56 M32 50 V56 M38 50 V56" fill="none"/>
    <path d="M14 22 H20 M14 32 H20 M44 26 H50 M44 38 H50" fill="none" stroke="{C['yellow']}" stroke-width="2.5"/>
    <circle cx="48" cy="20" r="2.5" fill="{C['yellow']}" stroke="none"/>''',
    "goods/ammo": f'''
    <rect x="8" y="30" width="48" height="26" rx="3" fill="{C['military']}"/>
    <path d="M8 44 H56 V53 A3 3 0 0 1 53 56 H11 A3 3 0 0 1 8 53 Z" fill="{C['military_dk']}" stroke="none"/>
    <rect x="8" y="30" width="48" height="26" rx="3" fill="none"/>
    <path d="M17 30 V16 A4 4 0 0 1 25 16 V30 Z" fill="{C['rust_light']}"/>
    <path d="M29 30 V12 A4 4 0 0 1 37 12 V30 Z" fill="{C['rust_light']}"/>
    <path d="M41 30 V16 A4 4 0 0 1 49 16 V30 Z" fill="{C['rust_light']}"/>
    <rect x="28" y="38" width="8" height="5" fill="{C['yellow']}"/>''',
    # ---------------- roles (8)
    "roles/gatherer": f'''
    <path d="M18 56 L44 14" fill="none" stroke="{C['ink']}" stroke-width="9"/>
    <path d="M18 56 L44 14" fill="none" stroke="{C['wood_light']}" stroke-width="5"/>
    <path d="M36 10 C46 6 56 12 56 22 L44 26 Z" fill="{C['concrete_light']}"/>
    <path d="M10 40 C10 28 22 24 26 30 C24 38 18 42 10 40 Z" fill="{C['leaf']}"/>''',
    "roles/transporter": f'''
    <rect x="14" y="16" width="30" height="40" rx="6" fill="{C['sage']}"/>
    <rect x="19" y="34" width="20" height="14" rx="3" fill="{C['olive']}"/>
    <path d="M20 16 C20 8 38 8 38 16" fill="none"/>
    <path d="M46 26 H58 M52 20 L58 26 L52 32" fill="none" stroke-width="3"/>''',
    "roles/operator": f'''
    <path d="M32 6 L36 12 L43 10 L44 17 L51 19 L49 26 L55 31 L50 36 L53 43 L46 45 L45 52 L38 50 L34 56 L30 56 L26 50 L19 52 L18 45 L11 43 L14 36 L9 31 L15 26 L13 19 L20 17 L21 10 L28 12 Z" fill="{C['concrete']}"/>
    <circle cx="32" cy="31" r="9" fill="{C['yellow']}"/>''',
    "roles/builder": f'''
    <path d="M8 44 C8 24 20 14 32 14 C44 14 56 24 56 44 Z" fill="{C['yellow']}"/>
    <path d="M28 14 L30 6 H34 L36 14" fill="{C['rust_light']}"/>
    <path d="M4 44 H60 V50 H4 Z" fill="{C['rust_light']}"/>
    <path d="M20 40 C20 30 24 24 28 22" fill="none" stroke="{C['cream']}" stroke-width="3"/>''',
    "roles/fighter": f'''
    <path d="M32 4 L54 12 L54 32 C54 46 44 54 32 60 C20 54 10 46 10 32 L10 12 Z" fill="{C['military']}"/>
    <path d="M32 4 L54 12 L54 32 C54 46 44 54 32 60 Z" fill="{C['military_dk']}" stroke="none"/>
    <path d="M32 4 L54 12 L54 32 C54 46 44 54 32 60 C20 54 10 46 10 32 L10 12 Z" fill="none"/>
    <path d="M32 14 V48 M20 28 H44" fill="none" stroke="{C['cream']}" stroke-width="4"/>''',
    "roles/scout": f'''
    <rect x="8" y="24" width="20" height="28" rx="8" fill="{C['concrete_dark']}"/>
    <rect x="36" y="24" width="20" height="28" rx="8" fill="{C['concrete_dark']}"/>
    <rect x="26" y="30" width="12" height="10" fill="{C['concrete']}"/>
    <circle cx="18" cy="44" r="6" fill="{C['water']}"/>
    <circle cx="46" cy="44" r="6" fill="{C['water']}"/>
    <path d="M12 24 V16 H24 V24 M40 24 V16 H52 V24" fill="{C['concrete']}"/>''',
    "roles/medic": f'''
    <path d="M6 22 H58 V42 H6 Z" fill="{C['cream']}"/>
    <path d="M6 36 H58 V42 H6 Z" fill="{C['cream_dk']}" stroke="none"/>
    <path d="M6 22 H58 V42 H6 Z" fill="none"/>
    <path d="M28 24 H36 V28 H42 V36 H36 V40 H28 V36 H22 V28 H28 Z" fill="{C['red']}"/>''',
    "roles/generalist": f'''
    <circle cx="32" cy="20" r="11" fill="{C['cream']}"/>
    <path d="M12 58 C12 40 22 34 32 34 C42 34 52 40 52 58 Z" fill="{C['blue']}"/>
    <path d="M32 34 V58" fill="none" stroke="{C['blue_dk']}"/>
    <circle cx="48" cy="14" r="7" fill="{C['yellow']}"/>
    <path d="M48 10 V18 M44 14 H52" fill="none" stroke-width="2"/>''',
    # ---------------- facts (8; missing_supplies exists already)
    "facts/working": f'''
    <path d="M28 6 L32 12 L39 10 L40 17 L47 19 L45 26 L51 31 L46 36 L49 43 L42 45 L41 52 L34 50 L30 56 L26 56 L22 50 L15 52 L14 45 L7 43 L10 36 L5 31 L11 26 L9 19 L16 17 L17 10 L24 12 Z" fill="{C['concrete']}"/>
    <circle cx="28" cy="31" r="8" fill="{C['concrete_light']}"/>
    <circle cx="46" cy="46" r="13" fill="{C['leaf']}"/>
    <path d="M40 46 L45 51 L53 41" fill="none" stroke="{C['cream']}" stroke-width="4"/>''',
    "facts/waiting_for_input": f'''
    <path d="M16 6 H48 V12 C48 24 38 28 34 32 C38 36 48 40 48 52 V58 H16 V52 C16 40 26 36 30 32 C26 28 16 24 16 12 Z" fill="{C['cream']}"/>
    <path d="M22 52 C22 46 28 42 32 42 C36 42 42 46 42 52 Z" fill="{C['wood_light']}"/>
    <path d="M12 6 H52 M12 58 H52" fill="none" stroke-width="4"/>
    <path d="M32 32 V40" fill="none" stroke="{C['wood_light']}" stroke-width="2"/>''',
    "facts/output_full": f'''
    <path d="M8 30 H48 V58 H8 Z" fill="{C['wood_light']}"/>
    <path d="M8 48 H48 V58 H8 Z" fill="{C['wood_dk']}" stroke="none"/>
    <path d="M8 30 H48 V58 H8 Z" fill="none"/>
    <rect x="12" y="18" width="14" height="12" fill="{C['wood']}"/>
    <rect x="28" y="14" width="14" height="16" fill="{C['concrete_light']}"/>
    <rect x="18" y="6" width="14" height="12" fill="{C['rust_light']}"/>
    <rect x="52" y="10" width="8" height="48" rx="2" fill="{C['red']}"/>''',
    "facts/no_operator": f'''
    <circle cx="32" cy="20" r="11" fill="{C['cream']}"/>
    <path d="M12 58 C12 40 22 34 32 34 C42 34 52 40 52 58 Z" fill="{C['concrete']}"/>
    <path d="M10 10 L54 54" fill="none" stroke="{C['ink']}" stroke-width="9"/>
    <path d="M10 10 L54 54" fill="none" stroke="{C['red']}" stroke-width="5"/>''',
    "facts/night": f'''
    <path d="M40 8 A24 24 0 1 0 56 44 A20 20 0 1 1 40 8 Z" fill="{C['cream']}"/>
    <path d="M14 14 L16 19 L21 20 L17 23 L18 28 L14 25 L10 28 L11 23 L7 20 L12 19 Z" fill="{C['yellow']}"/>
    <circle cx="48" cy="18" r="2.5" fill="{C['yellow']}"/>''',
    "facts/idle": f'''
    <path d="M12 28 H44 V48 C44 54 40 58 34 58 H22 C16 58 12 54 12 48 Z" fill="{C['blue']}"/>
    <path d="M44 32 C54 32 54 46 44 46" fill="none" stroke-width="4"/>
    <path d="M44 32 C54 32 54 46 44 46" fill="none" stroke="{C['blue']}" stroke-width="1.5"/>
    <path d="M16 28 H40 V32 H16 Z" fill="{C['wood_dark']}"/>
    <path d="M20 20 C16 14 24 12 20 6 M30 20 C26 14 34 12 30 6 M40 20 C36 14 44 12 40 6" fill="none" stroke="{C['concrete']}" stroke-width="3"/>''',
    "facts/walking": f'''
    <path d="M14 34 C10 24 14 14 20 14 C26 14 28 24 26 34 Z" fill="{C['wood_dark']}"/>
    <rect x="15" y="37" width="11" height="9" rx="4" fill="{C['wood_dark']}"/>
    <path d="M38 22 C34 12 38 4 44 4 C50 4 52 12 50 22 Z" fill="{C['wood']}"/>
    <rect x="39" y="25" width="11" height="9" rx="4" fill="{C['wood']}"/>
    <path d="M10 56 H54" fill="none" stroke="{C['olive']}" stroke-width="3"/>''',
    "facts/injured": f'''
    <path d="M10 40 L40 10 L54 24 L24 54 Z" fill="{C['cream']}"/>
    <path d="M24 26 L38 40 L32 46 L18 32 Z" fill="{C['wood_light']}"/>
    <circle cx="26" cy="34" r="1.6" fill="{C['wood_dk']}" stroke="none"/>
    <circle cx="31" cy="38" r="1.6" fill="{C['wood_dk']}" stroke="none"/>
    <circle cx="30" cy="31" r="1.6" fill="{C['wood_dk']}" stroke="none"/>
    <circle cx="48" cy="48" r="10" fill="{C['red']}"/>
    <path d="M48 42 V54 M42 48 H54" fill="none" stroke="{C['cream']}" stroke-width="3"/>''',
}


def build(root):
    base = os.path.join(root, "assets/ui/icons")
    for key, body in ICONS.items():
        os.makedirs(os.path.join(base, os.path.dirname(key)), exist_ok=True)
        name = key.split("/")[1].replace("_", " ")
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">\n'
               f'  <!-- {key}: {name} -->\n  {OUT}{body}\n  </g>\n</svg>\n')
        # stray invisible helper paths are not allowed
        svg = svg.replace(f'\n    <path d="M24 20 H44" fill="none" stroke="#FFFFFF" stroke-opacity="0"/>', "")
        open(os.path.join(base, key + ".svg"), "w").write(svg)
    return len(ICONS)


if __name__ == "__main__":
    print(build(sys.argv[1] if len(sys.argv) > 1 else "."), "icons written")
