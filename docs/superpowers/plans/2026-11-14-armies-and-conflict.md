# Armies and Conflict Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans inline; one independent whole-feature review at completion.

**Goal:** Make armies, travel, battles and settlement consequences playable and persistent.

**Architecture:** Registry owns army records; ArmySystem validates commands and simulates completed rounds. CombatEngine computes detailed reports; Registry reconciles settlements. Native themed controls call shared services.

**Tech Stack:** Godot4.7.2, GDScript, version2 saves and existing event bus.

**Spec:** ../specs/2026-11-14-armies-and-conflict-design.md

## Constraints / review focus

Preserve project.godot editor changes. No NPC war policy, catastrophe UI or conquest rules. Canonical Command City4/3 and decisive margin5. Guard callback replay and duplicate completed rounds. Save validation must cover origin/realm/cell links and older missing fields. Do not leave ruined capitals, cell populations or army occupancy inconsistent. Report events follow commits; terrain changes cannot strand forces.

## Task 1: Authoritative forces and mobilization

- [x] Failing tests in tests/test_armies.gd for ArmySystem presence, owned/age/affordable muster, exact4/3 cost, duplicate cells/origins, pure eligibility and callback replay.
- [x] Add Registry armies/last_military_round capture/restore/validation and settlement reconciliation. New service scripts/simulation/army_system.gd exposes muster_error(city_id, actor), muster(city_id, actor), order_error(army_id,target,actor), order_march(army_id,target,actor), hold(army_id,actor), find_route(army,target), simulate_round(round,age,year).
- [x] Wire ArmySystem into main.tscn and GameManager before Geopolitics. Verify/migrate optional entity fields without changing schema version.

## Task 2: Routes and real conflict

- [x] Red tests for wrap, tiers1–5 transit/speed, unreachable/friendly blocks, repeat timing, damage thresholds, field casualties, capital relocation/extinction, research/race/terrain/wall/fatigue effects and water shaping safety.
- [x] Add pure CombatEngine.calculate_battle(attacker,defender,cell,att_roll,def_roll); resolve_battle rolls actual2d6 and returns data without precommit signal. ArmySystem applies reports, fatigue, losses and Chronicle entries atomically. Test helper provides deterministic rolls without production test flags.
- [x] Verify actual round progression, save/load/Continue, invalid army records and historical reports. Checkpoint only when service tests and prior suites pass.

## Task 3: Military controls and reports

- [x] Red UI tests for Armies/Cities entry points, selectors, costs/locks, issuing/holding orders, report reopening, markers/survey and compact geometry.
- [x] Add army_panel.gd PopupPanel and replace battle_modal.gd placeholder with a detailed scrolling report. Connect HUD, powers dock, atlas banners/ruins and inspector labels; update prepared research descriptions now combat/logistics are connected.
- [x] Render normal/compact military and battle screens. Request independent review, fix material findings through red/green regression checks. Run all suites, update README/roadmap, generate new script UIDs and commit feature.

## Ledger

Base f5e38b9 on codex/armies-and-conflict. Prior full suite395 green. Existing feature checkout retained; user's project.godot changes remain unstaged. Implement inline using the established session workflow.


Results: 143 army checks plus the previous395 pass (538 total). Initial service/HUD checks failed on missing functionality before implementation. Deterministic service tests cover margins -1/0/1/4/5, garrisons/field armies, live modifiers, fatigue, exact4/3 costs, actual End Turn, speed tiers, wrap/water limits, relocation/extinction and saved reports. Rendered normal/compact controls, battle reports and atlas banners/ruins were inspected. OpenGL checks also pass.

Rulings: realms with the same creator deity are friendly until diplomacy is implemented. Friendly blockers are excluded from BFS; already-issued orders wait when only friendly occupancy blocks the route. Independent review exposed army/city ownership collisions, blocked shortest paths despite legal detours, and malformed saved reports. Regression checks failed before fixes. Race and automatic settlement founding now avoid occupied sites; battle reconciliation targets the actual city realm even when an allied realm supplies its garrison. Structured reports have dedicated validation and a presentation guard. Capital/extinction save invariants are checked. The Chronicle suppresses its legacy duplicate battle line when a committed structured entry exists.

No schema version bump: armies/watermark are optional in existing version2, and old saves load as empty forces. User project.godot editor settings remain unstaged. NPC war policy, mana spending, diplomacy, dedicated catastrophes and visual redesign remain explicit later work.
