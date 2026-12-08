# Population and Expansion Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans for implementation.

**Goal:** Grow mortal populations and connected settlements once per complete round.

**Architecture:** Geopolitics scene service consumes registry/world state during GameManager.conclude_round; registry snapshots persist a simulation watermark. Map/inspector render authoritative cells and cities.

**Tech Stack:** Godot 4.7.2, GDScript, existing version-2 JSON saves.

**Spec:** ../specs/2026-11-13-population-expansion.md

## Global constraints

- Preserve existing saves and scene paths.
- Population/cell records remain synchronized; migration conserves population.
- No rival claims, water crossings, growth on load or duplicate simulation.
- Keep NPC action/research/diplomacy features deferred.

## Review focus

- Round completion versus individual turn, initial scene entry and load/Continue.
- Old saves without fertility or simulation metadata; invalid rate/round values.
- Contested frontiers, wrap boundaries, water-created disconnections and ruined cities.
- Town IDs, capital preservation, migration counts and first growth timing.
- Accurate inspector totals and water-cleared territory visibility.

## Task 1: Round simulation and persistence

Files: scripts/simulation/geopolitics.gd, scripts/simulation/civilization_registry.gd, scripts/core/game_manager.gd, scripts/simulation/save_manager.gd, scenes/main.tscn, tests/test_geopolitics.gd.

- [x] Write/run failing real-round growth, claims, migration, deduplication and save/restore tests.
- [x] Implement simulate_round(round_number, age, year), growth_rate(), adjacent_indices(), connected-land expansion, settlement migration and persisted last_simulated_round.
- [x] Verify exact counts, edge cases and existing suites.

## Task 2: Visible realms and settlements

Files: scripts/ui/main_hud.gd, scripts/simulation/world_grid.gd, tests/run_tests.ps1, README.md, docs/ROADMAP.md.

- [x] Test all-city inspector totals, owned-cell survey, and clearing uninhabited claims on submergence.
- [x] Render territory ownership and show growth, totals and settlement lists; log completed-round summaries.
- [x] Run complete suites, inspect rendered results and independently review; fix material findings and document defaults.

## Execution record

Founding work was checkpointed locally as a96d8dd; branch codex/population-expansion. Existing user project.godot edits remain outside feature commits. Startup PR #1 is unchanged.

## Verification and review

- 47 session, 45 interface, 44 founding and 55 geopolitics checks pass (191 total); geopolitics checks also pass with the OpenGL renderer.
- Real round tests cover exact growth, migration conservation, next-round town growth, capital preservation, once-only execution, age transitions, saturation, rival claims, rotated priority, longitude wrapping, disconnected land, zero/ruined populations, old populated saves and no catch-up on load.
- Name/ID boundary tests reproduced invalid generated town records; names are now bounded and IDs use round, cell and realm hash to fit existing save constraints.
- Inspected rendered owned territory, three-settlement map and populated realm inspector.
- Independent review found cross-water migration between two inhabited components. Added a failing reproduction, associated each candidate site with a donor in the same land component, and reran the full suite. No additional material findings.
- Ruling: keep version-2 saves backward compatible with optional watermark/growth metadata rather than bumping the schema for additive fields. Last simulated round must precede the saved active round.
- Ruling: use deterministic thresholds instead of the TypeScript settlement chance, and migrate existing people instead of spawning extra settlers. These balance defaults are stated in the design and README.
