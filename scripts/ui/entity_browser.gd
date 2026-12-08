extends PopupPanel
const UI = preload("res://scripts/ui/game_theme.gd")
const Model = preload("res://scripts/ui/browser_model.gd")
const Art = preload("res://scripts/ui/identity_art.gd")
signal location_requested(index: int)
var registry: Node
var grid: Node
var browser_kind = "civilizations"
var view_mode = "gallery"
var selected_id = ""
var private_open = false
var banner_buttons = {}
var realm_buttons = {}
var summary_text = ""
var details_text = ""
var heading: Label
var hint: Label
var scroll: ScrollContainer
var summary_panel: PanelContainer
var summary_content: VBoxContainer
var gallery: HFlowContainer
var details_content: VBoxContainer
var details_button: Button
var capital_button: Button
var private_button: Button
var alignment_bar: Control
var back_button: Button
var close_button: Button
var refresh_pending = false

class Alignment extends Control:
	var value = 0
	func _draw():
		var w = size.x
		for i in 60:
			var t = i / 59.0
			var color = Color("a95566").lerp(Color("bca780"),t*2) if t < 0.5 else Color("bca780").lerp(Color("52a99a"),(t-0.5)*2)
			draw_rect(Rect2(i*w/60,2,w/60+1,7),color)
		var at = clampf((float(value)+1.0)/2,0,1)*(w-8)+4
		draw_colored_polygon(PackedVector2Array([Vector2(at-4,13),Vector2(at+4,13),Vector2(at,7)]),Color("fff0c8"))
		var font = get_theme_default_font()
		draw_string(font,Vector2(0,28),"Evil",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("aeb7c7"))
		draw_string(font,Vector2(w/2-19,28),"Neutral",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("aeb7c7"))
		draw_string(font,Vector2(w-29,28),"Good",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("aeb7c7"))

func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation",6)
	add_child(layout)
	heading = _label(layout,"",22,UI.GOLD)
	hint = _label(layout,"",12)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 90
	layout.add_child(scroll)
	var body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	summary_panel = PanelContainer.new()
	body.add_child(summary_panel)
	summary_content = VBoxContainer.new()
	summary_panel.add_child(summary_content)
	gallery = HFlowContainer.new()
	gallery.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(gallery)
	details_content = VBoxContainer.new()
	body.add_child(details_content)
	var footer = HBoxContainer.new()
	layout.add_child(footer)
	back_button = _button(footer,"Back to banners",_back)
	close_button = _button(footer,"Close",hide)
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	registry.entities_changed.connect(_queue_refresh)
	EventBus.deity_power_changed.connect(func(_a,_b,_c): _queue_refresh())
	get_tree().root.size_changed.connect(_fit)

func open_browser(kind: String) -> void:
	browser_kind = kind if kind in ["civilizations","pantheon"] else "civilizations"
	view_mode = "gallery"
	selected_id = ""
	private_open = false
	_render()
	var dimensions = get_tree().root.size
	popup_centered(Vector2i(mini(1040,dimensions.x-24),mini(680,dimensions.y-24)))
	scroll.scroll_vertical = 0
	call_deferred("_fit")
	call_deferred("_initial_focus")

func _items() -> Array:
	return registry.civilizations if browser_kind == "civilizations" else GameManager.deities

func _data() -> Dictionary:
	return Model.civilization(selected_id,registry,grid.cells,GameManager.deities) if browser_kind == "civilizations" else Model.deity(selected_id,registry,GameManager.deities)

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _art(parent: Node, record: Dictionary, style: String, dimensions: Vector2) -> Control:
	var art = Art.new()
	art.custom_minimum_size = dimensions
	parent.add_child(art)
	art.configure(record,style)
	return art

func _render() -> void:
	_clear(summary_content)
	_clear(gallery)
	_clear(details_content)
	banner_buttons.clear()
	realm_buttons.clear()
	summary_text = ""
	details_text = ""
	heading.text = "Civilizations of Meglin" if browser_kind == "civilizations" else "The Great Pantheon"
	var data = _data()
	if view_mode != "gallery" and data.is_empty():
		selected_id = ""
		view_mode = "gallery"
		private_open = false
	summary_panel.visible = view_mode != "gallery"
	gallery.visible = view_mode != "details"
	details_content.visible = view_mode == "details"
	back_button.visible = view_mode != "gallery"
	back_button.text = "Back to summary" if view_mode == "details" else ("All banners" if browser_kind == "civilizations" else "All sigils")
	hint.text = ("Choose a banner" if browser_kind == "civilizations" else "Choose a deity's sigil") + " · %d %s" % [_items().size(),"civilizations" if browser_kind == "civilizations" else "deities"]
	if _items().is_empty(): _label(gallery,"No civilizations have been founded yet. Create a race to give its people a place in the world.",14)
	for item in _items():
		var button = Button.new()
		button.custom_minimum_size = Vector2(144,184)
		button.tooltip_text = item.name
		button.set_meta("entity_name",item.name)
		button.add_theme_stylebox_override("normal",UI.box(Color("142032"),UI.GOLD if selected_id == item.id else Color("34445c"),8))
		gallery.add_child(button)
		var content = VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 6
		content.offset_right = -6
		content.offset_top = 4
		content.offset_bottom = -4
		content.add_theme_constant_override("separation",2)
		var record = {"id":item.id,"name":item.name,"color":item.color}
		if browser_kind == "civilizations": record.heraldry = item.heraldry
		else: record.domain = item.domain
		_art(content,record,"heraldry" if browser_kind == "civilizations" else "deity",Vector2(132,140))
		var caption = _label(content,item.name,12,UI.TEXT)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.max_lines_visible = 2
		button.pressed.connect(_select_entity.bind(item.id))
		button.focus_entered.connect(_reveal.bind(button))
		banner_buttons[item.id] = button
	if not data.is_empty() and view_mode != "gallery": _summary(data)
	if view_mode == "details" and not data.is_empty(): _details(data)
	call_deferred("_measure_after_layout")

func _summary(data: Dictionary) -> void:
	var row = HBoxContainer.new()
	summary_content.add_child(row)
	_art(row,data.art,"heraldry" if browser_kind == "civilizations" else "deity",Vector2(112,144))
	var facts = VBoxContainer.new()
	facts.add_theme_constant_override("separation",5)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(facts)
	var nameplate = PanelContainer.new()
	nameplate.add_theme_stylebox_override("panel",UI.box(Color("27344a"),UI.GOLD,8))
	facts.add_child(nameplate)
	_label(nameplate,data.name,20,UI.GOLD)
	if browser_kind == "civilizations":
		summary_text = "%s\nRace: %s · Founded by %s\nCapital: %s\nPopulation %d · Territory %d cells · Settlements %d%s" % [data.name,data.race,data.founder,data.capital,data.population,data.territory,data.settlements.size()," · FALLEN REALM" if data.fallen else ""]
		_label(facts,"Race: %s · Population %d\n%d settlements · %d territory cells%s" % [data.race,data.population,data.settlements.size(),data.territory," · Fallen realm" if data.fallen else ""],13,UI.TEXT)
		var founder = _button(facts,"Founded by " + data.founder,_open_founder.bind(data.founder_id))
		founder.clip_text = true
		var actions = HBoxContainer.new()
		facts.add_child(actions)
		capital_button = _button(actions,"%s: %s ↗" % ["Last capital" if data.fallen else "Capital",data.capital],_capital.bind(data.capital_index))
		capital_button.clip_text = true
		capital_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		capital_button.tooltip_text = "Show cell #%d on the atlas" % data.capital_index
		capital_button.disabled = data.capital_index < 0
		details_button = _button(actions,"Details",_show_details)
		details_button.visible = view_mode != "details"
		alignment_bar = Alignment.new()
		alignment_bar.custom_minimum_size = Vector2(140,32)
		alignment_bar.value = data.alignment
		alignment_bar.tooltip_text = "Alignment: %+d" % data.alignment
		facts.add_child(alignment_bar)
	else:
		summary_text = "%s\n%s\n%s\nPower %d · Thrift +%d · Realms %d" % [data.name,data.title,data.domain,data.power,data.thrift,data.realms.size()]
		_label(facts,data.title,15,UI.GOLD)
		_label(facts,data.domain,13,UI.TEXT)
		_label(facts,"Power %d · Thrift +%d · Created realms %d" % [data.power,data.thrift,data.realms.size()],13,UI.TEXT)
		details_button = _button(facts,"Details",_show_details)
		details_button.visible = view_mode != "details"

func _section(title: String, text: String, parent: Node = null) -> void:
	if parent == null: parent = details_content
	var panel = PanelContainer.new()
	parent.add_child(panel)
	var body = VBoxContainer.new()
	body.add_theme_constant_override("separation",5)
	panel.add_child(body)
	_label(body,title,15,UI.GOLD)
	var prose = text if not text.strip_edges().is_empty() else "No account has been recorded yet."
	_label(body,prose,13,UI.TEXT)
	details_text += title + "\n" + prose + "\n"

func _details(data: Dictionary) -> void:
	if browser_kind == "civilizations":
		var hero = HBoxContainer.new()
		details_content.add_child(hero)
		var portrait = VBoxContainer.new()
		hero.add_child(portrait)
		_art(portrait,data.portrait,"portrait",Vector2(176,216))
		_label(portrait,"An impression of " + data.race,12)
		var lore = VBoxContainer.new()
		lore.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hero.add_child(lore)
		_section("Founding myth",data.myth,lore)
		_section("Culture",data.culture,lore)
		_section("People & appearance",data.profile + "\nTraits: " + ", ".join(data.traits) + ("\nAdaptations: " + ", ".join(data.adaptations) if not data.adaptations.is_empty() else ""))
		var settlements = []
		for city in data.settlements: settlements.append("%s · %d people · Cell #%d%s" % [city.name,city.population,city.cell_index," · Ruins" if city.ruined else ""])
		_section("Settlements", "\n".join(settlements))
		private_button = _button(details_content,"Hide research & strategy" if private_open and not data.private.is_empty() else "Research & strategy",_toggle_private)
		private_button.disabled = data.private.is_empty()
		if data.private.is_empty():
			private_open = false
			_section("Unknown knowledge","This realm's research, skills and focus are not known to you.")
		elif private_open:
			var private = data.private
			_section("Research & strategy",private.status + "\n\n" + "\n\n".join(private.rows) + "\n\nDiscoveries: " + private.discoveries + "\n" + private.skills)
			_section("Realm economy & chapters","\n".join(private.cities) + "\nChapters: " + ", ".join(private.chapters))
	else:
		_section("Ethos",data.ethos)
		_section("Divine myth",data.myth)
		_section("Traits",", ".join(data.traits))
		for aspect in data.personality:
			var column = VBoxContainer.new()
			details_content.add_child(column)
			UI.label(column,str(aspect).capitalize(),13,UI.GOLD)
			var meter = ProgressBar.new()
			meter.value = data.personality[aspect]
			meter.show_percentage = false
			meter.custom_minimum_size.y = 10
			meter.tooltip_text = "%s: %d/100" % [str(aspect).capitalize(),data.personality[aspect]]
			column.add_child(meter)
		if data.realms.is_empty(): _section("Created realms","No realm has yet been founded by this deity.")
		else:
			_section("Created realms","Choose a realm to view its banner and public history.")
			for realm in data.realms: realm_buttons[realm.id] = _button(details_content,realm.name,_open_realm.bind(realm.id))

func _select_entity(id: String) -> void:
	if not _items().any(func(item): return item.id == id): return
	selected_id = id
	view_mode = "summary"
	private_open = false
	_render()
	scroll.scroll_vertical = 0
	details_button.grab_focus()

func _show_details() -> void:
	if selected_id.is_empty(): return
	view_mode = "details"
	private_open = false
	_render()
	scroll.scroll_vertical = 0
	back_button.grab_focus()

func _toggle_private() -> void:
	if _data().get("private",{}).is_empty(): return
	private_open = not private_open
	_render()
	private_button.grab_focus()
	call_deferred("_reveal",private_button)

func _back() -> void:
	private_open = false
	view_mode = "summary" if view_mode == "details" else "gallery"
	if view_mode == "gallery": selected_id = ""
	_render()
	scroll.scroll_vertical = 0
	_initial_focus()

func _capital(index: int) -> void:
	if index < 0 or index >= grid.cells.size(): return
	hide()
	location_requested.emit(index)

func _open_founder(id: String) -> void:
	open_browser("pantheon")
	_select_entity(id)

func _open_realm(id: String) -> void:
	open_browser("civilizations")
	_select_entity(id)

func _initial_focus() -> void:
	if not is_inside_tree() or not visible: return
	if view_mode == "summary": details_button.grab_focus()
	elif not banner_buttons.is_empty(): banner_buttons.values()[0].grab_focus()
	else: close_button.grab_focus()

func _reveal(control: Control) -> void:
	if not is_instance_valid(control) or not control.is_inside_tree(): return
	var area = scroll.get_global_rect()
	var rect = control.get_global_rect()
	if rect.position.y < area.position.y: scroll.scroll_vertical += int(rect.position.y-area.position.y)
	elif rect.end.y > area.end.y: scroll.scroll_vertical += int(rect.end.y-area.end.y)

func _fit() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var dimensions = get_tree().root.size
	size = Vector2i(mini(1040,dimensions.x-24),mini(680,dimensions.y-24))
	position = (dimensions-size)/2
	call_deferred("_measure_after_layout")

func _queue_refresh() -> void:
	if not is_inside_tree() or not visible or refresh_pending: return
	refresh_pending = true
	call_deferred("_refresh_queued")

func _refresh_queued() -> void:
	refresh_pending = false
	if is_inside_tree() and visible: _render()
func _label(parent: Node, text: String, font_size: int = 13, color: Color = UI.MUTED) -> Label:
	var result = UI.wrapped_label(parent,text,font_size,color)
	# Wrapped prose must not enlarge a PopupPanel while nested containers settle.
	result.clip_text = true
	result.custom_minimum_size.y = font_size + 6
	return result
func _button(parent: Node, text: String, action: Callable = Callable()) -> Button:
	var result = UI.button(parent,text,action)
	result.clip_text = true
	result.tooltip_text = text
	var font = result.get_theme_font("font")
	result.custom_minimum_size.x = clampi(ceili(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,result.get_theme_font_size("font_size")).x) + 20,64,180)
	if scroll != null and scroll.is_ancestor_of(parent): result.focus_entered.connect(_reveal.bind(result))
	return result

func _measure_after_layout() -> void:
	if not is_inside_tree() or not visible: return
	for pass_number in 2:
		await get_tree().process_frame
		if not is_inside_tree() or not visible: return
		_measure_labels(self)
	var focused = get_viewport().gui_get_focus_owner()
	if focused != null and scroll.is_ancestor_of(focused): _reveal(focused)

func _measure_labels(parent: Node) -> void:
	for child in parent.get_children():
		if child is Label and child.is_visible_in_tree() and child.autowrap_mode != TextServer.AUTOWRAP_OFF and child.clip_text:
			var font = child.get_theme_font("font")
			var font_size = child.get_theme_font_size("font_size")
			var height = font.get_multiline_string_size(child.text,HORIZONTAL_ALIGNMENT_LEFT,maxf(30,child.size.x),font_size).y
			var lines = child.get_line_count()
			if child.max_lines_visible > 0:
				lines = mini(lines,child.max_lines_visible)
				height = minf(height,font.get_height(font_size) * child.max_lines_visible)
			height = maxf(height,font.get_height(font_size) * lines)
			height += maxi(0,lines-1) * child.get_theme_constant("line_spacing")
			child.custom_minimum_size.y = ceili(height) + 4
		_measure_labels(child)
