# Dawn of Worlds development roadmap

Updated December 8, 2026.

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

Current validation: 1,672 automated checks pass across twenty suites, including 165 Agriculture/Naval-tree, 68 Knowledge-tree, 40 browser, 73 Arcane-tree, 62 Warfare-tree, 54 organic-learning, 70 pantheon and 51 multi-action NPC checks. Eight additional CI failure-detection checks pass. Previews, aftermath reports and military/research screens were rendered and inspected at 1280×720 and 800×480. Water shaping protects settlements, ruins and armies; reviewed catastrophes now perform explicit, saved destruction. All five disciplines now have branching paths in the main Research screen. Further research balance and richer naval/agricultural systems remain.

## Age-based power balance

User-directed revision, November15: terraforming/land shaping base5 uses ×1 in Age1, ×1.5 in Age2 and ×2 in Age3 (5/8/10 after rounding up). Creating a race base6 uses ×2/×1/×1.5 (12/6/9), unlocking Age1 creation. From Age2 onward, corruption and subrace evolution use base6 and in-place advancement uses base8 without later-age inflation. Other powers retain their existing costs. The current game has three ages; adding further ages should support the requested later terraforming escalation toward ×3 through the central modifier table. Earlier completed-milestone notes describe their original prices; this revision governs current gameplay.

## Completed: graphical civilization and Pantheon browsers

- [x] Civilizations opens banners/coats of arms only. Select one for a high-level summary at the top with gallery beneath; Details expands only that realm.
- [x] Show nameplate, saved heraldry, race, founder, clickable capital, population, alignment bar and fallen status. Expanded view adds myth, culture, physical profile, adaptations, settlements and deterministic trait-based portrait.
- [x] Own research/skills/focus/economy are collapsed by default; foreign strategy is omitted from view data and rendered controls. Visible Chronicle filters foreign research names while retaining complete saved history.
- [x] Pantheon uses the same gallery → summary → details flow with sigils, identity, power, public lore/traits/personality and links to created realms. Hide internal NPC research/action/reserve goals.
- [x] Keep Back/Close fixed; reflow/scroll galleries and long lore, reveal keyboard focus, preserve identity across save/load, and safely cancel layout work during scene replacement.

Implemented on `codex/graphical-browsers` after user mockup/clarification, December8. Native procedural illustrations use stored identity/heraldry/physical traits without world RNG or network calls. Rendered galleries, summaries, expanded lore and compact layouts inspected at1280×720 and800×480. Spy-earned knowledge remains below.

## Planned: civilization intelligence and espionage

- [ ] Add actual spy/intelligence activities with meaningful cost, eligibility, success/failure and completed reports; no free reveal toggle.
- [ ] Persist which foreign realms, research nodes, skills, focus/doctrine/tradition and economic information the player has learned, with timestamps and clear stale/partial knowledge.
- [ ] Use earned reports to unlock appropriate expanded-browser information; keep unknown data omitted from rendered views.
- [ ] Define disclosure consistently across Chronicle/history, Pantheon, research screens and observed battle reports, preserving complete historical records for later discovery without exposing hidden strategy early.
- [ ] Test knowledge acquisition, ownership changes, expired/stale reports, save/load and UI privacy transitions.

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

## Completed: race synthesizer and fantasy archetypes

- [x] Add Synthesizer, Fantasy Archetypes and Current Races views with civilized/monstrous/aberration filtering.
- [x] Include Humans, High Elves, Mountain Dwarves, Meadow Halflings; Steppe Orcs, Deep Goblins, Cavern Kobolds, Lizardmen, Marsh Troglodytes; Graveborn Revenants and Demonic Chitin Brood.
- [x] Load complete archetype profiles into the synthesizer for customization, with free profile/name/realm generation and editable cradle-aware myth and culture.
- [x] Expose anatomy, senses, cognition, society, lifespan, metabolism, alignment, banner, habitats, traits and bounded military/growth/affinity values. Apply real growth/combat values; apply affinity and inhabited favored habitats to natural learning.
- [x] Persist rich profiles and actual civilization banners, keep legacy worlds compatible, protect against stale founding targets, and verify scrolling controls at 1280×720 and 800×480.

Implemented on `codex/race-synthesizer`. Generation works locally without external services and does not consume simulation randomness. Context uses terrain, coordinates, coast/resources and culture; regenerate explicitly to preserve manual prose. Browsing/loading/generation are free; confirmed founding uses current12/6/9 costs. Current Races and Civilizations inspect stored profiles. Derived subraces and physiological movement/immunity rules remain separate work; organic research affinities now affect learning.

## Completed: configurable NPC pantheons and deliberate spending

- [x] Add new-world setup for0–10 NPC deities, six presets, local seeded generation, adding/removing profiles and editing before starting.
- [x] Persist identity, title, portfolio, color, ethos, myth, behavioral traits and aggression/patience/curiosity controls. Generated profiles vary in personality and explicit spending behavior.
- [x] Add independently editable age weights for shaping, founding races, research, race advancement, founding orders, miracles, avatars and avatar commands. Zero disables an action; personality influences enabled priorities.
- [x] Use preferred terrain, habitats, coastal sites, racial archetypes, alignment and ordered research branches in real legal actions. NPC-created races retain their archetype's physiology, traits and actual combat/growth values.
- [x] Replace the one-action-per-turn restriction with repeated useful paid actions. Spenders exhaust useful affordable options, Frugal profiles retain a reserve, and Patient profiles bank toward an enabled avatar goal. All services enforce canonical costs, ownership and cooldowns; failed/no-effect actions cannot loop or spend.
- [x] Explain budget use and stopping reasons in Chronicle; inspect profiles and all age priorities in Pantheon.
- [x] Validate/save variable councils, generated identities and priorities, restore legacy profiles without rerolling or replaying turns, and verify editor/keyboard controls at1280×720 and800×480.

Implemented on `codex/npc-pantheons`. No-argument new_game retains the six presets; an explicit empty council creates a solo world. Generated ten-NPC worlds completed20 real rounds across all ages with valid saves in independent review. Ordinary actions use shared systems rather than NPC-only cost rules. Long-name order titles retain uniqueness after realm collapse.

## Planned: deeper NPC personality and relationships

- [ ] Expand caution, ambition, generosity, territoriality, cooperation and rivalry into independent strategic controls, beyond the initial three personality values and explicit savings styles.
- [ ] Support alliances, grudges and deity/race/realm attitudes with actual diplomacy and military campaign decisions, including responses to threats and losses.
- [ ] Extend preferred-race customization beyond archetype/biome/alignment/research choices to detailed physiology, growth/expansion tendencies and cultural priorities, integrating organic development and the branching tree.

## Completed: organic civilization learning foundation

- [x] Give living player and NPC realms gradual progress in all five current disciplines from Age 2, beyond paid divine research.
- [x] Let age, population, settlements, racial affinity, cognition, society, supported trait tags, inhabited favored habitats, resources/coasts, orders, blessings and study focus influence learning.
- [x] Use recorded current-round conflict for martial experience, local living cultural contact for diffusion, and sacks/disasters for reduced gains. Ruin/extinction pause progress while preserving discoveries.
- [x] Cap gains at 80 per discipline/round, with thresholds 100/160/240/340 and at most one natural tier per discipline/round. Share rules across player and NPC realms; preserve partial progress after paid advancement.
- [x] Show forecasts, progress, focus and actual causes in Research; inspect all realms' progress in Civilizations and record discoveries in Chronicle. Existing tier effects apply from subsequent rounds.
- [x] Save partial progress, causes and completed-round timing; support older worlds and Load/Continue without replay. Freeze neighbor tiers to avoid ordering cascades.

Implemented on `codex/organic-learning`. Natural study resolves after combat and demographics/income, before blessing expiry. Free player focus and enabled NPC research preferences each grant the same +3 base points. Trade networks, independent magical practice, rebuilding/recovery mechanics and deeper diplomacy remain separate; local adjacency represents contact only. Learning now supports Warfare, Arcane and Knowledge graphs; Agriculture and Naval now have four paths each.

## Completed: first Warfare research tree

- [x] Deliver three connected paths from Stone: existing Bronze/Iron/Steel/Mithril equipment, Archery/Ironwood/Composite Bows/Runic Bows, and Husbandry/Scouting/Cavalry/War Beasts.
- [x] Enforce real Knowledge/Arcane/Agriculture cross-prerequisites, shared advancement costs and player/NPC ownership/turn rules.
- [x] Support per-node natural progress, selectable study paths, paid discoveries, frozen same-round prerequisites and saved optional metadata without replacing historical equipment tiers.
- [x] Add selectable realm doctrines with actual ranged/wall and mounted/rough-terrain tradeoffs; apply supported racial senses, locomotion and cognition. Report tactics and racial fit separately from existing equipment/racial bonuses.
- [x] Provide a connected Warfare graph with node states, costs, prerequisites, race fit and study/doctrine controls; compact scrolling and keyboard access preserve fixed Close.

Implemented on `codex/warfare-research`. This is the first playable slice of branching research, not completion of the full multi-discipline milestone. Arcane and Knowledge are now delivered below. Agriculture and Naval are now delivered with compatible primary-path migration and cross-links. No flying units, movement changes, mana spending or upkeep were introduced by Warfare nodes.

## Completed: Arcane research tree

- [x] Deliver Spiritualism with Mage, Druid and Divine/Pact paths, cross-discipline prerequisites and thirteen connected nodes, reusing the Warfare graph controls.
- [x] Preserve historical Mage tiers and saved effects; add optional Arcane discoveries, per-node natural study and active tradition. Player/NPC use shared legal commands and costs.
- [x] Apply real Druid terrain/skin-based growth, forest/swamp defense, and Divine inhabited-city/field defense with separate racial fit in actual battles and saved reports.
- [x] Show node prerequisites, profile fit, progress/forecasts, free study/tradition controls, and compact keyboard navigation. Validate old saves/reports, bounded carry and once-per-round/frozen prerequisites.

Implemented on `codex/arcane-research`. Mage: Arcane Weaving → Leyline Mastery → High Wizardry → Astral Ascension. Druid: Naturalism → Druidcraft → Wild Magic → Worldsong. Divine/Pacts: Apostate → Cleric → Covenant Wards → Eternal Pact. Apostate is a chosen covenant without forced alignment. Only one side tradition is active, alongside shared Mage tiers and independent Warfare doctrine. Independent review found no correctness defect; 1,000 accepted randomized learning transitions stayed valid. Knowledge is now delivered below; Agriculture and Naval are now delivered below.

## Completed: CI reliability and unified Knowledge research

- [x] Pin official Godot4.7.2 plus archive checksum; strictly verify editor import and all suites, including zero-exit errors and missing completion. Upload failure logs.
- [x] Exercise wrong-version, import/suite error, native failure and missing-completion cases with eight fake-engine checks.
- [x] Add thirteen Knowledge nodes, optional validated save metadata, canonical player/NPC commands, cultural preferences, frozen natural learning and capped carry.
- [x] Apply one active Infrastructure/Scholarship policy with real growth, entirely dry-land march and other-discipline learning effects; preserve historical Writing income and old saves.
- [x] Open all disciplines directly in one graph screen, preserve free study focus/path/choice controls and remove duplicate tier cards/popups.
- [x] Inspect all five disciplines at1280×720 and800×480; test purchases, costs, ownership, saves, NPC fallback, keyboard and scene teardown.

Implemented on `codex/ci-and-knowledge`. Agriculture/Naval have since gained four branches each in the following milestone. Existing numeric tier caches preserve historical primary-path effects and cross-links, while player-facing research uses discovery nodes. The workflow is configured and locally verified; its first remote run follows submission.

## Completed: Agriculture and Naval branching research


All five disciplines now use branching discoveries in the unified Research screen. Agriculture and Naval each have seventeen nodes and one active policy, with real simulation effects and compatible historical primary paths.

- [x] Deliver War specializations and their first connected tree (above): metallurgy, ranged through Runic Bows, mounted through War Beasts, shared Stone root and cross-discipline prerequisites. All paths can be learned; one doctrine is active at a time.
- [x] Deliver Arcane specializations and shared-root graph (above), including Mage, Druid and Divine/Pact nodes, real tradition effects, prerequisites and saved natural research.
- [x] Deliver Knowledge specializations: Writing through Great Archives, Infrastructure through Imperial Networks, Scholarship through Universal Scholarship; cross-links and real growth, dry-land movement and other-discipline learning policies.
- [x] Deliver Agriculture branches with shared Foodways roots: Seed Keeping → Crop Rotation → Selective Breeding → Living Granaries; Irrigation → Canals → Reservoirs → Watershed Stewardship; Pastoralism → Animal Husbandry → Managed Pastures → Great Herds; Foraging → Herbalism → Agroforestry → Sacred Groves.
- [x] Deliver Seamanship/Naval branches with shared Watercraft roots: Coastal Sailing → Navigation → Ocean Voyaging → Celestial Navigation; Fishing Boats → Trade Galleys → Merchant Fleets → Maritime Networks; Boarding Tactics → War Galleys → Heavy Warships → Mithrilclads; Boatbuilding → Drydocks → Reinforced Hulls → Sky-Skiffs.
- [x] Connect new nodes to Writing, Warfare, Navigation and Mage foundations, including Mithrilclads → Mithril and Sky-Skiffs → High Wizardry + Navigation. Preserve historical Arcane/Warfare/Knowledge prerequisites on equivalent primary nodes.
- [x] Apply bounded freshwater irrigation/resilience, terrain-dependent pastoral/foraging growth, coastal Trade income, water combat and Shipbuilding water-route movement. Show real effects, profile fit, poor-terrain and heavy-hull shallows penalties.
- [x] Give all five disciplines connected nodes with explicit costs, prerequisites, caps and actual effects, while preserving primary effects.
- [x] Link delivered research to supported physiology, locomotion, senses, culture, habitats and affinity. Explain bounded fit and penalties; avoid race-name checks.
- [x] Deliver contextual Warfare tactics: mounted terrain penalties, ranged/wall tradeoffs and racial senses/locomotion modifiers. Apply them to actual realm armies and garrisons and expose separate battle-report fields. Distinct unit types and their upkeep remain future work.
- [x] Extend natural study and NPC cultural/physiological path selection to Agriculture/Naval, with legal fallback, disabled spending priorities, frozen prerequisites, separate progress and no replay.
- [x] Replace the old tier-card screen with one five-discipline node interface: branching Warfare/Arcane/Knowledge/Agriculture/Naval, named prerequisites, natural focus, costs, racial fit, keyboard and compact scrolling.
- [x] Migrate existing Agriculture/Naval primary progress into equivalent discoveries, retaining benefits, army water legality and saved history. Validate optional metadata, bounded carry, reports and Save/Load/Continue.
- [ ] Continue playtesting alternative builds and long-run balance across growth, wealth, movement and combat; initial automated checks cover all delivered policies and cross-links.

Implemented on the current development branch after Knowledge. Four-lane graphs fit all paths at1280×720 and scroll/reveal the fourth lane at800×480. Native previews are in docs/screenshots/research-agriculture* and research-naval*. The old single-chain adapter is removed. Independent review identified study-focus age/resolution locks; regressions now cover Age1, research callbacks and battle resolution.

## Next: deeper research systems and balance

- [ ] Expand agriculture beyond growth modifiers: food storage/security, famine, resource consumption, medicine and climate recovery with explicit saved costs and limits.
- [ ] Add distinct naval units, hull capacity, supply/upkeep, diplomatic trade networks and flying-vessel rules before promising those capabilities.
- [ ] Consider additional side-to-side prerequisites (such as Herbalism into Druidcraft) with an explicit compatibility plan for existing saves.
- [ ] Extend long-run balance/playtesting and polish dense compact research information.

## Later: divine systems and graphical expansion

- [ ] Autonomous NPC military decisions and diplomacy; battle-driven capital relocation/extinction are already implemented.
- [ ] Rebuilding ruined settlements/chapters.
- [ ] Pantheon relationships and richer chronicles.
- [ ] Map overlays and 3D globe presentation, using the same underlying world state.

The interface milestone improves the current atlas and component foundation. A 3D globe and richer world rendering remain separate deliverables so visual polish and simulation completeness can be evaluated independently.
