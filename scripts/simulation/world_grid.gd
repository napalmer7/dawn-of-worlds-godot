extends Node2D
## Cartographer's 2D World Atlas (24 Latitudinal Bands x 48 Meridians = 1,152 Blocks)
## (res://scripts/simulation/world_grid.gd)
## Renders the world map, 11 terrain classes, 2-stage ocean sinking, and handles multi-block drag selection.

const ROWS: int = 24
const COLS: int = 48
const TOTAL_BLOCKS: int = 1152
const MiracleRules = preload("res://scripts/simulation/miracle_rules.gd")

const TERRAIN_TYPES = {
	"deep_ocean": { "color": Color("102a40"), "name": "Deep Ocean", "is_water": true },
	"ocean": { "color": Color("3293ae"), "name": "Ocean / Shallows", "is_water": true },
	"shallow_water": { "color": Color("65b8c2"), "name": "Lake / Shallows", "is_water": true },
	"plains": { "color": Color("719456"), "name": "Plains", "is_water": false },
	"forest": { "color": Color("335e4c"), "name": "Forest", "is_water": false },
	"hills": { "color": Color("a47b4d"), "name": "Hills", "is_water": false },
	"mountains": { "color": Color("7e8794"), "name": "Mountain", "is_water": false },
	"swamp": { "color": Color("4e6e60"), "name": "Swamp", "is_water": false },
	"desert": { "color": Color("c4a56c"), "name": "Desert", "is_water": false },
	"volcanic": { "color": Color("8e4843"), "name": "Volcanic", "is_water": false },
	"tundra": { "color": Color("b4c4ce"), "name": "Frozen Tundra", "is_water": false }
}

var cells: Array[Dictionary] = []
var selected_indices: Array[int] = [14 * 48 + 28]
var hovered_index: int = -1
var is_mouse_down: bool = false
var ripple_scope: String = "cascade"
var show_resources: bool = true
var atlas_canvas: Control
var last_power_error = ""
var catastrophe_preview: Dictionary = {} # Transient UI overlay; never serialized.
var miracle_preview_index = -1 # Transient weaving target, never serialized.

var atlas_origin: Vector2 = Vector2(24, 80)
var atlas_size: Vector2 = Vector2(880, 440)
var block_w: float = 880.0 / 48.0
var block_h: float = 440.0 / 24.0

func _ready() -> void:
	generate_equirectangular_atlas()
	if EventBus:
		EventBus.cell_terrain_shaped.connect(func(_idx, _t, _e): queue_redraw())
		EventBus.catastrophe_unleashed.connect(func(_idx, _t, _c): queue_redraw())
		EventBus.city_founded.connect(func(_d): queue_redraw())
	queue_redraw()
	if not selected_indices.is_empty():
		call_deferred("emit_selection_signal")

func generate_equirectangular_atlas() -> void:
	cells.clear()
	var idx = 0
	for r in range(ROWS):
		var lat = 90.0 - (float(r) / float(ROWS - 1)) * 180.0
		for c in range(COLS):
			var lon = -180.0 + (float(c) / float(COLS)) * 360.0

			var terrain = "deep_ocean"
			var elevation = -0.75

			var in_nw_land = (r >= 9 and r <= 15 and c >= 3 and c <= 11)
			var in_nw_coast = (r >= 8 and r <= 16 and c >= 2 and c <= 13 and not in_nw_land)

			var in_mid_land = (r >= 11 and r <= 14 and c >= 24 and c <= 30)
			var in_mid_coast = (
				((r >= 10 and r <= 15 and c >= 22 and c <= 34) or (r >= 8 and r <= 10 and c >= 16 and c <= 25)) and not in_mid_land
			)

			var in_se_land = (
				(r >= 13 and c >= 35 and (r - 13) * 1.5 + (c - 35) >= 0) or
				(r >= 15 and c >= 28 and (r - 15) * 1.8 + (c - 28) >= 0) or
				(r >= 18 and c >= 22)
			)
			var in_se_coast = (
				((r >= 12 and c >= 33 and (r - 12) * 1.5 + (c - 33) >= -2) or
				 (r >= 14 and c >= 26 and (r - 14) * 1.8 + (c - 26) >= -2) or
				 (r >= 17 and c >= 20)) and not in_se_land
			)

			var is_polar_south = (r >= 21)

			if in_nw_land:
				elevation = 0.4
				if c == 4 or c == 5 or r == 14: terrain = "hills"
				elif c == 7 or c == 8: terrain = "forest"
				elif c == 10: terrain = "mountains"
				else: terrain = "plains"
			elif in_nw_coast:
				terrain = "ocean"
				elevation = -0.05
			elif in_mid_land:
				elevation = 0.35
				if c <= 25: terrain = "hills"
				elif c == 27 or c == 28: terrain = "forest"
				else: terrain = "plains"
			elif in_mid_coast:
				terrain = "ocean"
				elevation = -0.05
			elif in_se_land:
				elevation = 0.5
				if is_polar_south:
					terrain = "tundra"
					elevation = 0.2
				elif r <= 15 and c <= 33:
					terrain = "hills"
				elif r >= 16 and r <= 18 and c >= 34 and c <= 41:
					terrain = "mountains"
				elif r >= 14 and r <= 18 and c >= 26 and c <= 33:
					terrain = "forest" if (r + c) % 3 == 0 else "plains"
				elif r >= 18 and r <= 20 and c >= 28 and c <= 38:
					terrain = "swamp" if (r + c) % 4 == 0 else "forest"
				else:
					terrain = "plains" if c % 2 == 0 else "forest"
			elif in_se_coast:
				terrain = "ocean"
				elevation = -0.05
			else:
				terrain = "deep_ocean"
				elevation = -0.75

			var resource_type = ""
			var seed_hash = sin(float(r) * 37.1 + float(c) * 83.3) * 10000.0
			var rand_val = seed_hash - floor(seed_hash)
			var is_dry = not TERRAIN_TYPES[terrain]["is_water"]

			if (is_dry and rand_val > 0.82) or (terrain == "ocean" and rand_val > 0.94):
				if terrain == "mountains" or terrain == "hills":
					resource_type = "mithril" if rand_val > 0.92 else "ore_gold"
				elif terrain == "forest" or terrain == "plains":
					if rand_val > 0.93: resource_type = "mana_springs"
					elif rand_val > 0.88: resource_type = "ore_gold"
					else: resource_type = "river_delta"
				elif terrain == "tundra":
					resource_type = "mithril" if rand_val > 0.90 else "ore_gold"
				elif terrain == "ocean" and rand_val > 0.94:
					resource_type = "river_delta"

			cells.append({
				"index": idx,
				"row": r,
				"col": c,
				"lat": lat,
				"lon": lon,
				"elevation": elevation,
				"terrain": terrain,
				"resource_type": resource_type,
				"city_id": "",
				"city_name": "",
				"population": 0
			})
			idx += 1

func set_atlas_area(area: Rect2) -> void:
	var width = minf(area.size.x, area.size.y * 2.0)
	atlas_size = Vector2(width, width * 0.5)
	atlas_origin = area.position + (area.size - atlas_size) * 0.5
	block_w = atlas_size.x / COLS
	block_h = atlas_size.y / ROWS
	queue_redraw()

func clear_selection() -> void:
	selected_indices.clear()
	emit_selection_signal()
	queue_redraw()

func _draw() -> void:
	if is_instance_valid(atlas_canvas): atlas_canvas.queue_redraw()

func draw_atlas(canvas: Control) -> void:
	if atlas_size.x <= 0: return
	var realm_colors: Dictionary = {}
	var army_cells: Dictionary = {}
	var ruined_cells: Dictionary = {}
	var miracle_cells: Dictionary = {}
	var avatar_cells: Dictionary = {}
	var registry = get_parent().get_node_or_null("CivilizationRegistry")
	if registry:
		for civ in registry.civilizations: realm_colors[civ["id"]] = Color.html(civ["color"])
		for army in registry.armies: army_cells[int(army["cell_index"])] = army["civ_id"]
		for city in registry.cities:
			if city["is_ruined"]: ruined_cells[int(city["cell_index"])] = true
		for av in registry.avatars:
			if av["is_alive"]: avatar_cells[int(av["cell_index"])] = true
		for miracle in registry.miracles:
			if miracle["created_round"] <= GameManager.current_round and miracle["expires_after_round"] >= GameManager.current_round and MiracleRules.valid_location(miracle, cells, registry.civilizations, registry.cities): miracle_cells[int(miracle["cell_index"])] = miracle["effect"]
	for cell in cells:
		var position = atlas_origin - canvas.get_global_rect().position + Vector2(float(cell["col"]) * block_w, float(cell["row"]) * block_h)
		var rect = Rect2(position, Vector2(block_w, block_h))
		var terrain: String = cell["terrain"]
		canvas.draw_rect(rect, TERRAIN_TYPES[terrain]["color"])
		canvas.draw_rect(rect, Color(0.015, 0.04, 0.08, 0.45), false, 0.65)
		var owner: String = cell.get("civ_id", "")
		if realm_colors.has(owner):
			var tint: Color = realm_colors[owner]
			canvas.draw_rect(rect, Color(tint, 0.16))
			var row = int(cell["row"])
			var column = int(cell["col"])
			if cells[row * COLS + posmod(column - 1, COLS)].get("civ_id", "") != owner: canvas.draw_line(rect.position, rect.position + Vector2(0, block_h), tint, 1.7)
			if cells[row * COLS + posmod(column + 1, COLS)].get("civ_id", "") != owner: canvas.draw_line(rect.position + Vector2(block_w, 0), rect.end, tint, 1.7)
			if row == 0 or cells[(row - 1) * COLS + column].get("civ_id", "") != owner: canvas.draw_line(rect.position, rect.position + Vector2(block_w, 0), tint, 1.7)
			if row == ROWS - 1 or cells[(row + 1) * COLS + column].get("civ_id", "") != owner: canvas.draw_line(rect.position + Vector2(0, block_h), rect.end, tint, 1.7)
		var center = rect.get_center()
		var radius = clampf(block_w * 0.18, 1.0, 4.0)
		if show_resources and cell["resource_type"] != "":
			match cell["resource_type"]:
				"mithril":
					canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)]), Color("80d1ec"))
				"ore_gold": canvas.draw_rect(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), Color("edca69"))
				"mana_springs": canvas.draw_circle(center, radius, Color("bf9fe7"))
				"river_delta": canvas.draw_circle(center, radius, Color("83d5a4"))
		if cell["city_id"] != "":
			canvas.draw_rect(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), Color("fff1b7"), false, 1.5)
		if ruined_cells.has(int(cell["index"])):
			canvas.draw_line(center - Vector2.ONE * radius, center + Vector2.ONE * radius, Color("ed9589"), 2.0)
			canvas.draw_line(center + Vector2(-radius, radius), center + Vector2(radius, -radius), Color("ed9589"), 2.0)
		if army_cells.has(int(cell["index"])):
			var pole = rect.position + Vector2(block_w * 0.15, block_h * 0.1)
			canvas.draw_line(pole, pole + Vector2(0, block_h * 0.8), Color.WHITE, 1.4)
			canvas.draw_colored_polygon(PackedVector2Array([pole, pole + Vector2(block_w * 0.65, block_h * 0.2), pole + Vector2(0, block_h * 0.45)]), realm_colors.get(army_cells[int(cell["index"])], Color.WHITE))
		if selected_indices.has(cell["index"]):
			canvas.draw_rect(rect, Color(1, 0.83, 0.42, 0.16))
			canvas.draw_rect(rect.grow(-0.6), Color("f1d08b"), false, 1.8)
		elif cell["index"] == hovered_index:
			canvas.draw_rect(rect, Color(1, 1, 1, 0.12))
			canvas.draw_rect(rect.grow(-0.5), Color("d4e5f5"), false, 1.2)
		if catastrophe_preview.has(int(cell["index"])):
			var preview_color = Color("ef7567") if catastrophe_preview[int(cell["index"])] else Color("edbc69")
			canvas.draw_rect(rect, Color(preview_color, 0.38))
			canvas.draw_rect(rect.grow(-0.5), preview_color, false, 1.2)
		if miracle_cells.has(int(cell["index"])):
			var color: Color = {"blessing_of_abundance": Color("7ce0b8"), "leyline_conflux": Color("b7a1ee"), "holy_sanctuary": Color("f4d887")}[miracle_cells[int(cell["index"])]]
			canvas.draw_arc(center, radius * 1.8, 0, TAU, 16, color, 1.5)
		if avatar_cells.has(int(cell["index"] )):
			var star = PackedVector2Array()
			for point in 8:
				var angle = -PI / 2 + point * PI / 4
				star.append(center + Vector2(cos(angle), sin(angle)) * radius * (1.5 if point % 2 == 0 else 0.45))
			canvas.draw_colored_polygon(star, Color("fff0a8"))
		if miracle_preview_index == int(cell["index"]): canvas.draw_rect(rect.grow(-0.5), Color("c9b2ff"), false, 2.4)
	canvas.draw_rect(Rect2(atlas_origin - canvas.get_global_rect().position, atlas_size), Color("6b5b3e"), false, 1.0)

func _input(event: InputEvent) -> void:
	# Releases over UI or outside the map still terminate a drag.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		is_mouse_down = false

func handle_atlas_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mouse_pos = event.position
		var idx = get_cell_index_at_pos(mouse_pos)
		if idx != hovered_index:
			hovered_index = idx
			if is_mouse_down and idx != -1 and not selected_indices.has(idx):
				selected_indices.append(idx)
				emit_selection_signal()
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var mouse_pos = event.position
			var idx = get_cell_index_at_pos(mouse_pos)
			if idx != -1:
				is_mouse_down = true
				if event.shift_pressed:
					if selected_indices.has(idx):
						selected_indices.erase(idx)
					else:
						selected_indices.append(idx)
				else:
					selected_indices = [idx]
				emit_selection_signal()
				queue_redraw()
		else:
			is_mouse_down = false

func get_cell_index_at_pos(pos: Vector2) -> int:
	if pos.x < atlas_origin.x or pos.x >= atlas_origin.x + atlas_size.x:
		return -1
	if pos.y < atlas_origin.y or pos.y >= atlas_origin.y + atlas_size.y:
		return -1
	var c = int((pos.x - atlas_origin.x) / block_w)
	var r = int((pos.y - atlas_origin.y) / block_h)
	c = clampi(c, 0, COLS - 1)
	r = clampi(r, 0, ROWS - 1)
	return r * COLS + c

func emit_selection_signal() -> void:
	if selected_indices.is_empty():
		EventBus.cell_selected.emit(-1, {})
		return
	var first_cell = cells[selected_indices[0]]
	if EventBus:
		EventBus.cell_selected.emit(selected_indices[0], first_cell)

func compute_distance(c1: Dictionary, c2: Dictionary) -> float:
	var dy = abs(float(c1["row"] - c2["row"]))
	var raw_dx = abs(float(c1["col"] - c2["col"]))
	var dx = minf(raw_dx, float(COLS) - raw_dx)
	return sqrt(dx * dx + dy * dy)

func invoke_divine_power(target_terrain: String, _cost: int) -> bool:
	return shape_land("player_deity", selected_indices, target_terrain, ripple_scope)

func shape_land(deity_id: String, targets: Array[int], target_terrain: String, scope: String) -> bool:
	last_power_error = "Select a valid target and terrain."
	if not scope in ["pinpoint", "regional", "cascade"]: return false
	var seen: Dictionary = {}
	for index in targets:
		if index < 0 or index >= cells.size() or seen.has(index): return false
		seen[index] = true
	if targets.is_empty() or (not TERRAIN_TYPES.has(target_terrain) and target_terrain != "sink_ocean"):
		return false
	var actor = GameManager.get_deity_by_id(deity_id)
	if actor.is_empty() or not GameManager.is_deity_turn(deity_id):
		last_power_error = "Wait for the acting deity's turn."
		return false
	if not actor["is_player"]:
		var reach = 0.0 if scope == "pinpoint" else (2.2 if scope == "regional" else 4.2)
		for cell in cells:
			if cell["city_id"].is_empty() and cell.get("civ_id", "").is_empty(): continue
			for index in targets:
				if compute_distance(cell, cells[index]) <= reach:
					last_power_error = "NPC shaping must leave claimed land unchanged."
					return false
	if target_terrain in ["sink_ocean", "shallow_water", "ocean", "deep_ocean"]:
		var water_radius = 2.8 if target_terrain == "sink_ocean" else (1.5 if target_terrain == "shallow_water" else 2.6)
		var radius = 0.0 if scope == "pinpoint" else minf(2.2 if scope == "regional" else 4.2, water_radius)
		var registry = get_parent().get_node("CivilizationRegistry")
		for army in registry.armies:
			for index in targets:
				if compute_distance(cells[int(army["cell_index"])], cells[index]) <= radius:
					last_power_error = "An army occupies the affected area. Move it before reshaping the waters."
					return false
		for cell in cells:
			if cell["city_id"].is_empty(): continue
			for index in targets:
				if compute_distance(cell, cells[index]) <= radius:
					last_power_error = "A settlement would be submerged. Water shaping protects cities and ruins; use a reviewed catastrophe for destructive changes."
					return false
	last_power_error = "Wait for your turn and make sure you have enough power."
	if not GameManager.spend_power(deity_id, "shape_land"):
		return false
	last_power_error = ""

	for idx in targets:
		var center = cells[idx]
		if target_terrain == "sink_ocean":
			center["elevation"] = -0.85
			center["terrain"] = "deep_ocean"
		elif target_terrain == "shallow_water":
			center["elevation"] = -0.05
			center["terrain"] = "ocean"
		else:
			apply_terrain_to_cell(center, target_terrain)
		EventBus.cell_terrain_shaped.emit(center["index"], center["terrain"], center["elevation"])

	if scope != "pinpoint":
		var max_radius = 2.2 if scope == "regional" else 4.2
		for cell in cells:
			if targets.has(cell["index"]):
				continue
			var min_dist = 999.0
			for idx in targets:
				var center = cells[idx]
				var d = compute_distance(center, cell)
				if d < min_dist:
					min_dist = d

			if min_dist <= max_radius:
				if target_terrain == "sink_ocean":
					if min_dist <= 1.5:
						cell["elevation"] = -0.65
						cell["terrain"] = "deep_ocean"
					elif min_dist <= 2.8:
						cell["elevation"] = -0.05
						cell["terrain"] = "ocean"
				elif target_terrain == "shallow_water":
					if min_dist <= 1.5:
						cell["elevation"] = -0.05
						cell["terrain"] = "ocean"
				elif target_terrain == "desert":
					if min_dist <= 1.8:
						apply_terrain_to_cell(cell, "desert")
					elif min_dist <= 3.2 and cell["terrain"] == "forest":
						cell["terrain"] = "plains"
				elif target_terrain == "tundra":
					if cell["terrain"] != "mountains" and cell["terrain"] != "hills":
						apply_terrain_to_cell(cell, "tundra")
				elif target_terrain == "volcanic":
					if min_dist <= 1.5:
						apply_terrain_to_cell(cell, "mountains")
					elif min_dist <= 2.8:
						apply_terrain_to_cell(cell, "hills")
				elif target_terrain == "mountains":
					if min_dist <= 1.6:
						apply_terrain_to_cell(cell, "hills")
				else:
					if min_dist <= 1.4:
						apply_terrain_to_cell(cell, target_terrain)
					elif min_dist <= 2.6 and randf() > 0.4:
						apply_terrain_to_cell(cell, target_terrain)
				EventBus.cell_terrain_shaped.emit(cell["index"], cell["terrain"], cell["elevation"])

	var released_claim = false
	for cell in cells:
		if cell["city_id"].is_empty() and not cell.get("civ_id", "").is_empty() and (cell["elevation"] <= 0 or TERRAIN_TYPES[cell["terrain"]]["is_water"]):
			cell["civ_id"] = ""
			cell["population"] = 0
			released_claim = true
	if released_claim:
		var registry = get_parent().get_node_or_null("CivilizationRegistry")
		if registry: registry.entities_changed.emit()
	var miracles = get_parent().get_node_or_null("Miracles")
	if miracles: miracles.cancel_invalid("terrain changed")
	queue_redraw()
	return true

func apply_terrain_to_cell(cell: Dictionary, terrain_name: String) -> void:
	cell["terrain"] = terrain_name
	match terrain_name:
		"mountains": cell["elevation"] = maxf(cell["elevation"], 0.75)
		"hills": cell["elevation"] = clampf(cell["elevation"], 0.35, 0.65)
		"plains", "forest", "swamp", "desert": cell["elevation"] = clampf(cell["elevation"], 0.1, 0.4)
		"volcanic": cell["elevation"] = maxf(cell["elevation"], 0.65)
		"tundra": cell["elevation"] = maxf(0.1, cell["elevation"])
		"deep_ocean": cell["elevation"] = -0.75
		"ocean", "shallow_water": cell["elevation"] = -0.05
