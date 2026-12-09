extends Node
## Demographics and connected frontier expansion, once per completed round.
const Knowledge = preload("res://scripts/simulation/knowledge_research.gd")
const Agriculture = preload("res://scripts/simulation/agriculture_research.gd")
const Naval = preload("res://scripts/simulation/naval_research.gd")
const Arcane = preload("res://scripts/simulation/arcane_research.gd")
const Registry = preload("res://scripts/simulation/civilization_registry.gd")
const FERTILITY = {"plains": 0.7, "forest": 0.55, "hills": 0.35, "swamp": 0.4, "mountains": 0.15, "desert": 0.1, "tundra": 0.15, "volcanic": 0.05}
const COLONISTS = 180
const MAX_POPULATION = 2147483647
var simulating = false

func fertility(cell: Dictionary) -> float:
	return clampf(float(cell.get("fertility", FERTILITY.get(cell["terrain"], 0.0))), 0.0, 1.0)

func effective_fertility(cell: Dictionary, civ: Dictionary) -> float:
	var order_effects = get_parent().get_node("Orders").effects(civ.get("id", ""), cell.get("city_id", ""))
	var miracle = get_parent().get_node("Miracles").effects(int(cell.get("index", -1)))
	var base = fertility(cell) if miracle["fertility_override"] < 0 else float(miracle["fertility_override"])
	return minf(1.0, base * order_effects["fertility_multiplier"] + Agriculture.fertility_bonus(civ,cell,get_parent().get_node("WorldGrid").cells))

func growth_rate(cell: Dictionary, race: Dictionary, civ: Dictionary) -> float:
	var rate = 0.05 + effective_fertility(cell, civ) * 0.08
	if cell["terrain"] in ["plains", "forest"]: rate += 0.03
	if cell["terrain"] in ["desert", "tundra"]: rate -= 0.04
	rate += Agriculture.resilience(civ,cell,get_parent().get_node("WorldGrid").cells)
	var effects = get_parent().get_node("TechTree").get_effects(civ["tech_tiers"])
	return clampf(rate * float(race.get("procreation_rate", 1.0)) * effects["growth_multiplier"] * Arcane.growth_multiplier(civ, race, cell["terrain"]) * Knowledge.growth_multiplier(civ,race) * Agriculture.growth_multiplier(civ,race,cell.terrain), 0.0, 0.5)

func adjacent_indices(index: int) -> Array[int]:
	var neighbors: Array[int] = []
	var row = int(index / 48)
	var column = index % 48
	for dy in [-1, 0, 1]:
		if row + dy < 0 or row + dy >= 24: continue
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0: continue
			neighbors.append((row + dy) * 48 + posmod(column + dx, 48))
	return neighbors

func dry_land(cell: Dictionary) -> bool:
	return cell["elevation"] > 0 and not cell["terrain"] in ["deep_ocean", "ocean", "shallow_water"]

func connected_territory(civ_id: String, active_cities: Array, cells: Array) -> Array[int]:
	var frontier: Array[int] = []
	var visited: Dictionary = {}
	for city in active_cities:
		var index = int(city["cell_index"])
		if dry_land(cells[index]) and not visited.has(index):
			frontier.append(index)
			visited[index] = true
	var cursor = 0
	while cursor < frontier.size():
		for neighbor in adjacent_indices(frontier[cursor]):
			if not visited.has(neighbor) and cells[neighbor].get("civ_id", "") == civ_id and dry_land(cells[neighbor]):
				visited[neighbor] = true
				frontier.append(neighbor)
		cursor += 1
	return frontier

func best_site(indices: Array, cells: Array) -> int:
	var chosen = -1
	var best_score = -1.0
	for index in indices:
		var score = fertility(cells[index]) * 2.5 + (2.0 if not cells[index]["resource_type"].is_empty() else 0.0)
		if score > best_score or (score == best_score and (chosen == -1 or index < chosen)):
			chosen = int(index)
			best_score = score
	return chosen

func simulate_round(round_number: int, age: int, year: int) -> bool:
	var registry = get_parent().get_node("CivilizationRegistry")
	if not GameManager.is_game_active or simulating or round_number <= registry.last_simulated_round: return false
	if round_number != GameManager.current_round or age != GameManager.current_age or year != GameManager.current_year or GameManager.active_deity_index < GameManager.turn_order.size(): return false
	simulating = true
	registry.last_simulated_round = round_number
	if age < 2:
		simulating = false
		return true
	var grid = get_parent().get_node("WorldGrid")
	var cells: Array = grid.cells
	var races: Dictionary = {}
	var civs: Dictionary = {}
	var before: Dictionary = {}
	var occupied: Dictionary = {}
	for army in registry.armies: occupied[int(army["cell_index"])] = true
	for race in registry.races: races[race["id"]] = race
	for civ in registry.civilizations:
		civs[civ["id"]] = civ
		before[civ["id"]] = 0
	# Grow only cities that existed at the start of this round.
	for city in registry.cities:
		before[city["civ_id"]] += int(city["population"])
		city["last_growth"] = 0
		if city["is_ruined"] or city["population"] <= 0: continue
		var civ: Dictionary = civs[city["civ_id"]]
		var effects = get_parent().get_node("TechTree").get_effects(civ["tech_tiers"])
		var order_effects = get_parent().get_node("Orders").effects(civ["id"], city["id"])
		var miracle = get_parent().get_node("Miracles").effects(int(city["cell_index"]))
		city["wealth"] = mini(int(city.get("wealth", 0)) + int(effects["wealth_per_city"]) + int(order_effects["wealth_income"]) + int(miracle["wealth_income"]) + Naval.wealth_income(civ,cells[int(city.cell_index)],cells), MAX_POPULATION)
		var old_population = int(city["population"])
		var growth = int(floor(old_population * growth_rate(cells[int(city["cell_index"])], races[civ["race_id"]], civ)))
		city["population"] = mini(old_population + growth, MAX_POPULATION)
		city["last_growth"] = city["population"] - old_population
		cells[int(city["cell_index"])]["population"] = city["population"]
	# Rotate priority for contested frontier cells instead of always favoring creation order.
	for offset in registry.civilizations.size():
		var civ: Dictionary = registry.civilizations[(round_number + offset) % registry.civilizations.size()]
		var active_cities: Array = []
		for city in registry.cities:
			if city["civ_id"] == civ["id"] and not city["is_ruined"] and city["population"] > 0: active_cities.append(city)
		if active_cities.is_empty(): continue
		var territory = connected_territory(civ["id"], active_cities, cells)
		var candidates: Dictionary = {}
		for index in territory:
			for neighbor in adjacent_indices(index):
				if dry_land(cells[neighbor]) and cells[neighbor].get("civ_id", "").is_empty() and cells[neighbor]["city_id"].is_empty(): candidates[neighbor] = true
		var expanded = 0
		if float(races[civ["race_id"]].get("procreation_rate", 1.0)) > 0:
			var claim = best_site(candidates.keys(), cells)
			if claim >= 0:
				cells[claim]["civ_id"] = civ["id"]
				cells[claim]["population"] = 0
				territory.append(claim)
				expanded = 1
		var settlement_name = ""
		if territory.size() >= active_cities.size() * 4:
			# Every potential town must have a qualifying donor in its own
			# land component; realm-wide ownership is not a migration route.
			var donors_by_site: Dictionary = {}
			for city in active_cities:
				if city["population"] < 500: continue
				for index in connected_territory(civ["id"], [city], cells):
					if cells[index]["city_id"].is_empty() and not occupied.has(index) and (not donors_by_site.has(index) or city["population"] > donors_by_site[index]["population"]): donors_by_site[index] = city
			var target = best_site(donors_by_site.keys(), cells)
			if target >= 0:
				var donor: Dictionary = donors_by_site[target]
				var town = _found_settlement(registry, civ, donor, target, round_number, year, cells)
				settlement_name = town["name"]
		var total = 0
		for city in registry.cities:
			if city["civ_id"] == civ["id"]: total += int(city["population"])
		var description = "%s: population %d → %d (+%d); claimed %d frontier cell." % [civ["name"], before[civ["id"]], total, total - before[civ["id"]], expanded]
		if not settlement_name.is_empty(): description += " 180 colonists founded %s." % settlement_name
		EventBus.chronicle_entry_logged.emit({"text": description, "age": age, "round": round_number, "year": year, "category": "civilization"})
	registry.entities_changed.emit()
	grid.queue_redraw()
	simulating = false
	return true

func _found_settlement(registry: Node, civ: Dictionary, donor: Dictionary, target: int, round_number: int, year: int, cells: Array) -> Dictionary:
	var number = 2
	var names: Array[String] = []
	for city in registry.cities:
		if city["civ_id"] == civ["id"]: names.append(city["name"])
	var name_prefix = civ["name"].strip_edges().get_slice(" ", 0).left(40)
	var settlement_name = "%s Settlement %d" % [name_prefix, number]
	while settlement_name in names:
		number += 1
		settlement_name = "%s Settlement %d" % [name_prefix, number]
	var city = {"id": "city_r%d_%d_%d" % [round_number, target, civ["id"].hash()], "name": settlement_name, "civ_id": civ["id"], "cell_index": target, "population": COLONISTS, "wall_defense": 0, "is_ruined": false, "founded_year": year, "last_growth": 0, "wealth": 0}
	donor["population"] -= COLONISTS
	cells[int(donor["cell_index"])]["population"] = donor["population"]
	registry.cities.append(city)
	cells[target].merge({"city_id": city["id"], "city_name": settlement_name, "civ_id": civ["id"], "population": COLONISTS}, true)
	EventBus.city_founded.emit(city)
	return city
