# Assets, origins and licensing — v0.20
## Current asset provenance
All game art/audio is original project-generated procedural content or Godot engine-provided primitives/default font. No downloaded third-party textures, models, audio, fonts, asset packs or code dependencies are recorded in [ASSET_CREDITS.md](../ASSET_CREDITS.md). Last Stronghold is inspiration for UX, not a source of graphics, sound, maps, models, branding or extracted files. The current game does not require Blender/manual rigging.

| Asset category | Origin / location | Method |
|---|---|---|
| Player, recruit, infected models | scripts/view/field_art.gd + scripts/actors/*.gd | primitive mesh combinations, original stylized figures and poses |
| Tools, weapon, backpacks, armor | field_art.gd / bootstrap_player.gd | procedural equipment geometry, changes with actual effective loadout |
| HQ, depot, workshop, guard posts | field_art.gd + world/bootstrap_world.gd | procedural building detail on separate authoritative colliders; solar panels, crates, roofs |
| Trees, food, scrap, salvage | field_art.gd | original low-poly mesh combinations |
| Terrain, patches, region decorations | field_art.gd | deterministic procedural decoration; MultiMesh and batched static meshes |
| Locator, breadcrumbs, feedback | bootstrap_world.gd / field_feedback.gd | world markers and reusable labels |
| Map and minimap | scripts/ui/field_map.gd / mini_navigation.gd | code-drawn actual topology, original markers |
| UI | assets/outpost_theme.tres + scripts/ui/ | original theme and programmatically constructed controls, Godot default font |
| Launcher icon | assets/outpost_icon.svg | original vector icon |
| Sound effects | scripts/ui/slice_sound.gd | original generated PCM tones, independent bounded audio voices |
| Engine | Godot 4.4.1 standard | engine built-in meshes/font/renderer and official export templates |

## Visual direction
Muted olive greens, warm earth/sand, dark industrial HQ, amber caution, readable silhouettes and clear separation of safe/dangerous areas. Fixed elevated orthographic mobile view, portrait. Character equipment and worker role colors communicate actual state. Avoid decorative clutter masking interactions. Keep visual geometry separate from colliders/nav, preserve player locator, readable labels and contrast.

## If using external assets in future
Kenney (https://kenney.nl/assets) and Quaternius (https://quaternius.com/) were candidate sources only; **not downloaded or license-verified for this project**. Before import, verify the exact pack's license and rights (commercial use, modification, distribution), record URL/version/author/license/date/checksum and attribution, retain license text, store originals under assets/source/<pack> and wrappers under assets/wrappers/<pack>, test export and mobile performance. No extracting competitor assets, unverified free packs or copyrighted music. Do not invent a project license or claim ownership of engine assets. Consult owner before paid assets or material art-direction changes. Update both this file and ASSET_CREDITS.md with actual provenance, not guesses.
