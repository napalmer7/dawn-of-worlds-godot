# Gameplay interface rebuild

Status: implementing the user-requested next roadmap milestone, following PR #1.

## Intent and reference

Bring the playable Godot screen into the original TypeScript application's visual family: navy layered panels, gold cartographic headings, compact status/navigation, clear action cards and a collapsible powers dock. Preserve the new start menu's dark/gold direction and saved-session behavior.

Reference inspected directly in AI Studio fullscreen on November 12, 2026; source components: TopStatusBar.tsx and ControlDock.tsx in napalmer7/divine_simulator.

## Design

- Full-window container layout: two compact header rows, expanding content row, and unobtrusive save/status footer.
- Header contains Meglin, age/round/year, current deity, power/dice/thrift, End Turn, Save, Menu, Help, Pantheon and Chronicle. Existing pantheon/history data populate readable dialogs; unimplemented civilization and 3D features are visibly disabled.
- Content row divides atlas card and a 360-pixel powers panel with independent scrolling. Hiding the dock expands the atlas; the header always offers Show Powers. At smaller windows controls wrap and panels scroll. Minimum gameplay window: 800×480.
- Atlas card contains its own heading, resource toggle, selection instructions, aspect-preserving map surface, wrapping survey details and wrapping legend. Map never extends into the powers panel. Pointer coordinates come from the same fitted rectangle as drawing, including resizing and dock collapse.
- Powers panel contains category tabs, terrain/climate tabs, selected targets, scope cards, a two-column terrain-action grid and sinking actions. Land is functional; unavailable categories/climate are disabled and explained. Active scopes are highlighted. Actual cost, affordability and turn/selection requirements determine button states and tooltips.
- Shared theme covers start/load screens, gameplay panels, buttons, tooltips and dialogs. Reuse native drawing for simple terrain/resource symbols; no new dependencies or raster assets.
- Successful actions briefly highlight the atlas; saving provides timed quiet feedback, errors persist. Keyboard focus remains visible inside scrolling panels.

## Decisions

Keep RulesEngine costs (5/6/8 for shape_land) as the authoritative charge. Display the same value everywhere. Preserve the existing single action cost for multi-selection and scope; explain this in scope help. Do not silently adopt the TypeScript discounts or change balance in a UI rebuild.

Use existing WorldGrid state at its current scene path and a dedicated Control surface for layout/input. Fit drawing into that surface rather than introducing a second simulation viewport/state. Remove the fixed camera that would offset drawing on resize.

Alternative considered: theme existing absolute-positioned controls. Rejected because it preserves overlap, fixed dimensions and inaccurate pointer mapping. A 3D globe remains a later milestone.

## Verification

Automated checks: layout separation at 1280×720, 800×480 and 1920×1080; map hit positions before/after resize and collapse; clear selection; real action costs/affordability/turn guards; disabled unfinished features; resource toggle; visible keyboard focus in dock; all existing saved-session checks. Render menu and gameplay at multiple sizes for visual inspection and independent review.
