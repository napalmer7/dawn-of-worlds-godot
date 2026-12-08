extends SceneTree

var failures = 0
var checks = 0
var completed = false

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://ui_tests_" + str(Time.get_ticks_usec())
	root.get_node("SessionController").new_game()
	await settle()
	var hud = current_scene.get_node("HUD")
	check(hud.get("map_surface") is Control, "dedicated atlas layout surface exists")
	if failures:
		quit(1)
		return
	await scenarios(hud)
	check(completed, "all UI scenarios completed")
	print("Gameplay UI tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func settle() -> void:
	for n in range(5): await process_frame

func scenarios(hud: Node) -> void:
	var grid = current_scene.get_node("WorldGrid")
	for dimensions in [Vector2i(1280, 720), Vector2i(800, 480), Vector2i(1920, 1080)]:
		root.content_scale_size = Vector2i.ZERO
		root.size = dimensions
		await settle()
		var map_rect: Rect2 = hud.map_surface.get_global_rect()
		var dock_rect: Rect2 = hud.powers_panel.get_global_rect()
		check(not map_rect.intersects(dock_rect), "atlas and dock do not overlap at " + str(dimensions))
		check(map_rect.size.x >= 280 and map_rect.size.y >= 140, "atlas has usable space at " + str(dimensions))
		check(dock_rect.end.x <= dimensions.x + 1 and hud.content_scroll.get_global_rect().end.y <= dimensions.y + 1, "content stays inside window with vertical scrolling when needed")
		var cell_center: Vector2 = grid.atlas_origin + Vector2(28.5 * grid.block_w, 14.5 * grid.block_h)
		check(grid.get_cell_index_at_pos(cell_center) == 700, "rendered cell maps to correct selection")
		var press = InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = cell_center
		root.push_input(press, true)
		await process_frame
		check(grid.selected_indices == [700], "real pointer input selects rendered cell")
		press.pressed = false
		press.position = Vector2(4, 4)
		root.push_input(press, true)
		check(not grid.is_mouse_down, "releasing outside atlas terminates drag")
		var old_width = hud.map_surface.size.x
		hud.toggle_powers()
		await settle()
		check(hud.map_surface.size.x > old_width, "collapsing powers expands atlas area")
		cell_center = grid.atlas_origin + Vector2(28.5 * grid.block_w, 14.5 * grid.block_h)
		check(grid.get_cell_index_at_pos(cell_center) == 700, "selection remains aligned after collapse")
		hud.toggle_powers()
		await settle()
	var manager = root.get_node("GameManager")
	var player = manager.get_deity_by_id("player_deity")
	var panel = hud.powers_panel
	player["power"] = 4
	hud.refresh_state()
	check(panel.action_buttons["forest"].disabled, "unaffordable powers disabled")
	check(panel.action_buttons["forest"].tooltip_text.contains("5"), "unaffordable tooltip states actual cost")
	player["power"] = 12
	hud.refresh_state()
	panel.scope_buttons["pinpoint"].pressed.emit()
	check(grid.ripple_scope == "pinpoint", "scope changes actual shaping scope")
	check(panel.scope_buttons["pinpoint"].button_pressed, "active scope highlighted")
	grid.selected_indices.assign([700])
	hud.refresh_state()
	panel.action_buttons["forest"].pressed.emit()
	check(player["power"] == 7 and grid.cells[700]["terrain"] == "forest", "action charges displayed specification cost")
	check(panel.action_buttons["forest"].text.contains("5"), "card displays charged cost")
	grid.clear_selection()
	check(panel.action_buttons["forest"].disabled, "empty selection disables actions immediately")
	check(hud.survey_label.text.contains("Select"), "cleared selection resets survey")
	var resources_before = grid.show_resources
	hud.resource_button.pressed.emit()
	check(grid.show_resources != resources_before, "resource toggle changes rendering state")
	check(panel.climate_button.disabled and not panel.category_buttons["Races"].disabled, "climate remains unavailable while races work in Age1")
	manager.current_age = 3
	player["power"] = 12
	grid.selected_indices.assign([700])
	hud.refresh_state()
	check(panel.action_buttons["forest"].text.contains("10"), "cost updates with age")
	panel.action_buttons["forest"].pressed.emit()
	check(player["power"] == 2, "age-3 action charges 10 points")
	manager.is_game_active = false
	hud.refresh_state()
	check(panel.action_buttons["forest"].disabled and hud.end_turn_btn.disabled, "inactive game rejects actions")
	manager.is_game_active = true
	manager.current_age = 1
	player["power"] = 12
	hud.refresh_state()
	root.size = Vector2i(800, 480)
	await settle()
	var last_action = panel.action_buttons["sink_ocean"]
	last_action.grab_focus()
	await settle()
	var action_rect: Rect2 = last_action.get_global_rect()
	check(action_rect.position.y >= 0 and action_rect.end.y <= root.size.y, "focused lower action stays visible in compact window")
	hud.content_scroll.scroll_vertical = 0
	await settle()
	var scrolled_center = grid.atlas_origin + Vector2(28.5 * grid.block_w, 14.5 * grid.block_h)
	check(grid.get_cell_index_at_pos(scrolled_center) == 700, "input mapping remains aligned after scrolling")
	check(grid.get_cell_index_at_pos(grid.atlas_origin - Vector2.ONE) == -1, "outside atlas is never a cell")
	grid.clear_selection()
	var drag_press = InputEventMouseButton.new()
	drag_press.button_index = MOUSE_BUTTON_LEFT
	drag_press.pressed = true
	drag_press.position = grid.atlas_origin + Vector2(10.5 * grid.block_w, 2.5 * grid.block_h)
	root.push_input(drag_press, true)
	var drag_motion = InputEventMouseMotion.new()
	drag_motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag_motion.position = Vector2(drag_press.position.x, hud.content_scroll.get_global_rect().end.y + 12)
	root.push_input(drag_motion, true)
	check(grid.selected_indices.size() == 1, "dragging over footer cannot select hidden map cells")
	drag_press.pressed = false
	drag_press.position = drag_motion.position
	root.push_input(drag_press, true)
	hud._show_pantheon()
	check(hud.entity_browser.banner_buttons["player_deity"].tooltip_text.contains("Sol-Adon"), "pantheon gallery shows live deities")
	hud.entity_browser.hide()
	hud._show_chronicle()
	check(not hud.dialog_text.text.is_empty(), "chronicle shows history or an understandable empty state")
	hud.dialog.hide()
	completed = true
