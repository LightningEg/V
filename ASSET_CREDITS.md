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

## Batch 0 asset pipeline — imported 2026-12-07
The earlier original-only statements describe the procedural demo, not the newly supplied asset library. Batch 0 includes 14 GLB files (KayKit-derived CC0 character/building assets and generated props), palette materials, original SVG goods icons, generation and validation tooling, review images and the supplied KayKit CC0 notice. See [logs/04_ASSETS_PROVENANCE.md](logs/04_ASSETS_PROVENANCE.md), [license](assets/models/LICENSE_KayKit_CC0.txt), [review notes](docs/asset_review/batch0_notes.md), and [pipeline](tools/assets/README.md). Source pack names, pinned revisions and modifications are documented there. The Drive import preserves the 48 supplied files byte-for-byte; no gameplay scene or runtime code changed. Material remapping, animation integration and actual Godot/phone verification are separate tasks. Palette additions and art direction remain subject to the owner's review as noted in the supplied review notes.
