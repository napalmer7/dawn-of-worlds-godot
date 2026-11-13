# Civilization Foundation Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans for implementation.

**Goal:** Race creation, linked founding civilization/city, inspection and compatible persistence.

**Architecture:** CivilizationRegistry scene service owns entities/transaction; RaceCreationDialog and PowersPanel expose it; version-2 saves validate relations and migrate version 1.

**Tech Stack:** Godot 4.7.2, GDScript, existing shared theme and JSON.

**Spec:** ../specs/2026-11-13-civilization-foundation.md

## Global constraints

- Age 2/3 costs 6/8; starting population 500; technology tier 1.
- Preserve old saves, current scene paths and existing gameplay.
- Cancel/invalid actions never spend power or leave partial entities.
- Defer growth, expansion, NPC civilizations and research to later steps.

## Review focus

- Stale dialog target, duplicate submits, cancellation and atomic spending.
- Missing/duplicate IDs, dangling capitals/races/city ownership and cell mismatches.
- Loading version-1 empty worlds and preventing populated worlds from losing entities.
- Reset and repeated load/new-game transitions.
- Scrolling form submission and inspection at 800×480.

## Task 1: Founding and persistence

Files: scripts/simulation/civilization_registry.gd, scripts/simulation/save_manager.gd, scripts/core/session_controller.gd, scenes/main.tscn, scripts/simulation/world_grid.gd, tests/test_civilizations.gd.

- [x] Write and run failing founding/validation/round-trip/migration tests.
- [x] Implement creation_error(), found_race(), capture_entities(), restore_entities() and static validate_entities(); integrate scene and version-2 saves.
- [x] Verify tests and existing suites.

## Task 2: Creation and inspection UI

Files: scripts/ui/race_creation_dialog.gd, scripts/ui/powers_panel.gd, scripts/ui/main_hud.gd, tests/test_civilizations.gd, tests/run_tests.ps1.

- [x] Test real form submission, Age 1 lock, target validation, inspector and compact layout.
- [x] Implement themed creation dialog, Races category and civilization inspector; update survey and chronicle feedback.
- [x] Render screenshots, request independent review, fix material findings and run all suites. Update README and roadmap.

## Execution record

Accepted interface work was checkpointed locally as commit 186da56; current branch codex/civilization-foundation. Startup PR #1 is unchanged. Preserve the user's uncommitted project.godot editor changes.

## Verification record

- 47 session, 45 interface and 44 civilization checks pass (136 total). Civilization suite also passes with the OpenGL renderer.
- Tested Age 1/2/3, invalid/water/occupied targets, multiple selection, cancellation, blank names, invalid profiles, insufficient power, duplicate founding, independent realms, exact costs, history, inspection, reset, populated-world Load/Continue, version-1 migration and broken-reference rejection.
- Inspected default creation form, compact 800×480 form with fixed confirmation footer, city survey/marker and populated civilization inspector.
- Compact PopupPanel sizing initially used stale wrapped-label heights. The form is fitted after layout, with scene/visibility guards for deferred callbacks.
- Independent review found generic ocean/deep_ocean ripples could submerge cities outside the protected radius and invalidate saves. Reproduced with a failing test, matched the guard to the actual ripple radius, then reran all suites successfully. No additional material findings.
- Ruling: preserve terrain-only version-1 saves through validated migration; populated version-2 files require linked records and matching cell ownership/populations. Do not overwrite corrupt saves with partial state.
- Ruling: block settlement submergence for now rather than invent destruction/relocation behavior ahead of its milestone.
