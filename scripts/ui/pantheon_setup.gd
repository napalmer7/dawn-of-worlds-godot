extends PopupPanel
const P = preload("res://scripts/ai/pantheon.gd")
const Races = preload("res://scripts/simulation/race_synthesis.gd")
const UI = preload("res://scripts/ui/game_theme.gd")
var profiles: Array = []
var selected_index = -1
var fields: Dictionary = {}
var age_fields: Dictionary = {}
var habitat_buttons: Dictionary = {}
var count_field: SpinBox
var seed_field: SpinBox
var roster: OptionButton
var preset_picker: OptionButton
var start_button: Button
var close_button: Button
var status_label: Label
var scroll: ScrollContainer
var editor: VBoxContainer
var form: GridContainer
var weights_grid: GridContainer
var serial = 0

func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	add_child(layout)
	UI.label(layout, "✦  Assemble the Pantheon", 22, UI.GOLD)
	UI.wrapped_label(layout, "Choose up to ten rival deities. Edit their personalities, portfolios and age priorities before the first dawn. Cancel leaves your existing worlds intact.", 12)
	var generation = HBoxContainer.new()
	layout.add_child(generation)
	UI.label(generation, "NPCs", 12)
	count_field = _spin(generation, 0, 10, 6)
	UI.label(generation, "Seed", 12)
	seed_field = _spin(generation, 0, 2147483647, 42)
	UI.button(generation, "Generate", _generate)
	UI.button(generation, "Six Presets", _defaults)
	var council = HBoxContainer.new()
	layout.add_child(council)
	roster = _picker(council, {})
	roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.button(council, "Add NPC", _add_generated)
	UI.button(council, "Remove", _remove)
	var presets = HBoxContainer.new()
	layout.add_child(presets)
	preset_picker = _picker(presets, {})
	preset_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in P.PRESETS:
		preset_picker.add_item(P.PRESETS[id][0])
		preset_picker.set_item_metadata(preset_picker.item_count - 1, id)
	UI.button(presets, "Add Preset", _add_preset)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	editor = VBoxContainer.new()
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	generation.reparent(content)
	presets.reparent(content)
	content.add_child(editor)
	form = GridContainer.new()
	form.columns = 2
	editor.add_child(form)
	for entry in [["name", "Name", 64], ["title", "Title", 64], ["domain", "Domain / portfolio", 64], ["ethos", "Ethos / goals", 240], ["myth", "Origin myth", 240], ["traits", "Traits · up to eight, comma-separated", 270]]:
		var edit = LineEdit.new()
		edit.max_length = entry[2]
		_box(entry[1]).add_child(edit)
		fields[entry[0]] = edit
	var color = ColorPickerButton.new()
	color.edit_alpha = false
	color.custom_minimum_size.y = 36
	_box("Divine color").add_child(color)
	fields.color = color
	for key in ["aggression", "patience", "curiosity"]: fields[key] = _spin(_box(key.capitalize() + " · 0–100"), 0, 100, 50)
	fields.terrain = _picker(_box("Preferred terrain"), Races.HABITATS)
	var races = {}
	for id in Races.ARCHETYPES: races[id] = Races.ARCHETYPES[id][1]
	fields.archetype_id = _picker(_box("Preferred racial archetype"), races)
	fields.branch = _picker(_box("First research preference"), P.BRANCHES)
	fields.alignment = _picker(_box("Preferred alignment"), {-1: "Corrupt (-1)", 0: "Neutral", 1: "Virtuous (+1)"})
	fields.spending_style = _picker(_box("Spending behavior"), P.STYLES)
	fields.reserve_power = _spin(_box("Frugal reserve · power points"), 0, 30, 0)
	var coast = CheckButton.new()
	coast.text = "Prefer coastal cradles"
	editor.add_child(coast)
	fields.coastal = coast
	UI.label(editor, "Favored habitats · choose at least one", 13, UI.GOLD)
	var habitats = HFlowContainer.new()
	editor.add_child(habitats)
	for biome in Races.HABITATS:
		var button = CheckButton.new()
		button.text = Races.HABITATS[biome]
		habitats.add_child(button)
		habitat_buttons[biome] = button
	UI.label(editor, "Age priorities · 0 disables; higher values favor an action", 13, UI.GOLD)
	UI.wrapped_label(editor, "Spenders keep choosing useful affordable actions. Frugal deities retain their reserve. Patient deities save for an avatar only when its age priority is enabled and no living avatar exists. Personality influences the relative priorities; no policy grants free powers.", 12)
	weights_grid = GridContainer.new()
	weights_grid.columns = 3
	editor.add_child(weights_grid)
	for age in ["1", "2", "3"]:
		var box = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		weights_grid.add_child(box)
		UI.label(box, "AGE " + age, 14, UI.GOLD)
		age_fields[age] = {}
		for action in P.ACTIONS:
			UI.label(box, str(action).replace("_", " ").capitalize(), 12)
			age_fields[age][action] = _spin(box, 0, 100, 0)
	status_label = UI.wrapped_label(layout, "", 12, UI.GOLD)
	var footer = HBoxContainer.new()
	layout.add_child(footer)
	close_button = UI.button(footer, "Cancel", hide)
	start_button = UI.button(footer, "Begin New World", _start)
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.theme_type_variation = "PrimaryButton"
	roster.item_selected.connect(_select)
	get_tree().root.size_changed.connect(_fit)
	_wire_focus(content)

func _box(title: String) -> VBoxContainer:
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_child(box)
	UI.label(box, title, 12, UI.MUTED)
	return box

func _spin(parent: Node, minimum: int, maximum: int, value: int) -> SpinBox:
	var spin = SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.value = value
	spin.custom_minimum_size.x = 75
	parent.add_child(spin)
	return spin

func _picker(parent: Node, options: Variant) -> OptionButton:
	var result = OptionButton.new()
	result.fit_to_longest_item = false
	result.clip_text = true
	for key in options:
		result.add_item(str(options[key]) if options is Dictionary else str(key))
		result.set_item_metadata(result.item_count - 1, key)
	parent.add_child(result)
	return result

func _wire_focus(node: Node) -> void:
	for child in node.get_children():
		if child is SpinBox: child.get_line_edit().focus_entered.connect(_reveal.bind(child))
		elif child is Control and child.focus_mode != Control.FOCUS_NONE: child.focus_entered.connect(_reveal.bind(child))
		_wire_focus(child)

func _reveal(control: Control) -> void:
	var rect = control.get_global_rect()
	var viewport = scroll.get_global_rect()
	if rect.position.y < viewport.position.y: scroll.scroll_vertical += int(rect.position.y - viewport.position.y)
	elif rect.end.y > viewport.end.y: scroll.scroll_vertical += int(rect.end.y - viewport.end.y)

func open_panel() -> void:
	_defaults()
	var dimensions = get_tree().root.size
	popup_centered(Vector2i(mini(900, dimensions.x - 40), mini(680, dimensions.y - 40)))
	call_deferred("_fit")
	close_button.grab_focus()
	scroll.scroll_vertical = 0

func _fit() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var dimensions = get_tree().root.size
	form.columns = 2 if dimensions.x >= 940 else 1
	weights_grid.columns = 3 if dimensions.x >= 940 else 1
	size = Vector2i(mini(900, dimensions.x - 40), mini(680, dimensions.y - 40))
	position = (dimensions - size) / 2

func _defaults() -> void:
	profiles = P.defaults()
	count_field.value = 6
	selected_index = 0
	_refresh()

func _generate() -> void:
	profiles = P.generate(int(count_field.value), int(seed_field.value))
	selected_index = 0 if not profiles.is_empty() else -1
	_refresh()

func _append(profile: Dictionary) -> void:
	_store_current()
	if profiles.size() >= 10:
		status_label.text = "A council supports at most ten NPC deities."
		return
	var base_name: String = profile.name.left(58)
	var base_id: String = profile.id.left(52)
	var number = 1
	while profiles.any(func(p): return p.id == profile.id or p.name.to_lower() == profile.name.to_lower()):
		number += 1
		profile.name = base_name + " " + str(number)
		profile.id = base_id + "_" + str(number)
	profiles.append(profile)
	selected_index = profiles.size() - 1
	count_field.value = profiles.size()
	_refresh()

func _add_generated() -> void:
	serial += 1
	_append(P.generate(1, (int(seed_field.value) + serial) & 2147483647)[0])

func _add_preset() -> void:
	_append(P.preset(preset_picker.get_item_metadata(preset_picker.selected)))

func _remove() -> void:
	if selected_index >= 0: profiles.remove_at(selected_index)
	selected_index = mini(selected_index, profiles.size() - 1)
	count_field.value = profiles.size()
	_refresh()

func _store_current() -> void:
	if selected_index < 0 or selected_index >= profiles.size(): return
	var p: Dictionary = profiles[selected_index]
	for key in fields:
		var field = fields[key]
		if key == "branch": continue
		if field is LineEdit:
			if key == "traits":
				p.traits = []
				for word in field.text.split(",", false): p.traits.append(word.strip_edges())
			else: p[key] = field.text.strip_edges()
		elif field is SpinBox: p[key] = int(field.value)
		elif field is OptionButton: p[key] = field.get_item_metadata(field.selected)
		elif field is ColorPickerButton: p[key] = field.color.to_html()
		elif field is CheckButton: p[key] = field.button_pressed
	var branch = fields.branch.get_item_metadata(fields.branch.selected)
	p.branches.erase(branch)
	p.branches.push_front(branch)
	var biomes = []
	for biome in p.biomes:
		if habitat_buttons[biome].button_pressed: biomes.append(biome)
	for biome in habitat_buttons:
		if habitat_buttons[biome].button_pressed and not biome in biomes: biomes.append(biome)
	p.biomes = biomes
	for age in age_fields:
		for action in age_fields[age]: p.age_priorities[age][action] = int(age_fields[age][action].value)
	if p.spending_style != "spender":
		var behavior = "Frugal" if p.spending_style == "reserve" else "Patient"
		if not behavior in p.traits and p.traits.size() < 8: p.traits.append(behavior)

func _select(index: int) -> void:
	_store_current()
	selected_index = index
	_refresh()

func _refresh() -> void:
	roster.clear()
	for p in profiles: roster.add_item(p.name if not p.name.is_empty() else "Unnamed deity")
	editor.visible = selected_index >= 0
	status_label.text = "%d NPC deities + you. Priorities apply to the current powers; diplomacy and autonomous wars are later milestones." % profiles.size()
	if selected_index < 0: return
	roster.select(selected_index)
	var p: Dictionary = profiles[selected_index]
	for key in fields:
		var field = fields[key]
		var value = p.branches[0] if key == "branch" else p[key]
		if field is LineEdit: field.text = ", ".join(value) if value is Array else value
		elif field is SpinBox: field.value = value
		elif field is OptionButton:
			for i in field.item_count:
				if field.get_item_metadata(i) == value: field.select(i)
		elif field is ColorPickerButton: field.color = Color.html(value)
		elif field is CheckButton: field.set_pressed_no_signal(value)
	for biome in habitat_buttons: habitat_buttons[biome].set_pressed_no_signal(biome in p.biomes)
	for age in age_fields:
		for action in age_fields[age]: age_fields[age][action].value = p.age_priorities[age][action]

func _start() -> void:
	_store_current()
	if not P.valid_roster(profiles):
		status_label.text = "Check unique nonblank names, at least one habitat, and up to eight short traits in every profile."
		return
	if SessionController.new_game(profiles): hide()
	else: status_label.text = SessionController.last_error
