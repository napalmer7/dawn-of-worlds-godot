# Dawn of Worlds development roadmap

Updated November 13, 2026.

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
- [x] Make displayed costs agree with actual deductions. Current decision: keep specification costs (5/6/8); scope and multi-cell discounts remain a separate balance change.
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

## Next: playable civilization loop

First deliverable: select suitable land in Age 2, create a race, establish its civilization and founding city, inspect the result, and save/reload it. Connect growth, expansion, NPC world changes and research after that foundation works.

- [x] Create a sentient race, its civilization, and a cradle city from the interface. Implemented on `codex/civilization-foundation`: Age 2/3 costs 6/8, configurable profile and names, population 500, heraldry, map marker, survey, inspector and history entry.
- [x] Persist entity ownership and relationships in the save schema. Version 2 validates linked entities; version-1 empty-world saves migrate on load.
- [x] Connect population growth and settlement expansion to round completion. Implemented on `codex/population-expansion`: fertility/terrain/agriculture-based growth, connected frontier claims, population-conserving town founding, visible borders, all-settlement inspection and saved simulation metadata.
- [x] Make NPC actions produce visible world changes. Implemented on `codex/npc-world-actions`: all six deities shape land, found owned realms and research real technologies, with protected territory and truthful history.
- [ ] Connect player technology research controls and remaining effects. Shared research validation, NPC research, inspector tiers and agriculture growth effects are implemented.

Current validation: 283 automated checks pass across sessions, interface, civilization, geopolitics and NPC suites. The next implementation step is player research controls and remaining technology effects. City submergence remains blocked until destruction/relocation rules can keep entity records consistent; water shaping releases uninhabited claims.

## Deferred: interface polish and possible redesign

- [ ] Revisit the overall gameplay composition and visual direction with player feedback once the civilization loop is usable.
- [ ] Refine map presentation, information density, navigation, action cards and component interactions around real gameplay needs.
- [ ] Improve compact-window usability and reduce reliance on nested scrolling.
- [ ] Review consistency across the start/load menus and newly implemented gameplay dialogs.
- [ ] Obtain player approval of the revised visual direction before treating the interface as final.

This remains a distinct milestone. Acceptance of the current functional interface does not close the remaining visual work.

## Later: conflict, divine systems, and graphical expansion

- [ ] Armies, movement, combat consequences, and battle presentation.
- [ ] Catastrophes, extinction, and capital relocation.
- [ ] Orders, miracles, avatars, and race evolution.
- [ ] Pantheon relationships and richer chronicles.
- [ ] Map overlays and 3D globe presentation, using the same underlying world state.

The interface milestone improves the current atlas and component foundation. A 3D globe and richer world rendering remain separate deliverables so visual polish and simulation completeness can be evaluated independently.
