# Outpost • A valley you can make your own

**Design review and proposed roadmap for V** | Working copy of `3937a51` including the starter building, Warehouse, interaction and camera changes. This proposal leaves the live rules and approved milestones in place.

## 1. The decision

Make Outpost a **hands-on building sandbox where the village learns to do your work**. Let the player make a useful thing anywhere sensible, change their mind cheaply, and watch real people use what they made. The best moment would be coming home from a walk and discovering that the shortcut you laid has become the busiest street in town.

The most valuable lesson from Minecraft is that a player can have an idea, test it in the world, keep the result and use it in another idea. That works in a small handcrafted valley. Outpost has an unusual advantage here. A path can change where people walk. A Warehouse can change who carries wood and how far. A player can do a shift at a sawmill, then hand the same machine to a villager. Put these consequences where the player can see and control them.

**First milestone** — On the same seed, a solo builder, a foreman and a wanderer should have visibly different places after 15 minutes. Each should be able to point to something they designed, explain one consequence, and say what they want to try next without reading the goal row.

I would keep the low-poly perspective, portrait controls, calm default, finite goods and real travel. Defer voxel terrain, infinite walkable generation, multiplayer, extra combat families and another production tier. They each introduce large costs before we know if building one street is fun. If digging and vertical construction are the primary fantasy, prototype a separate small height-grid scene before making any world-format commitments.

## 2. What the current build actually lets me do

I inspected the gameplay scripts, content, design history and portrait captures. I also ran a temporary Godot 4.4.1 headless probe against the main scene. This was a controlled model experiment with injected resources and positions. It measures rules, not how a phone feels in someone's hand.

### The opening still feels prescribed

Fresh town, three unassigned recruits. The HUD shows 2 spendable wood and 2 scrap. The reserve protects the rest. Counting ordinary unrotated previews at all 64 starting-section anchors with current actor positions gave the following results. Counts are alternatives, not simultaneous capacity.

| Choice | Valid anchors | Cost | Additional spendable goods needed |
|---|---:|---|---|
| Well | 26 | 6 wood, 4 scrap | 4 wood, 2 scrap |
| Camp | 16 | 8 wood | 6 wood |
| Shelter | 16 | 10 wood | 8 wood |
| Warehouse | 16 | 12 wood, 6 scrap | 10 wood, 4 scrap |
| Sawmill | 5 | 12 wood, 8 scrap | 10 wood, 6 scrap |
| Kiln | 5 | 10 wood, 10 scrap | 8 wood, 8 scrap |
| Trading post | 5 | 14 wood, 8 scrap | 12 wood, 6 scrap |
| Workshop | 5 | 14 wood, 10 scrap | 12 wood, 8 scrap |
| House | 5 | 4 wood, 8 planks | 2 wood, 8 planks |

All nine can find space. **Zero of nine can begin construction from initial stock.** That's reasonable for a gathering game if the first handful of wood gets you something of your own. Today, the dominant instruction is still to deliver 12 wood and 8 scrap. The entire 20-unit starter pack fits that quota exactly, while wood and scrap are in different directions. A player may follow the quota without learning that a smaller load would fund their chosen build.

There is also a second gate. I queued a Sawmill, added 24 wood and 12 scrap, then invoked the normal plan-start check. It was funded, with one plan and zero sites. `SimWorld._start_planned_build` requires a healthy requested Maker. Automatic staffing may satisfy it later. A player determined to work alone cannot explicitly start the plan through that check. Only the queue head is tried. A House plan waiting for planks could sit ahead of the Sawmill intended to make them.

Even after construction, land claims check opening deliveries, assignment and Warehouse. The Warehouse cap is gone. Workshop and Armoury still have settlement caps of one. Buildings must fit within a single section even if both sides are owned. These are separate restrictions with different costs. Removing every check together would break worker access and special-building assumptions.

### Three defects and two risks to establish before adding features

| Finding | Evidence and reproduction | Required result |
|---|---|---|
| Station cargo can disappear into construction | With a Sawmill and spare stock, use Take for stations at HQ. In the probe it took 10 wood. Enter Shelter site reach and run the handover. Cargo became 0, the station earmark stayed 10. Add 2 fresh wood. Deposit counted 0. | Keep promised inputs for the station until explicit diversion or return. After every transfer, earmarked units ≤ held units. Fresh wood stays depositable. Test house needs, trading and save/reload too. |
| One hero contributes at two sites | Place Shelter sites at cells (8,10) and (8,14). With recruits unassigned and the hero at (−7, 0.8, 3), summing builders gave 3.0 instead of one 1.5 contribution. This checks work eligibility, not completed production. | One chosen work target per tick, shared by the prompt, transfers, building and operation. A walk through a site cannot count as a second job. |
| A funded plan depends on staffing | Reproduce as above. Compare with placing an already affordable building directly. | A Build myself action starts a valid funded plan. A blocked head says why and offers Start this one on another eligible plan. Respect agreed priority for automatic work. |
| Cargo intent may change on reload | Source review found hero_fetch on SimWorld, absent from the session save and state digest. | Round-trip a loaded pack mid-trip. Restore valid intent or explicitly release it with a clear message. Include in determinism coverage. |
| Save compatibility needs a fixture | SessionSave documents schema 31, but the legacy allowlist ends at 30 and current version is 33. Both read and validation check it. Schema 32 was unused. | Establish whether a real v31 save shipped. If yes, test an authentic fixture through migration and backup recovery. Avoid blindly accepting unknown versions. |

The first two reproduce with the same adjacent sites. They explain why enlarging a proximity radius alone can make interaction less predictable in dense towns. The earlier Warehouse test proves a rear-side deposit and solo mill operation in isolation. Keep it and add the crowded case.

## 3. Build one exceptionally good street

**The playable example** — I see a stand of trees. I lay out a timber yard. I cut a tree, use the timber myself, and mark the edge of a path. At the mill I see a log enter and a board appear. I ask one recruit to take over. Their long walk gives me a reason to add a Warehouse. The next load goes there. I pave the busiest stretch and see the delivery time change. I name the yard. Tomorrow I might extend the street toward a village or turn it into a market square.

Every step should work without a compulsory tutorial sequence. The numbers below are prototype targets, not measured pacing.

| Time | What the player sees or does | What the game must prove |
|---|---|---|
| 0–30 seconds | Pan or walk, see trees and salvage, select a cheap marker or a full building. | One visible edit without a menu tour. Existing spendable stock pays for it. |
| 30–90 seconds | Place a stake, split-rail fence or sign, rotate it, move it. Pin a larger project if desired. | A mistake is reversible. A pin shows the actual deficit and where to get it. |
| 2–5 minutes | Build a small facility, gather and hand over inputs, or let recruits do it. | No mandatory job assignment. The first finished item visibly goes somewhere. |
| 5–10 minutes | Watch a carrier, move a planned store, or head out to a landmark. | Money, population and combat are optional motivations for this trip. |
| 10–15 minutes | Lay a street, automate a batch or bring home a distinctive find. | A second player can recognize what this settlement is for. |
| Next session | Return to the same project, with no offline penalty. | Show the last pin, placed edits and actual unresolved need. Let the player dismiss it. |

### A. Put authorship before the checklist

- Keep Build and People accessible. Replace the compulsory-looking delivery line with a collapsible **What do you want to make?** prompt. Offer Build, Explore and Let people help as shortcuts, with free movement immediately available. These are shortcuts that can be mixed at any time.
- A Sawmill pin on a fresh save should read **Need 10 wood and 6 scrap**. Tap wood to highlight nearby trees. Show carried, stored, reserved and missing on expansion. Recompute as recruits deposit or another site reserves goods. Count each unit exactly once.
- Retain the useful auto-skip teaching logic. Give the player Skip and Show tips again. Make Ambitions accessible independently of tutorial completion. Existing cards already support swapping without expiry. Never replace a player's chosen pin with a tier reminder.
- For the sandbox rules, remove the historic delivery and job flags from claims. Prototype an adjacent surveyed first claim paid with surplus goods, with a Warehouse recommended for travel efficiency. Keep fog, voluntary danger, safe routes and later territorial cost visible. Update claim validation, pending savings, autopolicies and card copy together. Compare against the current rules before changing defaults.
- Keep paid buildings meaningful. Give the first placeable an actual cost of 1 wood, allow free repositioning of unbuilt plans, and reserve funds only when construction starts. Test the existing initial stock first. A blanket stock increase could hide the interaction problems.

### B. Make one pair of hands reliable

Use one shared interaction decision in simulation and UI. Walking shows a target outline. Stopping keeps easy automatic gathering and machine work for a single unambiguous target. Tapping an object fixes the target while in reach. When two jobs overlap, show one action and a small switch control with names. Keep the target stable across small movements. Release it on leaving range, removal or combat. At equal distance use a stable ID. A full machine should explain the blockage and allow switching to the tree behind it.

Show **Take 2 wood for Sawmill**, **Return materials**, **Make 1 plank**, **Give to a Maker** and **Collect** only when relevant. Use the same perimeter for guidance, prompts and validation. An explicit target takes precedence over automatic delivery. Keep HQ healing passive. A player walking through a building should keep their cargo. Allow a voluntary auto-deliver preference for players who like the current convenience.

The Sawmill takes 2 wood and 24 seconds of base work for 1 plank. Eight planks for a House represent **192 operator-seconds** at one operator before carrying, upgrades or speed changes. A single paved tile takes 2 planks and 1 scrap. A six-tile lane therefore costs 12 planks, 6 scrap and **288 operator-seconds** of milling alone. A decorative avenue competes directly with housing. Let players draw dirt paths cheaply, with paid paving as an upgrade. For hands-on play, test active short work strokes versus a one-tap batch with progress and seamless handoff. Never force repeated tapping or make the player stand idle for the entire lane.

### C. Give builders a small, reusable kit

| Piece | Player choice | Simulation contract |
|---|---|---|
| Dirt trail | Drag, preview, trim, confirm. Connect a door to a destination. | Start as a visual guide. Show clearly whether a segment affects speed. Keep existing natural wear. |
| Paving | Paint only selected high-traffic stretches. | Quote per-cell and total cost before confirmation. Deduplicate cells. Stage jobs within save limits. A failed stroke leaves no partial reservations. |
| Fence, short wall, gate | Frame a yard, garden or square. Auto-join corners. | Start with decorative low borders, passable like buildings for the hero. Add worker-blocking pieces only after route previews and safe removal exist. |
| Sign, dye, roof trim, banner | Name places and visually group workshops. | Cosmetic metadata, no per-frame jobs. Text and shaped icons support players who cannot distinguish colors. |
| Tree and garden plot | Choose what stays green and where future resources grow. | Respect existing fixed trees, node occupancy, regrowth, ownership and worker access. Preserve finite input costs. |
| Floor, post, wall, roof | Later, assemble a custom open-sided workshop around a functional station. | Keep the station as the production authority. Test camera occlusion and touch selection before adding height or interiors. |

Build mode should remember the last piece, support repeat placement, rotation, a lifted preview above the thumb, and undo for uncommitted changes. Make a visible design layer for plans. For built structures, start with empty decorative items, then empty stations. Existing demolition recovers a fraction of cost and checks capacity. A stocked Warehouse move touches holder IDs, inventory, en-route jobs and reservations. Defer it until a physical packing and delivery process can preserve all of those. Never turn undo into free duplication.

### D. Turn automation into something players can design

The current path system already rewards 40 and 160 visits with 10% and 20% speed bonuses. Paving gives 30%. Workers can prefer roads. Hub ranking estimates travel using unweighted grid steps, so a longer paved road can win the actual trip while losing the estimate. Confirm with two competing Warehouses and a timed delivery before changing the algorithm.

1. Tap a building to show the last real trip, its source, destination, cargo and time. Tap a worker to follow them. Distinguish walking, waiting, blocked and deliberately idle.
2. Preview a Warehouse with the routes it could shorten. Use measured times where available and clearly label estimates. Refresh hub data on navigation or relevant road changes. Benchmark before adding weighted distance fields.
3. Add **Keep 6 wood here** and **Supply this mill first** as optional local preferences. Explain fallback if the store fills. Preserve the town reserve and the ability of households to get supplies. A preference must not allocate the same stock twice.
4. Later, expose simple rules such as **When planks fall below 4, make up to 8**. Reuse stock targets and the job board. Show the active rule, its last result and a stop button. Avoid programming screens until two connected stations are easy to understand.

A town with all targets met should be allowed to rest. The historical bot missed an idle threshold in four of six runs. Separate satisfied idleness from time spent with an actionable unmet need and no progress. Only the second is a clear failure.

## 4. Give the world reasons to leave home and come back

### Exploration and landscape

The walkable valley has 36 sections of 16 m each, with nine home sections revealed. At the configured 5 m/s, crossing its 96 m width in a straight unobstructed line takes about 19 seconds. The separate seeded frontier has a configured ring limit of 10 and expedition and holding logic. A bigger map would spread the existing decisions farther apart. **Make the first 96 metres memorable.**

- Give each direction a silhouette and a sound. From home, frame a broken windmill above the tree line, a leaning pylon beyond the scrap, and a band of bright planting beds near farmland. One landmark should be legible from the starting camera. Fade unowned boundaries outside Build and Map.
- Prototype three discoveries with persistent consequences. Repair a collapsed footbridge to shorten a worker route. Restore an orchard to choose a planting pattern. Salvage a dye recipe at a derelict mill and use it to mark a neighborhood. Offer a genuine choice at one location, such as preserving a ruin as a plaza or using its footprint for industry. Preview the consequences and provide a recovery path.
- Give the map user pins, names and a return trail. A trip should leave evidence even when the pack is full. Make the distinction between walkable valley and dispatch-only frontier explicit wherever those systems are exposed.
- Keep resource regions learnable. Once local play works, vary landmark combinations, route obstacles and village specialties by seed. Preserve reliable access to starter wood, food and scrap. Save the generation version and edits so a patch cannot move an old town's landscape.
- Test one bounded terrain change, such as filling a shallow ditch with a small bridge. If players repeatedly ask to reshape the land after that, evaluate shallow elevation and retaining walls. Vertical stacking needs new camera, touch picking, navigation, construction and save work.

### Crafting, settlement identity and progression

Use a few materials for many purposes. Wood becomes shelter, fences, planks and fuel. Planks become houses, bridges, paving or market stalls. Cloth becomes awnings, banners or clothing. Bricks become a workshop façade, a chimney or a public square. Add recipes that change the visible world before adding new currencies. The existing recipe data already has the beginnings of these choices.

Offer two eventual save types, with separate worlds and explicit labels. **Living Valley** would keep the economy, hands-on gathering, trade, delegation and optional danger. **Creative** would provide a separate building palette with immediate placement, free cosmetic materials, undo and controllable time. Start by prototyping the palette in an isolated test world. Keep creative saves separate from normal inventories, achievements and benchmarks. No new mode selection should delay first play.

| Player ambition | Early proof | Longer project | Reward |
|---|---|---|---|
| Builder | Make a recognizable yard | Turn scattered houses into distinct districts | New silhouettes, signs and roof finishes |
| Engineer | Shorten a delivery | Run a mill, kiln and Workshop from two hubs | Route history and reusable layouts |
| Explorer | Mark a landmark and return | Reconnect abandoned sites | New building techniques, seeds and stories |
| Merchant | Complete a stall exchange | Supply a village from a custom trade quarter | Distinctive village materials and visitors |
| Caretaker | Stock one household | Make a garden village that thrives through winter | Livelier public spaces and seasonal details |

Tier growth should unlock more ways to solve a problem. Keep optional village trade and local industry as useful alternatives. Show both buying tools and producing them when a House needs them. Ensure solo players can obtain basic construction pieces without population tiers. Verify every displayed recipe against actual unlock and blueprint checks. For example, tiers.json lists Well under Settlers while a fresh Well preview is valid. Generate the guide and cards from the same availability query.

Historical Stage 3 bot results reached Settlers at a 10.9-minute median and Engineers around 44–48 minutes with trade. Those were earlier builds and scripted goals. Do not add waiting just to stretch the old windows. Track how often people choose to postpone advancement for a personal project, and whether they can resume without confusion.

### People, seasons, trade and danger

- Give recruits persistent names, a visible carried item, a workplace and one line of recent activity. Let a player remember who built the first house. Use existing task events to populate the line. Avoid a new social simulation until people care about individual workers.
- Give each neighbor an immediately recognizable stall, one specialty and one design reward. A merchant should see expected price, travel time, return cargo and local stock impact together. Retain actual carriers, no remote stock transfers.
- Use seasons for visual variety and opportunities. Blooming orchards, a market gathering, autumn colors and winter tracks can change what players build. Show actual winter supply changes in advance. At 120 seconds per day, repeated popups can interrupt a building session quickly. Keep autosaving independent of dismissible news.
- Keep combat opt-in. A dangerous route can offer a shortcut or an unusual finish. Supply a peaceful route to core materials. Explain stakes, withdrawal and recovery before commitment. Skip combat expansion until the basic settlement is rewarding without it.
- Long-term projects should visibly transform the valley in stages. A repaired viaduct, a trading hall with individually supplied stalls, or a garden trail can use existing materials and logistics. Let players choose the site, style and order. After completion, the project should stay useful.

## 5. Make the game readable and satisfying on a phone

These observations come from existing 540 × 960 desktop captures. The startup and minute-20 images show different game states. Confirm on a device before locking visual changes.

| Capture | What I see | Proposed change and check |
|---|---|---|
| HQ | The large pale building dominates the upper field. The hero, supply props and three recruits overlap near the center. The delivery quota is more prominent than any invitation to create. | Retain the new 14.5 m camera baseline. Spread starting recruits into distinct activities. Outline the hero through roofs and fade occluding geometry. Verify you can pick out the hero immediately while crossing HQ. |
| Build | A readable category strip and useful building illustrations. The lower sheet covers the hero. Costs alone give little help choosing a project. | Add an affordable or missing amount to each card. Collapse to a thin placement tray after selection. Show the footprint, worker entrance, access and exact invalid cells in the world. |
| Minute 20 | At night the backpack text and ground are hard to read. Notifications and the goal compete with the field. | Raise ambient fill on actors, roads and usable props. Use text with tested contrast. Combine repeated alerts. Show one tracked project or a compact context action. Test in broad daylight and with sound off. |
| Map | The boundary is clearer than the character of the land. The legend and field compete for space. | Name known places at useful zoom levels. Show player pins first, then toggle ownership or logistics. Test the return from a pan without losing the chosen site. |

**Feel.** Give chopping an anticipation, contact and visible chip. A loaded worker should carry a recognizable bundle. A sawmill should pull a log through and stack a board on the output side. Show a small movement on the receiving Warehouse shelf. Reuse simulation events so animation never changes quantities. At high speed, batch effects per destination.

**Sound.** The current feedback player synthesizes short tones. Add original or licensed wood, saw, cloth and stone sounds. Use distance attenuation and per-source cooldowns. Distinguish a completed board from a blocked output. Reduce repetitive activity at fast-forward. Provide separate effect and ambience levels, optional haptics and equivalent visual cues.

**Touch and accessibility.** Keep the primary action in the lower reachable area and outside joystick capture. Support a mirrored layout, adjustable UI scale, high-contrast selection, reduced camera motion and an alternative to hold or drag. Test 48 dp targets using device density. Use a lifted ghost, tap-to-place alternative and cancel path for road strokes. Maintain pinch zoom without accidental purchases. Keep the camera steady during repeated builds.

## 6. Engineering plan and sequencing

| Order | Deliverable and main source files | Exit condition |
|---|---|---|
| 0 • Fix trust | `sim_hero_work.gd`, `sim_world.gd`, `sim_commands.gd`, `session_save.gd`. Centralize target selection, transfer intent and funded plan start. | Adjacent-site and mixed-cargo regressions pass. Solo start works without a Maker. Save/load reproduces the same next action. |
| 1 • Freedom in the first minute | `ui_teaching.gd`, `slice_hud.gd`, `strategy_panel.gd`, `settlement.gd`. Optional tips, pinned deficit, cheap marker, editable plans. Prototype claim changes separately. | A new player makes an edit and can begin a self-chosen project without performing the quota. A guided player can still follow tips. |
| 2 • One street | `build_mode.gd`, `sim_placement.gd`, `sim_paths.gd`, `sim_hubs.gd`, `sim_job_board.gd`. Draw a path, inspect a carrier, compare delivery times, hand off a batch. | Same-seed before/after trial demonstrates a route change and correct goods conservation. Players can say why the route changed. |
| 3 • Personal style | Add data-driven cosmetic definitions and a versioned edit layer. Use existing scenery instancing patterns. | Three testers produce three recognizable yards. Hundreds of pieces survive reload without one active physics body per decoration. |
| 4 • Meaningful exploration | `valley.gd`, `sim_fields.gd`, `map_layer.gd`, `sim_ambitions.gd`. Build three landmark interactions, pins and one persistent shortcut. | A peaceful trip changes a later building decision. Old worlds retain their routes and nodes. |
| 5 • Sustained projects | `sim_neighbors.gd`, housing, routes, stock targets and facts. Introduce local preferences, reusable designs, staged public works and optionally Creative saves. | Two distinct 60-minute play styles remain viable. An existing settlement can ignore all new prompts. |

**Keep the first release candidate to rows 0–2.** Build one cheap marker and one street before commissioning a full kit. If only one change fits, fix cargo and work targeting. If the street is comprehensible but players still want to sculpt individual buildings, bring the modular kit ahead of new landmarks.

### Code and data safeguards

- The largest integration file, `scripts/world/bootstrap_world.gd`, is about 3,000 lines. Extract the interaction presenter when touching it. Keep the decision in simulation, UI rendering in one presenter and mutations behind commands. Avoid a general rewrite.
- Define a read-only project quote with cost, locally reachable stock, total spendable stock, in-transit units, blockers and valid actions. Use it in cards, plan rows and confirmations. Revalidate at commit time. A helpful preview must never reserve or spend twice.
- Model painted paths as an ordered set of cells. Validate ownership, existing plans, route access, price and save bounds before commit. A plan waiting on a slot must preserve its cells. Check cancellation mid-delivery, packed stores and worker rerouting. Separate decorative edits from economic sites.
- Use persistent object IDs before moving loaded buildings. Current cell-based identity makes relocation risky. For an initial release keep loaded stores fixed, explain why and allow the player to empty them. Test capacity, partial unloading, rollbacks and in-flight destinations.
- Write migration fixtures for v33 and relevant older versions before adding edit records. Test corrupt saves, backup restoration, pause on resume, no offline progress and deterministic play at 1× and 16×. Never serialize visual caches as simulation truth.
- Profile target selection as the town grows. The current gather query filters live nodes and nearby work scans sites and stations. Only add a cell index after profiling. Instance repeated visuals by material and area, and invalidate route caches on relevant changes. Measure save size and worst-frame stalls as well as average tick time.
- Refresh the player-facing README when rules ship. Its opening advice still mentions a guard post and gold. Keep player instructions, live guide and design references aligned.

## 7. How to decide whether it is better

Run matched seeds on the current build and the prototype. For a first qualitative pass use five new players per version, with an Android phone, no coaching and the same neutral prompt, **Make a place you would like to return to.** Observe for 15 minutes. Ask what they intended, what changed, who owns the next task, and what they want to do tomorrow. Repeat with returning players and one longer session. These are proposed release checks, not statistical claims.

| Question | Provisional success signal |
|---|---|
| Do I have agency? | At least 4 of 5 make a persistent edit in 90 seconds. At least three distinct first projects across five sessions. |
| Do I understand the rules? | 4 of 5 explain why a chosen build is waiting and resolve it without coaching. |
| Can I do it myself? | A solo run goes from raw wood to a collected plank and a built object with no assigned recruit. Zero accidental transfers during ten crowded walk-throughs. |
| Does delegation matter? | A player hands off the mill, leaves, and finds a real output or an accurate reason for stoppage. No overlapping work credit. |
| Does layout matter? | A controlled 10-trip sample on identical stock and staffing shows the expected travel-time direction. Report travel and idle time separately. |
| Is it personal? | With HUD hidden, another person can distinguish at least three towns. Four players can name a next project that the HUD never assigned. |
| Does the world survive? | Reload during a transfer, road stroke confirmation, construction, output blockage and return trip. No lost, duplicated or silently reassigned goods. |
| Does it hold up on Android? | Target sustained 30 fps on the chosen low-end phone through a 20-minute dense-town run. Record frame-time percentiles, heat, memory, battery use and touch errors. Retain the existing simulation benchmark separately. |

Use local test traces with player consent for time to first edit, undo, failed interactions, transfer destination, active project and blocked duration. Pair counts with observation. A player who spends ten minutes rearranging a garden by choice is succeeding. One who spends ten minutes hunting for a hidden button is stuck.

### Evidence map

- Opening, claims, placement, queues and refunds — `scripts/systems/settlement.gd`, `scripts/sim/sim_world.gd`, `data/balance.json`, `data/buildings.json`.
- Work and cargo — `scripts/sim/sim_hero_work.gd`, `sim_site.gd`, `sim_station.gd`, `scripts/core/slice_inventory.gd`, `tests/play_flow_tests.gd`.
- Travel, resources and world bounds — `scripts/core/valley.gd`, `scripts/sim/sim_fields.gd`, `sim_frontier.gd`, `sim_hubs.gd`, `sim_paths.gd`.
- Progression and presentation — `data/recipes.json`, `data/tiers.json`, `scripts/ui/ui_teaching.gd`, `strategy_panel.gd`, `slice_sound.gd`, `scripts/sim/sim_ambitions.gd` and the existing portrait captures.
- Earlier test results — Stage 3 entry in `logs/CHANGELOG.md` and `logs/14_AUDIT_AND_GAMEPLAN.md`. Earlier audit findings are historical. This review did not rerun the long bot suites, playtest with humans or test physical Android hardware.
