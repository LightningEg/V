# M0-02 work saved as a patch (blocked, not applied)

`M0-02_untested_wip.patch` is the complete M0-02 change (night cosmetic, lamp posts retired, v14 save migration with refund, the `jobs staff` pin fix, `tests/r1_m0_tests.gd` 25/25, m3/m4/wo test updates). Apply with `git apply --3way tasks/wip/M0-02_untested_wip.patch`.

Full gate with it: every suite rc=0 bad=0 except `econ_tests` 19/20: "after 70 minutes every house is supplied (7/8)". The reference bot (seed 7) has one house waiting for its refill at the minute-70 snapshot, with plenty in storage (transient at a day boundary; minutes 65-69 alternate between 0 and 1 unsupplied houses). `m7_report` gate median Settlers 16.0 min ([16, 16, 28]). Fixing it means changing a test or the bot, which the card does not allow; see STATUS.md "Questions for the owner". Delete this folder when M0-02 is committed.

**Note (M0-04 landed first):** M0-04 took save VERSION 14 and added `scripts/core/retired_buildings.gd` (the same helper). When applying this patch, renumber its migration to v15 (`VERSION:=15`, add 14 to `LEGACY_VERSIONS`, `source_schema<15`, a second table for lamp posts) and drop its copy of the helper file. Its `r1_m0_tests.gd` part must be merged by hand.
