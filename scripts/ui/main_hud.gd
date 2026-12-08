extends CanvasLayer
## Container layout owns all screen space; the atlas draws only inside its surface.
const UI = preload("res://scripts/ui/game_theme.gd")
const PowersPanel = preload("res://scripts/ui/powers_panel.gd")
const AtlasSurface = preload("res://scripts/ui/atlas_surface.gd")
const RaceDialog = preload("res://scripts/ui/race_creation_dialog.gd")
const ResearchDialog = preload("res://scripts/ui/tech_tree_modal.gd")
const ArmyDialog = preload("res://scripts/ui/army_panel.gd")
const BattleDialog = preload("res://scripts/ui/battle_modal.gd")
const CatastropheDialog = preload("res://scripts/ui/catastrophe_panel.gd")
const CatastropheReport = preload("res://scripts/simulation/catastrophe_report.gd")
const OrdersDialog = preload("res://scripts/ui/orders_panel.gd")
const OrderRules = preload("res://scripts/simulation/order_rules.gd")
const ArcaneDialog = preload("res://scripts/ui/arcane_tree_panel.gd")
const WarfareDialog = preload("res://scripts/ui/warfare_tree_panel.gd")
const LearningRules = preload("res://scripts/simulation/learning_rules.gd")
const Pantheon = preload("res://scripts/ai/pantheon.gd")
const EvolutionDialog = preload("res://scripts/ui/evolution_panel.gd")
const EvolutionRules = preload("res://scripts/simulation/evolution_rules.gd")
const AvatarDialog = preload("res://scripts/ui/avatar_panel.gd")
const MiracleDialog = preload("res://scripts/ui/miracle_panel.gd")
const MiracleRules = preload("res://scripts/simulation/miracle_rules.gd")
var world_grid: Node2D
var map_surface: Control
var powers_panel: PanelContainer
var survey_label: Label
var resource_button: Button
var end_turn_btn: Button
var epoch_label: Label
var year_label: Label
var power_label: Label
var deity_label: Label
var session_message: Label
var save_button: Button
var menu_button: Button
var powers_toggle: Button
var dialog: PopupPanel
var dialog_heading: Label
var dialog_text: RichTextLabel
var message_timer: Timer
var refresh_pending = false
var content_scroll: ScrollContainer
var civilizations_button: Button
var race_dialog: PopupPanel
var research_dialog: PopupPanel
var research_button: Button
var armies_button: Button
var army_dialog: PopupPanel
var arcane_dialog: PopupPanel
var warfare_dialog: PopupPanel
var battle_dialog: PopupPanel
var catastrophe_dialog: PopupPanel
var catastrophes_button: Button
var orders_dialog: PopupPanel
var orders_button: Button
var miracle_dialog: PopupPanel
var miracles_button: Button
var avatar_dialog: PopupPanel
var avatars_button: Button
var evolution_dialog: PopupPanel
var evolution_button: Button

func _ready() -> void:
	world_grid = get_tree().root.find_child("WorldGrid", true, false)
	get_window().min_size = Vector2i(800, 480)
	get_window().content_scale_size = Vector2i.ZERO
	_build_layout()
	EventBus.round_started.connect(func(_round, _age, _year): refresh_state())
	EventBus.deity_power_changed.connect(func(_id, _power, _delta): refresh_state())
	EventBus.cell_selected.connect(func(_index, _data): refresh_state())
	EventBus.deity_turn_started.connect(func(_id): refresh_state())
	EventBus.cell_terrain_shaped.connect(func(_index, _terrain, _height): _queue_refresh())
	SessionController.status_changed.connect(_show_session_message)
	world_grid.get_parent().get_node("CivilizationRegistry").entities_changed.connect(refresh_state)
	refresh_state()
	call_deferred("_sync_atlas_rect")

func _build_layout() -> void:
	var surface = Control.new()
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.theme = UI.create_theme()
	add_child(surface)
	var background = ColorRect.new()
	background.color = UI.BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.add_child(background)
	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 14)
	surface.add_child(margin)
	var layout = VBoxContainer.new()
	margin.add_child(layout)
	var top_panel = PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", UI.box(Color("10192b"), Color("29354a"), 8))
	layout.add_child(top_panel)
	var top = VBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top_panel.add_child(top)
	var status = HFlowContainer.new()
	top.add_child(status)
	UI.label(status, "✦  MEGLIN", 20, UI.GOLD)
	epoch_label = UI.label(status, "", 15, UI.GOLD)
	year_label = UI.label(status, "", 14)
	deity_label = UI.label(status, "", 13, UI.MUTED)
	power_label = UI.label(status, "", 14, UI.GOLD)
	end_turn_btn = UI.button(status, "End Turn  ›", func(): GameManager.end_turn("player_deity"))
	end_turn_btn.theme_type_variation = "PrimaryButton"
	var navigation = HFlowContainer.new()
	top.add_child(navigation)
	save_button = UI.button(navigation, "◇ Save World", func(): SessionController.save_current_game())
	menu_button = UI.button(navigation, "Menu", func(): SessionController.return_to_menu())
	menu_button.tooltip_text = "Save this world and return to the start menu"
	UI.button(navigation, "? Guide", _show_guide)
	UI.button(navigation, "♔ Pantheon", _show_pantheon)
	UI.button(navigation, "▤ Chronicle", _show_chronicle)
	civilizations_button = UI.button(navigation, "Civilizations · 0", _show_civilizations)
	civilizations_button.tooltip_text = "Inspect the world's races, civilizations and founding cities."
	research_button = UI.button(navigation, "Research", _open_research)
	research_button.tooltip_text = "Guide technology in your civilizations. Unlocks in Age 2."
	armies_button = UI.button(navigation, "Armies", _open_armies)
	armies_button.tooltip_text = "Mobilize, march and inspect your forces and battle reports."
	catastrophes_button = UI.button(navigation, "Catastrophes", _open_catastrophes)
	catastrophes_button.tooltip_text = "Preview and review a disaster before unleashing it for 10 power."
	orders_button = UI.button(navigation, "Orders", _open_orders)
	orders_button.tooltip_text = "Found chapters and command their real role effects."
	evolution_button = UI.button(navigation, "Evolve Race", _open_evolution)
	avatars_button = UI.button(navigation, "Avatars", _open_avatars)
	miracles_button = UI.button(navigation, "Miracles", _open_miracles)
	miracles_button.tooltip_text = "Weave a named, temporary blessing for 5 power."
	var globe = UI.button(navigation, "3D Globe · Soon")
	globe.disabled = true
	globe.tooltip_text = "The 3D globe is planned; the 2D atlas is available now."
	powers_toggle = UI.button(navigation, "Hide Powers  ›", toggle_powers)
	content_scroll = ScrollContainer.new()
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_scroll.follow_focus = true
	content_scroll.get_v_scroll_bar().value_changed.connect(func(_value): call_deferred("_sync_atlas_rect"))
	layout.add_child(content_scroll)
	var body = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_scroll.add_child(body)
	var atlas = PanelContainer.new()
	atlas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atlas.custom_minimum_size.x = 300
	atlas.add_theme_stylebox_override("panel", UI.box(Color("131820"), Color("655334"), 14))
	body.add_child(atlas)
	var atlas_layout = VBoxContainer.new()
	atlas.add_child(atlas_layout)
	var tools = HFlowContainer.new()
	atlas_layout.add_child(tools)
	UI.label(tools, "◎  CARTOGRAPHER'S TABLE", 17, UI.GOLD)
	var geography = UI.button(tools, "2D Atlas · Geography")
	geography.toggle_mode = true
	geography.button_pressed = true
	geography.pressed.connect(func(): geography.set_pressed_no_signal(true))
	geography.tooltip_text = "The physical world: 24 latitude bands × 48 meridians"
	resource_button = UI.button(tools, "Resources", _toggle_resources)
	resource_button.toggle_mode = true
	UI.wrapped_label(atlas_layout, "Click to survey · Drag to select multiple cells · Shift-click to add or remove", 12, UI.MUTED)
	map_surface = AtlasSurface.new()
	map_surface.world_grid = world_grid
	world_grid.atlas_canvas = map_surface
	map_surface.custom_minimum_size = Vector2(270, 140)
	map_surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_surface.clip_contents = true
	atlas_layout.add_child(map_surface)
	map_surface.resized.connect(func(): call_deferred("_sync_atlas_rect"))
	map_surface.item_rect_changed.connect(func(): call_deferred("_sync_atlas_rect"))
	map_surface.gui_input.connect(_on_atlas_input)
	map_surface.mouse_exited.connect(func(): world_grid.hovered_index = -1; world_grid.queue_redraw())
	var survey_card = PanelContainer.new()
	survey_card.add_theme_stylebox_override("panel", UI.box(Color("0b1322"), Color("2b3a4d"), 10))
	atlas_layout.add_child(survey_card)
	survey_label = UI.wrapped_label(survey_card, "", 13)
	var legend = HFlowContainer.new()
	legend.add_theme_constant_override("h_separation", 10)
	legend.add_theme_constant_override("v_separation", 4)
	atlas_layout.add_child(legend)
	for terrain in ["deep_ocean", "ocean", "plains", "forest", "mountains", "hills", "swamp", "desert", "tundra", "volcanic"]:
		UI.label(legend, "■ " + world_grid.TERRAIN_TYPES[terrain]["name"], 11, world_grid.TERRAIN_TYPES[terrain]["color"].lightened(0.25))
	UI.wrapped_label(atlas_layout, "◇ Mithril   ▪ Gold / ore   ● Mana springs   ● River delta   ⚑ Army   × Ruins   ○ Miracle · ✦ Avatar", 11, UI.MUTED)
	powers_panel = PowersPanel.new()
	powers_panel.world_grid = world_grid
	powers_panel.collapse_requested.connect(toggle_powers)
	powers_panel.power_invoked.connect(_on_power_invoked)
	powers_panel.create_race_requested.connect(_open_race_form)
	powers_panel.research_requested.connect(_open_research)
	powers_panel.armies_requested.connect(_open_armies)
	powers_panel.catastrophe_requested.connect(_open_catastrophes)
	powers_panel.orders_requested.connect(_open_orders)
	powers_panel.evolution_requested.connect(_open_evolution)
	powers_panel.avatars_requested.connect(_open_avatars)
	powers_panel.weave_requested.connect(_open_miracles)
	body.add_child(powers_panel)
	var footer = HBoxContainer.new()
	layout.add_child(footer)
	UI.label(footer, "DAWN OF WORLDS  /  GENESIS OF DEITIES", 10, UI.MUTED)
	UI.spacer(footer)
	session_message = UI.wrapped_label(footer, "", 12, UI.MUTED)
	session_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	message_timer = Timer.new()
	message_timer.one_shot = true
	message_timer.wait_time = 5
	message_timer.timeout.connect(func(): session_message.text = "")
	add_child(message_timer)
	_build_dialog(surface)
	race_dialog = RaceDialog.new()
	race_dialog.registry = world_grid.get_parent().get_node("CivilizationRegistry")
	race_dialog.race_founded.connect(_on_race_founded)
	surface.add_child(race_dialog)
	research_dialog = ResearchDialog.new()
	research_dialog.tech_tree = world_grid.get_parent().get_node("TechTree")
	research_dialog.registry = world_grid.get_parent().get_node("CivilizationRegistry")
	surface.add_child(research_dialog)
	army_dialog = ArmyDialog.new()
	army_dialog.military = world_grid.get_parent().get_node("ArmySystem")
	army_dialog.registry = world_grid.get_parent().get_node("CivilizationRegistry")
	army_dialog.world_grid = world_grid
	surface.add_child(army_dialog)
	arcane_dialog = ArcaneDialog.new()
	arcane_dialog.technology = world_grid.get_parent().get_node("TechTree")
	arcane_dialog.registry = world_grid.get_parent().get_node("CivilizationRegistry")
	surface.add_child(arcane_dialog)
	research_dialog.arcane_requested.connect(arcane_dialog.open_for_civilization)
	arcane_dialog.research_requested.connect(research_dialog.open_for_civilization)
	warfare_dialog = WarfareDialog.new()
	warfare_dialog.technology = world_grid.get_parent().get_node("TechTree")
	warfare_dialog.registry = world_grid.get_parent().get_node("CivilizationRegistry")
	surface.add_child(warfare_dialog)
	research_dialog.warfare_requested.connect(warfare_dialog.open_for_civilization)
	warfare_dialog.research_requested.connect(research_dialog.open_for_civilization)
	battle_dialog = BattleDialog.new()
	surface.add_child(battle_dialog)
	army_dialog.report_requested.connect(battle_dialog.show_battle_result)
	catastrophe_dialog = CatastropheDialog.new()
	catastrophe_dialog.system = world_grid.get_parent().get_node("CatastropheSystem")
	catastrophe_dialog.world_grid = world_grid
	surface.add_child(catastrophe_dialog)
	catastrophe_dialog.report_requested.connect(_show_catastrophe_report)
	orders_dialog = OrdersDialog.new()
	orders_dialog.system = world_grid.get_parent().get_node("Orders")
	orders_dialog.registry = world_grid.get_parent().get_node("CivilizationRegistry")
	surface.add_child(orders_dialog)
	miracle_dialog = MiracleDialog.new()
	miracle_dialog.system = world_grid.get_parent().get_node("Miracles")
	miracle_dialog.world_grid = world_grid
	surface.add_child(miracle_dialog)
	avatar_dialog = AvatarDialog.new()
	avatar_dialog.system = world_grid.get_parent().get_node("Avatars")
	avatar_dialog.world_grid = world_grid
	surface.add_child(avatar_dialog)
	evolution_dialog = EvolutionDialog.new()
	evolution_dialog.system = world_grid.get_parent().get_node("RaceEvolution")
	surface.add_child(evolution_dialog)

func _open_evolution() -> void:
	evolution_dialog.open_panel()

func _open_avatars() -> void:
	avatar_dialog.open_panel()

func _open_miracles() -> void:
	miracle_dialog.open_panel()

func _open_orders() -> void:
	orders_dialog.open_panel()

func _open_catastrophes() -> void:
	catastrophe_dialog.open_panel()

func _show_catastrophe_report(report: Dictionary) -> void:
	_open_dialog("Catastrophe Aftermath", CatastropheReport.describe(report))

func _open_armies() -> void:
	army_dialog.open_panel()

func _open_research() -> void:
	research_dialog.open_for_civilization()

func _sync_atlas_rect() -> void:
	if is_instance_valid(map_surface) and map_surface.size.x > 0:
		world_grid.set_atlas_area(map_surface.get_global_rect())

func toggle_powers() -> void:
	powers_panel.visible = not powers_panel.visible
	powers_toggle.text = "Hide Powers  ›" if powers_panel.visible else "‹  Show Powers"
	call_deferred("_sync_atlas_rect")

func _on_atlas_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var translated = event.duplicate()
		translated.position += map_surface.get_global_rect().position
		# A pressed Control keeps receiving motion after the pointer leaves it.
		# Ignore hidden map rows beneath the scrolling content/footer.
		if not content_scroll.get_global_rect().intersection(map_surface.get_global_rect()).has_point(translated.position):
			world_grid.hovered_index = -1
			world_grid.queue_redraw()
			return
		world_grid.handle_atlas_input(translated)

func refresh_state() -> void:
	if not is_instance_valid(powers_panel): return
	var player = GameManager.get_deity_by_id("player_deity")
	var age_name = {1: "First Age · Land", 2: "Second Age · Races", 3: "Third Age · Empires"}
	epoch_label.text = age_name[GameManager.current_age]
	year_label.text = "Year %d  ·  Round %d" % [GameManager.current_year, GameManager.current_round]
	if GameManager.current_age < 3: year_label.text += "  (%d/5)" % GameManager.age_round
	deity_label.text = "Your turn · " + player.get("name", "") if GameManager.is_deity_turn("player_deity") else "Council in session"
	power_label.text = "⚡ %d Pts  ·  2d6: %d  ·  Thrift +%d" % [player.get("power", 0), player.get("last_roll", 0), player.get("thrift", 0)]
	var can_act = GameManager.is_deity_turn("player_deity")
	end_turn_btn.disabled = not can_act
	save_button.disabled = not can_act
	menu_button.disabled = not can_act
	powers_panel.refresh_state()
	var registry = world_grid.get_parent().get_node("CivilizationRegistry")
	civilizations_button.text = "Civilizations · %d" % registry.civilizations.size()
	resource_button.set_pressed_no_signal(world_grid.show_resources)
	resource_button.text = "Resources · " + ("On" if world_grid.show_resources else "Off")
	armies_button.text = "Armies · %d" % registry.armies.size()
	avatars_button.text = "Avatars · %d" % registry.avatars.filter(func(av): return av["is_alive" ]).size()
	orders_button.text = "Orders · %d" % registry.orders.size()
	miracles_button.text = "Miracles · %d" % registry.miracles.size()
	if world_grid.selected_indices.is_empty():
		survey_label.text = "Select a cell to survey its terrain, elevation and resources."
	else:
		var cell: Dictionary = world_grid.cells[world_grid.selected_indices[0]]
		survey_label.text = "Cell #%d  ·  %s  ·  Elevation %.2f\n%.1f° latitude / %.1f° longitude  ·  %s" % [cell["index"], world_grid.TERRAIN_TYPES[cell["terrain"]]["name"], cell["elevation"], cell["lat"], cell["lon"], "No resource vein" if cell["resource_type"].is_empty() else cell["resource_type"].replace("_", " ").capitalize()]
		if world_grid.selected_indices.size() > 1: survey_label.text = "%d cells selected  ·  First target: " % world_grid.selected_indices.size() + survey_label.text
		if not cell["city_id"].is_empty():
			for city in registry.cities:
				if city["id"] == cell["city_id"] and city["is_ruined"]: survey_label.text = "RUINED SETTLEMENT · " + survey_label.text
			for civ in registry.civilizations:
				if civ["id"] == cell.get("civ_id", ""):
					survey_label.text = "%s · %s · Population %d\n" % [cell["city_name"], civ["name"], cell["population"]] + survey_label.text
		elif not cell.get("civ_id", "").is_empty():
			for civ in registry.civilizations:
				if civ["id"] == cell["civ_id"]: survey_label.text = "Frontier of %s\n" % civ["name"] + survey_label.text
		for army in registry.armies:
			if army["cell_index"] == cell["index"]:
				survey_label.text = "%s · Fatigue %d · %s\n" % [army["name"], army["fatigue"], "Holding" if army["target_index"] < 0 else "Marching to #%d" % army["target_index"]] + survey_label.text
		for av in registry.avatars:
			if av["is_alive"] and av["cell_index"] == cell["index"]: survey_label.text = "Avatar: %s · %s\n" % [av["name"], GameManager.get_deity_by_id(av["deity_id"])["name"]] + survey_label.text
		for miracle in registry.miracles:
			if miracle["cell_index"] == cell["index"]:
				survey_label.text = "%s · %s · Ends after round %d\n" % [miracle["name"], MiracleRules.TYPES[miracle["effect"]]["name"], miracle["expires_after_round"]] + survey_label.text

func _queue_refresh() -> void:
	if not refresh_pending:
		refresh_pending = true
		call_deferred("_refresh_world")

func _refresh_world() -> void:
	refresh_pending = false
	refresh_state()

func _toggle_resources() -> void:
	world_grid.show_resources = not world_grid.show_resources
	world_grid.queue_redraw()
	refresh_state()

func _on_power_invoked(message: String) -> void:
	_show_session_message(message)
	refresh_state()
	var tween = create_tween()
	map_surface.modulate = Color(1.18, 1.13, 1.02)
	tween.tween_property(map_surface, "modulate", Color.WHITE, 0.35)

func _show_session_message(message: String) -> void:
	session_message.text = message
	var error = not SessionController.last_error.is_empty()
	session_message.modulate = Color("ffb7a3") if error else Color("b3cfb0")
	message_timer.stop()
	if not error: message_timer.start()

func _build_dialog(parent: Control) -> void:
	dialog = PopupPanel.new()
	dialog.size = Vector2i(640, 420)
	parent.add_child(dialog)
	var column = VBoxContainer.new()
	dialog.add_child(column)
	dialog_heading = UI.label(column, "", 22, UI.GOLD)
	dialog_text = RichTextLabel.new()
	dialog_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialog_text.custom_minimum_size = Vector2(280, 220)
	dialog_text.selection_enabled = true
	column.add_child(dialog_text)
	UI.button(column, "Close", func(): dialog.hide())

func _open_dialog(title: String, content: String) -> void:
	dialog_heading.text = title
	dialog_text.text = content
	dialog.popup_centered(Vector2i(mini(640, get_window().size.x - 60), mini(440, get_window().size.y - 60)))

func _show_pantheon() -> void:
	var content = ""
	for deity in GameManager.deities:
		content += "%s — %s\n%s\nPower: %d  ·  Thrift: +%d\n\n" % [deity["name"], deity["title"], deity["domain"], deity["power"], deity["thrift"]]
		if not deity["is_player"]:
			var p: Dictionary = deity.get("ai_profile", Pantheon.legacy_profile(deity))
			content += "%s\n%s\nTraits: %s\nAggression %d · Patience %d · Curiosity %d\n%s · Reserve %d\nFavored terrain: %s · Race: %s\n\n" % [p.ethos, p.myth, ", ".join(p.traits), p.aggression, p.patience, p.curiosity, Pantheon.STYLES[p.spending_style], p.reserve_power if p.spending_style == "reserve" else 0, p.terrain, p.archetype_id]
			for age in ["1", "2", "3"]:
				var priorities: Array[String] = []
				for action in Pantheon.ACTIONS:
					if p.age_priorities[age][action] > 0: priorities.append("%s %d" % [str(action).replace("_", " "), p.age_priorities[age][action]])
				content += "Age %s: %s\n" % [age, ", ".join(priorities) if not priorities.is_empty() else "Conserve; all priorities disabled"]
			content += "\n"
	_open_dialog("The Divine Pantheon", content)

func _show_chronicle() -> void:
	var entries = get_tree().current_scene.get_node("Chronicler").history_log
	var content = "The world's history will unfold here as the ages advance."
	if not entries.is_empty():
		content = ""
		for entry in entries:
			content += "Age %d · %s\n\n" % [entry.get("age", GameManager.current_age), entry.get("text", "")]
	_open_dialog("The Great Chronicle", content)

func _show_guide() -> void:
	_open_dialog("A Guide to Creation", "Select a cell on the atlas, or drag across several cells. Shift-click adds or removes a cell.\n\nChoose Cascade, Regional, or Pinpoint to set the area of effect, then invoke a terrain power. Each card shows its actual power cost. Land shaping costs 5/8/10 in Ages 1/2/3 (base 5 × 1/1.5/2, rounded up). Creating a race costs 12/6/9 (base 6 × 2/1/1.5).\n\nIn any age, select one empty land cell and open Races → Create Race. The Synthesizer lets you generate a complete profile or build one manually; Fantasy Archetypes offers eleven editable peoples in Civilized, Monstrous and Aberration groups. Load one into the synthesizer, customize its anatomy, senses, society, habitats, banner, traits and bounded stats, and use Adapt Myth and Culture to Cradle to regenerate location-based lore. All editing and generation is free. Military and growth values affect simulation; research affinity and inhabited favored habitats now influence natural learning. Current Races inspects existing peoples. Name your people, their realm and their founding city. Inspect them with Civilizations.\n\nEnd Turn lets the other deities act and advances the round. End with 5 points or fewer to increase your Thrift bonus, up to +3.\n\nSave World preserves your progress. Menu saves before leaving; Continue resumes your latest world.\n\nAfter complete rounds in Age 2/3, cities grow and realms claim adjacent land. Four territory cells per active settlement and a city of at least 500 people can support a new town: 180 colonists migrate along a land route. Inspect realm totals and every town with Civilizations.\n\nNew Game lets you assemble a council of up to ten NPC deities, using presets, local generation or edited profiles. Their portfolios, racial archetypes, personalities and per-age weights guide current powers. NPCs repeatedly spend on useful legal actions until none fit their budget. Frugal profiles retain a specified reserve; Patient profiles save for an enabled avatar goal. Chronicle explains each turn result; Pantheon shows profiles and priorities. Automatic military campaigns and diplomacy remain planned. Other deities shape unclaimed land, found realms and research their technologies. Inspect research tiers in Civilizations and actual actions in Chronicle. Open Research or Races → Research Civilizations to advance one tier in a realm you founded. Research costs 6 power in Age 2 or 4 in Age 3. Agriculture increases growth; knowledge earns each inhabited city 5/15/30/60 wealth per completed round at tiers 2–5. New towns earn from their next round. Open Armies or Cities → Armies & Battle Reports to mobilize from an inhabited city you own for 4 power in Age 2 or 3 in Age 3. Select an atlas destination before opening the panel, or enter its cell number. March orders are free; forces move and fight after the full round. Naval research improves speed and water transit; martial and arcane research affect battle scores. A decisive sack ruins the city, kills 70% of its population, and relocates its capital if another city survives. Last Battle Report shows the rolls and consequences. Open Catastrophes, or Miracles → Catastrophes, with exactly one atlas cell selected. All four disasters cost 10 power in every age. The colored atlas overlay shows the core and fringe; Review Impact lists the actual losses, ruins, capital relocations and extinction before Unleash is enabled. Changing the target, type or world requires another review. A realm needs an active city outside the blast to survive. Last Report reopens the saved aftermath. Open Orders, or Miracles → Orders & Chapters, in Age 2/3. Found an order in an inhabited city you own for 6/4 power; command it once per round for 3/2. Knightly chapters strengthen armies and host defense and can rally fatigue; holy orders defend the realm and can consecrate its alignment; arcane colleges defend and repair host walls; druids improve fertility and can restore their grove; syndicates earn wealth and can run trade missions. The Orders screen shows current host stats, active benefits and command results. Ruined or empty chapters become dormant and lose their benefits. Open Miracles, or Miracles → Weave Miracle, with one atlas cell selected. Name the blessing, choose its effect and 1–3 completed rounds, then Review before Weave. Every miracle costs 5 power. Abundance raises effective fertility to 1 without changing the base, Leyline adds up to 10 city wealth each completed round, and Sanctuary gives +2 local defense. Gifts can aid rivals. Only one miracle fits a cell. Effects last through their final combat/growth round and then expire; unsuitable terrain, ruined cities and disasters can cancel them sooner. The roster, map rings and survey show active blessings and their expiry. Open Avatars, or Miracles → Divine Avatars, to manifest one champion per patron on dry land for 10/7/8 power by age. All forms can fly. Select a neighboring atlas cell to Move, or the avatar cell to Lead Host or weave a one-round blessing. Review before Command; costs are 2/1/1, one successful command each round. Lead gives +2 attack/defense to a same-patron host through this combat round and follows its march. A lost host takes its attached avatar with it. Catastrophe forecasts name fallen avatars; unattached champions survive ordinary city ruin. Fallen records remain, allowing another manifestation. Open Evolve Race, or Races → Advance a People, in Age 2/3. Choose a people you created, one permanent adaptation and optional new names. Review the profile and settlement growth changes, then Advance for 8 power in Age 2 or 3. All realms of that race share the racial military and procreation changes; population, sovereignty and research stay intact. Each preset can be learned once, with one advancement per race per round. The race needs a living inhabited settlement and room for its added trait. Evolution history survives saving and appears in Civilizations. Living player and NPC realms gain natural learning each completed round from Age 2. Research shows progress, causes and a free study focus. Affinity, culture, resources, coasts/contact, active chapters/blessings and current conflict influence gains. Sacks/disasters halve study; lost realms pause. Discoveries affect subsequent rounds. Paid research preserves partial progress and clears it at maximum. Creating a divergent subrace remains planned. Mana spending, the full climate model and 3D tools will follow later.")

func _open_race_form() -> void:
	if world_grid.selected_indices.size() != 1:
		_show_session_message("Select exactly one empty land cell for a founding city.")
		return
	var registry = world_grid.get_parent().get_node("CivilizationRegistry")
	var reason = registry.creation_error(world_grid.selected_indices[0])
	if not reason.is_empty():
		_show_session_message(reason)
		return
	race_dialog.open_for_cell(world_grid.selected_indices[0])

func _on_race_founded(civ: Dictionary) -> void:
	refresh_state()
	_show_session_message(civ["name"] + " founded. Inspect it with Civilizations.")

func _show_civilizations() -> void:
	var registry = world_grid.get_parent().get_node("CivilizationRegistry")
	var content = "No civilizations have awakened yet.\n\nIn any age, select one empty land cell, open Races, and create your first people and founding city."
	if not registry.civilizations.is_empty():
		content = ""
		for civ in registry.civilizations:
			var race: Dictionary = {}
			var city: Dictionary = {}
			for candidate in registry.races:
				if candidate["id"] == civ["race_id"]: race = candidate
			for candidate in registry.cities:
				if candidate["id"] == civ["capital_city_id"]: city = candidate
			var founder = GameManager.get_deity_by_id(civ["creator_deity_id"])
			var population = 0
			var territory = 0
			var settlements: Array = []
			for candidate in registry.cities:
				if candidate["civ_id"] == civ["id"]:
					population += int(candidate["population"])
					settlements.append(candidate)
			for cell in world_grid.cells:
				if cell.get("civ_id", "") == civ["id"]: territory += 1
			content += "%s\n%s · Founded by %s\nCapital: %s · Cell #%d · Population %d\nAlignment: %+d\n%s skin · %s · %s · %s\nLifespan: %d years · Demonym: %s\nTraits: %s\nHeraldry: %s\n\n" % [civ["name"], race["name"], founder.get("name", "Unknown"), city["name"], city["cell_index"], city["population"], civ["alignment"], race["carapace_or_skin"], race["stature"], race["limbs"], race["metabolism"], race["lifespan_years"], race["demonym"], ", ".join(race["traits"]), civ["heraldry"]["blazon"]]
			content += "Realm population: %d · Territory: %d cells · Settlements: %d\n" % [population, territory, settlements.size()]
			content += "Racial military: %+d · Procreation multiplier: %.2f\n" % [race["military_bonus"], race.get("procreation_rate", 1.0)]
			content += "Category: %s · Thought: %s · Society: %s\nLocomotion: %s · Senses: %s\nHabitats: %s · Research affinity: %.2f×\n" % [str(race.get("category", "civilized")).capitalize(), race["intelligence_level"], race["societal_behavior"], race.get("locomotion", "Normal Bipedal Gait"), race.get("sensory", "Normal Trichromatic Vision"), ", ".join(race.get("favored_biomes", [])), race.get("tech_affinity", 1.0)]
			if not race.get("myth", "").is_empty(): content += "Myth: " + race["myth"] + "\n"
			if not race.get("culture", "").is_empty(): content += "Culture: " + race["culture"] + "\n"
			for entry in race.get("evolutions", []): content += "Adaptation: %s · Round %d\n" % [EvolutionRules.PRESETS[entry["preset"]]["name"], entry["round"]]
			var branches: Array[String] = []
			for category in civ["tech_tiers"]: branches.append("%s %d/5" % [category.capitalize(), civ["tech_tiers"][category]])
			content += "Research: " + " · ".join(branches) + "\n"
			var learning = LearningRules.metadata(civ)
			content += "Natural learning · Focus: %s · Last studied round: %d\n" % [learning.learning_focus if not learning.learning_focus.is_empty() else "Automatic / none", learning.learning_last_round]
			for branch in LearningRules.BRANCHES:
				var limit = LearningRules.THRESHOLDS[int(civ.tech_tiers[branch])]
				if branch == "martial" and civ.get("warfare_study_path", "metallurgy") != "metallurgy":
					var war = LearningRules.Warfare.metadata(civ)
					var target = LearningRules.Warfare.next_node(civ, war.warfare_study_path)
					content += "Warfare: %s study · Doctrine: %s\n" % [war.warfare_study_path.capitalize(), war.warfare_doctrine.capitalize()]
					limit = LearningRules.Warfare.THRESHOLDS[LearningRules.Warfare.NODES[target].depth] if not target.is_empty() else 0
					learning.learning_progress.martial = war.warfare_study_progress[target] if not target.is_empty() else 0
				if branch == "arcane" and civ.get("arcane_study_path", "mage") != "mage":
					var arcane = LearningRules.Arcane.metadata(civ)
					var target = LearningRules.Arcane.next_node(civ, arcane.arcane_study_path)
					limit = LearningRules.Arcane.THRESHOLDS[LearningRules.Arcane.NODES[target].depth] if not target.is_empty() else 0
					learning.learning_progress.arcane = arcane.arcane_study_progress[target] if not target.is_empty() else 0
				content += "%s: %s · Last gain +%d\n" % [str(branch).capitalize(), "%d/%d" % [learning.learning_progress[branch], limit] if limit > 0 else "Complete", learning.learning_last_gains[branch]]
			if civ.get("is_extinct", false): content += "EXTINCT · No active settlements survive.\n"
			for order in registry.orders:
				if order["civ_id"] != civ["id"]: continue
				var chapter = OrderRules.find(registry.cities, order["city_id"])
				content += "Order: %s · %s · Chapter: %s · %s\n" % [order["name"], OrderRules.TYPES[order["type"]]["name"], chapter["name"], "Active" if OrderRules.active(order, registry.civilizations, registry.cities) else "Dormant"]
			var effects = world_grid.get_parent().get_node("TechTree").get_effects(civ["tech_tiers"])
			content += "Agriculture multiplier: %.2f× · Knowledge income: +%d wealth per inhabited city each round\n" % [effects["growth_multiplier"], effects["wealth_per_city"]]
			content += "Arcane tradition: %s · Study path: %s\nArcane discoveries: %s\n" % [LearningRules.Arcane.PATHS[civ.get("arcane_tradition", "mage")], LearningRules.Arcane.PATHS[civ.get("arcane_study_path", "mage")], ", ".join(civ.get("arcane_discoveries", []).map(func(id): return LearningRules.Arcane.NODES[id].name))]
			content += "Warfare discoveries: %s · Doctrine: %s\n" % [", ".join(civ.get("warfare_discoveries", [])), civ.get("warfare_doctrine", "metallurgy").capitalize()]
			content += "Army technology: +%d attack · +%d defense · Logistics range %d\n" % [effects["atk"], effects["def"], effects["range"]]
			for settlement in settlements:
				content += "%s%s · Cell #%d · %d people · +%d growth last round\n" % ["Capital: " if settlement["id"] == civ["capital_city_id"] else "Town: ", settlement["name"], settlement["cell_index"], settlement["population"], settlement.get("last_growth", 0)]
				content += "City wealth: %d\n" % settlement.get("wealth", 0)
				if settlement["is_ruined"]: content += "RUINED · No growth, income or mobilization.\n"
				for av in registry.avatars:
					if av["is_alive"] and av["cell_index"] == settlement["cell_index"]: content += "Avatar: %s\n" % av["name"]
				for miracle in registry.miracles:
					if miracle["cell_index"] == settlement["cell_index"]: content += "Miracle: %s · Ends after round %d\n" % [miracle["name"], miracle["expires_after_round"]]
			content += "\n"
	_open_dialog("Civilizations of Meglin", content)
