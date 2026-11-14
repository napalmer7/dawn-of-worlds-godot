# NPC World Actions Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans.

**Goal:** NPC turns shape terrain, found realms and advance real research using shared validated actions.

**Architecture:** Explicit actor/target WorldGrid shaping, existing Registry founding, shared TechTree research, and a bounded portfolio-driven NPC planner/executor. Save schema stays version 2.

**Tech Stack:** Godot 4.7.2, GDScript, current rule/event/save services.

**Spec:** ../specs/2026-11-13-npc-world-actions.md

## Constraints and review focus

- At most one paid effect per NPC turn; charge only successful actions.
- Preserve player selection, scope, power and territory; no hidden test behavior in production.
- Validate actor, turn, age, ownership, targets, next research tier and affordability.
- Verify impossible worlds, research saturation, reentrancy, real turn handoff and load without action replay.
- Keep independent demographic fixtures isolated with a passive test helper rather than weakening NPC behavior.

## Task 1: Shared actions and NPC strategy

Files: scripts/simulation/world_grid.gd, scripts/simulation/tech_tree.gd, scripts/ai/npc_deity_ai.gd, tests/test_npc_actions.gd.

- [x] Write/run failing tests for all six terrain portfolios, real founding, research, exact spending and turn handoff.
- [x] Implement explicit shape_land(actor, targets, terrain, scope), research(civ_id, category, deity_id), plan_action() and execute_turn().
- [x] Verify wrong turns, insufficient power, max tiers, no land, selection preservation and action history.

## Task 2: Integration and persistence

Files: scripts/ui/main_hud.gd, tests/helpers/passive_deity_ai.gd, tests/test_geopolitics.gd, tests/run_tests.ps1, README.md, docs/ROADMAP.md.

- [x] Verify real round progression into NPC civilizations/research and save/Continue without replay.
- [x] Show technology tiers in the inspector and isolate demographic test fixtures from independent AI actions.
- [x] Run full suites, render a developed world, request independent review, fix material findings and document scope.

## Execution record

Growth milestone checkpointed locally as 52c5dbf; working on codex/npc-world-actions. Preserve preexisting project.godot edits; do not amend startup PR #1.


Verified: 283 checks pass in all five suites; the NPC suite also passed with the OpenGL renderer. Developed-world atlas and research inspector renders were inspected. Independent review identified outgoing-turn callback replay and nested research double charging; both received failing regression checks, transaction guards and passing verification. GameManager now rejects actions during turn handoff, and TechTree rejects nested research. Test fixtures use a passive helper only in the isolated demographics suite. Player research controls and non-agriculture technology effects remain future work. No save schema change was needed.
