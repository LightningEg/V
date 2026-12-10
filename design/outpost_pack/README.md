# Project Outpost · Design Pack (2026-12-09)

Everything from the design and review work in one self-contained folder. Nothing here links to outside tools.

## Start here
1. **`OUTPOST_MASTER.md`** — the single source of truth.
   - **Part A** is the current design. Build from it, in the order of its build plan (Part A, section 7, steps 0a, 0b, …). Where anything else in this pack disagrees with Part A, **Part A wins**.
   - **Part A §0.1** lists every change made in the last review round.
   - **Part A §12** says what ships in each release (R1 "The Valley", R2 "Living Valley", R3 "Pioneers").
   - **Parts B–D** are the evidence (audit, deep dive, economy model), the status of every older work order, and the code state.
1b. **`DESIGN_V2.md`** — "Frontier & Trade" (owner brainstorm, 2026-12-10): trading post lists and carts, village types, growth and friendship, trained fighters and the Barracks, expeditions and the endless frontier, automatic jobs. **Built and tested.** Where it disagrees with Part A (fighters can fall, carts can be lost, staffing is automatic, 18 goods), **DESIGN_V2 wins**: the owner approved those changes.
2. **`mockups/index.html`** — the UI screens. Open in any browser; the bottom bar links between screens. Screenshots are in `mockups/png/`.
3. **`economy/Outpost_economy_model.xlsx`** — every production chain, people needed per town size, winter fuel, trade income and pacing. Yellow cells are inputs. The **Changes** tab lists each tuned number with its game-data key (build step 0f).

## Folders

| Folder | What's in it |
|---|---|
| `mockups/` | 9 screens as standalone HTML + PNG: minute 0, world view, People, Build, Trade, Route builder, Village stall, Goal card, Valley map |
| `economy/` | The economy model (Excel) |
| `reports/improvement_pack/` | The first game audit (`01_AUDIT.md`), its work orders WO-06…27 (`02_WORK_ORDERS.md`) and screenshot evidence |
| `reports/valley_polish/` | The Valley Blueprint (`12`), the deep dive (`14`), the PD-00…23 cards and bot evidence |
| `reports/art_handoff_README.md` | Notes from the art and animation handoff |
| `patches/improvement_pack/` | 0011 (economy soft-lock fix) and 0012 (readable HUD). **Already in the valley line** |
| `patches/repo_commits/` | Commits on top of `audit/valley-trade-integrity` (`5a3151a`): docs, PD-18 (longer year), PD-19 (shortage stops growth, tier stays). Apply with `git am` in order |
| `patches/PD-20_…_UNCOMMITTED_UNTESTED.patch` | Night cosmetic + lamp posts retired. Written but **not tested**; apply after the three commits and run the gate |
| `patches/art_handoff/` | Art and animation patches 0001–0005 and a git bundle |
| `art/` | Art batches (Batch 0, Batch 0 v2, batches 0006–0010) as delivered |

## Rules for the implementing AI
- The sim owns all changes; the UI reads snapshots and sends commands.
- Goods and coins are never created or lost silently.
- Calm rules C1–C7 (Part A §1.1): danger never enters your land, nothing expires, nobody dies.
- One build step = one commit. Never weaken a test; if a test encodes an old rule the owner changed, update it and say so.
- Save-format changes need a version bump, a migration and a test.
