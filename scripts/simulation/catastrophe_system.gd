extends Node
## Pure plans power both previews and atomic paid commits.
const TYPES = {"meteor": "Meteor", "supervolcano": "Supervolcano", "deluge": "Deluge", "wildfire": "Wildfire"}
const RADIUS = 3.8
const CORE_RADIUS = 2.0
const AvatarRules = preload("res://scripts/simulation/avatar_rules.gd")
const MiracleRules = preload("res://scripts/simulation/miracle_rules.gd")
@onready var grid = get_parent().get_node("WorldGrid")
@onready var registry = get_parent().get_node("CivilizationRegistry")
var busy = false
var last_error = ""
var last_report: Dictionary = {}

func _signature(index: int, kind: String) -> String:
	return (var_to_str(grid.cells) + var_to_str(registry.capture_entities()) + str(GameManager.current_age) + ":" + str(GameManager.current_round) + ":" + str(GameManager.current_year) + ":" + str(index) + ":" + kind).sha256_text()

func preview(index: int, kind: String) -> Dictionary:
	if index < 0 or index >= grid.cells.size() or not TYPES.has(kind): return {}
	var cells: Dictionary = {}
	var hit: Dictionary = {}
	var cities: Dictionary = {}
	var realms: Dictionary = {}
	var affected_realms: Dictionary = {}
	for city in registry.cities: cities[city["id"]] = city.duplicate(true)
	for civ in registry.civilizations: realms[civ["id"]] = civ.duplicate(true)
	var indices: Array[int] = []
	var center: Dictionary = grid.cells[index]
	for original in grid.cells:
		var distance = grid.compute_distance(center, original)
		if distance > RADIUS: continue
		if kind == "wildfire" and (grid.TERRAIN_TYPES[original["terrain"]]["is_water"] or original["elevation"] <= 0): continue
		var cell: Dictionary = original.duplicate(true)
		indices.append(int(cell["index"]))
		hit[int(cell["index"])] = true
		if kind == "meteor" and distance < 1.0:
			cell.merge({"terrain": "deep_ocean", "elevation": -0.5, "resource_type": "", "fertility": 0.0}, true)
		elif kind == "supervolcano" and distance < 1.0:
			cell.merge({"terrain": "volcanic", "elevation": 0.85, "resource_type": "", "fertility": 0.05}, true)
		elif kind == "deluge":
			cell.merge({"terrain": "shallow_water", "elevation": minf(float(cell["elevation"]), -0.1), "resource_type": "", "fertility": 0.0}, true)
		elif kind == "wildfire":
			if cell["terrain"] == "forest": cell["terrain"] = "plains"
			cell["fertility"] = minf(get_parent().get_node("Geopolitics").fertility(original), 0.1)
		if not cell["city_id"].is_empty():
			var city: Dictionary = cities[cell["city_id"]]
			city["population"] = int(floor(float(city["population"]) * (0.1 if distance < CORE_RADIUS else 0.3)))
			city["is_ruined"] = city["is_ruined"] or distance < CORE_RADIUS or kind == "deluge" or city["population"] == 0
			city["wall_defense"] = 0 if city["is_ruined"] else maxi(0, int(city["wall_defense"]) - 1)
			city["last_growth"] = 0
			cell["population"] = city["population"]
			affected_realms[city["civ_id"]] = true
		elif grid.TERRAIN_TYPES[cell["terrain"]]["is_water"] or cell["elevation"] <= 0:
			if not cell.get("civ_id", "").is_empty() or cell["population"] != 0:
				cell["civ_id"] = ""
				cell["population"] = 0
		cells[int(cell["index"])] = cell
	var relocations: Array = []
	var extinct: Array = []
	var collapsed: Dictionary = {}
	for civ_id in affected_realms:
		var civ: Dictionary = realms[civ_id]
		var outside: Array = []
		for city in cities.values():
			if city["civ_id"] == civ_id and not hit.has(int(city["cell_index"])) and not city["is_ruined"] and city["population"] > 0: outside.append(city)
		if outside.is_empty():
			for city in cities.values():
				if city["civ_id"] == civ_id and hit.has(int(city["cell_index"])):
					city["is_ruined"] = true
					city["wall_defense"] = 0
			if not civ.get("is_extinct", false): extinct.append({"id": civ_id, "name": civ["name"]})
			civ["is_extinct"] = true
			collapsed[civ_id] = true
			for original in grid.cells:
				if original.get("civ_id", "") == civ_id and original["city_id"].is_empty():
					var cell: Dictionary = cells.get(int(original["index"]), original).duplicate(true)
					cell["civ_id"] = ""
					cells[int(original["index"])] = cell
		else:
			civ["is_extinct"] = false
			var capital: Dictionary = cities[civ["capital_city_id"]]
			if hit.has(int(capital["cell_index"])) or capital["is_ruined"] or capital["population"] <= 0:
				outside.sort_custom(func(a, b): return a["population"] > b["population"] if a["population"] != b["population"] else a["id"] < b["id"])
				civ["capital_city_id"] = outside[0]["id"]
				relocations.append({"civ_id": civ_id, "city_id": outside[0]["id"], "city_name": outside[0]["name"]})
	var removed: Array = []
	for army in registry.armies:
		if hit.has(int(army["cell_index"])) or collapsed.has(army["civ_id"]): removed.append({"id": army["id"], "name": army["name"], "civ_id": army["civ_id"], "cell_index": int(army["cell_index"])})
	var fallen_avatars: Array = []
	var removed_host_ids: Dictionary = {}
	for army in removed: removed_host_ids[army["id"]] = true
	for av in registry.avatars:
		if av["is_alive"] and (hit.has(int(av["cell_index"])) or removed_host_ids.has(av["army_id"])): fallen_avatars.append(AvatarRules.summary(av))
	var removed_miracles: Array = []
	var projected_cells: Array = grid.cells.duplicate()
	for location in cells: projected_cells[int(location)] = cells[location]
	for miracle in registry.miracles:
		if not MiracleRules.valid_location(miracle, projected_cells, realms, cities): removed_miracles.append(MiracleRules.summary(miracle))
	var city_updates: Array = []
	var city_changes: Array = []
	var lost = 0
	for original in registry.cities:
		if not hit.has(int(original["cell_index"])): continue
		var city: Dictionary = cities[original["id"]]
		city_updates.append(city)
		lost += int(original["population"]) - int(city["population"])
		city_changes.append({"id": city["id"], "name": city["name"], "civ_id": city["civ_id"], "cell_index": int(city["cell_index"]), "population_before": int(original["population"]), "population_after": int(city["population"]), "was_ruined": bool(original["is_ruined"]), "is_ruined": bool(city["is_ruined"]), "walls_before": int(original["wall_defense"]), "walls_after": int(city["wall_defense"])})
	var cell_count = 0
	for location in cells:
		if cells[location] != grid.cells[int(location)]: cell_count += 1
	if cell_count == 0 and lost == 0 and removed.is_empty() and fallen_avatars.is_empty() and removed_miracles.is_empty() and extinct.is_empty() and relocations.is_empty(): return {}
	var updates: Array = []
	for civ_id in affected_realms: updates.append(realms[civ_id])
	var report = {"disaster_type": kind, "epicenter_index": index, "cost": 10, "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year, "affected_indices": indices, "cell_changes_count": cell_count, "city_changes": city_changes, "removed_armies": removed, "extinguished_civs": extinct, "relocations": relocations, "population_lost": lost}
	report["fallen_avatars"] = fallen_avatars
	report["removed_miracles"] = removed_miracles
	return {"signature": _signature(index, kind), "cell_updates": cells, "city_updates": city_updates, "civ_updates": updates, "report": report}

func invocation_error(index: int, kind: String, actor: String = "player_deity") -> String:
	if busy: return "A catastrophe is already in progress."
	if not GameManager.is_deity_turn(actor): return "Wait for the acting deity's turn."
	if index < 0 or index >= grid.cells.size() or not TYPES.has(kind): return "Select one valid atlas cell and catastrophe type."
	if GameManager.get_deity_by_id(actor)["power"] < 10: return "Catastrophes require 10 power."
	if preview(index, kind).is_empty(): return "This disaster would have no effect here."
	return ""

func unleash_catastrophe(index: int, kind: String, actor: String = "player_deity", expected_signature: String = "") -> Dictionary:
	last_error = invocation_error(index, kind, actor)
	if not last_error.is_empty(): return {}
	var plan = preview(index, kind)
	if not expected_signature.is_empty() and expected_signature != plan["signature"]:
		last_error = "The world changed. Review the impact again before unleashing."
		return {}
	busy = true
	if not GameManager.spend_power(actor, "catastrophe"):
		last_error = "The turn or available power changed."
		busy = false
		return {}
	for location in plan["cell_updates"]: grid.cells[int(location)].merge(plan["cell_updates"][location], true)
	for update in plan["city_updates"]:
		for city in registry.cities:
			if city["id"] == update["id"]: city.merge(update, true)
	for update in plan["civ_updates"]:
		for civ in registry.civilizations:
			if civ["id"] == update["id"]: civ.merge(update, true)
	var removed: Dictionary = {}
	for army in plan["report"]["removed_armies"]: removed[army["id"]] = true
	registry.armies = registry.armies.filter(func(army): return not removed.has(army["id"]))
	for casualty in plan["report"]["fallen_avatars"]:
		for av in registry.avatars:
			if av["id"] == casualty["id"]:
				av["is_alive"] = false
				av["army_id"] = ""
	var ended_miracles: Dictionary = {}
	for miracle in plan["report"]["removed_miracles"]: ended_miracles[miracle["id"]] = true
	registry.miracles = registry.miracles.filter(func(miracle): return not ended_miracles.has(miracle["id"]))
	for update in plan["civ_updates"]: registry.reconcile_civilization(update["id"])
	var report: Dictionary = plan["report"].duplicate(true)
	report["deity_id"] = actor
	last_report = report.duplicate(true)
	var forces = "%d %s" % [report["removed_armies"].size(), "army" if report["removed_armies"].size() == 1 else "armies"]
	var text = "%s unleashed %s at #%d: %d people lost, %s lost, %d realms extinguished." % [GameManager.get_deity_by_id(actor)["name"], TYPES[kind], index, report["population_lost"], forces, report["extinguished_civs"].size()]
	for av in report["fallen_avatars"]: text += " " + av["name"] + " fell in the disaster."
	for miracle in report["removed_miracles"]: text += " " + miracle["name"] + " ended in the disaster."
	EventBus.chronicle_entry_logged.emit({"text": text, "category": "catastrophe", "action": "catastrophe", "cost": 10, "deity_id": actor, "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year, "catastrophe_report": report.duplicate(true)})
	for civ in report["extinguished_civs"]: EventBus.civilization_extinguished.emit(civ["id"], "Extinction by " + TYPES[kind])
	var ruins: Array = []
	for city in report["city_changes"]:
		if city["is_ruined"]: ruins.append(city["id"])
	EventBus.catastrophe_unleashed.emit(index, kind, ruins)
	registry.entities_changed.emit()
	grid.queue_redraw()
	busy = false
	last_error = ""
	return report
