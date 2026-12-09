# Agriculture and Naval Implementation Plan

> For agentic workers: execute inline using superpowers:executing-plans, with one independent whole-batch review after implementation.

Goal: complete the remaining branching disciplines with real simulation effects and compatible saves.
Architecture: two rule models share bounded optional metadata mechanics; existing TechTree services and unified renderer dispatch all five real trees. Preserve primary caches; extend natural-learning definitions and effect queries.
Tech stack: GDScript, Godot4.7.2, existing PowerShell strict CI runner.
Spec: ../specs/2026-12-08-agriculture-naval-design.md.

Global constraints:6/4 power Ages2/3; thresholds100/160/240/340, cap80; one discovery/discipline/round, frozen prerequisites, side work retained, learned side progress0. Legacy primary effects and project.godot unchanged. No push/merge.

Review focus: JSON numeric normalization and invalid metadata; saves containing armies on water; inland/coastal and freshwater/ocean distinction; inactive policies and primary/side double-counting; future-node progress, four-lane focus and scene teardown. No invented food inventory, diplomatic trade, ship classes or flight.

- [x] Add failing tests/test_agriculture_naval.gd for both17-node definitions, metadata migration/validation, commands, costs, skipped/foreign/reentry choices. Implement branching_research.gd shared metadata helper, agriculture_research.gd, naval_research.gd, TechTree descriptor/commands and registry integration. Verify targeted model tests.
- [x] Add red natural-round, cross prerequisite, paid work, capped carry, Save/Load/Continue and NPC cultural/fallback/disabled cases. Extend LearningRules/OrganicLearning and NPC dispatch. Verify targeted suites.
- [x] Add red actual growth/freshwater/trade income, mixed/dry marches, water/deep/shallow/inland combat and report persistence tests. Integrate Geopolitics, ArmySystem, CombatEngine, BattleReport validation/presentation. Preserve old global tier5 movement and army legality.
- [x] Add red four-lane UI/compact/long-name browser cases. Generalize renderer dimensions/root/policy, remove unused linear adapter, migrate transitional UI assertions to named nodes. Own strategy includes new policies; foreign data remains empty. Render/inspect at1280x720 and800x480.
- [x] Independent review; resolve findings with regressions; strict editor/import/full suite, docs and roadmap evidence; local commit on current development branch.

Ledger: retain current codex/ci-and-knowledge workspace/branch for the next authorized roadmap batch; no worktree/branch churn. User has repeatedly handed implementation decisions to us. The concrete design above follows the requested roadmap paths and established interaction; provisional effect values are builder rulings. Existing cross-links map to primary equivalents rather than retroactively invalidating older worlds.

Completed ledger:
- Model/command red1/1, green39/0; natural/NPC red70/17, green70/0.
- Real-effect red97/10; integrations passed. Save-report comparison normalizes expected JSON numbers rather than comparing runtime int variants to parsed floats; persisted numeric values and validated report fields remain unchanged.
- UI17-node/policy/fourth-lane regressions, all side-node endpoints, caps and metadata completeness exercised. Four paths now fit together at1280x720, with both-axis focus reveal at800x480; six refreshed native screenshots inspected.
- Independent whole-batch review found one shared-focus lock defect. Six regressions failed for Age1, research callback reentry and ArmySystem busy across both new disciplines; common research guard now passes all. Army inspector displays the actual route-specific budget.
- Final strict Godot4.7.2 editor/import and20 regression suites:1,672 checks,0 failures, no script errors. New suite165/0. Current branch codex/ci-and-knowledge, base5b52b0b. Existing project.godot preserved. Local commit only; no remote publish/merge.

CI failure contract rerun with twenty suites:8 checks,0 failures. Actual engine logs were preserved/restored after fake-engine checks. Final native fourth-lane compact screenshots inspected; git diff --check clean.
