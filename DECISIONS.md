# Owner review — P0 design lock
Status: awaiting owner approval. The roadmap and owner-approved choices are binding; proposals below are intentionally reversible. No gameplay system is implemented from an unapproved proposal in P0.

| ID | Decision | Proposed default | Consequence |
|---|---|---|---|
| D01 | Camera and controls | Fixed elevated orthographic, follow player, WASD/arrows; mobile joystick later | Easy positioning and clear grid; no camera rotation initially |
| D02 | Gathering/combat activation | Auto-gather while in reach; manual attack, optional auto-attack only in opted-in fight; no attack trigger from passive proximity to base | Active play can improve efficiency; safe observation never escalates danger |
| D03 | Loadout | One weapon, one backpack, one armor/accessory slot; melee fallback, finite ranged ammo | Cargo and combat specialization compete; no durability chores |
| D04 | Opening objective | Gather/deposit 12 wood + 8 scrap, assign first recruit; claim adjacent territory after first depot/guard-post objective | First automation payoff, no forced combat |
| D05 | Map and expansion | 2m cells; 8x8 cells per section; one section owned, adjacent claims; 30 wood/20 scrap/10 gold for first claim | Meaningful space, no sprawling first map |
| D06 | Risk and recovery | At most one recruit death per accepted encounter, two since full recovery, healthy floor two; reserve 10 wood/6 scrap/4 food; safe player retreat at 20 HP; max 25 gate damage, max 20% exposed physical stock loss | Bounded real losses; no death spiral |
| D07 | Art | Warm muted green/sand terrain, dark industrial HQ, amber danger accents; simple low-poly primitives until assets are licensed | Readability first, no paid dependencies |
| D08 | Early balance | Three recruits, physical backpack 20, storage 80, treasury 100; economy numbers in BALANCE.md | Provisional; tune after P1/P2 playtests |

Approved: C (hybrid territory/grid construction); Windows-first Godot 4/GDScript; low-poly 3D; strategy and automation; bounded loss; no artificial waiting. D01–D08 require owner review. Godot patch version and technical folder structure are routine implementation decisions, not gameplay approvals.

Owner may approve the complete bundle or request changes by ID. Record explicit approval here before marking P0 complete and beginning P1.
