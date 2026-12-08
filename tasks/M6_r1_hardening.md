# M6 · R1 hardening

This milestone covers:
- making runs repeatable from a seed
- the finds in the valley
- sound
- a long soak run
- a phone test kit for the owner.

Master references: §7 Sections 4 and 8, §12.1 "R1 is done", and the trims in `logs/13` §2. The valley stays the authored 6×6 map; it is only *seeded*, not generated.

---

### M6-01 · Seed in the menu; new game takes a seed
Size: S · Depends on: M2-01 · Master: 4a (seed part only), U33 · Save change: **yes** (if the seed is not saved yet)

**Do:**
- The new-game screen has an optional seed field, and a Random seed is used if it is left empty.
- The ≡ menu shows the seed with a Copy button.
- Every seeded system reads this one seed: villages, nests, fields, crew, finds.

**Acceptance:**
- The same seed gives a byte-identical sim snapshot after 10 simulated minutes of scripted input.
- Two seeds give different snapshots.

---

### M6-02 · Starting crew
Size: S · Depends on: M6-01, M1-02 · Master: 4c · Save change: no (verify)

**Do:**
- 3 survivors with seeded names from a pool and seeded traits, never two with the same trait.
- One random starting blueprint from a small list, if master §3 or the data defines one. If not, add a question to `STATUS.md` and skip that part.
- The new-game screen shows the 3 crew portraits as a placeholder (head icon, name, trait).

**Acceptance:**
- No duplicate traits across 100 seeds.
- The crew is deterministic per seed.

---

### M6-03 · Finds
Size: M · Depends on: M6-01, M5-02 · Master: 4e, §4.12 · Save change: **yes**

**Do:**
- About 60% of outer sections hold one find, chosen by the seed, never in a nest section.
- Share and reward per find:

| Find | Share | Reward |
|---|---|---|
| Survivor | 25% | A rescue (M5-02) |
| Ruin | 20% | A blueprint you don't own |
| Cache | 35% | 5–12 of one raw good, or 20 coins |
| Lookout | 20% | Reveals radius 2 |

- A "?" shows on the map only once its section is revealed.
- The hero collects a find by walking to it.
- A cache goes into the hero's bag. Any overflow stays as a pile on the ground; never delete it.
- Collected finds keep a small marker.

**Acceptance:**
- The shares are within ±5% over 200 seeds.
- Never in a nest section.
- Conservation holds for caches.
- A lookout reveals the right sections.

---

### M6-04 · Sound pass
Size: S · Depends on: M2-04 · Master: 8b · Save change: no

**Where:** `scripts/ui/slice_sound.gd`

**Do:**
- Soft chimes for good news: arrival, tier reached, village opened, route profit.
- Ambience per season.
- **No alarm sounds on Relaxed.**
- Use only original or CC0 sounds, and record each one in `ASSET_CREDITS.md` and `logs/04_ASSETS_PROVENANCE.md`.

**Acceptance:**
- An event → sound map test.
- No sound tagged as an alarm is reachable on Relaxed.

---

### M6-05 · 120-minute soak: conservation and save/load at any point
Size: M · Depends on: M5-09 · Master: §12.1 items 2–4 · Save change: no

**Do:**
- New test `tests/r1_soak.gd`, added to the gate with a long timeout, or as a separate CI job if it is too slow:
  - run the bot for 120 simulated minutes on seeds 7 and 3
  - every 5 minutes, check that goods and coins are conserved against the ledger
  - save, load into a fresh world, and compare snapshots
  - check that every waiting state has a reason in words.
- Record the results in `logs/06_TESTING_RELEASE.md`.

**Acceptance:**
- The soak passes on both seeds.
- Any failure becomes a regression test plus a fix card in `STATUS.md`.

---

### M6-06 · Phone test kit for the owner
Size: S (docs + CI) · Depends on: M6-05 · Master: 8c, 8d, §12.1 items 1 and 5 · Save change: no

**Do:**
- Make sure CI builds the Android playtest APK on the R1 branch. It already does this for `ccr-*` branches; verify.
- Write `docs/R1_PHONE_TEST.md`. The new-player script:
  1. find a village
  2. earn a coin
  3. run a route
  4. explain a waiting Trader
  5. choose whether to clear or avoid a nest.
- In the same doc, include a frame-rate note at about 24 and 48 people, and a short form for the owner to fill in.
- **Do not claim any device results.**

**Acceptance:** the doc exists and the APK artifact link is in `logs/06_TESTING_RELEASE.md`.

---

### M6-07 · R1 docs and release notes
Size: S (docs) · Depends on: M6-01 … M6-06 · Save change: no

**Do:**
- Update `README.md`, `DEMO_PLAYTEST.md`, `RELEASE_NOTES.md` and `logs/00_START_HERE.md` for R1:
  - what is in R1
  - what moved to R2
  - known limitations
  - test counts
- No store release and no merge into `main` without the owner.
