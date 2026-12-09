extends PopupPanel
const UI = preload("res://scripts/ui/game_theme.gd")
const BattleReport = preload("res://scripts/simulation/battle_report.gd")
var report_text: RichTextLabel
var close_button: Button
func _ready() -> void:
	theme = UI.create_theme()
	var layout = VBoxContainer.new()
	add_child(layout)
	UI.label(layout, "⚔  Battle Report", 22, UI.GOLD)
	report_text = RichTextLabel.new()
	report_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	report_text.custom_minimum_size = Vector2(300, 160)
	report_text.selection_enabled = true
	layout.add_child(report_text)
	close_button = UI.button(layout, "Close", hide)
	get_tree().root.size_changed.connect(_fit)

func show_battle_result(report: Dictionary) -> void:
	if not BattleReport.is_valid(report): return
	report_text.text = "%s vs %s\nCell #%d · %s · Margin %+d\n\n" % [report.get("attacker_name", "Attacker"), report.get("defender_name", "Defender"), report.get("location_index", 0), str(report.get("outcome", "")).replace("_", " "), report.get("margin", 0)]
	for side in ["attacker", "defender"]:
		report_text.text += "%s\n2d6: %d · Technology: %+d · Racial: %+d · Fatigue: -%d\n" % [side.capitalize(), report.get(side + "_roll", 0), report.get(side + "_tech", 0), report.get(side + "_racial", 0), report.get(side + "_fatigue", 0)]
		if side == "defender": report_text.text += "Terrain: +%d · Walls: +%d\n" % [report.get("defender_terrain", 0), report.get("defender_walls", 0)]
		report_text.text += "Naval policy: %+d · Naval racial fit: %+d\n%s\n" % [report.get(side+"_naval",0),report.get(side+"_naval_fit",0),report.get(side+"_naval_reason","Legacy Navigation foundation.")]
		report_text.text += "Arcane tradition: %+d · Arcane racial fit: %+d\n%s\n" % [report.get(side + "_arcane", 0), report.get(side + "_arcane_fit", 0), report.get(side + "_arcane_reason", "Legacy Mage foundation.")]
		report_text.text += "Tactics: %+d · Racial fit: %+d\n%s\n" % [report.get(side + "_tactics", 0), report.get(side + "_fit", 0), report.get(side + "_tactics_reason", "Legacy equipment doctrine.")]
		report_text.text += "Orders: +%d\n" % report.get(side + "_orders", 0)
		report_text.text += "Miracles: +%d\n" % report.get(side + "_miracles", 0)
		report_text.text += "Avatar: +%d\n" % report.get(side + "_avatars", 0)
		report_text.text += "Total: %d\n\n" % report.get(side + "_total", 0)
	report_text.text += "Attacking army: %s\nDefending army: %s\n" % ["Destroyed" if report.get("attacker_destroyed", false) else "Survived", "Destroyed" if report.get("defender_destroyed", false) else "Survived / city garrison"]
	if report.get("city_ruined", false): report_text.text += "City ruined. Population %d → %d. Walls leveled.\n" % [report.get("population_before", 0), report.get("population_after", 0)]
	elif report.get("wall_damage", 0) > 0: report_text.text += "City held. Wall defense reduced by %d.\n" % report["wall_damage"]
	if not str(report.get("relocated_to", "")).is_empty(): report_text.text += "Capital relocated to %s.\n" % report["relocated_to"]
	if report.get("extinguished", false): report_text.text += "The defending realm lost its last active city and became extinct.\n"
	for av in report.get("fallen_avatars", []): report_text.text += av["name"] + " fell with the lost host.\n"
	for miracle in report.get("removed_miracles", []): report_text.text += "%s ended with its ruined target.\n" % miracle["name"]
	report_text.scroll_to_line(0)
	var dimensions = get_tree().root.size
	popup_centered(Vector2i(mini(650, dimensions.x - 40), mini(580, dimensions.y - 40)))
	call_deferred("_fit")
	close_button.grab_focus()

func _fit() -> void:
	if not is_inside_tree() or not visible: return
	await get_tree().process_frame
	if not is_inside_tree() or not visible: return
	var dimensions = get_tree().root.size
	size = Vector2i(mini(650, dimensions.x - 40), mini(580, dimensions.y - 40))
	position = (dimensions - size) / 2
