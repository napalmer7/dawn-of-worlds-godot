extends PopupPanel
const UI = preload("res://scripts/ui/game_theme.gd")
const Rules = preload("res://scripts/simulation/order_rules.gd")
var system: Node
var registry: Node
var city_picker: OptionButton
var type_picker: OptionButton
var name_field: LineEdit
var description_field: LineEdit
var found_button: Button
var order_picker: OptionButton
var army_picker: OptionButton
var command_button: Button
var close_button: Button
var cost_label: Label
var role_hint: Label
var founding_hint: Label
var order_info: Label
var command_hint: Label
var roster_label: Label
var feedback_label: Label
var scroll: ScrollContainer
var selected_city = ""
var selected_type = "knightly"
var selected_order = ""
var selected_army = ""
var refresh_pending = false

func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	add_child(layout)
	UI.label(layout, "✦  Holy & Arcane Orders", 22, UI.GOLD)
	cost_label = UI.wrapped_label(layout, "", 13, UI.GOLD)
	cost_label.custom_minimum_size.x = 300
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	UI.label(content, "FOUND A CHAPTER", 14, UI.GOLD)
	UI.label(content, "Host city", 12, UI.MUTED)
	city_picker = _picker(content)
	city_picker.item_selected.connect(func(index): selected_city = city_picker.get_item_metadata(index); refresh_state())
	UI.label(content, "Role", 12, UI.MUTED)
	type_picker = _picker(content)
	for kind in Rules.TYPES:
		type_picker.add_item(Rules.TYPES[kind]["name"])
		type_picker.set_item_metadata(type_picker.item_count - 1, kind)
	type_picker.item_selected.connect(func(index): selected_type = type_picker.get_item_metadata(index); refresh_state())
	role_hint = UI.wrapped_label(content, "")
	UI.label(content, "Order title", 12, UI.MUTED)
	name_field = LineEdit.new()
	name_field.max_length = 80
	name_field.placeholder_text = "e.g. Knights of the First Dawn"
	content.add_child(name_field)
	name_field.text_changed.connect(func(_text): refresh_state())
	UI.label(content, "Creed (optional, one line)", 12, UI.MUTED)
	description_field = LineEdit.new()
	description_field.max_length = 240
	content.add_child(description_field)
	description_field.text_changed.connect(func(_text): refresh_state())
	found_button = UI.button(content, "", _found)
	found_button.theme_type_variation = "PrimaryButton"
	founding_hint = UI.wrapped_label(content, "", 12)
	UI.label(content, "COMMAND AN ORDER", 14, UI.GOLD)
	order_picker = _picker(content)
	order_picker.item_selected.connect(func(index): selected_order = order_picker.get_item_metadata(index); refresh_state())
	order_info = UI.wrapped_label(content, "")
	army_picker = _picker(content)
	army_picker.tooltip_text = "Rally an army belonging to this order's realm."
	army_picker.item_selected.connect(func(index): selected_army = army_picker.get_item_metadata(index); refresh_state())
	command_button = UI.button(content, "", _command)
	command_hint = UI.wrapped_label(content, "", 12)
	feedback_label = UI.wrapped_label(content, "", 13, UI.GOLD)
	UI.label(content, "ORDERS OF THE WORLD", 14, UI.GOLD)
	roster_label = UI.wrapped_label(content, "", 12)
	UI.wrapped_label(content, "One order per role in each realm. One successful command per order per round. Ruined or empty chapters are dormant; their benefits stop immediately. Opening or closing this screen spends nothing.", 12)
	close_button = UI.button(layout, "Close", hide)
	for control in [city_picker, type_picker, name_field, description_field, found_button, order_picker, army_picker, command_button]:
		control.focus_entered.connect(_reveal.bind(control))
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

func _reveal(control: Control) -> void:
	var rect = control.get_global_rect()
	var viewport = scroll.get_global_rect()
	if rect.position.y < viewport.position.y: scroll.scroll_vertical += int(rect.position.y - viewport.position.y)
	elif rect.end.y > viewport.end.y: scroll.scroll_vertical += int(rect.end.y - viewport.end.y)

func open_panel() -> void:
	feedback_label.text = ""
	refresh_state()
	scroll.scroll_vertical = 0
	var dimensions = get_tree().root.size
	popup_centered(Vector2i(mini(680, dimensions.x - 40), mini(650, dimensions.y - 40)))
	call_deferred("_fit")
	close_button.grab_focus()

func _fit() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var dimensions = get_tree().root.size
	size = Vector2i(mini(680, dimensions.x - 40), mini(650, dimensions.y - 40))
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
	for record in records:
		picker.add_item(record["name"])
		picker.set_item_metadata(picker.item_count - 1, record["id"])
		if record["id"] == selected:
			picker.select(picker.item_count - 1)
			found = true
	picker.disabled = records.is_empty()
	if not found and not records.is_empty():
		picker.select(0)
		return records[0]["id"]
	return selected if found else ""

func refresh_state() -> void:
	var owned_cities: Array = []
	var owned_orders: Array = []
	for city in registry.cities:
		var civ = Rules.find(registry.civilizations, city["civ_id"])
		if civ["creator_deity_id"] == "player_deity" and not civ.get("is_extinct", false) and not city["is_ruined"] and city["population"] > 0: owned_cities.append(city)
	for order in registry.orders:
		if order["creator_deity_id"] == "player_deity": owned_orders.append(order)
	selected_city = _populate(city_picker, owned_cities, selected_city)
	selected_order = _populate(order_picker, owned_orders, selected_order)
	var age = GameManager.current_age
	var found_cost = RulesEngine.get_power_cost("create_order", age)
	var command_cost = RulesEngine.get_power_cost("command_order", age)
	cost_label.text = "Available: %d Power · %s" % [GameManager.get_deity_by_id("player_deity")["power"], "Unlocks in Age 2" if age < 2 else "Found %d / Command %d Power" % [found_cost, command_cost]]
	var meta: Dictionary = Rules.TYPES[selected_type]
	role_hint.text = "%s\nFounding grants up to %d host wealth.\n%s: %s" % [meta["benefit"], meta["wealth"], meta["command"], meta["effect"]]
	var reason = system.founding_error(selected_city, selected_type, name_field.text, description_field.text)
	found_button.text = "Found Order · %d Power" % found_cost if age >= 2 else "Orders unlock in Age 2"
	found_button.disabled = not reason.is_empty()
	found_button.tooltip_text = reason
	founding_hint.text = reason if not reason.is_empty() else "Ready to establish this order."
	var order = Rules.find(registry.orders, selected_order)
	var armies: Array = []
	if not order.is_empty():
		for army in registry.armies:
			if army["civ_id"] == order["civ_id"]: armies.append(army)
	selected_army = _populate(army_picker, armies, selected_army)
	army_picker.visible = not order.is_empty() and order["type"] == "knightly"
	order_info.text = "No order yet. Found a chapter in one of your inhabited cities."
	var command_name = "Command Order"
	if not order.is_empty():
		var host = Rules.find(registry.cities, order["city_id"])
		var civ = Rules.find(registry.civilizations, order["civ_id"])
		meta = Rules.TYPES[order["type"]]
		command_name = meta["command"]
		order_info.text = "%s · %s\n%s · %s\n%s\n%s\n%s" % [order["name"], "ACTIVE" if system.is_active(order) else "DORMANT", host["name"], civ["name"], meta["benefit"], order["description"], meta["effect"]]
		var host_cell: Dictionary = system.grid.cells[int(host["cell_index"])]
		var fertility = system.get_parent().get_node("Geopolitics").fertility(host_cell)
		order_info.text += "\nHost: %d wealth · %d base walls · Fertility %.2f\nRealm alignment: %+d" % [host.get("wealth", 0), host["wall_defense"], fertility, civ["alignment"]]
		if order["type"] == "knightly":
			var army = Rules.find(registry.armies, selected_army)
			order_info.text += "\n" + ("Selected army: %s · Fatigue %d" % [army["name"], army["fatigue"]] if not army.is_empty() else "Mobilize an army of this realm to rally it.")
	var target_army = selected_army if not order.is_empty() and order["type"] == "knightly" else ""
	reason = system.command_error(selected_order, target_army)
	command_button.text = "%s · %d Power" % [command_name, command_cost] if age >= 2 else "Commands unlock in Age 2"
	command_button.disabled = not reason.is_empty()
	command_button.tooltip_text = reason
	command_hint.text = reason if not reason.is_empty() else "Ready. One successful command per order per round."
	roster_label.text = "No orders have been founded."
	if not registry.orders.is_empty():
		roster_label.text = ""
		for item in registry.orders:
			var patron = GameManager.get_deity_by_id(item["creator_deity_id"])
			var host = Rules.find(registry.cities, item["city_id"])
			var civ = Rules.find(registry.civilizations, item["civ_id"])
			roster_label.text += "%s · %s\n%s · Patron: %s\nChapter: %s · %s\n\n" % [item["name"], Rules.TYPES[item["type"]]["name"], civ["name"], patron["name"], host["name"], "Active" if system.is_active(item) else "Dormant"]

func _found() -> void:
	if not visible: return
	var result = system.establish_order(selected_city, selected_type, name_field.text, description_field.text)
	if result.is_empty(): feedback_label.text = system.last_error
	else:
		selected_order = result["id"]
		feedback_label.text = result["name"] + " founded. Its active benefits now apply."
	refresh_state()
	if not result.is_empty(): call_deferred("_focus_order")

func _focus_order() -> void:
	for frame in 2:
		await get_tree().process_frame
		if not is_inside_tree() or not visible: return
	# Keep the selected chapter's identity visible; Tab reveals its action below.
	order_picker.grab_focus()
	scroll.scroll_vertical = int(order_picker.position.y)

func _command() -> void:
	if not visible: return
	var order = Rules.find(registry.orders, selected_order)
	var army_id = selected_army if not order.is_empty() and order["type"] == "knightly" else ""
	feedback_label.text = "Command completed. The Chronicle records its actual result." if system.command_order(selected_order, army_id) else system.last_error
	refresh_state()
