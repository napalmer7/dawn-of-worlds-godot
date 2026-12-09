extends PopupPanel
const UI = preload("res://scripts/ui/game_theme.gd")
signal report_requested(report: Dictionary)
var military: Node
var world_grid: Node
var registry: Node
var city_picker: OptionButton
var army_picker: OptionButton
var muster_button: Button
var march_button: Button
var hold_button: Button
var report_button: Button
var close_button: Button
var target_field: SpinBox
var status_label: Label
var army_label: Label
var forces_label: Label
var feedback_label: Label
var selected_city = ""
var selected_army = ""
var refresh_pending = false

func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	add_child(layout)
	UI.label(layout, "⚑  Armies & Campaigns", 22, UI.GOLD)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	status_label = UI.wrapped_label(content, "", 13, UI.GOLD)
	status_label.custom_minimum_size.x = 300
	UI.label(content, "MOBILIZE FROM YOUR CITIES", 13, UI.GOLD)
	city_picker = _picker(content)
	city_picker.item_selected.connect(func(index): selected_city = city_picker.get_item_metadata(index); refresh_state())
	muster_button = UI.button(content, "", _muster)
	muster_button.theme_type_variation = "PrimaryButton"
	UI.wrapped_label(content, "Each inhabited city supports one army. No population is deducted. Select another city or move an occupying army if mobilization is blocked.", 12)
	UI.label(content, "COMMAND YOUR ARMIES", 13, UI.GOLD)
	army_picker = _picker(content)
	army_picker.item_selected.connect(func(index): selected_army = army_picker.get_item_metadata(index); refresh_state())
	army_label = UI.wrapped_label(content, "")
	UI.wrapped_label(content, "Select a destination on the atlas before opening this panel, or enter its cell number below. Orders are free; marches and battles happen after the complete round.", 12)
	var target_row = HBoxContainer.new()
	content.add_child(target_row)
	UI.label(target_row, "Destination cell", 13)
	target_field = SpinBox.new()
	target_field.min_value = 0
	target_field.max_value = 1151
	target_field.step = 1
	target_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_field.value_changed.connect(func(_value): refresh_state())
	target_row.add_child(target_field)
	UI.button(target_row, "Use Atlas", _use_atlas)
	march_button = UI.button(content, "Issue March Order", _march)
	hold_button = UI.button(content, "Hold Position", _hold)
	feedback_label = UI.wrapped_label(content, "", 13, UI.GOLD)
	UI.label(content, "FORCES IN THE WORLD", 13, UI.GOLD)
	forces_label = UI.wrapped_label(content, "", 12)
	report_button = UI.button(content, "Last Battle Report", _show_report)
	close_button = UI.button(layout, "Close", hide)
	# Popup coordinates need explicit reveal offsets to keep keyboard focus visible.
	for control in [city_picker, muster_button, army_picker, target_field.get_line_edit(), march_button, hold_button, report_button]:
		control.focus_entered.connect(func():
			var rect = control.get_global_rect()
			var viewport = scroll.get_global_rect()
			if rect.position.y < viewport.position.y: scroll.scroll_vertical += int(rect.position.y - viewport.position.y)
			elif rect.end.y > viewport.end.y: scroll.scroll_vertical += int(rect.end.y - viewport.end.y))
	registry.entities_changed.connect(_queue_refresh)
	EventBus.deity_power_changed.connect(func(_id, _power, _delta): _queue_refresh())
	EventBus.deity_turn_started.connect(func(_id): _queue_refresh())
	get_tree().root.size_changed.connect(_fit)

func _picker(parent: Node) -> OptionButton:
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(picker)
	return picker

func open_panel() -> void:
	feedback_label.text = ""
	if world_grid.selected_indices.size() == 1: target_field.value = world_grid.selected_indices[0]
	refresh_state()
	var dimensions = get_tree().root.size
	popup_centered(Vector2i(mini(690, dimensions.x - 40), mini(650, dimensions.y - 40)))
	call_deferred("_fit")
	close_button.grab_focus()

func _fit() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var dimensions = get_tree().root.size
	size = Vector2i(mini(690, dimensions.x - 40), mini(650, dimensions.y - 40))
	position = (dimensions - size) / 2

func _queue_refresh() -> void:
	if not visible or refresh_pending: return
	refresh_pending = true
	call_deferred("_flush_refresh")

func _flush_refresh() -> void:
	refresh_pending = false
	if visible: refresh_state()

func _populate(picker: OptionButton, records: Array, selected: String) -> String:
	picker.clear()
	var found = false
	for item in records:
		picker.add_item(item["name"])
		picker.set_item_metadata(picker.item_count - 1, item["id"])
		if item["id"] == selected:
			picker.select(picker.item_count - 1)
			found = true
	picker.disabled = records.is_empty()
	if not found and not records.is_empty():
		picker.select(0)
		return records[0]["id"]
	return selected if found else ""

func refresh_state() -> void:
	var cities: Array = []
	var armies: Array = []
	for city in registry.cities:
		var civ = military.record(registry.civilizations, city["civ_id"])
		if civ["creator_deity_id"] == "player_deity": cities.append(city)
	for army in registry.armies:
		if military.record(registry.civilizations, army["civ_id"])["creator_deity_id"] == "player_deity": armies.append(army)
	selected_city = _populate(city_picker, cities, selected_city)
	selected_army = _populate(army_picker, armies, selected_army)
	var cost = RulesEngine.get_power_cost("command_city", GameManager.current_age)
	status_label.text = "Available: %d Power · Mobilize: %s" % [GameManager.get_deity_by_id("player_deity")["power"], "%d Power" % cost if GameManager.current_age >= 2 else "Unlocks in Age 2"]
	var reason = military.muster_error(selected_city)
	muster_button.text = "Mobilize Army · %d Power" % cost if GameManager.current_age >= 2 else "Armies unlock in Age 2"
	muster_button.disabled = not reason.is_empty()
	muster_button.tooltip_text = reason
	if not reason.is_empty(): status_label.text += "\n" + reason
	var army = military.record(registry.armies, selected_army)
	army_label.text = "No army yet. Mobilize from an inhabited city you own."
	if not army.is_empty():
		var civ = military.record(registry.civilizations, army["civ_id"])
		var tier = int(civ["tech_tiers"]["naval"])
		army_label.text = "Cell #%d · %s · Fatigue %d\nNaval tier %d · %s" % [army["cell_index"], "Holding" if army["target_index"] < 0 else "Marching toward #%d" % army["target_index"], army["fatigue"], tier, "Global routes in one round" if tier == 5 else "%d cells per round" % tier]
		army_label.text += "\nDoctrine: " + str(civ.get("warfare_doctrine", "metallurgy")).capitalize() + " · Arcane tradition: " + str(civ.get("arcane_tradition", "mage")).capitalize() + " · Naval policy: " + str(civ.get("naval_policy","navigation")).capitalize()
		var route = military.find_route(army,int(target_field.value))
		if not route.is_empty(): army_label.text += "\nRoute budget: %d cells per completed round" % military.movement_steps(civ,route)
	reason = military.order_error(selected_army, int(target_field.value))
	march_button.disabled = not reason.is_empty()
	march_button.tooltip_text = reason
	hold_button.disabled = army.is_empty() or not GameManager.is_deity_turn("player_deity") or GameManager.current_age < 2
	forces_label.text = "No standing armies."
	if not registry.armies.is_empty():
		forces_label.text = ""
		for force in registry.armies:
			var civ = military.record(registry.civilizations, force["civ_id"])
			forces_label.text += "%s · %s · Cell #%d · %s\n" % [force["name"], civ["name"], force["cell_index"], "Holding" if force["target_index"] < 0 else "Destination #%d" % force["target_index"]]
	report_button.disabled = _latest_report().is_empty()

func _muster() -> void:
	if not visible: return
	var army = military.muster(selected_city)
	if not army.is_empty():
		selected_army = army["id"]
		feedback_label.text = army["name"] + " mobilized. Choose a destination or hold."
	else: feedback_label.text = military.last_error
	refresh_state()

func _march() -> void:
	if not visible: return
	feedback_label.text = "March ordered. Rival forces and inhabited cities along the route may trigger battle." if military.order_march(selected_army, int(target_field.value)) else military.last_error
	refresh_state()

func _hold() -> void:
	if not visible: return
	feedback_label.text = "Army holds position." if military.hold(selected_army) else military.last_error
	refresh_state()

func _use_atlas() -> void:
	if world_grid.selected_indices.size() == 1: target_field.value = world_grid.selected_indices[0]
	else: feedback_label.text = "Select exactly one atlas cell before opening Armies, or enter a cell number."

func _latest_report() -> Dictionary:
	var history = military.get_parent().get_node("Chronicler").history_log
	for index in range(history.size() - 1, -1, -1):
		if history[index].get("battle_report") is Dictionary: return history[index]["battle_report"]
	return {}

func _show_report() -> void:
	var report = _latest_report()
	if not report.is_empty(): report_requested.emit(report)
