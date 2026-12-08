# M3 · Build and plan

Placement is the main strategic lever, so "plan, then watch" is the core feeling of the game.

**Master references:**
- 2h
- §4.7
- §6.5 Build
- U22, U23
- proposals I1, I2 and I8, pulled into R1 by `logs/13` §2

**Mockup:** `mockups/png/Build.png`

**Existing code:**
- `scripts/ui/build_mode.gd` already provides grid build mode with a ghost, Rotate / Cancel / Place, and preview and place commands.
- `scripts/ui/strategy_panel.gd` holds the build cards.

---

### M3-01 · Build sheet: category strip and model cards
Size M · Depends on M2-02 · Master 2h, U22 · Save change: no

**Do**
- Categories: Homes · Gather · Make · Store · Trade · Land.
- Show one category at a time (clean-UI rule 8).
- Each card shows:
  - a model thumbnail (pre-rendered 128 px from the glb; a script in `tools/` writes PNGs to `assets/ui/thumbs/`)
  - cost chips, greyed when you are short
  - the lock reason under locked cards
- Tapping a card enters build mode with that kind.

**Acceptance**
- Every buildable id appears in exactly one category.
- Locked cards show a reason.
- Thumbnails exist for every card.

---

### M3-02 · Ghost starts at the best spot
Size S · Depends on M3-01 · Master 2h, §4.7 · Save change: no

**Do**
- On entering build mode, put the ghost at the best valid cell instead of near HQ. "Best" means the lowest round trip from M3-03; until M3-03 lands, use the nearest valid cell.
- For a Camp, the best cell is the one with the most raw goods within reach.
- Show the Camp's 12 m reach ring and its "In reach: …" list while placing.

**Acceptance**
- A Camp ghost lands within reach of the forest in the seed 1 fixture.
- The ring and list match `camp_reach_contents`.

---

### M3-03 · "Round trip N s ●" tag, its parts, and a better-spot arrow
Size M · Depends on M3-02 · Master §4.7, U23 · Save change: no

**Do**
- Round trip = walk to the nearest input source + walk to the nearest storage, using the real worker path (`scripts/sim/sim_paths.gd`). For houses, use walk to storage.
- Dot colour, compared with the best cell within about 16 m: green if within 2 s, amber if within 8 s, red otherwise.
- Tapping the tag shows the parts: walk to input, walk to storage, walk to the Trading post (only when a route uses this good).
- If a cell at least 4 s better exists, show a ground arrow pointing to it. The arrow has no text.
- Compute incrementally so dragging stays smooth: cache path costs per cell for one build session.

**Acceptance**
- Tag values match the path lengths in a fixture.
- The dot thresholds are right.
- The arrow appears only when a better cell exists.

**Don't**
- Don't use straight-line distance.

---

### M3-04 · Undo placement (I2)
Size S · Depends on M3-01 · Master §10 I2 · Save change: no (verify)

**Do**
- A site that no builder has delivered to yet can be cancelled with a full refund. Use the existing construction refund path; check `sim_site.gd`.
- After the first delivery, the normal demolish rule applies.
- Show [Undo] on the site card and as a 4 s toast action right after placing.

**Acceptance**
- Place then undo leaves stock exactly as before.
- After a delivery, the undo option is gone.

---

### M3-05 · Pause is planning mode (I8)
Size S · Depends on M3-01 · Master §10 I8 · Save change: no

**Do**
- While paused, the player can still:
  - place buildings and plan builds
  - change job counts and stock limits
  - edit routes
  - claim land
- Show "Planning (paused)" in the clock row.
- Commands apply to the sim state immediately. Nothing walks until resume.

**Acceptance**
- Every listed command succeeds while paused.
- The sim tick does not advance.
- The commands still take effect after resume.

---

### M3-06 · Planned builds (I1)
Size M · Depends on M3-04 · Master §10 I1 · Save change: **yes**

**Do**
- Placing a building you can't afford creates a **planned** ghost: a translucent model with a ⏳ icon. Planned ghosts reserve their cells.
- Makers start a planned build in queue order once its full cost is in storage. The goods are reserved atomically at that moment, which turns the plan into a normal site.
- The queue is reorderable by drag in a "Plans" row of the Build sheet.
- Cancelling a plan is free.
- Save the queue.

**Acceptance**
- A plan with no goods never takes partial goods.
- When goods arrive, the first plan in the queue becomes a site.
- Reordering changes which plan starts first.
- Save and load keep the queue.

**Don't**
- Don't reserve goods while a build is only planned. The town keeps using them until the build starts.
