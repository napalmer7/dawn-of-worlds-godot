# Race Synthesizer Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans inline, then one independent whole-feature review.

**Goal:** Full customizable race creation with archetypes and cradle-aware local lore.
**Architecture:** Pure race_synthesis.gd catalog/generator/validation; existing Registry founding and persisted optional metadata; rebuilt race_creation_dialog.gd retains set/get_profile API and founding signal.
**Tech Stack:** Godot4.7.2, GDScript, native controls, version2 saves.
**Spec:** ../specs/2026-11-15-race-synthesizer-design.md

## Constraints and review focus
11 archetypes; free loading/generation; creation12/6/9 onlyonfound. Preserve existing demographics/IDs and evolution snapshots. Roundtrip extended profile, old optional fields, bounds and malformed JSON. Isolated generation RNG. Actual target/form/affordability onsubmit, no stalecradle spend. Responsive normal/compact controls and fixed Close.

## Task1: catalog and saved founding profiles
- [x] Red tests/test_synthesis.gd for all11 catalog profiles/categories, isolated seeded synthesis, cradle-specific myth/culture, validation and actual founding stats/banner/persistence.
- [x] Add scripts/simulation/race_synthesis.gd; extend Registry founding/restore/save validation and inspection. Verify service and legacyworlds.

## Task2: native creator
- [x] Red UI checks for Synthesizer/Archetypes/Current Races, filtering, complete archetype loading, free synthesis/lore/name generation, manualprofile preservation and actual paidfounding.
- [x] Rebuild scripts/ui/race_creation_dialog.gd with bounded richfields, scrolling responsive views/fixedfooter, truecosts, target refresh/stale protection; preserve API.

## Task3: review and delivery
- [x] Red/green regression edgecases, independent review/fixes, rendered1280×720/800×480, all suites.
- [x] Update Guide/README/roadmap, generateUIDs, commit locally excluding project.godot.

## Ledger
Base2350c3d. User screenshots are interaction/feature references; current power balance governs. Offline procedural synthesis works without credentials. Affinity/habitat behavior is intentionally described as profile data until organic NPC progress is implemented. NPC spending audit unchanged; this task focuses race creation.

Rulings: Current Races is read-only inspection; all archetypes load editable copies, while in-place advancement stays separate. Added user-requested branching research milestone with War/Arcane/Knowledge examples and proposed Agriculture/Naval paths, cross-links, racial effects, tradeoffs and legacy migration. Independent review found offscreen keyboard focus and compact popup expansion; reproduced focus failures, added regressions and fixed all scrolling buttons plus refit/wrapped-text measurement. Rendered cards/profile/lore/current-race views at normal and compact sizes. All106 synthesis checks pass both headless and rendered. Full suite target1,181 checks. New UIDs generated; project.godot excluded.
