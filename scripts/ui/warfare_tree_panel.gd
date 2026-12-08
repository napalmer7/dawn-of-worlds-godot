extends PopupPanel
const UI = preload("res://scripts/ui/game_theme.gd")
var W = preload("res://scripts/simulation/warfare_research.gd")
var category = "martial"
var prefix = "warfare"
var primary_path = "metallurgy"
var root_node = "stone"
var tree_name = "Warfare"
var choice_suffix = "doctrine"
var choice_title = "Doctrine"
var choice_hint = "Archery unlocks Ranged; Cavalry unlocks Mounted. One active realm doctrine."
var effect_note = "Equipment remains shared. Only the active doctrine adds tactics. Mounted forces struggle in rough terrain; ranged forces struggle against walls."
signal research_requested(civ_id: String)
var technology: Node
var registry: Node
var selected_civ_id = ""
var selected_node = "stone"
var node_buttons = {}
var graph_scroll: ScrollContainer
var details_scroll: ScrollContainer
var info_label: Label
var summary_label: Label
var feedback_label: Label
var purchase_button: Button
var study_button: Button
var doctrine_button: Button
var close_button: Button
var realm_picker: OptionButton
var refresh_pending = false
class Connections extends Control:
	var links: Array = []
	func _draw():
		for link in links:
			draw_line(link[0], link[1], Color("637687"), 2.0, true)

func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 4)
	add_child(layout)
	UI.label(layout, "✦  " + tree_name + " Research Paths", 20, UI.GOLD)
	realm_picker = OptionButton.new()
	layout.add_child(realm_picker)
	realm_picker.item_selected.connect(_select_realm)
	summary_label = UI.wrapped_label(layout, "", 12, UI.GOLD)
	graph_scroll = ScrollContainer.new()
	graph_scroll.follow_focus = false
	graph_scroll.custom_minimum_size.y = 100
	graph_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graph_scroll.size_flags_stretch_ratio = 2.5
	layout.add_child(graph_scroll)
	var canvas = Connections.new()
	canvas.custom_minimum_size = Vector2(900, 330)
	graph_scroll.add_child(canvas)
	for id in W.NODES:
		var data = W.NODES[id]
		var column = W.PATHS.keys().find(data.path)
		var position_in_tree = Vector2(310, 0) if id == root_node else Vector2(column * 310, 74 + (data.depth - 2) * 64)
		var button = Button.new()
		button.position = position_in_tree
		button.size = Vector2(280, 56)
		button.add_theme_font_size_override("font_size", 13)
		canvas.add_child(button)
		button.pressed.connect(_select_node.bind(id))
		button.focus_entered.connect(_node_focused.bind(id))
		node_buttons[id] = button
		if id != root_node:
			var x = column * 310 + 140
			var top = position_in_tree.y
			if data.depth == 2:
				canvas.links.append([Vector2(450,56), Vector2(450,66)])
				canvas.links.append([Vector2(450,66), Vector2(x,66)])
				canvas.links.append([Vector2(x,66), Vector2(x,top)])
			else: canvas.links.append([Vector2(x,top-8), Vector2(x,top)])
	details_scroll = ScrollContainer.new()
	details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	details_scroll.custom_minimum_size.y = 45
	details_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(details_scroll)
	info_label = UI.wrapped_label(details_scroll, "", 13)
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var actions = HBoxContainer.new()
	layout.add_child(actions)
	purchase_button = UI.button(actions, "Research", _purchase)
	study_button = UI.button(actions, "Study this path · Free", _study)
	doctrine_button = UI.button(actions, "Use " + choice_title.to_lower() + " · Free", _doctrine)
	feedback_label = UI.wrapped_label(layout, "", 12, UI.GOLD)
	var footer = HBoxContainer.new()
	layout.add_child(footer)
	UI.button(footer, "Standard Research", _return_to_research)
	close_button = UI.button(footer, "Close", hide)
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	registry.entities_changed.connect(_queue_refresh)
	EventBus.deity_power_changed.connect(func(_a, _b, _c): _queue_refresh())
	EventBus.deity_turn_started.connect(func(_a): _queue_refresh())
	get_tree().root.size_changed.connect(_fit)

func open_for_civilization(civ_id: String = "") -> void:
	selected_civ_id = civ_id
	feedback_label.text = ""
	refresh_state()
	var dimensions = get_tree().root.size
	popup_centered(Vector2i(mini(1060, dimensions.x - 24), mini(680, dimensions.y - 24)))
	call_deferred("_fit")
	call_deferred("_initial_focus")

func _initial_focus() -> void:
	for frame in 3: await get_tree().process_frame
	if visible: node_buttons[selected_node].grab_focus()

func _fit() -> void:
	if not visible: return
	await get_tree().process_frame
	if not visible: return
	var dimensions = get_tree().root.size
	size = Vector2i(mini(1060, dimensions.x - 24), mini(680, dimensions.y - 24))
	position = (dimensions - size) / 2

func _selected() -> Dictionary:
	var civ = W.Common.find(registry.civilizations, selected_civ_id)
	return civ if not civ.is_empty() and civ.creator_deity_id == "player_deity" else {}

func _select_realm(index: int) -> void:
	selected_civ_id = realm_picker.get_item_metadata(index)
	feedback_label.text = ""
	refresh_state()

func _select_node(id: String) -> void:
	if not W.NODES.has(id): return
	selected_node = id
	details_scroll.scroll_vertical = 0
	feedback_label.text = ""
	refresh_state()

func _node_focused(id: String) -> void:
	_select_node(id)
	var button: Control = node_buttons[id]
	var right = int(button.position.x + button.size.x)
	var bottom = int(button.position.y + button.size.y)
	if button.position.x < graph_scroll.scroll_horizontal: graph_scroll.scroll_horizontal = int(button.position.x)
	elif right > graph_scroll.scroll_horizontal + graph_scroll.size.x - 16: graph_scroll.scroll_horizontal = right - int(graph_scroll.size.x) + 16
	if button.position.y < graph_scroll.scroll_vertical: graph_scroll.scroll_vertical = int(button.position.y)
	elif bottom > graph_scroll.scroll_vertical + graph_scroll.size.y - 16: graph_scroll.scroll_vertical = bottom - int(graph_scroll.size.y) + 16

func refresh_state() -> void:
	var owned = registry.civilizations.filter(func(civ): return civ.creator_deity_id == "player_deity")
	var civ = _selected()
	if civ.is_empty() and not owned.is_empty():
		selected_civ_id = owned[0].id
		civ = _selected()
	realm_picker.clear()
	for item in owned:
		var index = realm_picker.item_count
		realm_picker.add_item(item.name)
		realm_picker.set_item_metadata(index, item.id)
		if item.id == selected_civ_id: realm_picker.select(index)
	realm_picker.disabled = owned.is_empty()
	var data = W.NODES[selected_node]
	var cost = RulesEngine.get_power_cost("advance_civ", GameManager.current_age)
	var metadata = W.metadata(civ)
	summary_label.text = ("Power %d · Research %d · Study: %s · " + choice_title + ": %s") % [GameManager.get_deity_by_id("player_deity").power, cost, W.PATHS[metadata[_key("study_path")]], W.PATHS[metadata[_key(choice_suffix)]]]
	var known = [] if civ.is_empty() else W.known(civ)
	for id in node_buttons:
		var state = "Known" if id in known else ("Available" if not civ.is_empty() and W.missing(civ, id).is_empty() else "Locked")
		var node = W.NODES[id]
		var cross = []
		for branch in node.cross: cross.append(("Knowledge" if branch == "philosophy" else ("Mage" if branch == "arcane" else str(branch).capitalize())) + " " + str(node.cross[branch]))
		node_buttons[id].text = "%s · %s\n%s" % [node.name, state, "Shared root" if id == root_node else (W.PATHS[node.path] + (" · " + ", ".join(cross) if not cross.is_empty() else ""))]
		node_buttons[id].add_theme_stylebox_override("normal", UI.box(Color("142c2b") if id in known else Color("142032"), UI.GOLD if id == selected_node else Color("3d5268"), 8))
	var reason = str(technology.call(prefix + "_node_error", selected_civ_id, selected_node))
	purchase_button.disabled = not reason.is_empty()
	purchase_button.text = "Research · %d Power" % cost
	purchase_button.tooltip_text = reason
	var owner_error = str(technology.call("_" + prefix + "_owner_error", selected_civ_id, "player_deity"))
	study_button.disabled = not owner_error.is_empty() or data.path.is_empty()
	doctrine_button.disabled = study_button.disabled or civ.is_empty() or not (W.tradition_unlocked(civ, data.path) if choice_suffix == "tradition" else W.doctrine_unlocked(civ, data.path))
	study_button.tooltip_text = owner_error
	doctrine_button.tooltip_text = owner_error if not owner_error.is_empty() else choice_hint
	info_label.text = "%s · %s\n%s\n" % [data.name, reason if not reason.is_empty() else "Available for research", data.benefit]
	var prerequisites = []
	for id in data.requires: prerequisites.append(W.NODES[id].name)
	for branch in data.cross: prerequisites.append(("Knowledge" if branch == "philosophy" else ("Mage" if branch == "arcane" else str(branch).capitalize())) + " tier " + str(data.cross[branch]))
	info_label.text += "Prerequisites: %s\n" % (", ".join(prerequisites) if not prerequisites.is_empty() else "Shared starting discovery")
	if not civ.is_empty():
		var race = W.Common.find(registry.races, civ.race_id)
		info_label.text += W.racial_fit(race) + "\n"
		if not data.path.is_empty() and not selected_node in known:
			var progress = int(civ.get("learning_progress", {}).get(category, 0)) if data.path == primary_path else int(metadata[_key("study_progress")][selected_node])
			if data.path == primary_path and W.next_node(civ, primary_path) != selected_node: progress = 0
			info_label.text += "Natural study: %d/%d points. " % [progress, W.THRESHOLDS[data.depth]]
			var plan = registry.get_parent().get_node("OrganicLearning").preview(civ.id)
			if plan.get(_key("target"), "") == selected_node: info_label.text += "Current forecast +%d per completed round. %s\n" % [plan.gains[category], "; ".join(plan.causes[category])]
			else: info_label.text += "Choose this path to study its next unlearned node.\n"
	info_label.text += effect_note

func _purchase() -> void:
	if not visible: return
	var ok = technology.call("research_" + prefix, selected_civ_id, selected_node)
	refresh_state()
	feedback_label.text = "Discovered " + W.NODES[selected_node].name + "." if ok else technology.last_error

func _study() -> void:
	var ok = technology.call("set_" + prefix + "_path", selected_civ_id, W.NODES[selected_node].path)
	refresh_state()
	feedback_label.text = "Study path updated; partial progress retained." if ok else technology.last_error

func _doctrine() -> void:
	var ok = technology.call("set_" + prefix + "_" + choice_suffix, selected_civ_id, W.NODES[selected_node].path)
	refresh_state()
	feedback_label.text = "Realm " + choice_title.to_lower() + " updated." if ok else technology.last_error

func _return_to_research() -> void:
	hide()
	research_requested.emit(selected_civ_id)

func _queue_refresh() -> void:
	if not visible or refresh_pending: return
	refresh_pending = true
	call_deferred("_refresh_queued")

func _refresh_queued() -> void:
	refresh_pending = false
	if visible: refresh_state()

func _key(suffix: String) -> String:
	return prefix + "_" + suffix
