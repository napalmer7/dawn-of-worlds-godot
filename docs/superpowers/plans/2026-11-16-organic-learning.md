# Organic Learning Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans inline, then one independent whole-feature review.

**Goal:** Gradual, saved, explainable natural advancement shared by all living civilizations.
**Architecture:** Pure learning_rules.gd forecast/validation, organic_learning.gd completed-round commit/focus, registry optional metadata, shared tiers and UI effects.
**Tech Stack:** Godot4.7.2, GDScript, version2 saves.
**Spec:** ../specs/2026-11-16-organic-learning-design.md

## Constraints/review focus
Thresholds100/160/240/340, max80 gain and one natural tier/branch/round. All realms equal; NPC and player focus +3. Freeze neighboring tiers to avoid ordering cascades. No retroactive income/growth; guard watermark/reentrancy. Preserve partial paid progress, max-tier zero, ruin pauses and old-world defaults. Current-round event causes only. No hidden trade or branch-tree claims; preserve editor config.

## Task1: forecasts and completed-round state
- [x] Red tests/test_learning.gd for service, pure forecast, affinity/culture/resources, thresholds/remainders, equal player/NPC rules, ordering, no power use and repeated-round rejection.
- [x] Add learning_rules.gd and organic_learning.gd, Registry metadata and validation, Save temporal checks and main/GameManager wiring. Run targeted tests.

## Task2: shared effects, events and persistence
- [x] Red tests for actual tier effects, paid progress preservation, caps, paused/extinct recipients, conflict/disaster/contact causes, frozen diffusion, Save/Load/Continue and malformed/legacy fields.
- [x] Integrate TechTree max-tier clearing and existing structured report causes; verify progress doesn't replay or retroactively award income.

## Task3: inspection and delivery
- [x] Red UI tests for research progress/forecast/focus, free focus/ownership, compact layout and civilization inspection.
- [x] Add UI controls and updated synthesis affinity descriptions. Independent review/fixes; rendered screens, full suite, docs/roadmap/UIDs and local commit.

## Ledger
Base8e637f3. User authorized continuing list. Current linear branches are reused as learning outcomes; branch graphs remain next. Natural learning applies equally to player and NPC realms. Contact is local adjacency, not an invented trade system. Save metadata optional and old progress zero.
Delivery verification: Godot 4.7.2, 15-suite runner (including 54 learning checks), plus rendered Research details/next tier/focus and Civilizations at 1280×720 and 800×480. Pure forecasts, real battle/disaster effects, save roundtrips, old-world defaults and compact keyboard controls covered. New scripts have resource UIDs. Only explicitly selected feature files are committed; preexisting project.godot editor changes remain untouched.

Independent whole-feature review found one P2: a new catastrophe touching an unchanged empty ruin halved a distant surviving realm's learning. Added a real catastrophe regression (54 checks, one failure before fix); disruption now requires population loss or a newly ruined settlement. Independent scratch reproduction confirmed the fix and the reviewer found no other actionable defects. Full regression rerun before commit. No push/merge is part of this delivery.