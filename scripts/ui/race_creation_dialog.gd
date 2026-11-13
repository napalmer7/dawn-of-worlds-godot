extends PopupPanel

const UI = preload("res://scripts/ui/game_theme.gd")
const Registry = preload("res://scripts/simulation/civilization_registry.gd")
signal race_founded(civilization: Dictionary)
var registry: Node
var fields: Dictionary = {}
var submit_button: Button
var error_label: Label
var target_label: Label
var target_index = -1

func _ready() -> void:
	size = Vector2i(560, 620)
	var layout = VBoxContainer.new()
	add_child(layout)
	UI.label(layout, "✦  Awaken a Sentient Race", 22, UI.GOLD)
	target_label = UI.wrapped_label(layout, "")
	target_label.custom_minimum_size.x = 300
	var scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var form = VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(form)
	for definition in [["name", "Race name", "e.g. Aelori"], ["demonym", "Demonym", "Optional; defaults to the race name"], ["civilization_name", "Civilization name", "Optional; defaults to <Race> Realm"], ["city_name", "Founding city", "Optional; defaults to <Race> Cradle"], ["traits", "Traits (comma-separated, up to 8)", "e.g. Curious, Seafaring"], ["carapace_or_skin", "Skin / carapace", "Normal"]]:
		UI.label(form, definition[1], 13, UI.MUTED)
		var edit = LineEdit.new()
		edit.placeholder_text = definition[2]
		edit.max_length = 270 if definition[0] == "traits" else (64 if definition[0] in ["city_name", "civilization_name"] else 48)
		form.add_child(edit)
		fields[definition[0]] = edit
	for definition in [["stature", "Stature", Registry.STATURES], ["limbs", "Body / limbs", Registry.LIMBS], ["metabolism", "Metabolism", Registry.METABOLISMS], ["base_alignment", "Alignment", ["Corrupt (-1)", "Neutral (0)", "Virtuous (+1)"]]]:
		UI.label(form, definition[1], 13, UI.MUTED)
		var options = OptionButton.new()
		for text in definition[2]: options.add_item(text)
		form.add_child(options)
		fields[definition[0]] = options
	UI.label(form, "Lifespan (years)", 13, UI.MUTED)
	var lifespan = SpinBox.new()
	lifespan.min_value = 1
	lifespan.max_value = 10000
	lifespan.step = 1
	form.add_child(lifespan)
	fields["lifespan_years"] = lifespan
	error_label = UI.wrapped_label(layout, "", 13, Color("ffb7a3"))
	error_label.custom_minimum_size.x = 300
	var actions = HBoxContainer.new()
	layout.add_child(actions)
	UI.button(actions, "Cancel", func(): hide())
	submit_button = UI.button(actions, "", _submit)
	submit_button.theme_type_variation = "PrimaryButton"
	submit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func open_for_cell(index: int) -> void:
	target_index = index
	error_label.text = ""
	set_profile({"name": "", "demonym": "", "civilization_name": "", "city_name": "", "traits": "", "carapace_or_skin": "Normal", "stature": "Medium", "limbs": "Bipedal", "metabolism": "Warm-blooded", "base_alignment": 0, "lifespan_years": 80})
	var cost = RulesEngine.get_power_cost("create_race", GameManager.current_age)
	target_label.text = "Founding target: cell #%d · Starting population: 500\nCreates a race, a realm and its capital for %d power." % [index, cost]
	submit_button.text = "Create Race · %d Power" % cost
	var viewport_size = get_tree().root.size
	popup_centered(Vector2i(mini(560, viewport_size.x - 40), mini(620, viewport_size.y - 40)))
	# Wrapped labels need a layout pass before their minimum height is final.
	call_deferred("_fit_after_layout")
	fields["name"].grab_focus()

func _fit_after_layout() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var viewport_size = get_tree().root.size
	size = Vector2i(mini(560, viewport_size.x - 40), mini(620, viewport_size.y - 40))
	position = (viewport_size - size) / 2

func set_profile(profile: Dictionary) -> void:
	for key in profile:
		if not fields.has(key): continue
		var field = fields[key]
		if field is LineEdit: field.text = profile[key]
		elif field is SpinBox: field.value = profile[key]
		elif key == "base_alignment": field.select(int(profile[key]) + 1)
		else:
			for index in field.item_count:
				if field.get_item_text(index) == profile[key]: field.select(index)

func get_profile() -> Dictionary:
	var profile: Dictionary = {}
	for key in fields:
		var field = fields[key]
		if field is LineEdit: profile[key] = field.text
		elif field is SpinBox: profile[key] = int(field.value)
		elif key == "base_alignment": profile[key] = field.selected - 1
		else: profile[key] = field.get_item_text(field.selected)
	return profile

func _submit() -> void:
	if not visible: return
	var result = registry.found_race(get_profile(), target_index)
	if result.is_empty():
		error_label.text = registry.last_error
		return
	hide()
	race_founded.emit(result)
