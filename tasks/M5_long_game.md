# M5 · The long game to Engineers

This milestone covers:
- growth, ambitions and nest clearing
- the dawn card
- the "Why?" chain
- autosave
- a bot that reaches Engineers.

Sources: master §7 Section 6, §4.3, §4.10, §4.10a, §4.13, and proposals I7 and I21. Trims are in `logs/13` §2: Guards are a count of Fighters, with orders Home and Follow me only.

Mockup: `Goal.png`.

---

### M5-01 · Ambitions board (10 templates)
Size M · Depends on: M2-03 · Master: 6a, §4.13, U30 · Save change: **yes**

**Do:**
- Use these 10 templates from master §4.13: **#1, 3, 4, 5, 6, 7, 8, 9, 10, 17**. The other 10 come in R2.
- Three cards are open at a time.
- Any card can be swapped at any time. Cards never expire.
- Rewards are coins or friendship only.
- The goal card (▸ on the goal row) shows the tier checklist (U11) and the 3 ambition cards (U10).
- The board appears once the goal row reaches the first tier step (§3.1).

**Acceptance:**
- Each template completes from a fixture.
- A swap replaces the card.
- A reward is granted exactly once.
- Save/load keeps the board.

---

### M5-02 · Growth: 1 a day (2 at Engineers), from three sources
Size M · Depends on: M0-03, M4-07 · Master: 6b, §4.3 · Save change: **yes**

**Do:**
- Arrivals share one daily limit: 1 per day, or 2 once the town has Engineers.
- Sources:

| Source | Condition |
|---|---|
| Wanderer | A free bed in a supplied house + 1 food |
| Village migrant | Friendly or above with that village. Every 4 days at Friendly, every 2 at Trusted. Walks in from that village's side; the toast names the village. |
| Rescue | Comes from finds (M6-03). Follows the hero home and waits at HQ if there is no bed. |

- Arrivals walk in; there is no spawning at HQ.

**Acceptance:**
- The daily limit is respected.
- A migrant arrives only at Friendly or above.
- No arrival happens without a bed, except a rescue waiting at HQ.

---

### M5-03 · Nest card and clearing by preparation
Size L, split into a and b · Depends on: M4-01, M5-04 · Master: 6c, §4.10 · Save change: **yes** (nest damage persists)

**M5-03a (sim):**
- Strength:
  - nest = 2 per living infected
  - hero = best weapon (crowbar 2, machete 3, rifle 3 needs ammo, fire axe 4)
  - each Guard Fighter = 3.
- Result, decided when the group arrives:

| Group strength | Result |
|---|---|
| ≥ 1.25 × nest | Cleared, nobody hurt |
| ≥ nest | Cleared, 1 hurt per 2 squad members (rounded up) |
| < nest | The nest permanently loses points equal to the group's strength; everyone walks home; 1 hurt per 2 squad members |

- Medicine reduces injuries only through Medics, which are R2. In R1, medicine does nothing in clearings.
- Retreat at any time: everyone comes home and damage dealt so far stays.
- Injured people limp home and heal after one night in a bed. Nobody dies.
- The fight animation plays itself.
- Reward: the section becomes claimable, the short road opens, 10 scrap, and +50 friendship with the nearest village. No fragment in R1.

**M5-03b (card):**
- Living count.
- What clearing opens, including the measured road saving ("112 s → 71 s per trip").
- Strength words: small ≤ 5, medium 6–10, large 11+. Shown with numbers for both sides.
- A Guards stepper and a one-line predicted result.
- [Lead a clearing], which is also the context button near a nest, and [Retreat].

**Acceptance:**
- Each of the three outcomes is reproduced in a fixture.
- Damage persists across save/load.
- Nobody dies.
- Conservation holds for the reward.
- The predicted line matches the sim result.

---

### M5-04 · Guards (count) with orders Home and Follow me
Size M · Depends on: M1-01 · Master: 6c2 (trimmed), §4.10a · Save change: **yes** (if group data changes)

**Where:** `scripts/sim/sim_groups.gd` (orders guard/follow/patrol/escort) and `scripts/ui/groups_panel.gd`.

**Do:**
- Guards are a job count (M1-02).
- On Relaxed R1 there are two orders:
  - **Home:** Guards help gather until called.
  - **Follow me:** Guards follow the hero, up to 6.
- Keep the patrol and escort code paths. Hide them on Relaxed and leave them for R2.
- A squad list goes on the hero sheet.
- Migration: existing groups map to Home or Follow.

**Acceptance:**
- Follow keeps up to 6 Guards with the hero.
- Guards on Home gather.
- Standard keeps patrol and escort (existing tests stay green).

---

### M5-05 · The hero gathers only on tap
> **Superseded by the owner (2026-12-17, logs/14 §6):** the hero keeps automatic gathering. What goes instead: the buttons that pilot the hero to a place, and the automatic deposit, which becomes a Deposit button (Stage 1).

Size S · Depends on: M1-13 · Master: §0.1 (auto-gather toggle removed), 6d (part) · Save change: no

**Where:** `scripts/sim/sim_hero_work.gd`, the stationary auto-gather near nodes.

**Do:**
- Remove the hero's automatic gathering while standing.
- Gathering happens through a tap on a node or the context button.
- The opening deposit of 12 wood and 8 scrap stays manual.
- Record hero carry % before and after in `logs/09_BOT_BASELINE.md`.

**Acceptance:**
- Standing near trees without tapping gathers nothing.
- A tap gathers.
- The bot still reaches Settlers. If it doesn't, record it and add a question to `STATUS.md`.

---

### M5-06 · Dawn card and season warnings
Size S · Depends on: M2-04 · Master: 6f, U31 · Save change: no

**Do:**
- At each dawn, show a one-line card at the top summarising yesterday ("Yesterday: +2 people, 34 planks made, 1 trip to Greenrow +18 coins"). It auto-hides after 6 s. A tap opens details.
- It can be turned off in Settings.
- Season warning toast two days before winter: "Winter in 2 days · fuel for N days".

**Acceptance:**
- The summary numbers match the sim counters.
- The warning fires once per year, on the right day.

---

### M5-07 · "Why?" on any waiting icon (I7)
Size M · Depends on: M1-09, M2-06 · Master: §10 I7 · Save change: no

**Do:**
- Tapping a waiting icon on a station, house or job row shows the cause chain, e.g. "Kiln waiting → no wood → wood trip 22 s → forest thin".
- It also lists the levers: claim a forest, build a Camp, more Gatherers.
- Facts only, no auto-fix.
- Build the chain from existing reasons, cover days and trip times. At most 4 links.

**Acceptance:**
- Fixtures for "no input", "storage full" and "no Maker" each produce the right first two links and at least one lever.

---

### M5-08 · Autosave at dawn and on close; Continue opens on the dawn card (I21)
Size S · Depends on: M5-06 · Master: §10 I21 · Save change: no

**Where:** `scripts/core/session_save.gd` and the existing autosave and recovery.

**Do:**
- Save at every dawn and when the app is closed or paused (`NOTIFICATION_APPLICATION_PAUSED` / `WM_CLOSE_REQUEST`).
- Keep the existing backup and recovery slot.
- Continue restores paused at normal speed, which is an existing rule, and shows the dawn card.

**Acceptance:**
- A dawn tick writes a save.
- A simulated close writes a save.
- Restore is paused.
- A corrupt main save falls back to the backup (existing tests stay green).

---

### M5-09 · Bot reaches Engineers
Size M · Depends on: M5-01 … M5-05 · Master: 6g, §12.1 · Save change: no

**Where:** `scripts/tools/reference_bot.gd` and `tests/m7_report.gd`.

**Do:**
- The bot plays through player commands only:
  - sets counts
  - places Camps
  - builds houses and stations
  - opens villages with the hero
  - sets up Trader routes
  - upgrades houses
  - leads one clearing when the predicted result is "cleared"
- Report: Settlers minute, first route minute, Engineers minute, hero carry %, idle % per job, coins.
- Write the results to `logs/09_BOT_BASELINE.md`.

**Acceptance:**
- Gate mode still checks Settlers 15–25 min.
- The 120-minute report prints the Engineers time.
- The targets (route by minute 40, Engineers in 60–100 min) are reported honestly. A miss is a question for the owner, not a retune.
