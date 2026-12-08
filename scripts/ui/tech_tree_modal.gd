extends PopupPanel
## A view of authoritative technology state; only TechTree may purchase a tier.
const UI = preload("res://scripts/ui/game_theme.gd")
const Learning = preload("res://scripts/simulation/learning_rules.gd")
const BRANCH_NAMES = {"martial": "Martial", "agriculture": "Agriculture", "philosophy": "Knowledge", "arcane": "Arcane", "naval": "Naval"}
signal warfare_requested(civ_id: String)
signal arcane_requested(civ_id: String)
var arcane_button: Button
var warfare_button: Button
var tech_tree: Node
var registry: Node
var selected_civ_id = ""
var selected_category = "martial"
var civilization_picker: OptionButton
var branch_buttons: Dictionary = {}
var research_buttons: Dictionary = {}
var tier_labels: Dictionary = {}
var tier_panels: Dictionary = {}
var status_label: Label
var power_label: Label
var economy_label: Label
var learning_label: Label
var focus_button: Button
var clear_focus_button: Button
var heading_label: Label
var feedback_label: Label
var close_button: Button
var scroll: ScrollContainer
var refresh_pending = false

func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	add_child(layout)
	UI.label(layout, "✦  Civilization Research", 22, UI.GOLD)
	power_label = UI.wrapped_label(layout, "", 13, UI.GOLD)
	var selector = HBoxContainer.new()
	layout.add_child(selector)
	UI.label(selector, "Your realm", 13, UI.MUTED)
	civilization_picker = OptionButton.new()
	civilization_picker.fit_to_longest_item = false
	civilization_picker.clip_text = true
	civilization_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	civilization_picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	civilization_picker.item_selected.connect(_select_realm)
	selector.add_child(civilization_picker)
	var branches = HFlowContainer.new()
	layout.add_child(branches)
	for category in BRANCH_NAMES:
		var button = UI.button(branches, BRANCH_NAMES[category], _select_branch.bind(category))
		button.toggle_mode = true
		branch_buttons[category] = button
	var path_actions = HFlowContainer.new()
	layout.add_child(path_actions)
	warfare_button = UI.button(path_actions, "Warfare Paths", _open_warfare)
	arcane_button = UI.button(path_actions, "Arcane Paths", _open_arcane)
	status_label = UI.wrapped_label(layout, "", 13, UI.GOLD)
	status_label.custom_minimum_size.x = 300
	scroll = ScrollContainer.new()
	# Explicit card scrolling keeps popup-local coordinates out of focus scrolling.
	scroll.follow_focus = false
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	heading_label = UI.wrapped_label(content, "", 16, UI.GOLD)
	economy_label = UI.wrapped_label(content, "", 12)
	learning_label = UI.wrapped_label(content, "", 12, UI.GOLD)
	var focus_actions = HBoxContainer.new()
	content.add_child(focus_actions)
	focus_button = UI.button(focus_actions, "Focus Natural Study Here · Free", _set_study_focus.bind(false))
	clear_focus_button = UI.button(focus_actions, "Clear Focus", _set_study_focus.bind(true))
	for button in [focus_button, clear_focus_button]: button.focus_entered.connect(_reveal_focus.bind(button))
	for tier in range(1, 6):
		var panel = PanelContainer.new()
		content.add_child(panel)
		tier_panels[tier] = panel
		var card = VBoxContainer.new()
		panel.add_child(card)
		tier_labels[tier] = UI.wrapped_label(card, "", 13, UI.TEXT)
		var button = UI.button(card, "", _submit.bind(tier))
		button.focus_entered.connect(_reveal_tier.bind(tier))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		research_buttons[tier] = button
	feedback_label = UI.wrapped_label(content, "", 13, UI.GOLD)
	UI.wrapped_label(content, "Agriculture improves growth; knowledge earns city wealth. Martial and arcane bonuses strengthen armies; naval research unlocks deeper water and faster marches. Mana spending remains planned.", 12)
	close_button = UI.button(layout, "Close", hide)
	EventBus.deity_power_changed.connect(func(_id, _power, _delta): _queue_refresh())
	EventBus.deity_turn_started.connect(func(_id): _queue_refresh())
	EventBus.epoch_advanced.connect(func(_age, _name): _queue_refresh())
	registry.entities_changed.connect(_queue_refresh)
	get_tree().root.size_changed.connect(_fit_to_window)

func open_for_civilization(civ_id: String = "") -> void:
	if not civ_id.is_empty(): selected_civ_id = civ_id
	feedback_label.text = ""
	refresh_state()
	var viewport_size = get_tree().root.size
	popup_centered(Vector2i(mini(760, viewport_size.x - 40), mini(650, viewport_size.y - 40)))
	call_deferred("_fit_to_window")
	call_deferred("_focus_next_tier")

func _focus_next_tier() -> void:
	if not visible: return
	# Popup fitting and wrapped labels each need a layout pass before scrolling.
	for frame in 3:
		await get_tree().process_frame
		if not is_inside_tree() or not visible: return
	if not is_inside_tree() or not visible: return
	for tier in research_buttons:
		var button: Button = research_buttons[tier]
		if not button.disabled:
			button.grab_focus()
			_reveal_tier(tier)
			return
	close_button.grab_focus()

func _reveal_tier(tier: int) -> void:
	# Cards share the scrolling VBox; its local offsets remain stable as it scrolls.
	var card: Control = tier_panels[tier]
	var card_top = int(card.position.y)
	var action_bottom = card_top + int(card.size.y)
	scroll.scroll_vertical = maxi(card_top, action_bottom - int(scroll.size.y))

func _fit_to_window() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var viewport_size = get_tree().root.size
	size = Vector2i(mini(760, viewport_size.x - 40), mini(650, viewport_size.y - 40))
	position = (viewport_size - size) / 2

func _queue_refresh() -> void:
	if not visible or refresh_pending: return
	refresh_pending = true
	call_deferred("_refresh_after_transaction")

func _refresh_after_transaction() -> void:
	refresh_pending = false
	if visible: refresh_state()

func _select_realm(index: int) -> void:
	if index < 0 or index >= civilization_picker.item_count: return
	selected_civ_id = civilization_picker.get_item_metadata(index)
	feedback_label.text = ""
	refresh_state()

func _select_branch(category: String) -> void:
	selected_category = category
	feedback_label.text = ""
	scroll.scroll_vertical = 0
	refresh_state()
	call_deferred("_focus_next_tier")

func _selected_civilization() -> Dictionary:
	for civ in registry.civilizations:
		if civ["id"] == selected_civ_id and civ["creator_deity_id"] == "player_deity": return civ
	return {}

func refresh_state() -> void:
	var owned: Array = []
	for civ in registry.civilizations:
		if civ["creator_deity_id"] == "player_deity": owned.append(civ)
	var civ = _selected_civilization()
	if civ.is_empty():
		selected_civ_id = "" if owned.is_empty() else owned[0]["id"]
		civ = _selected_civilization()
	# Keep control instances stable so keyboard focus and scroll survive purchases.
	civilization_picker.clear()
	for item in owned:
		var index = civilization_picker.item_count
		civilization_picker.add_item(item["name"])
		civilization_picker.set_item_metadata(index, item["id"])
		if item["id"] == selected_civ_id: civilization_picker.select(index)
	civilization_picker.disabled = owned.is_empty()
	var age = GameManager.current_age
	var power = GameManager.get_deity_by_id("player_deity").get("power", 0)
	var cost = RulesEngine.get_power_cost("advance_civ", age)
	power_label.text = "Available: %d Power · One tier at a time · %s" % [power, "Unlocks in Age 2" if age < 2 else "%d Power per advancement" % cost]
	for category in branch_buttons:
		branch_buttons[category].set_pressed_no_signal(category == selected_category)
		branch_buttons[category].text = BRANCH_NAMES[category] + (" · %d/5" % civ["tech_tiers"][category] if not civ.is_empty() else "")
	var current_tier = 0 if civ.is_empty() else int(civ["tech_tiers"][selected_category])
	heading_label.text = tech_tree.CATEGORIES[selected_category]["name"]
	status_label.text = tech_tree.research_error(selected_civ_id, selected_category, "player_deity")
	if civ.is_empty() and age >= 2: status_label.text = "Found your first realm with Races → Create Race to begin researching."
	if status_label.text.is_empty(): status_label.text = "Choose the next tier to guide this civilization."
	economy_label.text = ""
	if not civ.is_empty():
		var total = 0
		var active = 0
		for city in registry.cities:
			if city["civ_id"] != civ["id"]: continue
			total += int(city.get("wealth", 0))
			if not city["is_ruined"] and city["population"] > 0: active += 1
		var effects = tech_tree.get_effects(civ["tech_tiers"])
		economy_label.text = "City wealth: %d · Knowledge income: +%d per completed round across %d inhabited cities" % [total, active * effects["wealth_per_city"], active]
	var plan = registry.get_parent().get_node("OrganicLearning").preview(selected_civ_id)
	learning_label.text = "Natural learning begins in Age 2, in living inhabited realms."
	focus_button.disabled = not registry.get_parent().get_node("OrganicLearning").focus_error(selected_civ_id, selected_category).is_empty()
	clear_focus_button.disabled = focus_button.disabled or civ.get("learning_focus", "").is_empty()
	if not plan.is_empty():
		var threshold = int(plan.thresholds[selected_category])
		var metadata = Learning.metadata(civ)
		learning_label.text = "Natural study: %d/%d toward the next tier" % [plan.progress_before[selected_category], threshold] if threshold > 0 else "Natural study: fully researched"
		if selected_category == "arcane": learning_label.text += " · " + civ.get("arcane_study_path", "mage").capitalize() + " path"
		if selected_category == "martial": learning_label.text += " · " + civ.get("warfare_study_path", "metallurgy").capitalize() + " path"
		learning_label.text += "\nCurrent-condition forecast: +%d after the next completed round.\nStudy focus: %s · Research affinity %.2f×" % [plan.gains[selected_category], BRANCH_NAMES.get(plan.focus, "None"), Learning.Common.find(registry.races, civ.race_id).get("tech_affinity", 1.0)]
		learning_label.text += "\nForecast causes: " + "; ".join(plan.causes[selected_category])
		if metadata.learning_last_round > 0: learning_label.text += "\nLast completed round %d: +%d. %s" % [metadata.learning_last_round, metadata.learning_last_gains[selected_category], "; ".join(metadata.learning_last_causes[selected_category])]
		learning_label.text += "\nMovement, conflict and destruction can change this forecast. New discoveries affect subsequent rounds."
	for tier in range(1, 6):
		var data = tech_tree.branch_effects(selected_category, tier)
		var state = "Researched" if tier <= current_tier else ("Next advancement" if tier == current_tier + 1 else "Locked · research earlier tiers first")
		tier_labels[tier].text = "TIER %d · %s\n%s\n%s" % [tier, state, data["name"], _benefits(data)]
		if tier == current_tier + 1 and not plan.is_empty() and (selected_category != "martial" or civ.get("warfare_study_path", "metallurgy") == "metallurgy") and (selected_category != "arcane" or civ.get("arcane_study_path", "mage") == "mage"): tier_labels[tier].text += "\nNatural study: %d/%d · Current forecast +%d per completed round" % [plan.progress_before[selected_category], plan.thresholds[selected_category], plan.gains[selected_category]]
		var button: Button = research_buttons[tier]
		button.disabled = tier != current_tier + 1 or civ.is_empty() or not tech_tree.research_error(selected_civ_id, selected_category, "player_deity").is_empty()
		button.text = "Researched" if tier <= current_tier else ("Research · %d Power" % cost if age >= 2 else "Unlocks in Age 2")
		button.tooltip_text = state if tier != current_tier + 1 else tech_tree.research_error(selected_civ_id, selected_category, "player_deity")
		if civ.is_empty(): button.tooltip_text = status_label.text
		tier_panels[tier].add_theme_stylebox_override("panel", UI.box(Color("142c2b") if tier <= current_tier else Color("0b1424"), UI.GOLD if tier == current_tier + 1 else Color("29354a"), 10))

func _reveal_focus(control: Control) -> void:
	var rect = control.get_global_rect()
	var viewport = scroll.get_global_rect()
	if rect.position.y < viewport.position.y: scroll.scroll_vertical += int(rect.position.y - viewport.position.y)
	elif rect.end.y > viewport.end.y: scroll.scroll_vertical += int(rect.end.y - viewport.end.y)

func _set_study_focus(clear: bool) -> void:
	var service = registry.get_parent().get_node("OrganicLearning")
	if service.set_focus(selected_civ_id, "" if clear else selected_category): feedback_label.text = "Natural study focus updated."
	else: feedback_label.text = service.last_error
	refresh_state()

func _benefits(data: Dictionary) -> String:
	var parts: Array[String] = []
	if data.has("atk"): parts.append("+%d attack" % data["atk"])
	if data.has("def"): parts.append("+%d defense" % data["def"])
	if data.has("pop_mod"): parts.append("+%d%% population growth" % roundi((float(data["pop_mod"]) - 1.0) * 100))
	if data.has("wealth"): parts.append("+%d wealth per inhabited city each round" % data["wealth"])
	if data.has("mana"): parts.append("%d mana capability (spending planned)" % data["mana"])
	if data.has("range"):
		parts.append("Any legal route in one round" if data["tier"] == 5 else "March: %d cells per round" % data["range"])
		parts.append("Deep ocean navigation" if data["tier"] >= 3 else ("Ocean navigation" if data["tier"] == 2 else "Land and shallow water"))
	return " · ".join(parts) if not parts.is_empty() else "Foundational spiritual traditions"

func _submit(tier: int) -> void:
	research_technology(selected_civ_id, selected_category, tier)

func research_technology(civ_id: String, category: String, tier: int) -> void:
	if not visible: return
	var civ = _selected_civilization()
	if civ.is_empty() or civ_id != selected_civ_id or category != selected_category or tier != int(civ["tech_tiers"][category]) + 1:
		feedback_label.text = "Choose the next unresearched tier in the selected realm."
		return
	if tech_tree.research(civ_id, category, "player_deity"):
		feedback_label.text = "Researched: " + tech_tree.branch_effects(category, tier)["name"]
		call_deferred("_focus_next_tier")
	else:
		feedback_label.text = tech_tree.last_error
	refresh_state()

func _open_warfare() -> void:
	hide()
	warfare_requested.emit(selected_civ_id)

func _open_arcane() -> void:
	hide()
	arcane_requested.emit(selected_civ_id)
