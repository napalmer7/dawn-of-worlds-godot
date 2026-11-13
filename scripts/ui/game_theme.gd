extends RefCounted
## Shared celestial/cartographic visual language for menus and gameplay.

const GOLD = Color("dfbf7c")
const TEXT = Color("e6e9f1")
const MUTED = Color("92a0b8")
const BACKGROUND = Color("080e1b")

static func box(background: Color, border: Color, padding: int = 12) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

static func create_theme(font_size: int = 14) -> Theme:
	var result = Theme.new()
	result.default_font_size = font_size
	result.set_color("font_color", "Label", TEXT)
	result.set_color("default_color", "RichTextLabel", TEXT)
	result.set_stylebox("panel", "PanelContainer", box(Color("10192b"), Color("29354a")))
	result.set_stylebox("panel", "PopupPanel", box(Color("10192b"), GOLD, 20))
	result.set_stylebox("panel", "TooltipPanel", box(Color("18243a"), GOLD, 10))
	result.set_color("font_color", "TooltipLabel", TEXT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var background = Color("182239")
		var border = Color("334158")
		if state == "hover": background = Color("24334d"); border = GOLD
		if state in ["pressed", "hover_pressed"]: background = Color("45361f"); border = GOLD
		if state == "disabled": background = Color("101726"); border = Color("222d40")
		var style = box(background, border, 8)
		if state == "focus":
			style.bg_color = Color.TRANSPARENT
			style.border_color = GOLD
			style.set_border_width_all(2)
		result.set_stylebox(state, "Button", style)
	result.set_color("font_color", "Button", TEXT)
	result.set_color("font_hover_color", "Button", Color("fff1cc"))
	result.set_color("font_pressed_color", "Button", GOLD)
	result.set_color("font_disabled_color", "Button", Color("65728a"))
	result.set_stylebox("normal", "LineEdit", box(Color("0b1424"), Color("334158"), 8))
	result.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, GOLD, 8))
	result.set_color("font_color", "LineEdit", TEXT)
	result.set_color("font_placeholder_color", "LineEdit", MUTED)
	result.set_color("caret_color", "LineEdit", GOLD)
	result.set_type_variation("PrimaryButton", "Button")
	result.set_stylebox("normal", "PrimaryButton", box(Color("176d64"), Color("319286"), 10))
	result.set_stylebox("hover", "PrimaryButton", box(Color("208577"), Color("6bbaa7"), 10))
	result.set_stylebox("pressed", "PrimaryButton", box(Color("12544d"), Color("319286"), 10))
	result.set_constant("separation", "HBoxContainer", 10)
	result.set_constant("separation", "VBoxContainer", 10)
	result.set_constant("h_separation", "HFlowContainer", 8)
	result.set_constant("v_separation", "HFlowContainer", 8)
	result.set_constant("h_separation", "GridContainer", 8)
	result.set_constant("v_separation", "GridContainer", 8)
	return result

static func label(parent: Node, text: String, font_size: int = 14, color: Color = TEXT) -> Label:
	var result = Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	parent.add_child(result)
	return result

static func wrapped_label(parent: Node, text: String, font_size: int = 13, color: Color = MUTED) -> Label:
	var result = label(parent, text, font_size, color)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return result

static func button(parent: Node, text: String, action: Callable = Callable()) -> Button:
	var result = Button.new()
	result.text = text
	result.custom_minimum_size.y = 32
	if action.is_valid(): result.pressed.connect(action)
	parent.add_child(result)
	return result

static func spacer(parent: Node) -> Control:
	var result = Control.new()
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(result)
	return result
