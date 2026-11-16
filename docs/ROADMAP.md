# Dawn of Worlds development roadmap

Updated November 15, 2026.

The Godot game is a partial port of the original TypeScript game. Use the original application and source as references for established interactions and visual hierarchy, alongside GAME_SPECIFICATION.md. Resolve differences between implemented rules and the specification explicitly rather than assuming they agree.

References:
- Original application: https://aistudio.google.com/apps/a28c40d9-021e-4add-9c33-01bbf0c6d841?showPreview=true&showAssistant=true
- Original source: https://github.com/napalmer7/divine_simulator
- Game specification: ../GAME_SPECIFICATION.md

## Completed: startup and saved sessions

- [x] Dedicated start menu with New Game, Load Game, Continue, and Settings placeholder.
- [x] Initialize round 1 explicitly and guard actions by active turn.
- [x] Independent world saves, automatic saving, and resume without rerolling or advancing time.
- [x] In-game Save and Return to Menu controls.

## Completed: functional gameplay interface rebuild

Status: player accepted the interface as a functional baseline on November 13, 2026. Further polish and possible redesign remain planned; visual design is not final. Implementation is on `codex/gameplay-interface`, separate from startup/save [PR #1](https://github.com/napalmer7/dawn-of-worlds-godot/pull/1).

Goal: bring the Godot gameplay screen up to the visual quality and interaction clarity of the TypeScript version, with a consistent style across the start menu and game components. Preserve the successful start-menu direction while extending it into gameplay.

### Layout and shared visual style

- [x] Compare the original gameplay screen and component states directly; capture references and propose a Godot layout before rebuilding.
- [x] Establish shared colors, typography, spacing, icons, panels, buttons, tooltips, focus styles, and feedback states.
- [x] Replace default gray Godot styling throughout the gameplay screen with the established dark celestial/cartographic direction.
- [x] Rebuild the layout using containers and a dedicated map viewport. The powers dock must not overlap or obscure the atlas, its status bar, or its legend.
- [x] Adapt to window resizing with sensible minimum sizes, scrolling, and a collapsible powers drawer.

### Gameplay components

- [x] Rebuild the top bar: world, age, round/year, deity/turn, power/dice/thrift, and End Turn.
- [x] Rebuild the powers dock: category tabs, terrain/climate sections, scope selection, selected targets, action costs, affordability, age locks, and active states. Unimplemented categories are disabled; future powers retain rule-engine age gates.
- [x] Make displayed costs agree with actual deductions. Updated balance: land shaping uses base5 ×1/1.5/2 =5/8/10 in Ages1/2/3, rounded up. Race creation uses base6 ×2/1/1.5 =12/6/9 and is available in Age1. Corruption/subrace/advancement retain their Age2 base costs in Age3. Scope and multi-cell discounts remain separate.
- [x] Improve atlas presentation: terrain palette, grid, resources, selected/hovered cells, readable survey information, and a clear legend.
- [x] Integrate Save and Return to Menu into the shared navigation style, with unobtrusive success messages and clear errors.
- [ ] Apply the same design system to Load Game and future race/civilization, technology, battle, pantheon, and chronicle screens as those systems become available.
- [x] Keep unavailable features clearly labeled or disabled; active-looking buttons must perform their stated action.
- [x] Add restrained transitions and feedback for selection, invoking powers, turn changes, saving, and invalid actions.

### Acceptance criteria

- [x] At 1280×720, the atlas, powers dock, navigation, survey details, and legend are readable and do not overlap.
- [x] Resizing to a smaller window or a wide display keeps essential actions accessible without clipped controls or text. Compact windows use scrolling.
- [x] Mouse selection still targets the correct world cells after resizing or collapsing the drawer.
- [x] Keyboard focus stays visible, including inside scrolling panels.
- [x] Every implemented power shows its real cost and why it is unavailable when unaffordable or without a target/active turn.
- [x] Starting, loading, saving, and resuming continue to pass session regression checks.
- [x] Review rendered screens against the original TypeScript reference and obtain feedback on the visual result. Player feedback: cleaner and functional enough to continue building; another polish pass and possibly redesign are still needed.

## Completed: playable civilization foundation

First deliverable: select suitable land in Age 2, create a race, establish its civilization and founding city, inspect the result, and save/reload it. Connect growth, expansion, NPC world changes and research after that foundation works.

- [x] Create a sentient race, its civilization, and a cradle city from the interface. Implemented on `codex/civilization-foundation`: Age 2/3 costs 6/8, configurable profile and names, population 500, heraldry, map marker, survey, inspector and history entry.
- [x] Persist entity ownership and relationships in the save schema. Version 2 validates linked entities; version-1 empty-world saves migrate on load.
- [x] Connect population growth and settlement expansion to round completion. Implemented on `codex/population-expansion`: fertility/terrain/agriculture-based growth, connected frontier claims, population-conserving town founding, visible borders, all-settlement inspection and saved simulation metadata.
- [x] Make NPC actions produce visible world changes. Implemented on `codex/npc-world-actions`: all six deities shape land, found owned realms and research real technologies, with protected territory and truthful history.
- [x] Connect player technology research controls. Implemented on `codex/player-research`: owned-realm selector, five branch/tier views, linear advancement, live costs/locks, history, keyboard navigation and compact layout.
- [x] Apply agriculture growth and knowledge income. Shared effect queries preserve combat bonuses; each inhabited city earns 0/5/15/30/60 wealth at knowledge tiers 1–5 per completed round. Wealth persists, and older saves default to zero. Combat and travel capabilities now connect to armies; mana spending remains planned.

Current validation: 1,075 automated checks pass across twelve suites, including 95 race-evolution and age-cost checks. Previews, aftermath reports and military/research screens were rendered and inspected at 1280×720 and 800×480. Water shaping protects settlements, ruins and armies; reviewed catastrophes now perform explicit, saved destruction. The next implementation step is custom and generated NPC deities.

## Age-based power balance

User-directed revision, November15: terraforming/land shaping base5 uses ×1 in Age1, ×1.5 in Age2 and ×2 in Age3 (5/8/10 after rounding up). Creating a race base6 uses ×2/×1/×1.5 (12/6/9), unlocking Age1 creation. From Age2 onward, corruption and subrace evolution use base6 and in-place advancement uses base8 without later-age inflation. Other powers retain their existing costs. The current game has three ages; adding further ages should support the requested later terraforming escalation toward ×3 through the central modifier table. Earlier completed-milestone notes describe their original prices; this revision governs current gameplay.

## Deferred: interface polish and possible redesign

- [ ] Revisit the overall gameplay composition and visual direction with player feedback once the civilization loop is usable.
- [ ] Refine map presentation, information density, navigation, action cards and component interactions around real gameplay needs.
- [ ] Improve compact-window usability and reduce reliance on nested scrolling.
- [ ] Review consistency across the start/load menus and newly implemented gameplay dialogs.
- [ ] Obtain player approval of the revised visual direction before treating the interface as final.

This remains a distinct milestone. Acceptance of the current functional interface does not close the remaining visual work.

## Completed: armies and conflict

Implemented on `codex/armies-and-conflict`, using saved civilizations and shared technology effects. NPC warfare policy and diplomacy remain separate work; NPC realms currently defend with their researched garrisons.

- [x] Mobilize armies from owned inhabited cities with canonical Command City costs (4/3 in Age 2/3), visible forces and saved links to their realm/city.
- [x] Give armies legal routes and movement, with naval/logistics technology controlling travel capability.
- [x] Connect battle resolution to live martial/arcane/naval and racial bonuses, terrain and walls; apply recorded consequences to actual armies and settlements.
- [x] Present battle reports and verify save/load, ruined cities, surviving capitals and extinction consistently with the destruction milestone.

## Completed: catastrophes and survival

- [x] Replace the placeholder catastrophe routine with validated, paid powers operating on actual registry records.
- [x] Apply blast terrain/population effects consistently to cities, armies and map cells, including submerged ruins.
- [x] Reuse settlement reconciliation for surviving capitals/extinction and persist the resulting history.
- [x] Add targeting, affected-area previews, clear consequences and save/load regression checks.

Implemented on codex/catastrophes-and-survival: four disasters at 10 power, shared pure forecast/commit plan, state/type/target-bound review, core/fringe atlas overlay, outside-city survival rule, sunken historical ruins and validated persistent aftermath reports. NPC disaster policies and rebuilding remain future work.

## Completed: holy and arcane orders

- [x] Establish named holy/arcane orders in owned civilizations using canonical Create Order costs.
- [x] Persist each order's realm, patron, founding location and role; expose inspection and clear costs/locks.
- [x] Connect Command Order to a bounded, visible effect and record real outcomes in the Chronicle.

Implemented on `codex/holy-and-arcane-orders`: five chapter roles, canonical founding/command costs, derived combat/fertility/income effects, one command per order per round, saved cooldowns, dormant ruined chapters, owned controls and world roster. Native controls were rendered at 1280×720 and 800×480. NPC founding and chapter relocation/rebuilding remain planned.

## Completed: custom miracle weaving

- [x] Replace the miracle placeholder with named, bounded effects and canonical 5-power spending.
- [x] Add targeting, effect previews, clear durations/limits and real consequences in the shared world.
- [x] Persist effects/history and verify expiry, destruction interactions and save/load without replay.

Implemented on `codex/custom-miracle-weaving`: named Abundance, Leyline and Sanctuary gifts at 5 power in every age, lasting 1–3 completed rounds. Reviewed previews, active roster, map markers and inspection accompany derived fertility, income and local defense effects. Expiry follows combat and demographics; unsuitable terrain, ruined settlements and extinct recipients cancel gifts. Disasters preserve blessings whose resulting targets remain suitable. Save/Load/Continue preserve effects without replay. Screens were inspected at 1280×720 and 800×480.

## Completed: divine avatars

- [x] Establish named avatars with bounded roles, ownership and saved world locations using canonical creation costs (10/7/8 by age).
- [x] Add clear inspection and commands with canonical Command Avatar costs (2/1/1), reviewed targets and real world effects.
- [x] Verify command limits, destruction interactions, persistence and accessible native controls.

Implemented on `codex/divine-avatars`: named manifestations at canonical costs, one living avatar per patron, reviewed adjacent flight, temporary +2 host leadership and one-round blessings without an additional miracle charge. Real marches/battles, host loss, catastrophe previews/casualties, historical fallen records, map stars, roster and saved cooldowns are connected. Native screens were inspected at 1280×720 and 800×480. NPC avatar policy and standalone duels remain future work.

## Completed: in-place race advancement

- [x] Add founder-controlled race evolution using canonical Advance Race costs (8 in Ages 2/3 after age-modifier update).
- [x] Review bounded profile changes and their actual shared effects on existing realms, growth and military capabilities.
- [x] Persist evolution history, preserve existing populations/ownership, and verify save/load and accessible controls.

Implemented on `codex/race-evolution`: six bounded permanent adaptations, founder/live-recipient checks, reviewed shared growth/combat effects, unique presets and per-race cooldowns, preserved world relationships, validated history, legacy defaults and native screens at 1280×720 and 800×480. Central age modifiers implement the revised power balance.

## Planned: derived subraces

- [ ] Create divergent lineages and splinter realms with explicit population/territory transfer and canonical Create Subrace pricing (6 from Age2). In-place advancement must not silently split populations or charge this separate power.

## Next: custom and generated NPC deities

The current six-deity pantheon and ID-specific AI profiles are a baseline. This milestone adds configurable rivals and profile-driven behavior, not just new names or portraits.

- [ ] Add new-world pantheon setup: choose NPC count, include existing presets, create deities manually, generate/roll new deities, review/edit/reroll profiles before starting.
- [ ] Give each deity a stable identity, name, title, domains/portfolios, visual identity, ethos, myth/background and goals.
- [ ] Define editable/generated personalities, strengths, flaws and behavioral traits: aggression, caution, ambition, patience, generosity, territoriality, cooperation and rivalry, with bounded values and understandable descriptions.
- [ ] Configure distinct focuses and weighted priorities for every age: Age 1 terrain/climate, foundations for life and optional expensive early race creation; Age 2 race creation/adaptation, settlement growth, orders and research; Age 3 civilization advancement, military/diplomacy, avatars, miracles and legacy. Allow custom priorities alongside presets.
- [ ] Capture favored races/species/archetypes and their desired traits, anatomy, alignment, preferred biomes, growth/expansion patterns and research affinities. NPC-created peoples and race evolution should reflect their deity's profile rather than a hardcoded deity ID.
- [ ] Connect personality, domains, age focuses and race preferences to actual legal action selection, target choices, saving/spending power and responses to world events. Respect canonical costs, turn rules and ownership; provide safe fallback actions when preferred options are unavailable.
- [ ] Support alliances, grudges and deity/race/realm attitudes using the relationship and diplomacy systems; explain observed choices and changing goals in Pantheon/Chronicle views.
- [ ] Persist the generated pantheon, traits, preferences, age plans and any generation seed. Save/Load/Continue must preserve identities and turn order without rerolling; migrate earlier six-deity worlds safely.
- [ ] Provide local generation/presets that work without external services; any optional AI-assisted generation must produce reviewable, validated profiles and retain a usable fallback.
- [ ] Verify varied NPC counts/profiles, balanced generation, distinct behavior across ages, save compatibility and readable creation/inspection controls at normal and compact sizes.

## Planned: organic advancement of NPC peoples

- [ ] Give NPC races/civilizations natural progress in knowledge/philosophy, magic, warfare, agriculture, naval/logistics and other supported disciplines over completed rounds, beyond direct divine research purchases.
- [ ] Let race traits, culture, population, settlements, resources, environment, age and deity priorities influence rates and branches, so different peoples develop distinct strengths.
- [ ] Tie learning and setbacks to real events: conflict and military experience, trade/contact and knowledge exchange, magical practice, prosperity, isolation, disasters, city sacking, capital relocation, extinction and recovery. Preserve historical discoveries where appropriate rather than arbitrarily rerolling tiers.
- [ ] Define gradual progress thresholds, sensible caps and pacing for each age; natural growth should complement paid divine advancement without duplicate upgrades, free runaway tiers or NPC-only rule bypasses.
- [ ] Show progress, discoveries and their causes in civilization inspection and Chronicle; connect attained tiers to actual growth, wealth, magic/combat and movement effects.
- [ ] Save partial progress and simulation timing; verify once-per-round advancement, older-world migration and Load/Continue without replay, including wars and ruined/extinct realms.

## Later: divine systems and graphical expansion

- [ ] Autonomous NPC military decisions and diplomacy; battle-driven capital relocation/extinction are already implemented.
- [ ] Rebuilding ruined settlements/chapters.
- [ ] Pantheon relationships and richer chronicles.
- [ ] Map overlays and 3D globe presentation, using the same underlying world state.

The interface milestone improves the current atlas and component foundation. A 3D globe and richer world rendering remain separate deliverables so visual polish and simulation completeness can be evaluated independently.
