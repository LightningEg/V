# M2 · UI shell

The goal is a one-thumb portrait UI where the world stays visible. Master sources:
- §6 (principles, screen structure, HUD, world layer, cards, components U1–U12, polish list U20–U33, clean-UI rules §6.14)
- §7 Section 2
- §3.1 (first 10 minutes)

Mockups are in `design/outpost_pack/mockups/png/`. `Main.png` shows the world view and HUD.

Build reusable components once, in `scripts/ui/components/`:

| Component | What it is |
|---|---|
| U1 | stepper |
| U2 | state bar |
| U3 | goods chip |
| U7 | card |
| U8 | sheet |
| U9 | toast |
| U10 | progress row |
| U11 | checklist |

Later cards reuse these components. Do not copy-paste them into each card.

---

### M2-01 · Bottom bar of 5, the ≡ menu, and no legacy tabs on Relaxed
Size: M · Depends on: M1-12 · Master: 2a, §6.2, U33 · Save change: no

**Where:**
- `scripts/ui/slice_hud.gd`: `set_legacy_tabs`, `position_tabs`, `set_management`
- `scripts/ui/safe_area.gd`

**Do:**
- Add a bottom bar with five big icon+word buttons: People · Build · Trade · Valley · Facts.
- The hero screen opens from the HP/bag row.
- The ≡ menu holds Resume, Settings, Save, Help and More. On Standard/Challenge, More holds the Risk, Cache and Auto panels.
- Remove the Phase 1 top tabs on Relaxed.
- Remove the management lock: every sheet opens anywhere. Trading at a stall and hero gear stay physical.

**Acceptance:**
- A UI test shows exactly 5 bar buttons on Relaxed.
- Every bar button opens its panel away from HQ.
- Legacy panels are reachable only through More, on Standard.
- Visual smoke is updated.

---

### M2-02 · Sheet container (U8)
Size: M · Depends on: M2-01 · Master: 2b, §6.10 · Save change: no

**Do:**
- Make a `Sheet` control that opens at half height and drags up to full height.
- It has a title, an optional segmented toggle and a drag handle.
- It slides in and out over 150 ms. The world dims 10% behind a full sheet and not at all behind a half sheet.
- Move People, Build, Trade, Valley and Facts into sheets.
- Back and tapping the world close the sheet.

**Acceptance:**
- At 540×960, a half sheet is ≤ 50% of the screen height and the world is still visible above it (visual smoke).
- Drag and tap-to-close work (UI test).

---

### M2-03 · HUD of 4 rows (U20)
Size: M · Depends on: M2-01 · Master: 2c, §6.3, U20 · Save change: no

**Where:**
- `slice_hud.gd`: `update_view`, `update_resources`, `update_clock`, `update_goal_progress`
- Patch 0012 already added goods chips and the storage meter.

**Do:**
- **Row 1:** season clock (tinted glyph), speed, pause, ≡.
- **Row 2:** goods chips, the storage meter, and coins once a village has been found.
- **Row 3:** HP and bag.
- **Row 4:** goal row with progress, and ▸ to open the goal card. The goal card is a stub until M5-01.
- Chips count up and down with a 200 ms tween.
- Tapping a chip shows made/used per day. Tapping storage opens Facts → Storage.
- The whole HUD must be ≤ 190 px at 540×960.

**Acceptance:**
- Measure the HUD height in a test.
- Assert there are 4 rows.
- The raid/gate line is hidden on Relaxed while all is well.

---

### M2-04 · Toasts (U9) and the interaction pill
Size: S · Depends on: M2-01 · Master: 2d, §6.10 · Save change: no

**Do:**
- Show one toast at a time for 4 s.
- Queue at most 3. Merge similar toasts, e.g. "+3 newcomers today".
- Toasts replace the HUD notice line.
- The interaction pill sits above the joystick.
- Route sim events (arrivals, tier reached, village found, winter coming) through toasts.

**Acceptance:**
- Queue and merge behaviour is covered by a test.
- No notice text is left in the HUD.

---

### M2-05 · Context button
Size: S · Depends on: M2-01 · Master: 2e, §6.2 · Save change: no

**Do:**
- Add a bottom-right button whose action depends on where the hero is: *Return to HQ* · *Trade* at a stall · *Lead clearing* near a nest (wired in M5-03) · *Place* in build mode.

**Acceptance:**
- Hero position fixtures produce the right label and command for each case.

---

### M2-06 · World icons pass
Size: M · Depends on: M1-01 · Master: 2f, §6.4 · Save change: no

**Where:**
- `scripts/actors/recruit.gd`: role icons and carried goods, from patch 0012
- `bootstrap_world.gd`: station state icons and building labels

**Do:**
- Map role icons to the five jobs, using a good icon for Gatherers.
- Show a name tag only when a person is selected or injured.
- Show a station icon only when the station is not working: no input / output full / no Maker / stock reached.
- Show a house shield, or 🔸 when a supply is missing.
- Show building names only when selected or in overview (WO-21 already does part of this).

**Acceptance:**
- A look test covers icon state for each case.
- A working station shows no icon.

---

### M2-07 · Building card (U7, U24)
Size: M · Depends on: M2-02, M1-03, M1-09 · Master: 2g, §6.5, U24 · Save change: no

**Where:** `scripts/ui/selection_card.gd`. The WO-08 building card already exists.

**Do:**
- The card has: level badge, recipe line with icons, input and output bars, Makers working there, stock-limit stepper (U1), yesterday bar (U2), Upgrade with cost chips, and two-tap Demolish.
- Remove the priority controls.
- A Camp card shows its slots and "In reach: N trees, M bushes".

**Acceptance:**
- The stepper sends `jobs/max_stock`.
- No priority control remains (UI test).

---

### M2-08 · Person, house and field cards
Size: S · Depends on: M2-07 · Master: 2g, §6.5 · Save change: no

**Do:**
- **Person card:** name, trait chip, tier badge, job, current activity, and [Pin to building].
- **House card:** supply buffer bars, and which supply is missing.
- **Field card:** "Wood field · 64/120 · full again in ~2 days".

**Acceptance:**
- Each card opens from a tap fixture and shows the snapshot values.

---

### M2-09 · Facts sheet: Numbers and Storage (U28)
Size: M · Depends on: M2-02, M1-09, M1-11 · Master: 2i, U28 · Save change: no

**Where:** `scripts/ui/facts_panel.gd`. The current Chains tab (`chains_panel.gd`) stays where it is for now; the Chains view → R2.

**Do:**
- **Numbers:** per good — made/used per day, lasts N days, trip time; the wood split bar; job activity.
- **Storage:** used/limit, the top 3 goods, the stock limits, and the "FULL: gatherers cannot drop off" fact.
- Every row can be tapped to reach its source (the building or job).

**Acceptance:**
- Every row maps to a snapshot field.
- Tapping a row emits a focus command.

---

### M2-10 · Size pass
Size: S · Depends on: M2-01 … M2-09 · Master: 2j, §6.1, §6.13 · Save change: no

**Where:** `scripts/ui/touch_sizes.gd` and its audit test.

**Do:**
- Audit every new control: touch target ≥ 48 px, text ≥ 15 px, HUD ≤ 190 px, contrast ≥ 4.5:1 on chips.
- Add a text-scale setting (100/115/130%).

**Acceptance:**
- The audit test covers every new panel and passes at each text scale.

---

### M2-11 · The UI grows with the town
Size: M · Depends on: M2-03, M2-04 · Master: 2m, §3.1 "What waits until needed" · Save change: **yes**

**Do:**
- Each element first appears when it is needed:
  - Build and People are shown from the start.
  - Valley: minute ~8, or when the hero walks out of town.
  - Trade and the coins chip: when the first village is found.
  - Facts: when something first waits.
  - Storage meter: when storage passes 50%.
  - Each goods chip: when that good is first stored.
  - Bag/HP row: when the hero first carries something.
  - Guards row: when the first nest is revealed.
- A new button slides in with a "New: Trade" toast.
- Save the set of revealed elements. When migrating an old save, reveal everything the save already qualifies for.

**Acceptance:**
- On a fresh start the screen has: clock, the goods you have, the goal row, the joystick, Build and People. Nothing else.
- Each trigger reveals its element (one test per trigger).
- An old save opens with the qualifying elements visible.

---

### M2-12 · Goal-row teaching for the first 10 minutes
Size: M · Depends on: M2-11, M1-07 · Master: 2m, §3.1 table · Save change: **yes** (teaching step)

**Do:**
- Follow the §3.1 table:
  1. Place a Camp by the trees.
  2. Set 2 people to gather.
  3. Build a shelter.
  4. Build a sawmill.
  5. Build a house and a well.
  6. Walk east to explore.
  7. Trade with a village.
  8. Then show the Settlers checklist.
- Each step completes when its condition is met, in any order. Skipped steps are marked done.
- Only one soft highlight at a time. It stops when tapped or after 10 s.
- Nothing pauses the game and there are no text walls.
- When the Camp card is chosen, its ghost goes to the forest edge (needs M3-02; until then use the existing nearest-valid-cell placement).

**Acceptance:**
- A scripted run steps through every goal in order.
- Doing step 4 before step 3 advances correctly.
- The highlight count is never above 1.

---

### M2-13 · Clean UI rules sweep
Size: S · Depends on: M2-01 … M2-12 · Master: §6.14 rules 1–10 · Save change: no

**Do:**
- Go through every sheet against the ten rules: no empty or zero rows, one gold primary button per screen, one line per row, at most 5 items before grouping, an icon with a word on first appearance, nothing decorative.
- Fix what fails.
- Record the checklist result in `logs/06_TESTING_RELEASE.md`.

**Acceptance:**
- A UI test asserts at most one primary-styled button per open sheet.
- A UI test asserts no list shows rows with a count of 0.
