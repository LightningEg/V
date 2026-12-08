# 13 · R1 execution plan (2026-12-08)

How the owner's design pack (`design/outpost_pack/`) becomes shippable work. The owner asked for the recommended plan, split into milestones and small tasks that Sonnet sessions can pick up one at a time.

- **What to build:** `design/outpost_pack/OUTPOST_MASTER.md` Part A (systems §4, UI §6, art §8).
- **What ships in R1 and in what order:** this file. Where this file and the master disagree on scope, this file wins (§2).
- **How to do one task:** [`tasks/README.md`](../tasks/README.md); progress board [`tasks/STATUS.md`](../tasks/STATUS.md).

## 1. Starting point (verified 2026-12-08)
- `audit/valley-trade-integrity` (`5a3151a`) is a fast-forward of `prototype/v0.1` (`a0a7048`); `prototype/v0.1` had no extra commits. This branch was started from `5a3151a`, so **build step 0a is done**: this is the valley line.
- The valley line already has:
  - the 6×6 fogged valley
  - three settlements with stalls and the valley coin
  - a Trading post with Hauler-run trade routes and a Trade tab
  - infected nests with guard groups (orders guard / follow / patrol / escort)
  - finite fields (`sim_fields.gd`)
  - a grid build mode with a ghost (`scripts/ui/build_mode.gd`)
  - patches 0011 and 0012 (economy soft-locks, readable HUD), and the art batches.
- **Not on this line yet:** PD-18 longer year, PD-19 shortage stops growth (`design/outpost_pack/patches/repo_commits/0002`, `0003`; both apply cleanly with `git am`) and PD-20 (the patch applies; never tested).
- **Still present, to be removed by tasks:** caravans, fishery, lamp posts, the population cap of 12, the six old roles (gatherer, transporter, operator, builder, fighter, generalist), station priority, the three hut kinds and Phase 1 legacy tabs.
- Godot 4.4.1 is not preinstalled in cloud sessions. `tasks/README.md` §3 has the install commands (the same ones CI uses).

## 2. Scope decisions (owner: "do what you think is best")
| Topic | Decision | Why |
|---|---|---|
| Population cap (0e) | **Remove it. No crowd LOD, no FPS work.** | Owner, 2026-12-08: "just remove the cap; if it lags I will tell you." |
| R1 size | **Trim R1** to the items below; the rest goes to R2 (`tasks/R2_BACKLOG.md`). | The pack's R1 contained four milestone-sized features on top of the core loop. Shipping a calm, readable core loop first is the R1 promise. |
| Move buildings (2k) | → R2 | Undo (I2) and planned builds (I1) cover most layout mistakes for less work. |
| Town map view (2l) | → R2 | The existing overview camera stays. Section cards (3i) carry the claim decision in R1. |
| Map-drawn trade routes (3d) | R1 gets **route cards** (stops, load/unload slots, sentence read-out) plus a **read-only route line** on the map. Tap-to-draw on the map → R2. | Same sim, a fraction of the UI work; the route model is built so map drawing only adds input. |
| Generated 10×10 valley (4a) | → R2. R1 keeps the authored 6×6 valley, with **the seed shown in the menu** and seeded finds and crew. | Generation multiplies content and tests. The seed plumbing goes in now. |
| Guard roles and kits (6c2) | R1: **Guards as a count**, every Guard a Fighter, orders Home and Follow me. Roles (Tank / Medic / Carrier), kits and ammo → R2 with Drifters. | R1 has no moving enemies. Clearing only needs strength from people. |
| Hub flow rule (4.6 / 3i) | R1: **nearest hub** (each building drops off at and picks up from its nearest storage). The 2-day local-need balancing → R2. | It is the riskiest logistics change; nearest-hub alone makes far warehouses useful. |
| Hero | R1: the hero gathers **only on tap** (part of 6d). Explorer gear → R2. | The audit found the hero carrying 54–79% of all goods; the delegation promise needs this. |
| Proposals pulled into R1 | **I1** planned builds, **I2** undo placement, **I7** "Why?" chain, **I8** pause is planning, **I11** no-spoilage rule (doc), **I21** autosave at dawn and on close. | All [P1], cheap or core to "plan, then watch". |
| Proposals left out | All others in master §10 stay proposals. I4 is in R2; I13 and I23 were declined. | — |
| Docs | The master file supersedes `logs/12_VALLEY_BLUEPRINT.md`, `logs/10`, `logs/11` and older design docs where they disagree. Task M0-06 brings `logs/01` and `logs/02` in line. | One source of truth. |

**Unchanged hard rules** (AGENTS.md and master §1.1 C1–C7):
- conservation and atomic transactions
- physical carrying
- no offline accrual or loss
- local saves with recovery
- danger never enters owned land
- nothing expires; nobody dies.

## 3. Milestones
Each milestone ends in a **PR into `prototype/v0.1`** (opened only when the owner asks) with the full gate green and a changelog entry.

| # | Milestone | Master steps | Ends when |
|---|---|---|---|
| **M0** | Foundation | 0b, 0c, 0d, 0e (cap only), 0f, fishery removal, docs alignment | Gate green; bot before/after retune recorded in `logs/09_BOT_BASELINE.md` |
| **M1** | People and gathering | 1a–1i, People sheet | Scripted 30-min run using only job counts and Camp placements reaches Settlers |
| **M2** | UI shell | 2a–2g, 2i (Numbers + Storage), 2j, 2m, clean UI rules 6.14 | Visual smoke at 540×960 shows the 4-row HUD, bottom bar of 5, sheets; legacy tabs gone on Relaxed |
| **M3** | Build and plan | 2h, I1, I2, I8 | Place → ghost with "Round trip N s ●"; planned builds wait for goods; undo refunds |
| **M4** | Valley and trade | 3a–3i (with the §2 trims) | A Trader runs a route the player set up; nests never act on Relaxed; caravans gone |
| **M5** | Long game | 6a (10 templates), 6b, 6c, 6c2-lite, hero tap-gather, 6f, 6g, I7, I21 | Bot: Settlers 15–25 min, a route by 40 min, Engineers 60–100 min |
| **M6** | R1 hardening | Seed in menu, 4c, 4e, 8b, soak, phone-test kit | Master §12.1 "R1 is done" 1–4 checked headless; 1 and 5 handed to the owner's phone test |

Dependencies: M0 → M1 → M2. M3 needs M2-02 (sheet container). M4 needs M1-01 (job model, for Traders). M5 needs M1 and M4. M6 comes last. Inside a milestone, follow the card order unless a card says it can run in parallel.

## 4. What counts as evidence
- **Headless/desktop evidence:** the CI gate, `tests/run_gate.sh`, the visual smoke at 540×960 and the reference bot. Sonnet sessions can produce this.
- **Device evidence** (FPS, heat, touch feel, a new player's pacing): only the owner's phone. Never claimed by a session.
- **The bot is the pacing instrument.** Any balance change records before/after numbers (Settlers min, Engineers min, hero carry %, idle %) in `logs/09_BOT_BASELINE.md`.
