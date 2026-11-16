# Race Evolution Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans inline, then one independent whole-feature review.

**Goal:** Review and apply permanent in-place race adaptations without disrupting existing civilizations.
**Architecture:** EvolutionRules pure preset/snapshot validation, RaceEvolution authoritative service, optional bounded per-race history, native controls using shared growth/combat.
**Tech Stack:** Godot4.7.2, GDScript, version2 saves.
**Spec:** ../specs/2026-11-15-race-evolution-design.md

## Constraints / review focus
Advance Race costs8 Age2/3; dual-mode subrace creation remains planned. Founder, live recipients, one adaptation/round and each preset once. Preserve all entity IDs/population/ownership and combine live effects. Reject stale reviews, malformed saves, capped/overflow profiles and repeated signal actions. Keep project.godot changes excluded.

## Task1: permanent adaptations and validation
- [x] Write/run failing tests/test_evolution.gd for service, canonical costs, pure preview, ownership/age, six presets, duplicates, cooldown, caps/traits and invariant world records.
- [x] Add scripts/simulation/evolution_rules.gd and race_evolution.gd; registry history/normalization, save-round validation and main node. Verify service scenarios.

## Task2: real effects and persistence
- [x] Write/run failing checks for actual growth/combat, shared-race realms, no immediate demographic change, Load/Continue, legacy/malformed snapshots and reentrancy/stale world reviews.
- [x] Connect inspection/history using existing shared stats; validate evolution chains and temporal bounds. Run tests and previous suites.

## Task3: review controls and delivery
- [x] Write/run failing UI checks for access, free review/cancel, race/preset/name/world invalidation, actual advancement and normal/compact controls.
- [x] Add scripts/ui/evolution_panel.gd, HUD/Races/Guide entries; preserve visible status and fixed Close.
- [x] Independent review/fixes, rendered screens, all suites, docs/roadmap and UIDs; commit locally.

## Ledger
Base b7d500d on codex/race-evolution. User asked to add comprehensive NPC generation/personalities/traits/age/race focuses to roadmap, then execute next item. Added explicit milestone; implementing in-place Advance Race and deferring divergent subraces with correct separate costs.

User added age-based balance and organic NPC advancement roadmap mid-task. Added multiplier regression coverage across all three ages, real creation/shaping spending, and updated existing cost expectations. Service/card/race-tab Age1 gates now follow race creation availability; military/research/evolution remain Age2. Independent review found legacy missing procreation default and numeric evolution patron errors; reproduced before normalizing rates and checking actor type. Evolution save validation compares numeric rates with tolerance for JSON round trips.


Verification: 1,075 checks passed across twelve suites, including95 evolution/age-cost checks; rendered evolution suite95 passed. Reviewed forecast, completed history and forms at1280×720 and800×480, plus Age1 race access. NPC generation and organic advancement explicitly remain planned. New scripts received stable UIDs. Existing editor project.godot changes excluded from staging.
