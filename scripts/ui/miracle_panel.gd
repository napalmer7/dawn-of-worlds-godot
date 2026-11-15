extends PopupPanel
const UI = preload("res://scripts/ui/game_theme.gd")
const Rules = preload("res://scripts/simulation/miracle_rules.gd")
var system: Node
var world_grid: Node
var name_field: LineEdit
var description_field: LineEdit
var effect_picker: OptionButton
var duration_field: SpinBox
var review_button: Button
var weave_button: Button
var close_button: Button
var target_label: Label
var forecast_label: Label
var roster_label: Label
var scroll: ScrollContainer
var selected_effect = "blessing_of_abundance"
var reviewed_signature = ""
var feedback = ""
var refresh_pending = false

func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	add_child(layout)
	UI.label(layout, "✦  Weave a Miracle", 22, UI.GOLD)
	target_label = UI.wrapped_label(layout, "", 13, UI.GOLD)
	target_label.custom_minimum_size.x = 300
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	UI.label(body, "Miracle name", 12, UI.MUTED)
	name_field = LineEdit.new()
	name_field.max_length = 80
	name_field.placeholder_text = "e.g. The First Dawn's Blessing"
	body.add_child(name_field)
	UI.label(body, "Description (optional, one line)", 12, UI.MUTED)
	description_field = LineEdit.new()
	description_field.max_length = 240
	body.add_child(description_field)
	UI.label(body, "Effect", 12, UI.MUTED)
	effect_picker = OptionButton.new()
	effect_picker.fit_to_longest_item = false
	effect_picker.clip_text = true
	effect_picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for effect in Rules.TYPES:
		effect_picker.add_item(Rules.TYPES[effect]["name"])
		effect_picker.set_item_metadata(effect_picker.item_count - 1, effect)
	body.add_child(effect_picker)
	UI.label(body, "Duration: completed rounds (including this round)", 12, UI.MUTED)
	duration_field = SpinBox.new()
	duration_field.min_value = 1
	duration_field.max_value = 3
	duration_field.step = 1
	duration_field.value = 3
	body.add_child(duration_field)
	UI.wrapped_label(body, "Positive gifts may bless rival cities too. One active miracle per cell; effects do not stack. Base fertility and walls remain unchanged.", 12)
	forecast_label = UI.wrapped_label(body, "", 13, UI.GOLD)
	UI.label(body, "ACTIVE MIRACLES", 14, UI.GOLD)
	roster_label = UI.wrapped_label(body, "", 12)
	var footer = HBoxContainer.new()
	layout.add_child(footer)
	review_button = UI.button(footer, "Review", _review)
	weave_button = UI.button(footer, "Weave · 5 Power", _weave)
	weave_button.theme_type_variation = "PrimaryButton"
	close_button = UI.button(footer, "Close", hide)
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for control in [name_field, description_field, effect_picker, duration_field.get_line_edit()]: control.focus_entered.connect(_reveal.bind(control))
	name_field.text_changed.connect(func(_text): _form_changed())
	description_field.text_changed.connect(func(_text): _form_changed())
	effect_picker.item_selected.connect(func(_index): _form_changed())
	duration_field.value_changed.connect(func(_value): _form_changed())
	EventBus.cell_selected.connect(func(_index, _data): reviewed_signature = ""; weave_button.disabled = true; _queue_refresh())
	EventBus.deity_power_changed.connect(func(_id, _power, _delta): _queue_refresh())
	EventBus.deity_turn_started.connect(func(_id): _queue_refresh())
	EventBus.cell_terrain_shaped.connect(func(_index, _terrain, _height): _queue_refresh())
	system.registry.entities_changed.connect(_queue_refresh)
	popup_hide.connect(_clear_preview)
	get_tree().root.size_changed.connect(_fit)

func _target() -> int:
	return world_grid.selected_indices[0] if world_grid.selected_indices.size() == 1 else -1

func _effect() -> String:
	return effect_picker.get_item_metadata(effect_picker.selected)

func open_panel() -> void:
	reviewed_signature = ""
	feedback = ""
	var dimensions = get_tree().root.size
	popup(Rect2i(Vector2i(maxi(20, dimensions.x - 560), 20), Vector2i(mini(540, dimensions.x - 40), mini(650, dimensions.y - 40))))
	refresh_state()
	scroll.scroll_vertical = 0
	call_deferred("_fit")
	close_button.grab_focus()

func _fit() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var dimensions = get_tree().root.size
	size = Vector2i(mini(540, dimensions.x - 40), mini(650, dimensions.y - 40))
	position = Vector2i(maxi(20, dimensions.x - size.x - 20), (dimensions.y - size.y) / 2)

func _reveal(control: Control) -> void:
	var rect = control.get_global_rect()
	var viewport = scroll.get_global_rect()
	if rect.position.y < viewport.position.y: scroll.scroll_vertical += int(rect.position.y - viewport.position.y)
	elif rect.end.y > viewport.end.y: scroll.scroll_vertical += int(rect.end.y - viewport.end.y)

func _form_changed() -> void:
	reviewed_signature = ""
	weave_button.disabled = true
	feedback = ""
	refresh_state()

func _queue_refresh() -> void:
	if not visible or refresh_pending: return
	refresh_pending = true
	call_deferred("_flush_refresh")

func _flush_refresh() -> void:
	refresh_pending = false
	if visible: refresh_state()

func refresh_state() -> void:
	selected_effect = _effect()
	var index = _target()
	var plan = system.preview(index, selected_effect, name_field.text, duration_field.value, description_field.text)
	if plan.is_empty() or reviewed_signature != plan.get("signature", ""): reviewed_signature = ""
	var reason = system.weaving_error(index, selected_effect, name_field.text, duration_field.value, description_field.text)
	target_label.text = "%s · 5 Power · Available %d · Round %d" % ["Cell #%d" % index if index >= 0 else "Select exactly one atlas cell", GameManager.get_deity_by_id("player_deity")["power"], GameManager.current_round]
	review_button.disabled = plan.is_empty()
	weave_button.disabled = reviewed_signature.is_empty() or not reason.is_empty()
	weave_button.tooltip_text = reason if not reason.is_empty() else ("Review the effect first." if reviewed_signature.is_empty() else "Weave this reviewed miracle for 5 power.")
	forecast_label.text = feedback
	if not reason.is_empty(): forecast_label.text += "\n" + reason
	forecast_label.text += "\n" + Rules.TYPES[selected_effect]["benefit"]
	if not plan.is_empty():
		forecast_label.text += "\n\n%s · %d completed rounds\nEnds after round %d (after combat and growth)." % [plan["name"], plan["duration_rounds"], plan["expires_after_round"]]
		match selected_effect:
			"blessing_of_abundance": forecast_label.text += "\nEffective fertility: %.2f → %.2f.\nThe base value is preserved; normal growth caps still apply." % [plan["fertility_before"], plan["fertility_after"]]
			"leyline_conflux": forecast_label.text += "\nAt next round completion: income %d → %d.\nLater income remains limited by city wealth capacity." % [plan["income_before"], plan["income_after"]]
			"holy_sanctuary": forecast_label.text += "\nLocal miracle defense: +0 → +2.\nThis does not improve attacking armies."
		forecast_label.text += "\n" + ("Reviewed. Weave commits this blessing." if not reviewed_signature.is_empty() else "Review before weaving. Closing spends nothing.")
	roster_label.text = "No active miracles."
	if not system.registry.miracles.is_empty():
		roster_label.text = ""
		for record in system.registry.miracles:
			var patron = GameManager.get_deity_by_id(record["creator_deity_id"])
			roster_label.text += "%s · %s\nCell #%d · Caster: %s\n%d rounds left · Ends after round %d\n\n" % [record["name"], Rules.TYPES[record["effect"]]["name"], record["cell_index"], patron["name"], int(record["expires_after_round"]) - GameManager.current_round + 1, record["expires_after_round"]]
	world_grid.miracle_preview_index = index if visible and not plan.is_empty() else -1
	world_grid.queue_redraw()

func _review() -> void:
	if not visible: return
	var plan = system.preview(_target(), _effect(), name_field.text, duration_field.value, description_field.text)
	reviewed_signature = plan.get("signature", "")
	feedback = ""
	refresh_state()
	call_deferred("_show_forecast")

func _show_forecast() -> void:
	for frame in 2:
		await get_tree().process_frame
		if not is_inside_tree() or not visible: return
	scroll.scroll_vertical = int(forecast_label.position.y)
	if not weave_button.disabled: weave_button.grab_focus()

func _weave() -> void:
	if not visible or reviewed_signature.is_empty(): return
	var result = system.weave_miracle(_target(), _effect(), name_field.text, duration_field.value, description_field.text, "player_deity", reviewed_signature)
	if result.is_empty():
		feedback = system.last_error
		refresh_state()
	else: hide()

func _clear_preview() -> void:
	reviewed_signature = ""
	world_grid.miracle_preview_index = -1
	world_grid.queue_redraw()
