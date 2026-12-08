# Arcane tree implementation

Execute inline then independent whole-feature review. Spec: ../specs/2026-12-08-arcane-tree-design.md. Base1162401; branch codex/arcane-research. User authorized Arcane update and ongoing routine implementation choices. Existing checkout and project.godot edits preserved; local commit only.

## Review focus
Optional JSON numeric normalization, IDs/prerequisites/progress/carry bounds and active-tradition unlocks; defaults preserve old worlds. One natural Arcane discovery and no same-round cross unlock or callback reentry. Warfare and Arcane study/choices independent. Real growth/defense consume same rules as previews; no stacking inactive traditions or bonuses in wrong terrain. NPC shared cost/turn/disabled priorities. Shared graph configuration must keep Warfare behavior, correct terminology and compact keyboard/fixed actions.

- [x] Red tests/test_arcane_tree.gd command/model coverage; implement arcane_research.gd, TechTree command interface, Registry optional defaults/validation.
- [x] Red natural path/switch/paid/carry/frozen/deity tests; integrate LearningRules/OrganicLearning and NPC path/tradition choices through shared service.
- [x] Red actual growth/battle/save tests; connect Geopolitics and Army/Combat/report validation/presentation/inspection, preserving old reports/defaults.
- [x] Red Arcane graph UI and Warfare regressions; configure/reuse graph panel via Arcane subclass, Research actions, correct inspector/forecast/name labels. Generate UIDs and render normal/compact screens.
- [x] Independent review/fix regressions, full suite, README/roadmap and verification ledger, local commit excluding project.godot.

## Ledger
Ruling: Mage nodes map existing Arcane tiers; side traditions add explicit contextual effects without duplicating historical tier bonuses. Other disciplines' tier cross-links remain until their own tree migrations. Reuse the graph panel with a small configurable Arcane subclass; don't rewrite Warfare commands.
Verification: service presence failed before implementation, model/command tests then26/0. Natural/effect tests failed16 expectations before integration and then56/0. NPC/UI tests failed4 expectations before implementation; complete Arcane suite74/0. Full17-suite runner completed1,402 checks with no failures or script errors. Rendered and inspected Arcane tree/details/keyboard focus at1280×720 and800×480. New resources have UIDs. Independent reviewer found no actionable correctness defects and exercised1,000 accepted randomized combined Warfare/Arcane transitions without invalid output. Adopted minor presentation suggestion: existing growth label now says Agriculture multiplier to distinguish contextual Druid growth. User subsequently requested graphical Civilizations and Pantheon browsers; those follow as separate work after this local commit. Preserve project.godot, no remote operation.