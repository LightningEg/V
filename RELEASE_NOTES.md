# Project Outpost release candidate v0.20

## v0.20 — P7–P11 release-candidate pass
Verified source: 309553a54e42a3bdb07034a7f974bd0c6f318dce0d6bf457ee588e0d8f597049; successful CI: https://github.com/LightningEg/V/actions/runs/47774968551.
[Android](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040082940) · [Windows](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039784553) · [Rendered previews](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039673130) · [Logs](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040645172) · [CI](https://github.com/LightningEg/V/actions/runs/47774968551)

- P7: batched static meshes, simplified decorative ground geometry, equivalent navigation-grid calculation and bounded route caching with topology invalidation. Persistent battery/balanced/detail rendering profiles; presentation-only settings.
- P8: 12,000 seeded mixed ledger operations (2,904 invalid operations rejected); bounded arithmetic, atomic failure, save-validation and interrupted-write recovery; committed primary/backup preferred over validated staged files. Protect recovered staged data before replacement. Twenty simulated minutes of workforce and policy operation with repeated checkpoints.
- P9: 240 seeded first-claim model scenarios, 60/60 each for tool, logistics, recruitment and hauler openings. Defaults retained pending physical playtest; simulations do not establish subjective enjoyment or real-time human pacing.
- P10: original equipment-aware player visuals, melee fallback, recruit role colors and retained procedural artwork, interface and feedback polish. No new game rules or third-party assets.
- P11: Android ARM64 and Windows ZIP exports with versioned build, clean runtime content, installation notes and SHA-256 checksums. Android version code 11, package com.lightningeg.outpost, same debug signing certificate as v0.032 onward; not production signing.

**684/684 automated checks passed** (590 existing nonvisual +31 release +63 rendered). Desktop raid sample: 433 draw calls / 683 objects / 22,811 primitives versus v0.11 481 / 731 / 35,477. Desktop rendering evidence only, not a measured Android frame-rate or thermal improvement. Android ZIP 27,344,956 bytes; Windows ZIP 34,361,343 bytes. Physical Android installation, touch/cutouts, FPS, thermals, player enjoyment and owner acceptance remain outstanding; Windows export was not launched on Windows. Prototype branch only; main unchanged.
