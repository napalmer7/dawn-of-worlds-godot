extends PopupPanel
const UI = preload("res://scripts/ui/game_theme.gd")
const Report = preload("res://scripts/simulation/catastrophe_report.gd")
signal report_requested(report: Dictionary)
var system: Node
var world_grid: Node
var type_picker: OptionButton
var review_button: Button
var cast_button: Button
var close_button: Button
var report_button: Button
var target_label: Label
var summary: RichTextLabel
var selected_type = "meteor"
var target_index = -1
var reviewed_signature = ""
var feedback = ""
var refresh_pending = false

func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	add_child(layout)
	UI.label(layout, "✦  Catastrophes", 22, UI.GOLD)
	target_label = UI.wrapped_label(layout, "", 13, UI.GOLD)
	target_label.custom_minimum_size.x = 300
	type_picker = OptionButton.new()
	for kind in system.TYPES:
		type_picker.add_item(system.TYPES[kind])
		type_picker.set_item_metadata(type_picker.item_count - 1, kind)
	layout.add_child(type_picker)
	type_picker.item_selected.connect(func(index): selected_type = type_picker.get_item_metadata(index); reviewed_signature = ""; feedback = ""; refresh_state())
	var actions = HBoxContainer.new()
	layout.add_child(actions)
	review_button = UI.button(actions, "Review Impact", _review)
	review_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cast_button = UI.button(actions, "Unleash · 10 Power", _cast)
	cast_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary = RichTextLabel.new()
	summary.selection_enabled = true
	summary.custom_minimum_size = Vector2(300, 60)
	summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(summary)
	var footer = HBoxContainer.new()
	layout.add_child(footer)
	report_button = UI.button(footer, "Last Report", _show_report)
	close_button = UI.button(footer, "Close", hide)
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	popup_hide.connect(_clear_preview)
	get_tree().root.size_changed.connect(_fit)
	EventBus.cell_selected.connect(func(_index, _data): reviewed_signature = ""; cast_button.disabled = true; _queue_refresh())
	EventBus.deity_power_changed.connect(func(_id, _power, _delta): _queue_refresh())
	EventBus.deity_turn_started.connect(func(_id): _queue_refresh())
	system.registry.entities_changed.connect(_queue_refresh)
	EventBus.cell_terrain_shaped.connect(func(_index, _terrain, _height): _queue_refresh())

func open_panel() -> void:
	reviewed_signature = ""
	feedback = ""
	target_index = world_grid.selected_indices[0] if world_grid.selected_indices.size() == 1 else -1
	var dimensions = get_tree().root.size
	popup(Rect2i(Vector2i(maxi(20, dimensions.x - 450), 20), Vector2i(mini(430, dimensions.x - 40), mini(650, dimensions.y - 40))))
	refresh_state()
	call_deferred("_fit")
	review_button.grab_focus() if not review_button.disabled else close_button.grab_focus()

func _fit() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var dimensions = get_tree().root.size
	size = Vector2i(mini(430, dimensions.x - 40), mini(650, dimensions.y - 40))
	position = Vector2i(maxi(20, dimensions.x - size.x - 20), (dimensions.y - size.y) / 2)

func _queue_refresh() -> void:
	if not visible or refresh_pending: return
	refresh_pending = true
	call_deferred("_flush_refresh")

func _flush_refresh() -> void:
	refresh_pending = false
	if visible: refresh_state()

func refresh_state() -> void:
	target_index = world_grid.selected_indices[0] if world_grid.selected_indices.size() == 1 else -1
	var plan = system.preview(target_index, selected_type)
	if plan.is_empty() or reviewed_signature != plan.get("signature", ""): reviewed_signature = ""
	target_label.text = "%s · 10 Power · Available %d" % ["Cell #%d" % target_index if target_index >= 0 else "Select exactly one atlas cell", GameManager.get_deity_by_id("player_deity")["power"]]
	var reason = system.invocation_error(target_index, selected_type)
	review_button.disabled = plan.is_empty()
	cast_button.disabled = reviewed_signature.is_empty() or not reason.is_empty()
	cast_button.tooltip_text = reason if not reason.is_empty() else ("Review the impact first." if reviewed_signature.is_empty() else "Commit the reviewed catastrophe for 10 power.")
	var notice = feedback
	if not reason.is_empty(): notice += ("\n" if not notice.is_empty() else "") + reason
	notice += "\nRed: core · Amber: fringe · Radius 3.8\n" + ("Impact reviewed. Unleash commits these effects." if not reviewed_signature.is_empty() else "Review the impact before unleashing. Closing spends nothing.")
	summary.text = notice + "\n\n" + (Report.describe(plan["report"]) if not plan.is_empty() else "No effect to preview at this target.")
	report_button.disabled = _latest_report().is_empty()
	world_grid.catastrophe_preview.clear()
	if visible and not plan.is_empty():
		for index in plan["report"]["affected_indices"]:
			world_grid.catastrophe_preview[int(index)] = world_grid.compute_distance(world_grid.cells[target_index], world_grid.cells[int(index)]) < system.CORE_RADIUS
	world_grid.queue_redraw()

func _review() -> void:
	if not visible: return
	var plan = system.preview(target_index, selected_type)
	reviewed_signature = plan.get("signature", "")
	feedback = ""
	refresh_state()
	summary.scroll_to_line(0)

func _cast() -> void:
	if not visible or reviewed_signature.is_empty(): return
	if world_grid.selected_indices.size() != 1 or world_grid.selected_indices[0] != target_index:
		reviewed_signature = ""
		feedback = "The target changed. Review the impact again."
		refresh_state()
		return
	var report = system.unleash_catastrophe(target_index, selected_type, "player_deity", reviewed_signature)
	if report.is_empty():
		feedback = system.last_error
		refresh_state()
	else:
		hide()
		report_requested.emit(report)

func _clear_preview() -> void:
	reviewed_signature = ""
	world_grid.catastrophe_preview.clear()
	world_grid.queue_redraw()

func _latest_report() -> Dictionary:
	var history = system.get_parent().get_node("Chronicler").history_log
	for index in range(history.size() - 1, -1, -1):
		if Report.is_valid(history[index].get("catastrophe_report")): return history[index]["catastrophe_report"]
	return {}

func _show_report() -> void:
	var report = _latest_report()
	if not report.is_empty():
		hide()
		report_requested.emit(report)
