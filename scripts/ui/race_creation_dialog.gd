extends PopupPanel
const UI = preload("res://scripts/ui/game_theme.gd")
const Registry = preload("res://scripts/simulation/civilization_registry.gd")
const S = preload("res://scripts/simulation/race_synthesis.gd")
signal race_founded(civilization: Dictionary)
var registry: Node
var fields: Dictionary = {}
var submit_button: Button
var close_button: Button
var error_label: Label
var target_label: Label
var stats_label: Label
var context_label: Label
var target_index = -1
var active_tab = "synthesizer"
var category_filter = "civilized"
var scroll: ScrollContainer
var form_grid: GridContainer
var card_grid: GridContainer
var bodies: Dictionary = {}
var tab_buttons: Dictionary = {}
var filter_buttons: Dictionary = {}
var filter_row: HBoxContainer
var habitat_buttons: Dictionary = {}
var archetype_cards: Dictionary = {}
var archetype_load_buttons: Dictionary = {}
var card_profiles: Dictionary = {}
var card_lore: Dictionary = {}
var current_label: Label
var source_archetype = ""
var context_cradle = -1
var generation_seed = 0
var setting_profile = false
var fitting = false

func _ready() -> void:
	theme = UI.create_theme()
	generation_seed = Time.get_ticks_usec()
	var layout = VBoxContainer.new()
	add_child(layout)
	UI.label(layout, "✦  Genesis of Sentient Races", 22, UI.GOLD)
	target_label = UI.wrapped_label(layout, "", 13, UI.GOLD)
	target_label.custom_minimum_size.x = 300
	var tabs = HBoxContainer.new()
	layout.add_child(tabs)
	for entry in [["synthesizer", "Synthesizer"], ["archetypes", "Fantasy Archetypes"], ["current", "Current Races"]]:
		var button = UI.button(tabs, entry[1], _show_tab.bind(entry[0]))
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_buttons[entry[0]] = button
	filter_row = HBoxContainer.new()
	layout.add_child(filter_row)
	for category in S.CATEGORIES:
		var button = UI.button(filter_row, S.CATEGORIES[category], _filter_category.bind(category))
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filter_buttons[category] = button
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	for tab in tab_buttons:
		var body = VBoxContainer.new()
		content.add_child(body)
		bodies[tab] = body
	_build_synthesizer(bodies.synthesizer)
	_build_archetypes(bodies.archetypes)
	current_label = UI.wrapped_label(bodies.current, "", 13)
	error_label = UI.wrapped_label(layout, "", 12, Color("ffb7a3"))
	error_label.custom_minimum_size.x = 300
	var footer = HBoxContainer.new()
	layout.add_child(footer)
	close_button = UI.button(footer, "Cancel", hide)
	submit_button = UI.button(footer, "Create Race", _submit)
	submit_button.theme_type_variation = "PrimaryButton"
	submit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for field in fields.values():
		if field is LineEdit: field.text_changed.connect(func(_text): _form_changed())
		elif field is TextEdit: field.text_changed.connect(_form_changed)
		elif field is SpinBox: field.value_changed.connect(func(_value): _form_changed())
		elif field is OptionButton: field.item_selected.connect(func(_index): _form_changed())
		elif field is ColorPickerButton: field.color_changed.connect(func(_color): _form_changed())
		var focus_control = field.get_line_edit() if field is SpinBox else field
		focus_control.focus_entered.connect(_reveal.bind(focus_control))
	_configure_scroll_content(content)
	EventBus.cell_selected.connect(_selection_changed)
	EventBus.deity_power_changed.connect(func(_id, _power, _delta): _refresh_if_visible())
	EventBus.deity_turn_started.connect(func(_id): _refresh_if_visible())
	get_tree().root.size_changed.connect(_fit_after_layout)
	_show_tab("synthesizer")

func _configure_scroll_content(node: Node) -> void:
	for child in node.get_children():
		if child is Label and child.autowrap_mode != TextServer.AUTOWRAP_OFF: child.clip_text = true
		if child is BaseButton:
			var reveal = _reveal.bind(child)
			if not child.focus_entered.is_connected(reveal): child.focus_entered.connect(reveal)
		_configure_scroll_content(child)

func _build_synthesizer(body: VBoxContainer) -> void:
	UI.wrapped_label(body, "Build a people from scratch, generate a profile, or customize a fantasy archetype. Editing and generation are free; only founding spends power.", 12)
	var tools = HBoxContainer.new()
	body.add_child(tools)
	for entry in [["Generate Profile", _synthesize], ["Roll Species Name", _roll_species], ["Roll Realm Name", _roll_realm]]:
		var button = UI.button(tools, entry[0], entry[1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_grid = GridContainer.new()
	form_grid.columns = 2
	body.add_child(form_grid)
	for entry in [["name", "Species name", "Name your people", 48], ["demonym", "Demonym / collective", "Defaults to species name", 48], ["civilization_name", "Initial realm / civilization", "Defaults to <Race> Realm", 64], ["city_name", "Founding capital", "Defaults to <Race> Cradle", 64], ["traits", "Traits · comma-separated, up to 8", "Curious, Seafaring", 270], ["carapace_or_skin", "Integument / skin · editable", "Normal", 48]]:
		var box = _field_box(entry[1])
		var edit = LineEdit.new()
		edit.placeholder_text = entry[2]
		edit.max_length = entry[3]
		box.add_child(edit)
		fields[entry[0]] = edit
	var skins = _option(_field_box("Skin presets · applies to the skin field"), S.SKINS)
	skins.item_selected.connect(func(index): fields.carapace_or_skin.text = skins.get_item_text(index); _form_changed())
	_add_option("category", "People category", S.CATEGORIES)
	_add_option("stature", "Stature", Registry.STATURES)
	_add_option("limbs", "Body / limbs", Registry.LIMBS)
	_add_option("locomotion", "Locomotion / anatomy", S.LOCOMOTION)
	_add_option("sensory", "Sensory / vision", S.SENSES)
	_add_option("metabolism", "Metabolism", Registry.METABOLISMS)
	_add_option("intelligence_level", "Cognitive matrix / thought", S.COGNITION)
	_add_option("societal_behavior", "Societal philosophy", S.SOCIETIES)
	_add_option("base_alignment", "Alignment", {-1: "Corrupt (-1)", 0: "Neutral (0)", 1: "Virtuous (+1)"})
	_add_spin("lifespan_years", "Lifespan · years", 1, 10000, 1)
	_add_spin("military_bonus", "Racial military · attack and defense", 0, 6, 1)
	_add_spin("procreation_rate", "Growth / procreation multiplier", 0.4, 3, 0.05)
	_add_spin("tech_affinity", "Research affinity · future organic progress", 0.5, 2, 0.05)
	var color = ColorPickerButton.new()
	color.edit_alpha = false
	color.custom_minimum_size.y = 36
	_field_box("Civilization banner color").add_child(color)
	fields.banner_color = color
	UI.label(body, "Favored habitats", 13, UI.GOLD)
	var habitats = HFlowContainer.new()
	body.add_child(habitats)
	for biome in S.HABITATS:
		var button = CheckButton.new()
		button.text = S.HABITATS[biome]
		habitats.add_child(button)
		habitat_buttons[biome] = button
		button.toggled.connect(func(_pressed): _form_changed())
	UI.button(body, "Adapt Myth and Culture to Cradle", _adapt_context)
	context_label = UI.wrapped_label(body, "", 12, UI.MUTED)
	for entry in [["myth", "Species myth and lore · up to 2,048 characters"], ["culture", "Cultural traditions · up to 1,024 characters"]]:
		UI.label(body, entry[1], 12, UI.MUTED)
		var prose_field = TextEdit.new()
		prose_field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		prose_field.custom_minimum_size.y = 110 if entry[0] == "myth" else 90
		body.add_child(prose_field)
		fields[entry[0]] = prose_field
	stats_label = UI.wrapped_label(body, "", 13, UI.GOLD)
	UI.wrapped_label(body, "Military and growth values affect combat and population rules. Research affinity and habitats are saved for planned organic development. Descriptive traits and anatomy add no hidden immunities or travel powers.", 12)

func _field_box(title: String) -> VBoxContainer:
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_grid.add_child(box)
	UI.label(box, title, 12, UI.MUTED)
	return box

func _option(parent: Control, options: Variant) -> OptionButton:
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for key in options:
		picker.add_item(str(options[key]) if options is Dictionary else str(key))
		picker.set_item_metadata(picker.item_count - 1, key)
	parent.add_child(picker)
	return picker

func _add_option(key: String, title: String, options: Variant) -> void:
	fields[key] = _option(_field_box(title), options)

func _add_spin(key: String, title: String, minimum: float, maximum: float, step: float) -> void:
	var spin = SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	_field_box(title).add_child(spin)
	fields[key] = spin

func _build_archetypes(body: VBoxContainer) -> void:
	UI.wrapped_label(body, "Choose a classic people. Adapt its myth and culture to the cradle, then load the full profile into the synthesizer to customize and found it.", 12)
	card_grid = GridContainer.new()
	card_grid.columns = 2
	body.add_child(card_grid)
	for id in S.ARCHETYPES:
		var profile = S.archetype(id)
		card_profiles[id] = profile
		var card = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_grid.add_child(card)
		archetype_cards[id] = card
		var box = VBoxContainer.new()
		card.add_child(box)
		UI.label(box, profile.name, 17, Color.html(profile.banner_color))
		UI.wrapped_label(box, "%s · %s\n%s" % [S.CATEGORIES[profile.category], profile.societal_behavior, profile.traits], 12)
		card_lore[id] = UI.wrapped_label(box, "", 12)
		UI.wrapped_label(box, "Military +%d · Growth %.2f×\nResearch affinity %.2f× (profile)" % [profile.military_bonus, profile.procreation_rate, profile.tech_affinity], 12, UI.GOLD)
		UI.button(box, "Adapt to Cradle", _adapt_archetype.bind(id))
		archetype_load_buttons[id] = UI.button(box, "Customize / Synthesize", load_archetype.bind(id))
		_refresh_card(id)

func _refresh_card(id: String) -> void:
	var p: Dictionary = card_profiles[id]
	card_lore[id].text = p.myth + "\n\n" + p.culture
	if p.context_cradle_index >= 0: card_lore[id].text += "\n\nContext: cradle #%d" % p.context_cradle_index

func _seed() -> int:
	generation_seed += 1
	return generation_seed

func _cradle() -> Dictionary:
	var grid = registry.get_parent().get_node("WorldGrid")
	if target_index < 0 or target_index >= grid.cells.size(): return {}
	var cell: Dictionary = grid.cells[target_index].duplicate(true)
	cell.coastal = false
	for neighbor in registry.get_parent().get_node("Geopolitics").adjacent_indices(target_index):
		if grid.cells[neighbor].terrain in ["deep_ocean", "ocean", "shallow_water"]: cell.coastal = true
	return cell

func load_archetype(id: String) -> void:
	if not id in card_profiles: return
	set_profile(card_profiles[id].duplicate(true))
	_show_tab("synthesizer")
	scroll.scroll_vertical = 0

func _adapt_archetype(id: String) -> void:
	if _cradle().is_empty():
		error_label.text = "Select one valid cradle first."
		return
	card_profiles[id].merge(S.contextual_lore(card_profiles[id], _cradle(), _seed()), true)
	_refresh_card(id)

func _adapt_context() -> void:
	if _cradle().is_empty():
		error_label.text = "Select one valid cradle first."
		return
	set_profile(S.contextual_lore(get_profile(), _cradle(), _seed()))

func _synthesize() -> void:
	if _cradle().is_empty(): return
	set_profile(S.synthesize(get_profile().category, _cradle(), _seed()))

func _roll_species() -> void:
	set_profile(S.species_name(get_profile().category, _cradle(), _seed()))

func _roll_realm() -> void:
	fields.civilization_name.text = S.realm_name(get_profile(), _seed())
	_form_changed()

func _show_tab(tab: String) -> void:
	active_tab = tab
	for key in bodies: bodies[key].visible = key == tab
	for key in tab_buttons: tab_buttons[key].set_pressed_no_signal(key == tab)
	filter_row.visible = tab != "synthesizer"
	_filter_category(category_filter)
	scroll.scroll_vertical = 0
	_refresh_if_visible()
	call_deferred("_fit_after_layout")

func _filter_category(category: String) -> void:
	category_filter = category
	for key in filter_buttons: filter_buttons[key].set_pressed_no_signal(key == category)
	for id in archetype_cards: archetype_cards[id].visible = card_profiles[id].category == category
	_refresh_current()

func _refresh_current() -> void:
	if current_label == null: return
	current_label.text = ""
	for race in registry.races:
		if race.get("category", "civilized") != category_filter: continue
		current_label.text += "%s · %s\n%s\n%s · %s · %s\nTraits: %s\nMilitary %+d · Growth %.2f× · Affinity %.2f× (profile)\nHabitats: %s\n\n%s\n\n%s\n\n" % [race.name, race.demonym, GameManager.get_deity_by_id(race.creator_deity_id).name, race.carapace_or_skin, race.get("locomotion", "Normal Bipedal Gait"), race.get("sensory", "Normal Trichromatic Vision"), ", ".join(race.traits), race.military_bonus, race.get("procreation_rate", 1.0), race.get("tech_affinity", 1.0), ", ".join(race.get("favored_biomes", [])), race.get("myth", ""), race.get("culture", "")]
	if current_label.text.is_empty(): current_label.text = "No %s peoples have awakened yet." % S.CATEGORIES[category_filter].to_lower()

func open_for_cell(index: int) -> void:
	target_index = index
	source_archetype = ""
	context_cradle = -1
	var blank = {"name": "", "demonym": "", "civilization_name": "", "city_name": "", "traits": "", "carapace_or_skin": "Normal", "stature": "Medium", "limbs": "Bipedal", "metabolism": "Warm-blooded", "base_alignment": 0, "lifespan_years": 80, "intelligence_level": "Scholastic", "societal_behavior": "Feudal", "military_bonus": 0, "procreation_rate": 1.0}
	blank.merge(S.metadata({}), true)
	blank.banner_color = GameManager.get_deity_by_id("player_deity").color.to_html()
	set_profile(blank)
	_show_tab("synthesizer")
	var dimensions = get_tree().root.size
	popup_centered(Vector2i(mini(950, dimensions.x - 40), mini(680, dimensions.y - 40)))
	_refresh()
	call_deferred("_fit_after_layout")
	close_button.grab_focus()

func _fit_after_layout() -> void:
	if not is_inside_tree() or not visible or fitting: return
	fitting = true
	for pass_index in 2:
		await get_tree().process_frame
		if not is_inside_tree() or not visible:
			fitting = false
			return
		var dimensions = get_tree().root.size
		form_grid.columns = 2 if dimensions.x >= 940 else 1
		card_grid.columns = 2 if dimensions.x >= 940 else 1
		size = Vector2i(mini(950, dimensions.x - 40), mini(680, dimensions.y - 40))
		position = (dimensions - size) / 2
		await get_tree().process_frame
		_resize_wrapped(get_child(0))
	fitting = false

func _resize_wrapped(node: Node) -> void:
	for child in node.get_children():
		if child is Label and child.is_visible_in_tree() and child.autowrap_mode != TextServer.AUTOWRAP_OFF and child.clip_text:
			var font = child.get_theme_font("font")
			var font_size = child.get_theme_font_size("font_size")
			child.custom_minimum_size.y = ceili(font.get_multiline_string_size(child.text, HORIZONTAL_ALIGNMENT_LEFT, maxf(30, child.size.x), font_size).y) + 4
		_resize_wrapped(child)

func _reveal(control: Control) -> void:
	var rect = control.get_global_rect()
	var view = scroll.get_global_rect()
	if rect.position.y < view.position.y: scroll.scroll_vertical += int(rect.position.y - view.position.y)
	elif rect.end.y > view.end.y: scroll.scroll_vertical += int(rect.end.y - view.end.y)

func set_profile(profile: Dictionary) -> void:
	setting_profile = true
	if profile.has("archetype_id"): source_archetype = profile.archetype_id
	if profile.has("context_cradle_index"): context_cradle = int(profile.context_cradle_index)
	for key in profile:
		if not fields.has(key): continue
		var field = fields[key]
		if field is LineEdit: field.text = ", ".join(profile[key]) if profile[key] is Array else str(profile[key])
		elif field is TextEdit: field.text = profile[key]
		elif field is SpinBox: field.value = profile[key]
		elif field is ColorPickerButton:
			if Color.html_is_valid(profile[key]): field.color = Color.html(profile[key])
		elif field is OptionButton:
			for index in field.item_count:
				if field.get_item_metadata(index) == profile[key]: field.select(index)
	if profile.has("favored_biomes"):
		for biome in habitat_buttons: habitat_buttons[biome].set_pressed_no_signal(biome in profile.favored_biomes)
	setting_profile = false
	_refresh_if_visible()
	call_deferred("_fit_after_layout")

func get_profile() -> Dictionary:
	var result = {"archetype_id": source_archetype, "context_cradle_index": context_cradle, "favored_biomes": []}
	for key in fields:
		var field = fields[key]
		if field is LineEdit or field is TextEdit: result[key] = field.text
		elif field is ColorPickerButton: result[key] = field.color.to_html()
		elif field is SpinBox: result[key] = int(field.value) if key in ["lifespan_years", "military_bonus"] else field.value
		elif field is OptionButton: result[key] = field.get_item_metadata(field.selected)
	for biome in habitat_buttons:
		if habitat_buttons[biome].button_pressed: result.favored_biomes.append(biome)
	return result

func _selection_changed(_index: int, _cell: Dictionary) -> void:
	if not visible: return
	var grid = registry.get_parent().get_node("WorldGrid")
	target_index = grid.selected_indices[0] if grid.selected_indices.size() == 1 else -1
	_refresh()

func _form_changed() -> void:
	if not setting_profile: _refresh_if_visible()

func _refresh_if_visible() -> void:
	if visible and submit_button != null: _refresh()

func _refresh() -> void:
	var profile = get_profile()
	var cell = _cradle()
	var cost = RulesEngine.get_power_cost("create_race", GameManager.current_age)
	target_label.text = "%s · %d Power · Available %d\nAwakens a race, realm and capital with 500 people." % ["Cradle #%d · %s · %.1f°, %.1f°" % [target_index, str(cell.terrain).capitalize(), cell.lat, cell.lon] if not cell.is_empty() else "Select exactly one dry-land cradle", cost, GameManager.get_deity_by_id("player_deity").power]
	submit_button.text = "Awaken Species · %d Power" % cost
	var reason = registry.creation_error(target_index)
	if reason.is_empty(): reason = S.profile_error(profile)
	if reason.is_empty() and not Registry.valid_text(profile.name, 48): reason = "Give your people a name of 1–48 characters."
	submit_button.disabled = active_tab != "synthesizer" or not reason.is_empty()
	submit_button.tooltip_text = reason if active_tab == "synthesizer" else "Load an archetype into the synthesizer to customize and awaken it."
	error_label.text = reason if active_tab == "synthesizer" else ""
	context_label.text = "Custom or archetypal lore. Adapt to Cradle regenerates only myth and culture." if context_cradle < 0 else "Context generated for cradle #%d.%s" % [context_cradle, " Select Adapt to Cradle to update it for this location." if context_cradle != target_index else ""]
	stats_label.text = "MILITARY %+d · GROWTH %.2f× · RESEARCH AFFINITY %.2f× (profile)" % [profile.military_bonus, profile.procreation_rate, profile.tech_affinity]
	tab_buttons.current.text = "Current Races (%d)" % registry.races.size()
	_refresh_current()
	call_deferred("_fit_after_layout")

func _submit() -> void:
	if not visible or active_tab != "synthesizer": return
	var grid = registry.get_parent().get_node("WorldGrid")
	if grid.selected_indices.size() != 1 or grid.selected_indices[0] != target_index:
		error_label.text = "The cradle selection changed. Select one cradle and review it before awakening."
		return
	var result = registry.found_race(get_profile(), target_index)
	if result.is_empty():
		error_label.text = registry.last_error
		return
	hide()
	race_founded.emit(result)