# NPC Pantheons Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans inline, then one independent whole-feature review.

**Goal:** Configurable, saved NPC personalities and multi-action turns with deliberate saving.
**Architecture:** Pure pantheon.gd profile model/generator, NPC candidate planner and paid loop, optional SessionController new-world config, native setup editor and inspection.
**Tech Stack:** Godot4.7.2, GDScript, version2 saves.
**Spec:** ../specs/2026-11-16-npc-pantheons-design.md

## Constraints/review focus
0–10 NPCs; old no-argument new_game defaults six. Stable IDs/optional legacy profiles, actual canonical spending, no one-action cap. Disabled priorities stay disabled. Validate malicious/malformed profiles before mutation. Stop reentrant/failed/nonpaid loops; preserve selection/scope. No automatic military/diplomacy promises. Existing editor settings excluded.

## Task1: profiles and session persistence
- [x] Red tests/test_pantheons.gd for generation/validation, variable rosters, safe new-game config, optional legacy profiles and Load/Continue.
- [x] Implement scripts/ai/pantheon.gd; GameManager defaults/reset, SessionController config/restore and SaveManager profile/roster validation. Run targeted tests.

## Task2: useful multi-action NPC turns
- [x] Replace old one-action regression expectations with spending/trait/priority/ownership/target/callback/timing scenarios; observe failures before loop implementation.
- [x] Refactor npc_deity_ai.gd into profile-driven candidates, scoring and useful multi-action execution across eight services. Verify costs, preservation and final reasons.

## Task3: world setup and inspection
- [x] Red tests for New Game setup, add/remove/generate/load presets, editor validation, Start/Cancel, free browsing and compact/keyboard controls.
- [x] Add scripts/ui/pantheon_setup.gd, start-menu routing, Pantheon inspection/Guide. Render normal/compact views.
- [x] Independent review/fixes, full suites, documentation/roadmap/UIDs and local commit.

## Ledger
Base00ac527. User authorized next roadmap milestone. Profile foundation and current powers implemented; diplomacy/military/relationships retain separate unchecked items. NPC spending audit established all six stopped after one paid action despite another affordable action. Replace that behavior with repeated useful paid actions and explicit savings policies.

Results:51 NPC and70 pantheon checks pass; independent generated10-NPC council completed20 rounds through all ages with valid saved states. Explicit saves/legacy defaults, custom-ID actions across eight services, variable rosters, reserve/goal policies and keyboard access tested. Independent review found SpinBox internal focus was not revealed, then long deity names truncated unique order suffixes after extinction. Both reproduced red and fixed; order titles now use bounded names, hashed city identity and collision numbering. Compact setup moves generation/preset tools into the scrolling body to preserve editor space. Broader personality and relationship mechanics remain explicitly planned. Existing project.godot edits excluded.

Final verification: all1,211 checks passed across14 suites; rendered pantheon70 checks passed. Screens inspected at1280×720 and800×480. Local milestone ready; no push or merge.
