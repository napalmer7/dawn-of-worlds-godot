extends PopupPanel
const UI = preload("res://scripts/ui/game_theme.gd")
const Rules = preload("res://scripts/simulation/evolution_rules.gd")
const Common = preload("res://scripts/simulation/miracle_rules.gd")
var system: Node
var race_picker: OptionButton
var preset_picker: OptionButton
var name_field: LineEdit
var demonym_field: LineEdit
var review_button: Button
var advance_button: Button
var close_button: Button
var status_label: Label
var forecast_label: Label
var history_label: Label
var scroll: ScrollContainer
var reviewed_signature = ""
var feedback = ""
var refresh_pending = false

func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	add_child(layout)
	UI.label(layout, "✦  Advance a People", 22, UI.GOLD)
	status_label = UI.wrapped_label(layout, "", 13, UI.GOLD)
	status_label.custom_minimum_size.x = 300
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	UI.wrapped_label(body, "Advance an existing race in place. Every realm of this people shares the change; populations and sovereignty stay intact. Creating a separate subrace will come later.", 12)
	UI.label(body, "People you created", 12, UI.MUTED)
	race_picker = _picker(body)
	UI.label(body, "Permanent adaptation · each can be learned once", 12, UI.MUTED)
	preset_picker = _picker(body)
	for preset in Rules.PRESETS:
		preset_picker.add_item(Rules.PRESETS[preset]["name"])
		preset_picker.set_item_metadata(preset_picker.item_count - 1, preset)
	UI.label(body, "Race name", 12, UI.MUTED)
	name_field = LineEdit.new()
	name_field.max_length = 48
	body.add_child(name_field)
	UI.label(body, "Demonym", 12, UI.MUTED)
	demonym_field = LineEdit.new()
	demonym_field.max_length = 48
	body.add_child(demonym_field)
	UI.wrapped_label(body, "One advancement per race per round. Names and skin describe the people; the military and procreation changes below are the mechanical benefits. Adaptation does not grant terrain immunity or water travel.", 12)
	forecast_label = UI.wrapped_label(body, "", 13, UI.GOLD)
	UI.label(body, "EVOLUTION HISTORY", 14, UI.GOLD)
	history_label = UI.wrapped_label(body, "", 12)
	var footer = HBoxContainer.new()
	layout.add_child(footer)
	review_button = UI.button(footer, "Review", _review)
	advance_button = UI.button(footer, "Advance", _advance)
	advance_button.theme_type_variation = "PrimaryButton"
	close_button = UI.button(footer, "Close", hide)
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	race_picker.item_selected.connect(func(_index): _load_names(); _form_changed())
	preset_picker.item_selected.connect(func(_index): _form_changed())
	name_field.text_changed.connect(func(_text): _form_changed())
	demonym_field.text_changed.connect(func(_text): _form_changed())
	for control in [race_picker, preset_picker, name_field, demonym_field]: control.focus_entered.connect(_reveal.bind(control))
	system.registry.entities_changed.connect(_queue_refresh)
	EventBus.deity_power_changed.connect(func(_id, _power, _delta): _queue_refresh())
	EventBus.deity_turn_started.connect(func(_id): _queue_refresh())
	get_tree().root.size_changed.connect(_fit)
	popup_hide.connect(func(): reviewed_signature = "")

func _picker(parent: Control) -> OptionButton:
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(picker)
	return picker

func _id() -> String:
	return race_picker.get_item_metadata(race_picker.selected) if race_picker.selected >= 0 else ""

func _preset() -> String:
	return preset_picker.get_item_metadata(preset_picker.selected)

func _load_names() -> void:
	var race = Common.find(system.registry.races, _id())
	name_field.text = race.get("name", "")
	demonym_field.text = race.get("demonym", "")

func _roster() -> void:
	var chosen = _id()
	race_picker.clear()
	var selected = -1
	for race in system.registry.races:
		if race["creator_deity_id"] != "player_deity": continue
		race_picker.add_item(race["name"])
		race_picker.set_item_metadata(race_picker.item_count - 1, race["id"])
		if race["id"] == chosen: selected = race_picker.item_count - 1
	if selected >= 0: race_picker.select(selected)

func open_panel() -> void:
	reviewed_signature = ""
	feedback = ""
	_roster()
	_load_names()
	var dimensions = get_tree().root.size
	popup(Rect2i(Vector2i(maxi(20, dimensions.x - 600), 20), Vector2i(mini(580, dimensions.x - 40), mini(650, dimensions.y - 40))))
	refresh_state()
	scroll.scroll_vertical = 0
	call_deferred("_fit")
	close_button.grab_focus()

func _fit() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var dimensions = get_tree().root.size
	size = Vector2i(mini(580, dimensions.x - 40), mini(650, dimensions.y - 40))
	position = Vector2i(maxi(20, dimensions.x - size.x - 20), (dimensions.y - size.y) / 2)

func _reveal(control: Control) -> void:
	var rect = control.get_global_rect()
	var viewport = scroll.get_global_rect()
	if rect.position.y < viewport.position.y: scroll.scroll_vertical += int(rect.position.y - viewport.position.y)
	elif rect.end.y > viewport.end.y: scroll.scroll_vertical += int(rect.end.y - viewport.end.y)

func _form_changed() -> void:
	reviewed_signature = ""
	feedback = ""
	refresh_state()

func _queue_refresh() -> void:
	if not visible or refresh_pending: return
	refresh_pending = true
	call_deferred("_flush")

func _flush() -> void:
	refresh_pending = false
	if visible: refresh_state()

func refresh_state() -> void:
	var plan = system.preview(_id(), _preset(), name_field.text, demonym_field.text)
	var reason = system.advancement_error(_id(), _preset(), name_field.text, demonym_field.text)
	if plan.is_empty() or reviewed_signature != plan.get("signature", ""): reviewed_signature = ""
	var cost = RulesEngine.get_power_cost("advance_race", GameManager.current_age)
	status_label.text = "%s · Available %d · Round %d" % ["Unlocks in Age 2" if GameManager.current_age < 2 else "%d Power" % cost, GameManager.get_deity_by_id("player_deity")["power"], GameManager.current_round]
	review_button.disabled = plan.is_empty()
	advance_button.text = "Advance · %d Power" % cost if GameManager.current_age >= 2 else "Age 2 Required"
	advance_button.disabled = reviewed_signature.is_empty() or not reason.is_empty()
	advance_button.tooltip_text = reason if not reason.is_empty() else "Review before advancing."
	forecast_label.text = feedback + ("\n" + reason if not reason.is_empty() else "")
	if not plan.is_empty():
		forecast_label.text += "\n%s → %s\nRacial military: %+d → %+d (attack and defense)\nProcreation multiplier: %.2f → %.2f\nSkin: %s → %s\nTraits: %s\n\n%d realms · %d inhabited settlements · %d people\n" % [plan["before"]["name"], plan["after"]["name"], plan["military_before"], plan["military_after"], plan["rate_before"], plan["rate_after"], plan["before"]["carapace_or_skin"], plan["after"]["carapace_or_skin"], ", ".join(plan["after"]["traits"]), plan["realm_count"], plan["cities"].size(), plan["population"]]
		for city in plan["cities"]: forecast_label.text += "%s (#%d): growth %.2f%% → %.2f%% per round\n" % [city["name"], city["cell_index"], city["growth_before"] * 100, city["growth_after"] * 100]
		forecast_label.text += "Population changes only at round completion; growth caps still apply.\n" + ("Reviewed. Advance applies this permanent adaptation." if not reviewed_signature.is_empty() else "Review before advancing. Closing spends nothing.")
	var race = Common.find(system.registry.races, _id())
	history_label.text = "No adaptations recorded."
	if not race.get("evolutions", []).is_empty():
		history_label.text = ""
		for entry in race["evolutions"]: history_label.text += "%s · Age %d · Round %d\n%s → %s · %d Power\n\n" % [Rules.PRESETS[entry["preset"]]["name"], entry["age"], entry["round"], entry["before"]["name"], entry["after"]["name"], entry["cost"]]

func _review() -> void:
	if not visible: return
	reviewed_signature = system.preview(_id(), _preset(), name_field.text, demonym_field.text).get("signature", "")
	feedback = ""
	refresh_state()
	call_deferred("_show_forecast")

func _show_forecast() -> void:
	for frame in 2:
		await get_tree().process_frame
		if not is_inside_tree() or not visible: return
	scroll.scroll_vertical = int(forecast_label.position.y)
	if not advance_button.disabled: advance_button.grab_focus()

func _advance() -> void:
	if not visible or reviewed_signature.is_empty(): return
	var success = system.advance(_id(), _preset(), name_field.text, demonym_field.text, "player_deity", reviewed_signature)
	feedback = "Adaptation completed." if success else system.last_error
	reviewed_signature = ""
	if success: _roster()
	refresh_state()
