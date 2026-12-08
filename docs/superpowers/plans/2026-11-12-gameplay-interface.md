# Gameplay Interface Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans to implement task-by-task.

**Goal:** Replace the overlapping default-styled gameplay UI with a responsive interface matching the TypeScript reference.

**Architecture:** Shared GameTheme helpers, container-based MainHUD, focused PowersPanel, and WorldGrid drawing/input fitted into an atlas Control. Preserve session paths/schema.

**Tech Stack:** Godot 4.7.2, native controls and drawing.

**Spec:** ../specs/2026-11-12-gameplay-interface-design.md

## Global Constraints

- No new dependencies or raster assets.
- Preserve session paths/schema and existing saves.
- Retain RulesEngine costs; displayed and charged values must agree.
- Minimum gameplay window: 800×480.

## Review Focus

- Draw/input alignment when the viewport resizes or the dock collapses.
- Pointer release outside the atlas and clearing the last selected cell.
- Zero power, no selection, inactive turn, and unimplemented controls.
- Scrolling/focus access to lower controls at short heights.
- Repeated load/new-game/menu transitions with the rebuilt UI.

## Task 1: Shared style and responsive atlas

Files: scripts/ui/game_theme.gd, scripts/ui/main_hud.gd, scripts/ui/start_menu.gd, scripts/simulation/world_grid.gd, scenes/ui/hud.tscn, scenes/main.tscn, tests/test_gameplay_ui.gd.

- [x] Write failing UI checks for dedicated map surface, layout separation, collapse expansion, and pointer mapping at three viewport sizes.
- [x] Add shared theme, build container-based header/atlas/footer, fit WorldGrid to atlas bounds, and route surface input to the unchanged world state.
- [x] Verify UI checks and all 47 session checks.

## Task 2: Powers components and feedback

Files: scripts/ui/powers_panel.gd, scripts/ui/main_hud.gd, tests/test_gameplay_ui.gd, tests/run_tests.ps1.

- [x] Write/run failing checks for cost/affordability, scope selection, empty selection, resource toggle, disabled unfinished features, and lower-panel keyboard focus.
- [x] Build themed powers panel, live state feedback, contextual tooltips, and read-only pantheon/chronicle dialogs.
- [x] Run full tests, render screenshots at multiple sizes, independently review, fix material findings, and update roadmap.

## Execution notes

Branch codex/gameplay-interface starts at startup PR commit 62d7340. PR #1 remains open; do not merge or amend it. Existing local project.godot editor changes remain outside the new commit. User authorized implementation of this roadmap milestone. Keep balance unchanged and preserve the current save format.

## Verification and decisions

- 47 session checks and 45 gameplay UI checks pass. UI checks also pass with the real OpenGL renderer.
- Inspected screenshots at 800×480, 1280×720, 1920×1080, collapsed-dock and pantheon-dialog states.
- Ruling: preserve the map's 2:1 aspect ratio. Hiding the dock expands its containing atlas area; actual map growth can be height-limited. Compact windows scroll the content instead of clipping essential controls.
- Ruling: draw into a Control surface inside the scrolling layout while keeping WorldGrid state at its existing path. This preserves save/session compatibility and correctly clips rendering.
- Independent review reproduced a P2 bug: captured drag motion over the footer selected hidden map rows. Added a failing real-input regression, restricted forwarding to the visible map/content intersection, and reran the complete suite successfully.
- Independent review also verified input after scrolling and repeated menu/continue cycles; no additional material findings.
- Future component dialogs will use the shared theme as their gameplay systems are implemented.
- November 13 player feedback: the interface is cleaner and functional enough to continue building the next milestones. A further polish pass and possible redesign are explicitly deferred, not considered complete.
