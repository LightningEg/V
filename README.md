# Project Outpost — sandbox development build
An Android-first 3D strategy and automation sandbox built with Godot 4.4.1. [Field guide, current controls and completion plan](logs/16_OUTPOST_GAMEPLAN.md). The v0.20 downloads below predate these changes.

Turn on **People → Auto jobs** for automatic staffing. Select a machine and raise **Maintain** to keep its product in stock. Automatic gatherers leave up to eight slots for queued construction materials. **Trade** previews valley routes and shows earnings from recent trips.

## Developer / AI handoff
[Sandbox design review and proposed roadmap](logs/15_SANDBOX_GAMEPLAN.md)

Start with [logs/README.md](logs/README.md) for the curated project knowledge base: design, mechanics, balance, architecture, asset provenance, decisions, CI and next-work checklist. [AGENTS.md](AGENTS.md) defines the contribution workflow. Keep the knowledge base current as the game evolves.

For the trading-valley branch, the developer blueprint maps all 36 regions of seed 41 and traces a shipment from production to sale and return. [Gameplay map and implementation briefs](logs/12_VALLEY_BLUEPRINT.md)

## Install
[Android v0.20](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040082940) — ARM64, 27.3 MB ZIP. Sign in to GitHub if required, extract Outpost.apk and install. Signing matches v0.032 through v0.11; updating these versions should preserve app data. Do not uninstall if you want to retain local progress. Earlier differently signed builds or signing cache eviction may require reinstall; uninstalling erases data. Test signing only.
[Windows preview](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039784553) · [Rendered screenshots](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039673130) · [Test evidence](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040645172) · [Verified CI](https://github.com/LightningEg/V/actions/runs/47774968551).

## First expedition
1. Move through wood, food or scrap clusters. Each swing collects from every live node in reach up to available bag space. Tap Deposit at HQ or a nearby Warehouse.
2. Open Build whenever you want. A funded plan starts without a Maker and can pass an unfunded plan. Supply and work the site yourself or use People → Auto jobs. Balance for me adjusts assignments once.
3. Stop beside a machine to work. Take for stations collects available inputs at storage. Return supplies unloads only reserved cargo. Tap an empty Workshop to switch recipes.
4. Hire from People for four surplus food and a free supplied bed. At HQ, open Hero to train Packing, Fieldcraft or Craftsmanship. Use Guards + and Follow me in People for an escort.
5. Discover a village and walk to the stall to trade from your pack. Use a Trading Post for automatic routes. Direct claims and ordinary production can proceed without completing the opening checklist or reaching a population tier.

Open **Menu → Inventory**. Choose Storage or Backpack, tap a resource in the grid and check how many units are protected before choosing a quantity. Delete asks for confirmation and keeps protected supplies. Build → Plans shows shortages.

## Controls and persistence
Use the thumbstick or WASD to move. Resume a loaded game to open Hero. Saves use schema 34 and include training and carried station supplies. Automatic jobs start off. Combat is voluntary and there is no offline simulation.

## Safety contract
No automatic raids, passive upkeep, time gates or offline losses. Accepted settlement raids lose at most 25 gate HP, 20% exposed resources and one recruit per encounter; at most two deaths before full replacement and recovery. A minimum of two healthy recruits survives. Protected reserves, HQ, technology, cache, cargo and treasury remain safe. Retreat from the nest or field patrol does not harm settlement resources. Gate and treatment each have two material routes. Combat is optional throughout territory expansion.

## Develop
Open project.godot with Godot 4.4.1 standard and F5. Fresh preview without autosave: `godot --path . -- --no-autosave`.
```sh
godot --headless --path . --editor --import --quit
godot --headless --fixed-fps 60 --path . --script res://tests/p6_demo.gd
```
CI executes all milestone regressions, full-map coherence, live physics, P6 fresh-session journey and actual desktop rendered portrait checks. See [ROADMAP.md](ROADMAP.md), [DESIGN.md](DESIGN.md), [ARCHITECTURE.md](ARCHITECTURE.md), [BALANCE.md](BALANCE.md), [TEST_PLAN.md](TEST_PLAN.md), [ASSET_CREDITS.md](ASSET_CREDITS.md), [DEMO_PLAYTEST.md](DEMO_PLAYTEST.md).

## Demo limitations
Actual Android device installation, frame rate, thermals, physical multitouch/cutout behavior, and subjective pacing/enjoyment remain owner playtest tasks. Visuals are coherent original low-poly demo art, not final commercial content. Windows export validated but not launched on Windows. No production signing, monetization, multiplayer or backend. Prototype branch only; main unchanged.

## Deep polish v0.11
Refined world geometry, terrain patches batched in a MultiMesh, rooftop solar cells, supply crates, clearer silhouettes, camera framing and readable HQ sign. Contextual guide accounts for carried resources and storage blockage. Accurate gather, transfer, damage and healing feedback, activity bar, independent sound voices, muted feedback cancellation, robust multi-finger cancellation. No changes to economy, combat balance, safety rules or save schema. See [POLISH_REVIEW.md](POLISH_REVIEW.md).

## v0.20 — P7–P11 release-candidate pass
Verified source: 309553a54e42a3bdb07034a7f974bd0c6f318dce0d6bf457ee588e0d8f597049; successful CI: https://github.com/LightningEg/V/actions/runs/47774968551.
[Android](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040082940) · [Windows](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039784553) · [Rendered previews](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039673130) · [Logs](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040645172) · [CI](https://github.com/LightningEg/V/actions/runs/47774968551)

- P7: batched static meshes, simplified decorative ground geometry, equivalent navigation-grid calculation and bounded route caching with topology invalidation. Persistent battery/balanced/detail rendering profiles; presentation-only settings.
- P8: 12,000 seeded mixed ledger operations (2,904 invalid operations rejected); bounded arithmetic, atomic failure, save-validation and interrupted-write recovery; committed primary/backup preferred over validated staged files. Protect recovered staged data before replacement. Twenty simulated minutes of workforce and policy operation with repeated checkpoints.
- P9: 240 seeded first-claim model scenarios, 60/60 each for tool, logistics, recruitment and hauler openings. Defaults retained pending physical playtest; simulations do not establish subjective enjoyment or real-time human pacing.
- P10: original equipment-aware player visuals, melee fallback, recruit role colors and retained procedural artwork, interface and feedback polish. No new game rules or third-party assets.
- P11: Android ARM64 and Windows ZIP exports with versioned build, clean runtime content, installation notes and SHA-256 checksums. Android version code 11, package com.lightningeg.outpost, same debug signing certificate as v0.032 onward; not production signing.

**684/684 automated checks passed** (590 existing nonvisual +31 release +63 rendered). Desktop raid sample: 433 draw calls / 683 objects / 22,811 primitives versus v0.11 481 / 731 / 35,477. Desktop rendering evidence only, not a measured Android frame-rate or thermal improvement. Android ZIP 27,344,956 bytes; Windows ZIP 34,361,343 bytes. Physical Android installation, touch/cutouts, FPS, thermals, player enjoyment and owner acceptance remain outstanding; Windows export was not launched on Windows. Prototype branch only; main unchanged.

## Design documents (from `main`)
- [GAME_DESIGN_DOCUMENT.md](GAME_DESIGN_DOCUMENT.md): the complete game design (v2.0, authoritative).
- [PHASE2_BRIEF.md](PHASE2_BRIEF.md): implementation brief for Phase 2 (economy, mechanics only); [SONNET_PROMPT_PHASE1.md](SONNET_PROMPT_PHASE1.md): Phase 1 brief; [ASSET_BRIEF.md](ASSET_BRIEF.md): asset designer brief.
- [GAME_BLUEPRINT.md](GAME_BLUEPRINT.md), [DESIGN_DIRECTION.md](DESIGN_DIRECTION.md): superseded earlier drafts (history).
- Code and knowledge base: `main` (the working line); see [logs/README.md](logs/README.md).
