# Outpost • A town worth coming back to

**Design goal** — Give the player a settlement that keeps working while they go exploring. The player decides what deserves scarce goods, where people work, and when to take a risk. A well-timed trip with the hero should solve a real problem faster.

The first test of that idea is simple. Queue a House before a Sawmill, turn on automatic jobs, and leave to sell scrap. The mill should get started, people should carry wood and make planks, and you should come home to visible progress or one specific explanation for the delay. In a hands-off trial both buildings finished within ten simulated minutes in all three seeds. The last section covers that test.

## 01 • Play the current build

**Managing on a phone.** Tap Expand to see a full panel, Collapse to see the town again, or Close to return to play. Dragging the title also resizes the panel. In Build, each card lists the total cost and how much you still need after reserves. You can queue a plan while short of materials. The Store tab lists the Warehouse.

**Editing a route.** Tap Edit or an unassigned route heading to jump to its stops. If no Trader is free, assign one in People or free one from another route, then tap Trader in Trade to attach them. Tapping an assigned route heading shows its Trader.

**For a town that manages itself**, open **People → Auto jobs** and switch it on. It starts off. The town balances work at dawn and when staffing or buildings change. **Balance for me** makes a single adjustment. Changing assignments by hand can turn automatic jobs off. Check the switch after organizing guards. Production runs while the simulation runs. Closing the game preserves the settlement without simulating time away.

**To gather**, move close to trees, bushes or scrap. The line above the joystick previews what the next swing can collect. If your bag has only one slot left, the preview shows the nearest resource that fits. The progress bar shows when the swing lands.

**To build**, open Build immediately. The HQ delivery line is optional. A plan can wait for goods while a later affordable plan starts. Among affordable plans, the first wins. A funded site still needs someone to deliver the goods and do the work. Stand close yourself or let a Hauler and Maker handle it. Direct land claims no longer require an opening checklist or a Warehouse. Ordinary buildings and recipes no longer wait for a population title. Land, materials, blueprints, worker access and some building-specific limits still matter.

**To run a machine**, take inputs from HQ or a Warehouse with **Take for stations**, or gather them. Stop near any side of the machine. The hero feeds it, works and collects output. If it needs supplies, the prompt lists missing ingredients for the next batch. Swipe up on long machine cards to reach the remaining controls. At overlapping sites, approach the one you want most closely. **Deposit** unloads loose goods. **Return supplies** unloads reserved inputs up to local capacity. You can walk through buildings and use several Warehouses in one section. Workers still need a path to the entrance.

**To free space**, open **Menu → Inventory**. Choose Storage for the town or Backpack for the hero. The bar shows occupied slots. Scroll through the goods and tap a resource to see how much you can use and how much is protected. Type a quantity or tap Max, then tap Delete and confirm. This is permanent. The available count excludes protected stock, goods promised to sites and carried station supplies. Storage combines HQ and Warehouses. If you have spare capacity elsewhere, trading or using the goods preserves their value.

Open **Build → Plans** to check the actual shortage. A House needs 8 planks and 4 wood. With 4 surplus planks already stored, automatic gatherers leave 4 spaces for the rest. The town leaves at most 8 spaces across all queued plans. Deposits and trade can use that space. If storage was already full, sell, use or manually discard surplus. Nothing gets deleted automatically.

<!-- inventory -->

**To grow**, build housing and stock it. In People, **Hire settler** spends 4 food above reserves and fills a free supplied bed immediately, even if someone already arrived at dawn. See the reason below the button when hiring is unavailable.

**To train**, resume play at HQ and open **Menu → Hero** or the bag shortcut when visible. Each branch has two ranks. First rank costs 6 wood and 4 scrap. Second costs 4 planks and 1 tool. Costs come from surplus. These are initial tuning values.

| Branch | Rank I | Rank II, total | Choose it when |
|---|---|---|---|
| Packing | +5 slots | +10 slots | Trips home interrupt good routes |
| Fieldcraft | +10% gathering speed | +20% | Clusters are dense and storage is close |
| Craftsmanship | +10% personal machine speed | +20% | A machine has inputs but needs your time |

For more carrying capacity, tap an idle, empty Workshop and use **Recipe −/+** to select a hero pack. Make and equip each size in order at HQ. Worker packs are separate items.

<!-- traits -->

## 02 • Try three different openings

### Gatherer • Make movement count

Steer through the middle of a cluster. Each base swing takes 0.75 seconds and collects one unit from **every** live node within 2 m, space permitting. A six-node pass with six free slots earns six units. With two slots, the closest two win. Automatic travel and combat suspend gathering. Compare a tight loop past a Warehouse against a longer trip with Packing. The useful measure is goods deposited per minute, including walking time.

### Trader • Buy the missing link

Discover a village, walk up to its stall and open **Trade**. Carry sale goods in the backpack. Check the batch quote because prices move as stock changes. A Trading Post supports automated routes. You can trade in person without one.

| Village | Bring | Take home |
|---|---|---|
| Timberhold | Scrap, metal, tools or components | Wood, planks or fuel |
| Ashforge | Scrap, food, fuel or medicine | Metal, tools, components or the Smelter blueprint |
| Greenrow | Planks, tools or fuel | Food, water or medicine |

Try selling scrap at Ashforge and buying a tool for training. Compare the cost of imports with the Smelter blueprint at 60 coins, or 30 with Friendly standing. The blueprint pays off over repeated batches only if you can keep it supplied. For repeat trade, protect a coin floor and use a price condition. A quiet route may be waiting for a better deal.

Before saving a valley route, check **Estimated net**. The preview uses current prices, available cargo, pack space and your coin floor. Prices can move before arrival. After a trip, compare the last three trips by total net coins divided by minutes traveling. Waiting between trips is excluded. A negative balance can be worthwhile if the imports unblock production.

<!-- trade -->

### Expedition leader • Take a small guard detail

Open **People → Guards → +** to assign people, then **Follow me** to take up to six. **Home** sends them back. There is one escort group in this build. Select a nest and choose to lead a clearing when ready. Fighting remains voluntary.

The hero starts with a crowbar. Build a Workshop, open Hero at HQ, unlock **Ranged** for 6 wood and 12 scrap, then equip the rifle. Bring 2 scrap to an Ammo Bench and stop nearby for 3 rounds. The hero falls back to melee when ammunition runs out. Keep some scrap for the next batch or sell it for imports. Assigning guards also leaves fewer people at work.

<!-- people -->

## 03 • Rethink production around choices

**Current recipes** use the following base work times. Travel, construction, buffers and bonuses affect elapsed time.

| Station | Inputs | Output | Work |
|---|---|---|---|
| Sawmill | 2 wood | 1 plank | 24 s |
| Kiln | 2 wood | 1 fuel | 24 s |
| Smelter | 2 scrap + 1 fuel | 1 metal | 40 s |
| Workshop | 1 plank + 1 metal | 1 tool | 48 s |

One tool from raw materials costs **4 wood, 2 scrap and 136 seconds of combined machine work**. With parallel operators the plank can finish during the fuel and metal steps. The fastest dependency path then takes 112 seconds before transport. One second-rank trait adds four more planks, bringing the total to 12 wood, 2 scrap and 232 seconds of work. Buying just the tool leaves 96 seconds of local sawing. This is where trading and industrial play can feel genuinely different.

**In this build**, choose Tools at a Workshop and set **Maintain** to 1. Workers prioritize the missing inputs through the machines you have configured. If metal has no source, build a Smelter or import metal. Spend the tool and workers make another. All machines making the same good share its target. A manual base limit can cap the target. Automatic limits accommodate outstanding building needs. **Cancel stock order** restores the base policy. Orders persist across saves. Workers still need access, the right jobs and room for the output.

**Future proposal for approval** — Keep the four base recipes until we measure the different openings. Give each desired output a small order card. For Packing II, show the four planks and tool, counts already held or in transit, and the nearest source of each shortage. Let the player choose among these options.

- **Make locally** reserves only what is still missing. Split the order into batches. A Workshop finishes its current batch, drains incompatible inputs and switches when empty. Canceling releases remaining reservations.
- **Buy the shortfall** shows the latest known stall price, travel distance and coin floor. Confirm price limits before dispatch. Recheck stock on arrival and return unsold goods safely.
- **Bring it myself** marks the source and destination and lets the player take over a single shipment. Remove that shipment from worker demand while it is carried.

Test interruptions, saving mid-trip and full output storage before combining production and trade orders. A single item must never count both as a reserved delivery and as free stock for another order.

**Recipe experiment for later approval** — Compare the existing 1-tool recipe with an optional batch of 3 planks and 3 metal for 3 tools in 120 seconds. That saves 24 seconds of Workshop time per batch but ties up three times the materials. Keep single-item production for small towns. Reject the change if it makes tools the obvious export in every seed or starves housing of planks.

## 04 • Finish in this order

These are proposals for review. The current build does not implement the new mechanics below.

1. **Make every stop understandable.** Tap a waiting House to see “2 planks missing → Sawmill → output full → no Hauler.” Link each step to the actual building or worker. Distinguish deliberate stock limits from faults. Check every visible button in empty, affordable, full, paused and restored states. Hide unavailable future systems. Pass when a first-time player can hire, equip a rifle, sell a batch and clear a stalled machine without this guide.
2. **Prove the town can run alone.** Add a small report with goods made, consumed, sold and blocked since the last visit to People. Offer target stock, minimum reserve and priority together. Keep manual assignments predictable. Run three seeds for 30 simulated minutes after setup with no hero labor. Require sustained deliveries, no permanent storage deadlock, no breaches of protected stock and a clear explanation for any unmet goal.
3. **Complete the economic loop.** Use the single-tool order above as a benchmark. Compare a self-sufficient mill town, a trader importing tools and a hybrid town. Record time to first upgrade, walking time, coins, idle machines and unsupplied beds. A trader must be able to reach the upgrade without owning a Smelter. A producer must have a peaceful path to the blueprint.
4. **Give expeditions a purpose.** Preview guards, equipment, ammunition and retreat before leaving. Prototype saved squad rosters and rally points only after the current escort is easy to use. Offer voluntary expeditions for alternate sources of materials also obtainable through trade. Verify that a peaceful run can still build a complete settlement and that returning a squad restores available labor.
5. **Make the valley tell the story.** Add visible loads on Haulers, moving saw blades only during work, filling crates and an optional range indicator. Use distinct shapes for stopped, waiting and full. Fade a roof when it obscures the hero. Measure on a midrange Android phone at noon and dusk in an established town. Target a 95th-percentile frame under 33 ms at normal speed and verify taps on a narrow screen.
6. **Define a satisfying finish.** Offer optional achievements for a self-sustaining town, profitable network or successful expedition. Show a history of what the player built, let them keep playing and keep the next map free of mandatory objectives. Test recovery from a full bag, empty treasury, no free beds, broken route and interrupted save before calling it release-ready.

## 05 • Evidence and open risks

Desktop checks exercise the main scene and deterministic simulation. The rendered examples use controlled inventory, location and time to show the controls. They do not establish Android performance or validate the fun of a long human session.

A focused desktop benchmark of the gathering display with 310 nodes fell from about 402 to 107 microseconds per refresh, using the median of three runs. The main improvement came from checking distance before querying detailed node state. The 60-worker simulation measured 3.07 ms per step in the quick suite. Test the renderer separately on hardware.

**What the bots found.** A 70-minute economy test passed 21 checks. Storage was full at two minute samples. All six homes were supplied at the end. Another bot that set job counts and placed buildings reached Settlers in a median of 21.2 minutes over three seeds with zero hero gathering after opening deliveries. A separate legacy bot reached the same milestone in 11.5 minutes, earlier than its 15–25 minute test window. That pacing test failed. No recipes or timing targets were adjusted.

**What happens with no bot decisions.** With three starter resource clusters, no hero work, automatic staffing and a House queued before a Sawmill, two of three towns previously stalled for 30 minutes with just 4 planks in 80 slots. After the gathering and small-batch delivery changes, all three finished both buildings by minute 10 without deleting goods. This probe covers a specific opening. The towns still need water for sustained growth.

Remaining risks include a Workshop refilled before a recipe switch, automatic job changes surprising a player who just assigned guards, and automated land saving following stricter preferences than a direct claim. A scripted town reaching a population milestone says little about whether a trader or fighter enjoyed the opening. Keep those runs separate when evaluating balance.
