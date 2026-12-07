# Outpost v0.11 — deep polish review

## Changes
- Navigation: live peaceful-field minimap, safe guided-route breadcrumbs, always-visible player marker and camera framing adjustment. Full map remains the planning surface; no automatic danger or teleporting.
- Presentation: regional terrain patches in a single additional MultiMesh, richer tree crowns, HQ solar cells, supply-stack details, clearer headgear and backpack silhouettes, revised label placement and warning color hierarchy. Original assets only. Colliders and buildability unchanged.
- Feel: gathering progress, actual applied damage, healing and deposit quantities, bounded floating-label pool, layered generated audio with per-kind rate limits and immediate mute. No misleading nominal damage or resource credit.
- Onboarding: recommended next route uses delivered plus carried stock, handles full bag or blocked storage, and leaves manual control available. No additional mandatory quest or combat.
- Controls: cancel one attack touch without clearing another; canceled joystick release clears motion. No gathering during accepted risk. Existing save schema and safety caps unchanged.

## Verification
Final tested revision 7484d9242295215c623918a3493b584d8b212b9750411077af753392cd3e6eba, CI https://github.com/LightningEg/V/actions/runs/47768776130, job 146459982720. 564 previous nonvisual, 26 new polish checks, 60 actual desktop rendered checks: 650/650. Real starting-stock demo playthrough and full-map coherence suites continue to pass. First polish CI succeeded; second pass detected an insufficiently filled backpack in its new test fixture, then corrected fixture and reran full suite. Inspect actual HQ and forest screenshots from final build: HQ sign clear, locator visible, region ground texture and navigation inset readable. No real phone launch or human enjoyment assessment.

## Deliverables
[Android](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16037176991) · [Windows](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16036524399) · [Rendered screenshots](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16036663266) · [Logs](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16037796764). Same test certificate as v0.10; install over existing build to preserve app data. No production signature or store release.

## Remaining risks
Desktop active-raid render sample increased from 408 draw calls/16,125 primitives to 481/35,477. This is a workload measurement, not an Android FPS or thermal benchmark. Physical phone touch/cutout behavior, heat and pacing still require playtest. Visuals remain original stylized demo art, not a commercial art pipeline. The feature set stays frozen; no main merge.
