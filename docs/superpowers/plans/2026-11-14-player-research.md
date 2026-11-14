# Player Research Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans to implement this plan inline, then request one independent review.

**Goal:** Let players research real technologies and receive visible, saved demographic and knowledge benefits.

**Architecture:** Shared pure research validation/effect queries, an existing themed modal entry point, and knowledge income in the once-per-round settlement simulation.

**Tech Stack:** Godot 4.7.2, GDScript, native controls, existing version-2 saves.

**Spec:** ../specs/2026-11-14-player-research-design.md

## Global constraints and review focus

Canonical research costs 6/4; no skipped tiers. Only player-founded realms with active cities. UI must refresh after synchronous transaction signals, preserve context/focus, fit compact windows and reject stale button submissions. Wealth defaults to zero in old saves and must not accrue on load, repeat simulation, or a town's founding round. Preserve project.godot changes.

## Task 1: Shared effects and settlement wealth

Files: scripts/simulation/tech_tree.gd, civilization_registry.gd, geopolitics.gd; tests/test_research.gd.

- [x] Write failing assertions for pure research_error(), all-five-tier effect values, philosophy income (5/15/30/60), no duplicate income, ruined/new towns, and optional integer wealth validation/restore.
- [x] Extract research_error(civ_id: String, category: String, deity_id: String) -> String; research() consumes it before its transaction lock. Add get_effects(tiers: Dictionary) -> Dictionary and branch_effects(category: String, tier: int) -> Dictionary; retain established combat results.
- [x] Add city wealth default/normalization/validation (0..2147483647); apply bonus to existing active cities in simulate_round; use central agriculture multiplier.
- [x] Run test_research and prior suites, expecting all checks to pass. Checkpoint shared effects.

## Task 2: Player research screen

Files: scripts/ui/tech_tree_modal.gd, main_hud.gd, powers_panel.gd; tests/test_research.gd, tests/run_tests.ps1.

- [x] Write failing UI checks for navigation, free browsing, owned realm selection, five tier states, actual purchases/costs/history, all branches/caps, affordability and age/turn locks, stale submissions and persistence.
- [x] Replace unused Window stub with PopupPanel, using fixed header, realm picker, HFlow branches, five scrolling tier cards and fixed Close. Expose open_for_civilization(civ_id: String = ""), refresh_state(), and guarded research_technology(civ_id, category, tier) routing to shared service.
- [x] Connect HUD Research and Races → Research entry points. Add wealth/technology effect inspection and Guide text. Queue visible refreshes from state events, without rebuilding focused controls.
- [x] Verify save/load/Continue, normal and compact layout bounds and keyboard-focus reachability. Add the sixth regression suite. Render and inspect screens.
- [x] Request independent review; red/green test material findings, run the full suite, update README/roadmap and checkpoint the feature.

## Execution ledger

Baseline: all 283 checks passed. Prior NPC work checkpointed as 0244ec1. Working on codex/player-research in the existing feature checkout; user editor settings remain unstaged. Continue the session's established inline workflow without creating an additional checkout or asking again for routine implementation decisions.


Execution results: shared-effect tests first failed on the missing API, then passed after implementation. HUD tests first failed on the missing research screen. Knowledge income, new-town delay, overflow cap, nonzero wealth save/load/Continue and invalid legacy values pass. Long realm names exposed OptionButton minimum width; clipping fixes the compact layout. Visual inspection exposed focus scrolling that hid the next upgrade; a failing bounds assertion and explicit popup-local card scrolling fix it. Independent review found stale Guide instructions, now corrected; unused scene root also matches the PopupPanel controller. All 395 checks pass across six suites; normal/compact renders inspected. No product configuration changes. Deferred battle/travel/mana uses remain explicit rather than marking those roadmap items complete.
