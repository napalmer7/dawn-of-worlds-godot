# Meaningful NPC deity turns

User approved continuing the roadmap after population/expansion. Replace point-spending placeholders with bounded, validated world actions.

## Behavior

- The six existing NPCs each attempt at most one successful action on their actual active turn, then always hand off. Unaffordable or impossible actions conserve power; inactive, spoofed or reentrant execution cannot spend or advance someone else's turn.
- Age 1: shape one unowned cell into a preferred terrain, choosing a cell that actually changes. Use Pinpoint for predictable effects and avoid altering claimed civilizations. Costs remain the same RulesEngine values as player shaping.
- Age 2/3: first try to found a realm if the deity has none with an active inhabited city. Use the existing founding service, same 6/8 cost, valid empty dry land and full ownership/profile/history/save linkage. Choose favored biomes, with coastal preference for Zephyros. If land is unavailable, reshape unowned water into land for a later turn rather than charging for an invalid founding.
- With a living realm, advance one owned technology branch by one tier through a shared TechTree research operation. Maximum tier 5, no skipped tiers, Age 2/3 costs 6/4 from the canonical advance_civ action. No separate tier surcharge. When all branches are maxed, consider terrain shaping or pass.
- Portfolio choices: Solaria plains/agriculture/virtuous Solarborn; Ignis-Khan volcanic/martial/Emberkin; Zephyros coastal plains/naval/Tideborn; Gorgoroth mountains/martial/Stoneborn; Elysia forest/agriculture/Grovefolk; Nyxathor swamp/arcane/Duskborn with negative alignment.
- Shared terrain API takes explicit actor, targets and scope. Player wrapper retains the existing API. NPCs never overwrite the player's selected cells or scope to execute an action.
- Chronicle records only actual successful effects or a clear conserve/pass reason, with deity, action, cost, round and year. Civilization inspection shows real research tiers. Agriculture research immediately influences existing demographic growth.
- Preserve NPC state, power, realms, technology and history through existing saves. Load/Continue must not execute another NPC turn or reroll.

## Constraints

Leave destruction, curses, avatars, combat and orders for their respective milestones. Player research controls are the next step; implement the shared research operation now so NPCs cannot fake research by emitting a signal. Tests of isolated demographics will explicitly use a test-only passive AI helper; production never branches on test flags.

## Verification

All six portfolios cause actual terrain changes; invalid/poor/blocked turns conserve points and advance once; player selection/scope remain identical. Founding creates correct NPC-owned records; research advances the right realm and charges once, with cap/ownership/age/turn checks. Test no-land fallback, all-maxed research, reentrant/wrong actor calls, real multi-round pantheon progression, save/Continue without extra AI actions, and all previous regression suites. Render a developed pantheon and inspect it independently.
