extends PopupPanel
const UI = preload("res://scripts/ui/game_theme.gd")
const Rules = preload("res://scripts/simulation/avatar_rules.gd")
const Common = preload("res://scripts/simulation/miracle_rules.gd")
var system: Node
var world_grid: Node
var name_field: LineEdit
var title_field: LineEdit
var form_picker: OptionButton
var avatar_picker: OptionButton
var action_picker: OptionButton
var manifest_button: Button
var review_button: Button
var command_button: Button
var close_button: Button
var creation_label: Label
var target_label: Label
var forecast_label: Label
var roster_label: Label
var scroll: ScrollContainer
var reviewed_signature = ""
var feedback = ""
var refresh_pending = false

func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	add_child(layout)
	UI.label(layout, "✦  Divine Avatars", 22, UI.GOLD)
	target_label = UI.wrapped_label(layout, "", 13, UI.GOLD)
	target_label.custom_minimum_size.x = 300
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	UI.label(body, "MANIFEST A CHAMPION", 14, UI.GOLD)
	UI.wrapped_label(body, "One living avatar per patron. Begin on dry land; all forms can fly. Fallen manifestations remain in the world's history.", 12)
	name_field = LineEdit.new()
	name_field.max_length = 64
	name_field.placeholder_text = "Avatar name"
	body.add_child(name_field)
	title_field = LineEdit.new()
	title_field.max_length = 100
	title_field.placeholder_text = "Title (optional)"
	body.add_child(title_field)
	form_picker = _picker(body, Rules.FORMS)
	manifest_button = UI.button(body, "Manifest", _manifest)
	creation_label = UI.wrapped_label(body, "", 12, UI.MUTED)
	UI.label(body, "COMMAND A MANIFESTATION", 14, UI.GOLD)
	avatar_picker = _picker(body, {})
	action_picker = _picker(body, {"move": "Move to neighboring cell", "lead": "Lead Host · +2 this round", "blessing_of_abundance": "Weave Abundance · 1 round", "leyline_conflux": "Weave Leyline · 1 round", "holy_sanctuary": "Weave Sanctuary · 1 round"})
	UI.wrapped_label(body, "Select the destination on the atlas before opening this screen. Lead and blessings require the avatar's own cell. One successful command per round. Leadership follows its host and ends after combat; a lost host takes its leader with it.", 12)
	forecast_label = UI.wrapped_label(body, "", 13, UI.GOLD)
	UI.label(body, "WORLD MANIFESTATIONS", 14, UI.GOLD)
	roster_label = UI.wrapped_label(body, "", 12)
	var footer = HBoxContainer.new()
	layout.add_child(footer)
	review_button = UI.button(footer, "Review", _review)
	command_button = UI.button(footer, "Command", _command)
	command_button.theme_type_variation = "PrimaryButton"
	close_button = UI.button(footer, "Close", hide)
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for picker in [avatar_picker, action_picker, form_picker]: picker.item_selected.connect(func(_index): _form_changed())
	for field in [name_field, title_field]: field.text_changed.connect(func(_text): _form_changed())
	for control in [name_field, title_field, form_picker, manifest_button, avatar_picker, action_picker]: control.focus_entered.connect(_reveal.bind(control))
	EventBus.cell_selected.connect(func(_index, _data): reviewed_signature = ""; command_button.disabled = true; _queue_refresh())
	EventBus.deity_power_changed.connect(func(_id, _power, _delta): _queue_refresh())
	EventBus.deity_turn_started.connect(func(_id): _queue_refresh())
	system.registry.entities_changed.connect(_queue_refresh)
	get_tree().root.size_changed.connect(_fit)
	popup_hide.connect(func(): reviewed_signature = "")

func _picker(parent: Control, options: Dictionary) -> OptionButton:
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for key in options:
		picker.add_item(options[key])
		picker.set_item_metadata(picker.item_count - 1, key)
	parent.add_child(picker)
	return picker

func _target() -> int:
	return world_grid.selected_indices[0] if world_grid.selected_indices.size() == 1 else -1

func _id() -> String:
	return avatar_picker.get_item_metadata(avatar_picker.selected) if avatar_picker.selected >= 0 else ""

func _action() -> String:
	return action_picker.get_item_metadata(action_picker.selected)

func open_panel() -> void:
	reviewed_signature = ""
	feedback = ""
	var dimensions = get_tree().root.size
	popup(Rect2i(Vector2i(maxi(20, dimensions.x - 580), 20), Vector2i(mini(560, dimensions.x - 40), mini(650, dimensions.y - 40))))
	refresh_state()
	scroll.scroll_vertical = 0
	call_deferred("_fit")
	close_button.grab_focus()

func _fit() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var dimensions = get_tree().root.size
	size = Vector2i(mini(560, dimensions.x - 40), mini(650, dimensions.y - 40))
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
	var chosen = _id()
	avatar_picker.clear()
	var selected = -1
	for av in system.registry.avatars:
		avatar_picker.add_item(av["name"] + ("" if av["is_alive"] else " · Fallen"))
		avatar_picker.set_item_metadata(avatar_picker.item_count - 1, av["id"])
		if av["id"] == chosen or (chosen.is_empty() and av["is_alive"] and av["deity_id"] == "player_deity"): selected = avatar_picker.item_count - 1
	if selected >= 0: avatar_picker.select(selected)
	var plan = system.preview(_id(), _action(), _target())
	if plan.is_empty() or reviewed_signature != plan.get("signature", ""): reviewed_signature = ""
	var cost = RulesEngine.get_power_cost("command_avatar", GameManager.current_age)
	var creation_cost = RulesEngine.get_power_cost("create_avatar", GameManager.current_age)
	target_label.text = "%s · Available %d · Round %d" % ["Cell #%d" % _target() if _target() >= 0 else "Select exactly one atlas cell", GameManager.get_deity_by_id("player_deity")["power"], GameManager.current_round]
	manifest_button.text = "Manifest · %d Power" % creation_cost
	manifest_button.tooltip_text = system.creation_error(_target(), name_field.text, form_picker.get_item_metadata(form_picker.selected), title_field.text)
	manifest_button.disabled = not manifest_button.tooltip_text.is_empty()
	creation_label.text = manifest_button.tooltip_text
	var reason = system.command_error(_id(), _action(), _target())
	review_button.disabled = plan.is_empty()
	command_button.text = "Command · %d Power" % cost
	command_button.disabled = reviewed_signature.is_empty() or not reason.is_empty()
	command_button.tooltip_text = reason if not reason.is_empty() else "Review before commanding."
	forecast_label.text = feedback + ("\n" + reason if not reason.is_empty() else "")
	if not plan.is_empty(): forecast_label.text += "\n" + plan["description"] + ("\nReviewed. Command applies this action." if not reviewed_signature.is_empty() else "\nReview before commanding. Closing spends nothing.")
	roster_label.text = "No avatars have manifested."
	if not system.registry.avatars.is_empty():
		roster_label.text = ""
		for av in system.registry.avatars:
			roster_label.text += "%s · %s\n%s · %s · #%d\n%s\n\n" % [av["name"] + (" · " + av["title"] if not av["title"].is_empty() else ""), Rules.FORMS[av["form"]], GameManager.get_deity_by_id(av["deity_id"])["name"], "Alive" if av["is_alive"] else "Fallen", av["cell_index"], "Command used this round" if av["last_command_round"] == GameManager.current_round else "Command available" if av["is_alive"] else "Historical manifestation"]

func _manifest() -> void:
	if not visible: return
	var result = system.manifest(_target(), name_field.text, form_picker.get_item_metadata(form_picker.selected), title_field.text)
	feedback = system.last_error if result.is_empty() else result["name"] + " manifested. Select their cell or a neighboring destination for a command."
	if not result.is_empty():
		avatar_picker.clear()
		avatar_picker.add_item(result["name"])
		avatar_picker.set_item_metadata(0, result["id"])
	reviewed_signature = ""
	refresh_state()

func _review() -> void:
	if not visible: return
	reviewed_signature = system.preview(_id(), _action(), _target()).get("signature", "")
	feedback = ""
	refresh_state()
	call_deferred("_show_forecast")

func _show_forecast() -> void:
	for frame in 2:
		await get_tree().process_frame
		if not is_inside_tree() or not visible: return
	scroll.scroll_vertical = int(forecast_label.position.y)
	if not command_button.disabled: command_button.grab_focus()

func _command() -> void:
	if not visible or reviewed_signature.is_empty(): return
	var success = system.command(_id(), _action(), _target(), "player_deity", reviewed_signature)
	feedback = "Command completed." if success else system.last_error
	reviewed_signature = ""
	refresh_state()
