extends PanelContainer

const UI = preload("res://scripts/ui/game_theme.gd")
signal power_invoked(message: String)
signal collapse_requested
signal create_race_requested
signal research_requested
signal armies_requested
signal catastrophe_requested
signal orders_requested
signal weave_requested
signal avatars_requested
signal evolution_requested
var world_grid: Node
var action_buttons: Dictionary = {}
var scope_buttons: Dictionary = {}
var category_buttons: Dictionary = {}
var climate_button: Button
var target_label: Label
var power_label: Label
var cost_label: Label
var scroll: ScrollContainer
var scope_label: Label
var clear_button: Button
var land_body: VBoxContainer
var race_body: VBoxContainer
var create_race_button: Button
var race_hint: Label
var research_button: Button
var armies_button: Button
var city_body: VBoxContainer
var miracle_body: VBoxContainer
var catastrophe_button: Button
var orders_button: Button
var weave_button: Button
var avatars_button: Button
var evolution_button: Button
var current_category = "Land & Sky"

const ACTIONS = {
	"volcanic": ["♨", "Volcanic Crags", "b35857"],
	"mountains": ["▲", "Raise Mountains", "b8b6ac"],
	"hills": ["△", "Rolling Hills", "c89557"],
	"swamp": ["♧", "Swamps & Mires", "85ae74"],
	"forest": ["♠", "Seed Forests", "61ac90"],
	"plains": ["☀", "Fertile Plains", "d8b761"],
	"desert": ["◇", "Arid Desert", "d7ac72"],
	"tundra": ["❄", "Frozen Tundra", "9bc6db"],
	"shallow_water": ["≈", "Create Lake", "7fb8d2"],
	"sink_ocean": ["≋", "Sink Ocean", "6a9ac5"]
}

func _ready() -> void:
	custom_minimum_size.x = 350
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	add_child(layout)
	var header = HBoxContainer.new()
	layout.add_child(header)
	UI.label(header, "✦  Divine Powers", 18, UI.GOLD)
	UI.spacer(header)
	UI.button(header, "›", func(): collapse_requested.emit()).tooltip_text = "Hide powers and expand the atlas"
	power_label = UI.label(layout, "", 14, UI.GOLD)
	var targets = HBoxContainer.new()
	layout.add_child(targets)
	target_label = UI.wrapped_label(targets, "Select a target on the atlas")
	clear_button = UI.button(targets, "Clear", func(): world_grid.clear_selection())
	var categories = HBoxContainer.new()
	categories.add_theme_constant_override("separation", 4)
	layout.add_child(categories)
	for category in ["Land & Sky", "Races", "Cities", "Miracles"]:
		var button = UI.button(categories, category)
		button.add_theme_font_size_override("font_size", 12)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_pressed = category == "Land & Sky"
		button.disabled = category != "Land & Sky"
		button.tooltip_text = "Terrain shaping" if category == "Land & Sky" else "Coming with the civilization and divine systems milestones."
		category_buttons[category] = button
	category_buttons["Land & Sky"].pressed.connect(select_category.bind("Land & Sky"))
	category_buttons["Races"].pressed.connect(select_category.bind("Races"))
	category_buttons["Cities"].pressed.connect(select_category.bind("Cities"))
	category_buttons["Miracles"].pressed.connect(select_category.bind("Miracles"))
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	layout.add_child(scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	var body = VBoxContainer.new()
	land_body = body
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	content.add_child(body)
	var subtabs = HBoxContainer.new()
	body.add_child(subtabs)
	var geology = UI.button(subtabs, "Geologic terrain")
	geology.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	geology.toggle_mode = true
	geology.button_pressed = true
	geology.pressed.connect(func(): geology.set_pressed_no_signal(true))
	climate_button = UI.button(subtabs, "Climate")
	climate_button.disabled = true
	climate_button.tooltip_text = "Climate simulation is not yet available in the Godot version."
	cost_label = UI.wrapped_label(body, "", 12, UI.GOLD)
	var scope_card = PanelContainer.new()
	scope_card.add_theme_stylebox_override("panel", UI.box(Color("0c1425"), Color("2a354a")))
	body.add_child(scope_card)
	var scope_body = VBoxContainer.new()
	scope_card.add_child(scope_body)
	scope_label = UI.label(scope_body, "RIPPLE SCOPE", 12, UI.MUTED)
	var scopes = HBoxContainer.new()
	scopes.add_theme_constant_override("separation", 6)
	scope_body.add_child(scopes)
	for scope in ["cascade", "regional", "pinpoint"]:
		var descriptions = {"cascade": "Cascade\n4 rings", "regional": "Regional\n2 rings", "pinpoint": "Pinpoint\n1 cell"}
		var button = UI.button(scopes, descriptions[scope], set_scope.bind(scope))
		button.add_theme_font_size_override("font_size", 12)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.tooltip_text = "Changes the area of effect. Power cost is the same for all scopes in the current rules."
		scope_buttons[scope] = button
	var grid = GridContainer.new()
	grid.columns = 2
	body.add_child(grid)
	for terrain in ACTIONS:
		var button = UI.button(grid, "", invoke_terrain.bind(terrain))
		button.custom_minimum_size.y = 56
		button.add_theme_font_size_override("font_size", 13)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_color_override("font_color", Color(ACTIONS[terrain][2]))
		action_buttons[terrain] = button
	UI.wrapped_label(body, "Lake creates shallow basins. Sink Ocean opens a deep trench. Use Races for civilization research or Cities for armies. Climate tools will follow later.", 12)
	race_body = VBoxContainer.new()
	race_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(race_body)
	UI.label(race_body, "SENTIENT GENESIS", 15, UI.GOLD)
	UI.wrapped_label(race_body, "Breathe life into a new people. Their civilization begins with one founding city on the selected land.")
	create_race_button = UI.button(race_body, "", func(): create_race_requested.emit())
	create_race_button.theme_type_variation = "PrimaryButton"
	race_hint = UI.wrapped_label(race_body, "")
	evolution_button = UI.button(race_body, "Advance a People", func(): evolution_requested.emit())
	research_button = UI.button(race_body, "Research Civilizations", func(): research_requested.emit())
	research_button.tooltip_text = "Advance your realms' technologies. No map selection is needed."
	UI.wrapped_label(race_body, "Create Race opens the Synthesizer and eleven customizable archetypes with cradle-based lore. Advance a people in place from Age 2. Divergent subraces, curses and settlement commands remain planned.", 12)
	city_body = VBoxContainer.new()
	content.add_child(city_body)
	UI.label(city_body, "ARMIES & CAMPAIGNS", 15, UI.GOLD)
	UI.wrapped_label(city_body, "Mobilize from inhabited cities you founded, then issue march orders. Forces move and fight when the round completes.")
	armies_button = UI.button(city_body, "Armies & Battle Reports", func(): armies_requested.emit())
	UI.wrapped_label(city_body, "Research improves combat and travel. Each city supports one army. Attack routes may encounter rival cities or hosts.", 12)
	miracle_body = VBoxContainer.new()
	content.add_child(miracle_body)
	UI.label(miracle_body, "CUSTOM MIRACLE WEAVING", 15, UI.GOLD)
	UI.wrapped_label(miracle_body, "Name a blessing, choose abundance, leyline income or sanctuary defense, and review 1–3 completed rounds of effect. Cost: 5 power in every age.")
	avatars_button = UI.button(miracle_body, "Divine Avatars", func(): avatars_requested.emit())
	weave_button = UI.button(miracle_body, "Weave Miracle · 5 Power", func(): weave_requested.emit())
	UI.label(miracle_body, "HOLY & ARCANE ORDERS", 15, UI.GOLD)
	UI.wrapped_label(miracle_body, "Found chapters in your cities for lasting active benefits, then command their role once per round. Orders unlock in Age 2.")
	orders_button = UI.button(miracle_body, "Orders & Chapters", func(): orders_requested.emit())
	UI.label(miracle_body, "CATASTROPHES", 15, UI.GOLD)
	UI.wrapped_label(miracle_body, "Meteor, Supervolcano, Deluge and Wildfire cost 10 power in every age. Select one atlas cell, preview the blast, then review the consequences before unleashing.")
	catastrophe_button = UI.button(miracle_body, "Catastrophes · 10 Power", func(): catastrophe_requested.emit())
	UI.wrapped_label(miracle_body, "The core ruins cities; fringe survivors need an active city outside the blast to sustain their realm. Avatars can manifest and perform reviewed commands.", 12)
	UI.wrapped_label(layout, "Thrift: end with 5 points or fewer to earn +1 next round (up to +3). Unspent power carries over.", 12)
	refresh_state()

func set_scope(scope: String) -> void:
	world_grid.ripple_scope = scope
	refresh_state()

func select_category(category: String) -> void:
	if category == "Cities" and GameManager.current_age < 2: category = "Land & Sky"
	current_category = category
	refresh_state()

func refresh_state() -> void:
	if not is_node_ready(): return
	var player = GameManager.get_deity_by_id("player_deity")
	var power = player.get("power", 0)
	var cost = RulesEngine.get_power_cost("shape_land", GameManager.current_age)
	var can_act = GameManager.is_deity_turn("player_deity")
	var selected = world_grid.selected_indices.size()
	var registry = world_grid.get_parent().get_node("CivilizationRegistry")
	category_buttons["Races"].disabled = false
	category_buttons["Cities"].disabled = GameManager.current_age < 2
	category_buttons["Miracles"].disabled = false
	category_buttons["Miracles"].tooltip_text = "Found and command orders, or review catastrophes. Avatars can manifest and perform reviewed commands."
	category_buttons["Cities"].tooltip_text = "Armies unlock in Age 2." if GameManager.current_age < 2 else "Mobilize and command armies."
	category_buttons["Races"].tooltip_text = "Create a race: 12/6/9 power in Ages 1/2/3. Advance a people from Age 2."
	if current_category == "Cities" and GameManager.current_age < 2: current_category = "Land & Sky"
	for category in ["Land & Sky", "Races", "Cities", "Miracles"]: category_buttons[category].set_pressed_no_signal(current_category == category)
	land_body.visible = current_category == "Land & Sky"
	race_body.visible = current_category == "Races"
	city_body.visible = current_category == "Cities"
	miracle_body.visible = current_category == "Miracles"
	var evolution_cost = RulesEngine.get_power_cost("advance_race", GameManager.current_age)
	evolution_button.text = "Advance a People · %d Power" % evolution_cost if GameManager.current_age >= 2 else "Advance a People · Age 2"
	evolution_button.tooltip_text = "Review a permanent adaptation in a race you created. Cost: %d power." % evolution_cost if GameManager.current_age >= 2 else "Unlocks in Age 2."
	var race_cost = RulesEngine.get_power_cost("create_race", GameManager.current_age)
	create_race_button.text = "Create Race · %d Power" % race_cost
	var reason = "Select exactly one empty land cell." if selected != 1 else registry.creation_error(world_grid.selected_indices[0])
	race_hint.text = reason if not reason.is_empty() else "Ready to create a race and found its capital."
	create_race_button.disabled = not reason.is_empty()
	create_race_button.tooltip_text = race_hint.text
	power_label.text = "⚡ Available power: %d points" % power
	target_label.text = "%d cells selected" % selected if selected > 1 else ("Target: cell #%d" % world_grid.selected_indices[0] if selected == 1 else "Select a target on the atlas")
	clear_button.disabled = selected == 0
	cost_label.text = "SHAPE LAND · %d POWER PER INVOCATION" % cost
	cost_label.tooltip_text = "Base 5 power × age multiplier (1/1.5/2); round up to whole points."
	scope_label.text = "RIPPLE SCOPE  /  " + world_grid.ripple_scope.to_upper()
	for scope in scope_buttons: scope_buttons[scope].set_pressed_no_signal(world_grid.ripple_scope == scope)
	for terrain in action_buttons:
		var button: Button = action_buttons[terrain]
		button.text = "%s  %s\n%d Power" % [ACTIONS[terrain][0], ACTIONS[terrain][1], cost]
		button.disabled = not can_act or selected == 0 or power < cost
		if not can_act: button.tooltip_text = "Wait for your turn."
		elif selected == 0: button.tooltip_text = "Select at least one cell on the atlas. Cost: %d power." % cost
		elif power < cost: button.tooltip_text = "Requires %d power; you have %d." % [cost, power]
		else: button.tooltip_text = "Invoke %s on your selection for %d power." % [ACTIONS[terrain][1], cost]

func invoke_terrain(terrain: String) -> void:
	if world_grid.invoke_divine_power(terrain, RulesEngine.get_power_cost("shape_land", GameManager.current_age)):
		power_invoked.emit(ACTIONS[terrain][1] + " invoked.")
	else:
		power_invoked.emit(world_grid.last_power_error)
	refresh_state()
