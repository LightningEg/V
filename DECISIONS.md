# Owner review — P0 design lock
Status: **APPROVED — 2026-12-07 (Cairo local date).** All D01–D08 approved, no reconsiderations or additional changes. These are binding design defaults; numeric balance remains tunable through playtesting.

| ID | Decision | Approved default | Consequence |
|---|---|---|---|
| D01 | Camera and controls | Fixed elevated orthographic, follow player, WASD/arrows; mobile joystick later | Easy positioning and clear grid; no camera rotation initially |
| D02 | Gathering/combat activation | Auto-gather while in reach; manual attack, optional auto-attack only in opted-in fight; no attack trigger from passive proximity to base | Active play can improve efficiency; safe observation never escalates danger |
| D03 | Loadout | One weapon, one backpack, one armor/accessory slot; melee fallback, finite ranged ammo | Cargo and combat specialization compete; no durability chores |
| D04 | Opening objective | Gather/deposit 12 wood + 8 scrap, assign first recruit; claim adjacent territory after first depot/guard-post objective | First automation payoff, no forced combat |
| D05 | Map and expansion | 2m cells; 8x8 cells per section; one section owned, adjacent claims; 30 wood/20 scrap/10 gold for first claim | Meaningful space, no sprawling first map |
| D06 | Risk and recovery | At most one recruit death per accepted encounter, two since full recovery, healthy floor two; reserve 10 wood/6 scrap/4 food; safe player retreat at 20 HP; max 25 gate damage, max 20% exposed physical stock loss | Bounded real losses; no death spiral |
| D07 | Art | Warm muted green/sand terrain, dark industrial HQ, amber danger accents; simple low-poly primitives until assets are licensed | Readability first, no paid dependencies |
| D08 | Early balance | Three recruits, physical backpack 20, storage 80, treasury 100; economy numbers in BALANCE.md | Provisional; tune after P1/P2 playtests |

Approved: C (hybrid territory/grid construction); Windows-first Godot 4/GDScript; low-poly 3D; strategy and automation; bounded loss; no artificial waiting. D01–D08 approved explicitly on 2026-12-07. Godot patch version and technical folder structure are routine implementation decisions, not gameplay approvals.

## Review record
Owner response: Approved D01 Camera, D02 Combat, D03 Equipment, D04 First objective, D05 Expansion, D06 Stop-loss, D07 Visual identity, D08 Starting balance. Reconsider: none. Additional changes: none.

Design gate closed. Future material changes require owner review; numerical tuning remains provisional within this approved contract. P0 runtime evidence is tracked separately in TEST_PLAN.md.

## P1.1 owner approval
Owner requested all recommended improvements and P2 next. Approved I1 A bounded recoverable cache + confirmed surplus disposal, I2 B physical guided voluntary return (emergency evacuation unchanged), I3 A stationary target-aware auto-melee, I4 A living enemies physically return home while preserving damage. Numeric cache cap 40 and 10-unit management actions are provisional implementation choices.

## P2m platform update
Owner requests Android and to emulate Last Stronghold. Interpret as Android-first portrait mobile control and interaction reference, not a literal clone. Keep original approved mechanics and IP. Portrait 540x960 design viewport, thumb drag, contextual touch buttons, 14.5m orthographic width and debug ARM64 APK are implementation defaults. Desktop preview retained.

## P3 implementation defaults (owner requested P3)
Existing hybrid construction and loadout design retained. Selected provisional footprint sizes, upgrade costs/effects, AStarGrid2D 1m navigation, workshop prerequisites, guard coverage preview and 3x3 bounded sections in existing 48m map. No timers, automatic loss or new currencies. P3 defense remains a coverage/position model until P4. No demolition tool added in this slice; placements are session-persistent until P5 save system. Owner review of pacing and UX still required.

## P3.1 refinement defaults
Owner requested deep review and refinements. Implemented previously approved demolition concept with provisional 50% material refund and no overflow; bounded 24-round HQ locker, separate worker-safe paths and clearer UI. No material economy redesign implemented: proposed gold recovery/market restock, section identities, staffed guard model and moving minimal saves before P4 are awaiting owner approval. See P3_REVIEW.md.

## P3.2 owner approval
Owner: “Fix all” in response to P3 review. Implemented recommended recovery, finite milestone trade, region purpose, production targets, staffed posts, safe replay, construction bounds and earlier local saves. Chosen provisional defaults: one extra wood per missing gold; +5 capped offer units per claim; W30/S24/F10 initial targets; max4 depots/one per section, max1 workshop, max6 guard posts; region bonuses as BALANCE.md; training 8 gold once; 10s safe autosave; debug test signing cache (not production). P4 risk limits remain unchanged. Actual phone playtest and owner balance review outstanding.

## P5 implementation decisions
Owner requested P5. Chosen explicit defaults: policy master off, per-resource exclusive Off/Buy/Sell, keep W20/S14/F8, gold floor10, remaining purchase budget0 until set, repair/withdrawal manual. Only safe HQ with menus closed executes economic policies; withdrawal separately opt-in for accepted raids. 2×/4× repeat same worker steps, no global acceleration; bounded objective limit120s and stall45s, pause on stop. Version 3 save migrates prior versions off and never restores active fast-forward. All values provisional; existing loss caps and optional risk retained. No P6 started.

## P6 owner direction
Owner requested P6, final coherence and a polished demo. Implemented original olive/amber low-poly industrial art, character rigs, shared UI theme, field guide and safe physical map routes, clearer status text, mobile multitouch fix, and final real-physics demo regression. Existing numerical balance and loss contract retained; only camera width, visuals, interface and safe approach coordinates changed. No owner approval implied for commercial release or new post-demo content. Physical device review outstanding; main untouched.

## v0.11 polish
Owner asked for deep polish. Chosen implementation defaults: small read-only field inset, six breadcrumb marks, ten floating feedback labels, visual camera focus bias 1.3m north, more detailed original low-poly scenery and actors, cargo-aware field guide, independent audio, cancellation edge fixes. Existing balance, layout, routes, colliders, risk and save contract unchanged. Desktop render workload increased; actual device performance and subjective quality remain open. No feature creep or main merge.
