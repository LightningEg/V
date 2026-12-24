# Asset manifest and licensing
P0 contains no imported third-party assets. All visible geometry is generated from Godot primitive meshes and code; no downloaded textures, models, fonts, or sounds. Godot's built-in default font and renderer are supplied by the engine, not redistributed asset files.

| Asset | Origin | License/provenance | Import path | Fallback |
|---|---|---|---|---|
| Player, HQ, obstacles | Project-generated primitives | No third-party asset; generated in scripts | None | Same primitive meshes |
| Wood/scrap/food markers | Project-generated primitives | No third-party asset | None | Same |
| Ground/territory/danger zone | Project-generated primitives | No third-party asset | None | Same |

Candidates only (not downloaded, approved or license-verified in this milestone):
- Kenney: https://kenney.nl/assets
- Quaternius: https://quaternius.com/

Before importing any pack, record exact pack URL/version, downloaded license text and date, author, permitted commercial use/redistribution, required attribution, file checksums, modifications, source path assets/source/<pack>, and game-ready wrapper path assets/wrappers/<pack>. Do not import when provenance is unclear. Preserve original license alongside assets. Do not assume a publisher-wide license applies to every pack. Placeholder fallback must remain available. No manual rigging by owner.

P1.1 feedback tones: original procedurally generated PCM in scripts/ui/slice_sound.gd (no imported audio); player tool, paths, resource props and recruit models are generated primitive meshes. No new third-party assets.

P2m original vector launcher icon: assets/outpost_icon.svg (generated for Outpost). Last Stronghold is a design reference only; no copied sprites, models, audio, interface assets or branding.

## P6 demo art
Original project-created primitive mesh combinations and actor rigs in scripts/view/field_art.gd, terrain MultiMesh flecks, building/resource decoration, procedural walking poses, original vector map and UI theme assets/outpost_theme.tres, project-generated sound tones. No downloaded third-party assets or external artwork; Godot built-in font and engine-provided primitives. Last Stronghold remains a design inspiration only; no copied assets or branding. Visual geometry is decorative and does not add gameplay colliders.

## v0.11 polish
Original procedural region ground patches, tree boughs, roof solar detail, supply-stack trim, rounded low-poly heads/headgear and backpack harness geometry; original field inset and player locator; existing generated tones played by independent bounded voices. No imported assets, textures, fonts or third-party audio. No new gameplay colliders.

## v0.20
Original procedural static mesh combinations and equipment-aware actor presentation, role tinting and simplified decoration. No imported third-party art, textures, audio or fonts; no new gameplay colliders.

## KayKit (Kay Lousberg) — CC0, added 2026-12-07
Characters, sawmill models and props in `assets/models/` are kit-bashed from KayKit Adventurers, Medieval Hexagon and City Builder Bits (CC0 1.0). Attribution is not required but gladly given: Kay Lousberg, https://kaylousberg.itch.io/. Licence text: `assets/models/LICENSE_KayKit_CC0.txt`. Full provenance and changes: `logs/04_ASSETS_PROVENANCE.md`.

## Paper look of all pages — 2026-12-24
Fonts: Fredoka (The Fredoka Project Authors, https://github.com/hafontia/Fredoka-One) and Lilita One (Juan Montoreano), both SIL Open Font License 1.1, texts in `assets/look/fonts/OFL-Fredoka.txt` and `OFL-LilitaOne.txt`. The 82 coloured pictures in `assets/ui/icons/color/` are original, drawn by `tools/assets/make_color_icons.py`.
