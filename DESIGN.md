# Game design contract — P0 approved / P1 implemented

## Identity
Build a small survivor outpost into an efficient autonomous settlement in a continuous low-poly 3D world. The pleasure is making clever allocation and layout decisions, then watching the machinery and people work. Combat, gathering and direct control let the player intervene without forcing constant attention. A setback costs something but cannot destroy a run. No artificial timers, survival upkeep or monetization.

**Player promise:** every investment has an opportunity cost; every risk is voluntary and bounded; every failed plan leaves a recovery route.

## First session (design target, not implemented in P0)
1. Spawn at safe HQ with a basic axe, limited backpack and three recruits.
2. Walk out, position near two or three wood/scrap nodes, automatically gather while eligible; see cargo fill.
3. Return to HQ and deposit as much as capacity allows. Surplus stays in backpack.
4. Assign recruits to wood/scrap/food or guard roles. Observe travel, gathering and deposits; inspect blocked tasks.
5. Choose a personal tool/backpack improvement, worker efficiency or defense investment with shared materials. Trade at finite posted prices to resolve shortages.
6. Place a depot or guard post on an owned grid. Choose an adjacent expansion or optional infected challenge; view its risk and reward before commitment.
7. Return, repair, recover and optimize; pause or accelerate safe operations as desired.

## Controls and camera (owner-approved D01/D02, 2026-12-07)
Desktop: WASD/arrows relative to the fixed camera, facing the movement vector; stop to gather automatically in reach of up to three nodes. Primary attack: hold Space/left mouse in the last facing direction (only when explicitly attacking); optional auto-attack in a committed combat encounter, never initiates dangerous encounters. Camera: orthographic, elevated fixed oblique view looking along world -Z; no rotation in P1; follow player with fixed offset. Later Android: left joystick, right attack/interaction, accessible toggle. Movement/return remains possible during combat. No auto-attack outside committed hostile encounters. P1 implements movement, camera, stop-to-gather, directional melee, and opt-in arena combat. E explicitly engages, F toggles auto-melee only while engaged, R retreats to HQ during combat.

## Economy contract
Wood = construction and basic tools; scrap = equipment/repair/ammo; food = recruitment and trade (no hunger drain); gold = trade currency. Ammo is a manufactured consumable, not a fifth primary resource. Recruits are population capacity, not currency. Every stack is a nonnegative integer.
- Ledger owns spendable HQ/depot stocks. Cargo belongs to carrier until deposited. An item has exactly one owner. Moves debit and credit the same quantity; recipes are explicit sources/sinks with costs and yields.
- Storage and backpack each use one shared physical unit pool (wood/scrap/food), not independent caps per resource. Gold uses a separate capped treasury; ammo uses a separate finite ammo pool. No overflow deletion. Partial deposit credits min(cargo, remaining storage), cargo retains remainder.
- Transactions validate all costs, quantities, reserve floors and receiving capacity before applying any mutation. On failure state is unchanged; output overflow rejects production. No hidden grants except explicit initial/recovery rule recorded as such.
- Market buys/sells whole units only, bounded per offer; buy price exceeds sale price, no profitable immediate round-trip. No unlimited restock by repeatedly opening a screen; refresh tied to distinct gameplay milestones or finite opportunities, never waiting.
- Protected reserve is a floor against involuntary losses, not an extra stockpile; deliberate spending below a floor must not eliminate the guaranteed recovery path. Spending and auto-trade respect reserved quantities unless player explicitly authorizes a safe override.
- Recruit can have exactly one assignment; changing role preserves cargo and equipment. No passive food consumption, weapon wear, or idle losses.

## Capacity and investment
Backpack profiles trade cargo against combat capability; one active weapon, one backpack, one armor/accessory slot. Melee is ammo-free, ranged consumes one ammo per attack regardless of targets; reload moves rounds from reserve to magazine; empty weapon falls back to melee. Upgrade options share the same ledger and limited worker/building space. Every capacity expansion must have an opportunity cost, but no purchase countdown. Values in BALANCE.md/data/balance.json are provisional. Preview costs, effects, and overflow before committing.

## Combat and recovery invariants
- Only a deliberate opt-in to a risky encounter can expose settlement to permanent loss. A telegraph and escape route precede danger. Walkers are baseline; a heavier Brute is a later enemy option, not a P1 requirement.
- HQ is safe, cannot be destroyed; essential population, technology, core buildings and minimum recovery resources protected. Offline or protected observation never produces irreversible damage or deaths.
- One resolution transaction per encounter ID; capped gate damage, exposed-resource losses and casualties. Injured are unavailable, not dead; never reduce healthy essential workers below floor. Gate can reach 0 without deleting HQ. The approved starting cap is one recruit per opted-in encounter and two cumulative since last full recovery, subject to healthy floor and voluntary recovery lock. See BALANCE.md.
- Retreat resolves the encounter once; no follow-on destructive attack while recovering. Auto-retreat triggers at low health, with no player permadeath. Repairs/recovery instant once requirements met; cannot depend on a timer or random drop.
- At least two reliable post-loss routes: player can gather free nearby safe materials using protected basic tool; finite guaranteed recovery trade/contract or protected reserve enables a second path. No exploit by repeatedly retreating for grants; recovery support once per eligible loss and no resale arbitrage.
- Idle/auto-play safety is a rule in the simulation, not just UI. Speed changes cannot bypass thresholds.

## Construction: owner-approved C
Predefined rectangular territory sections form a 4-neighbor adjacency graph. Start with one owned section; buy an adjacent section only after its objective and resource cost are satisfied. Within owned cells, grid-snap free placement and quarter-turn rotation. Occupied, inaccessible, reserved, or unowned footprints reject without debit. HQ/exit cannot be blocked. Pathing checks preserve HQ-to-gate, depot and resource access; gate, depot and guard positions influence travel/coverage. Placement/expansion is atomic, instant, persists in saves, and has no construction timer. Demolition refunds cannot exceed purchase price; HQ cannot be demolished.

## Progression scope
P0: design, docs and test map only. P1: movement, gathering, inventory, deposit, directional melee and one infected archetype (three instances to demonstrate multi-target attacks). P2: ledger/workforce/trade. P3: upgrades, loadouts, placement and expansion. P4: optional threats and recovery. P5: autonomous policies, safe observation, time controls, saves. P6: polished first alpha, desktop and later mobile. Factories, electricity, vehicles, rivals, advanced tech, multiplayer, backend and monetization are excluded from first alpha. See ROADMAP.md for binding sequence.

## P1 implementation notes
The safe resource clusters are renewable in this isolated slice, with output constrained by physical swing cadence, reach, and backpack capacity. The opening deposit objective tracks actual transfers, not starting stock. P1 HQ stores only physical resources; gold and recruitment are intentionally deferred to P2. A cleared arena remains cleared until a new session; no combat rewards in P1. Exiting the arena disengages survivors, preserves their HP, and resets their positions; voluntary R/automatic stop-loss returns to the safe HQ pad and restores player HP. Focus loss disengages; no permanent settlement losses are implemented. These are local test-slice rules, not a change to the approved P4 permanent-loss design.

## P1.1 and P2 implementation
Owner approved all P1 review recommendations. Voluntary retreat is physical guided return, interruptible by movement. Emergency retreat remains instant; enemy HP persists and survivors return physically before new engagement. Stationary auto-melee faces nearest reachable target; moving preserves manual heading. HQ cache capacity 40, explicit confirmed disposal as last resort, reserve protected. P2 adds a shared physical ledger and separate capped gold, three idle recruits, physical fixed safe routes, exclusive assignments, finite one-time market offers, recruitment and one supply contract. Worker deposits are not personal objective credit. Guard stands at a defined safe position; combat defense P4. No passive hunger, timer or external dependencies. All stock mutations are transactional; failed trades preserve quantities and offers.

## P2m mobile interaction direction
Last Stronghold is a reference for portrait presentation, thumb control, automatic interaction and visual readability, not a source of assets or copied content. Android-first portrait. Floating lower-left joystick, explicit Engage enables auto attack only in the opted-in arena, optional manual button, safe return, compact status and HQ management tabs. No involuntary danger, no ads, no premium currency or wait gates. Existing desktop input retained except global left click (prevent touch/UI actions becoming accidental attacks). Device safe areas and readability to be validated on real phones.

## P3 implementation
Grid 3×3 sections, 8×8 two-metre cells each. Cardinal adjacent claim after deposit objective, assignment and depot or guard post. Workshop 2×2, depot 1×2 with quarter-turn, guard post 1×1. Reserve HQ, safe pad, resource access, existing buildings and arena; validate traversability before charging. Depot adds shared storage and accessible drop-off (no remote healing); worker routes select shorter reachable drop-off. Guard coverage preview and stations, actual defense P4. Personal tool and faction logistics share 10W+8S price and each reduces own work interval 25%; hauler 32 vs 20 cargo with 16% slower movement and 9 vs 18 reserve rounds; ranged 5.2m cone, 24 damage, 0.8s cadence, one round per swing regardless of targets, 6 magazine and auto-reload, empty falls back to melee. Armor 25% reduction. No hidden starter ammo; craft at workshop. Upgrades, equipment, and territory are session-persistent, durable saves P5. All numbers provisional.

## P3.1 safety refinement
Confirmed demolition refunds 50% (round down), requires stock plus refund to fit post-removal storage, frees cells, removes the collider, and triggers worker replan. HQ cannot be removed. Removed dropoffs cannot receive remote deposits; idle recruits return home. An HQ ammo locker stores up to 24 existing rounds, preserving carried limits and conservation. Workers use a separate arena-excluding grid; player can enter and leave the optional arena. Finite-gold exhaustion reproduced; no new economy mechanism until owner review (P3_REVIEW.md).

## P3.2 progression safeguards
Direct goal-specific recovery payments consume existing treasury plus one extra surplus wood per missing gold, never mint gold; only when gold is insufficient for a claim/recruit. New claims refresh finite offers by five up to initial cap. Workers stop gathering at target including in-flight cargo; safe observation remains rewarding without automatic danger. Regional benefits and named exclusive staffed guard posts, one depot per section/max four, one workshop, six guard posts. Practice is explicit after clear; one finite training reward only when NE claimed. Versioned local saves now precede P4; checksummed, staged validation, previous valid backup, restore paused, no offline accrual. Later P4 must save loss resolution transaction atomically before another encounter. Existing protected reserves and P4 risk limits retained.
