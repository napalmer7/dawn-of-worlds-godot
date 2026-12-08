# Catastrophes Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans inline, followed by one independent feature review.

**Goal:** Deliver reviewed, paid disasters with accurate survival outcomes and persistent reports.

**Architecture:** CatastropheSystem builds pure plans, commits validated plans and records effects. CatastropheReport validates saved summaries; native popup and atlas overlays present predictions and results.

**Tech Stack:** Godot4.7.2, GDScript, existing version2 saves and native controls.

**Spec:** ../specs/2026-11-14-catastrophes-design.md

## Global constraints / review focus

Cost10, radius3.8 and core<2.0; no outside active city means collapse. Preview never mutates live records. Submerged ruins must retain valid ownership/city links. Reports must match actual commits, reject malformed saves and never replay on load. Reject stale reviewed plans, nested casts and turn-ending during spend notification. Preserve user project.godot edits.

## Task1: Shared disaster plans and consistent survivors

- [x] Write failing tests/test_catastrophes.gd for preview API/purity, target/radius/wrap and each type, exact casualties, outside survival/collapse, army removal, costs/turn/stale/reentrant guards.
- [x] Replace catastrophe_system.gd with preview(index,type), invocation_error(index,type,actor), unleash_catastrophe(index,type,actor,expected_signature). Return plans containing updates and a serializable consequence report. Use identical planning for forecast/commit.
- [x] Allow submerged ruins in Registry validation, retain dry-land requirement for active cities. Integrate existing reconciliation, remote army removal and safe capital selection. Guard GameManager power notification against reentrant actions/turn endings.
- [x] Verify all service checks and existing suites, including save/load/Continue of drowned cities and structured report validation.

## Task2: Review controls, atlas preview and historical reports

- [x] Add failing UI tests for navigation/Miracles entry, selection/type changes, review-before-cast, pure cancellation, stale review, price/locks, overlay clearing and report persistence.
- [x] Create catastrophe_panel.gd and catastrophe_report.gd; add HUD/powers entry points and WorldGrid transient preview overlay. Right-aligned fixed header/footer with scrolling content; no saved overlay.
- [x] Verify1280×720 and800×480, keyboard reachability, and actual costs/effects via button actions. Render and inspect normal/compact preview/report/map states.
- [x] Request independent review; reproduce/fix material findings through regression checks. Run complete suites, update README/roadmap/Guide, generate UIDs and checkpoint feature.

## Ledger

Base de44dfd, branch codex/catastrophes-and-survival; prior538 checks green. Existing feature checkout retained, project.godot editor changes excluded. Execute the established workflow without redundant design/permission check-ins.


Results:109 catastrophe checks plus prior538 pass (647 total). Red/green cycles cover missing preview/UI, submerged-save validation, spend callback handoff, target/type signature binding, stale selection racing deferred refresh, and no-effect casts that previously changed only empty ownership metadata. Reports validate all structured presentation fields; malformed saves and direct invalid presentation are rejected. GameManager prevents public action/turn reentry while paid-action notification is emitted. No schema bump; sunken ruins remain linked historical records.

Independent review found one material selection race; clear review synchronously on selection events and verify exact current selection inside _cast before invoking the service. Normal/compact preview/report/map screens rendered and inspected; full headless suites and rendered catastrophe suite pass. Shared plans guarantee the reviewed and committed losses agree. No NPC catastrophe policy, rebuilding, climate or visual redesign was added. User project.godot edits stay unstaged.
