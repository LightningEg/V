# Demo v0.20 — owner playtest
Build: [Android](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040082940) · [Windows](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039784553) · [Screenshots](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039673130) · [CI](https://github.com/LightningEg/V/actions/runs/47774968551).

## Suggested first session (about 15 minutes as a design target)
- Install over v0.11 or another matching signed build without uninstalling if preserving progress; use Cache → Restart only if you want a fresh opening. Verify the recommended route, player marker, minimap, movement, screen cutout, feedback and mute. Check the guide recommends scrap when sufficient wood is already carried and HQ when the bag is full.
- Walk to wood and scrap via Map or thumbstick. Stop near nodes, return HQ and check delivered counts, capacity and clear feedback.
- Assign wood/scrap/food workers; observe actual deliveries. Build one depot and choose the first region, considering storage versus logistics.
- Test safe observation at 2×/4× and advance to a resource goal. Check manual movement cancels acceleration and stock stops at targets.
- Choose a personal or faction upgrade. Explore the map, inspect one opportunity. Combat is optional. If interested, walk to nest approach, enter and engage; try moving with one finger and manual attack with the other.
- If accepting a raid, read its maximum losses, then fight or retreat deliberately. Check actual loss report and recovery. Return HQ, save, close/reopen and resume. No offline progress or damage should occur.

## Device acceptance still outstanding
Record device model, Android version, visible clipping, input issues, approximate performance/heat, time to first claim, confusing prompts, enjoyable and tedious moments. Check save survives update/force-close, pause/resume, multi-touch, and brief backgrounding. The verified CI rendered desktop Compatibility frames and injected touch IDs, not physical phone hardware. Do not label this a production-ready release until owner approves these tests.

## Release boundaries
The prototype contains the complete planned sandbox loop, not a finished commercial game. Avoid adding new content before deciding what needs refinement from actual play.

Check the revised camera framing, player visibility behind HQ/tree canopies, feedback during a stop-loss retreat, and cancellation of one attack finger while another holds. Compare thermals/FPS against v0.10: the added terrain and character detail increase the desktop render workload, and actual mobile cost is still unknown.

Compare battery, balanced and detail rendering profiles. Record actual device FPS and heat; CI sample is not a phone benchmark. Verify saved settings, equipment changes, local progress after interrupted restart, and optional combat recovery. No new required mechanics.
