extends Node
## Authoritative race, realm and settlement records for the current world.

signal entities_changed
const RaceModel = preload("res://scripts/simulation/race.gd")
const Heraldry = preload("res://scripts/simulation/heraldry.gd")
const STATURES = ["Small", "Medium", "Large"]
const LIMBS = ["Bipedal", "Quadrupedal", "Winged", "Many-limbed"]
const METABOLISMS = ["Warm-blooded", "Cold-blooded", "Magical"]
const BRANCHES = ["martial", "agriculture", "philosophy", "arcane", "naval"]
var races: Array[Dictionary] = []
var civilizations: Array[Dictionary] = []
var cities: Array[Dictionary] = []
var last_error = ""
var last_simulated_round: int = 0

func capture_entities() -> Dictionary:
	return {"races": races.duplicate(true), "civilizations": civilizations.duplicate(true), "cities": cities.duplicate(true), "last_simulated_round": last_simulated_round}

func restore_entities(data: Dictionary) -> void:
	last_simulated_round = int(data.get("last_simulated_round", 0))
	races.assign(data["races"].duplicate(true))
	civilizations.assign(data["civilizations"].duplicate(true))
	cities.assign(data["cities"].duplicate(true))
	for race in races:
		for key in ["lifespan_years", "base_alignment", "military_bonus"]: race[key] = int(race[key])
	for civ in civilizations:
		civ["alignment"] = int(civ["alignment"])
		for branch in BRANCHES: civ["tech_tiers"][branch] = int(civ["tech_tiers"][branch])
	for city in cities:
		city["wealth"] = int(city.get("wealth", 0))
		for key in ["cell_index", "population", "wall_defense", "founded_year"]: city[key] = int(city[key])
		if city.has("last_growth"): city["last_growth"] = int(city["last_growth"])
	entities_changed.emit()

func creation_error(cell_index: int, deity_id: String = "player_deity") -> String:
	if not GameManager.is_deity_turn(deity_id): return "Wait for your turn to create a race."
	if GameManager.current_age < 2: return "Sentient races awaken in Age 2."
	var grid = get_parent().get_node("WorldGrid")
	if cell_index < 0 or cell_index >= grid.cells.size(): return "Select one empty land cell for the founding city."
	var cell: Dictionary = grid.cells[cell_index]
	if grid.TERRAIN_TYPES[cell["terrain"]]["is_water"] or cell["elevation"] <= 0: return "A founding city needs unsubmerged land."
	if not cell["city_id"].is_empty() or not cell.get("civ_id", "").is_empty(): return "This land already belongs to a civilization."
	var cost = RulesEngine.get_power_cost("create_race", GameManager.current_age)
	if GameManager.get_deity_by_id(deity_id)["power"] < cost: return "Creating a race requires %d power." % cost
	return ""

func found_race(profile: Dictionary, cell_index: int, deity_id: String = "player_deity") -> Dictionary:
	last_error = creation_error(cell_index, deity_id)
	if not last_error.is_empty(): return {}
	for key in ["name", "demonym", "civilization_name", "city_name", "traits", "carapace_or_skin"]:
		if not profile.get(key, "") is String:
			last_error = "Enter a valid name and race profile."
			return {}
	var race_name: String = profile.get("name", "").strip_edges()
	if not valid_text(race_name, 48):
		last_error = "Give your race a name of 1–48 characters."
		return {}
	for race in races:
		if race["name"].nocasecmp_to(race_name) == 0:
			last_error = "A race with that name already exists in this world."
			return {}
	var civ_name: String = profile.get("civilization_name", "").strip_edges()
	if civ_name.is_empty(): civ_name = race_name + " Realm"
	var city_name: String = profile.get("city_name", "").strip_edges()
	if city_name.is_empty(): city_name = race_name + " Cradle"
	var demonym: String = profile.get("demonym", "").strip_edges()
	if demonym.is_empty(): demonym = race_name
	var skin: String = profile.get("carapace_or_skin", "Normal").strip_edges()
	if not valid_text(civ_name, 64) or not valid_text(city_name, 64) or not valid_text(demonym, 48) or not valid_text(skin, 48):
		last_error = "Names and skin descriptions must be short, single-line text."
		return {}
	if not profile.get("stature", "Medium") in STATURES or not profile.get("limbs", "Bipedal") in LIMBS or not profile.get("metabolism", "Warm-blooded") in METABOLISMS or not integer_between(profile.get("lifespan_years", 80), 1, 10000) or not integer_between(profile.get("base_alignment", 0), -1, 1):
		last_error = "Choose a valid anatomy, alignment and lifespan (1–10,000 years)."
		return {}
	var traits: Array[String] = []
	for raw in profile.get("traits", "").split(",", false):
		var trait_text: String = raw.strip_edges()
		if not valid_text(trait_text, 32) or traits.size() >= 8:
			last_error = "Use up to 8 traits, each 1–32 characters, separated by commas."
			return {}
		if not trait_text in traits: traits.append(trait_text)
	var model = RaceModel.new()
	var suffix = str(Time.get_ticks_usec()) + "_" + str(randi())
	model.id = "race_" + suffix
	model.name = race_name
	model.demonym = demonym
	model.creator_deity_id = deity_id
	model.traits = traits
	model.carapace_or_skin = skin
	model.stature = profile.get("stature", "Medium")
	model.limbs = profile.get("limbs", "Bipedal")
	model.metabolism = profile.get("metabolism", "Warm-blooded")
	model.lifespan_years = int(profile.get("lifespan_years", 80))
	model.base_alignment = int(profile.get("base_alignment", 0))
	var race_data = model.to_dictionary()
	var civ_id = "civ_" + suffix
	var city_id = "city_" + suffix
	var civ = {"id": civ_id, "name": civ_name, "race_id": model.id, "creator_deity_id": deity_id, "capital_city_id": city_id, "alignment": model.base_alignment, "color": GameManager.get_deity_by_id(deity_id)["color"].to_html(), "heraldry": Heraldry.generate_arms_for_civ(civ_name), "tech_tiers": {"martial": 1, "agriculture": 1, "philosophy": 1, "arcane": 1, "naval": 1}}
	var city = {"id": city_id, "name": city_name, "civ_id": civ_id, "cell_index": cell_index, "population": 500, "wall_defense": 0, "is_ruined": false, "founded_year": GameManager.current_year, "wealth": 0}
	# All validation and construction precede spending. Nothing below can reject.
	if not GameManager.spend_power(deity_id, "create_race"):
		last_error = "The turn or available power changed. Please try again."
		return {}
	races.append(race_data)
	civilizations.append(civ)
	cities.append(city)
	var grid = get_parent().get_node("WorldGrid")
	grid.cells[cell_index].merge({"city_id": city_id, "city_name": city_name, "civ_id": civ_id, "population": 500}, true)
	EventBus.race_created.emit(race_data)
	EventBus.city_founded.emit(city)
	EventBus.chronicle_entry_logged.emit({"text": "%s awakened the %s and founded %s, capital of %s, in year %d." % [GameManager.get_deity_by_id(deity_id)["name"], race_name, city_name, civ_name, GameManager.current_year], "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year, "category": "civilization", "deity_id": deity_id, "action": "create_race", "cost": RulesEngine.get_power_cost("create_race", GameManager.current_age)})
	entities_changed.emit()
	grid.queue_redraw()
	return civ

static func valid_text(value: Variant, limit: int) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length() <= limit and not "\n" in value and not "\r" in value and not "\t" in value

static func integer_between(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and value >= minimum and value <= maximum

static func validate_entities(data: Variant, cells: Array, deity_ids: Array) -> bool:
	if not data is Dictionary: return false
	if not integer_between(data.get("last_simulated_round", 0), 0, 2147483647): return false
	for key in ["races", "civilizations", "cities"]:
		if not data.get(key) is Array or data[key].size() > cells.size(): return false
	var race_ids: Dictionary = {}
	for race in data["races"]:
		if not race is Dictionary or not valid_text(race.get("id"), 100) or race["id"] in race_ids: return false
		for key in ["name", "demonym", "carapace_or_skin", "intelligence_level", "societal_behavior"]:
			if not valid_text(race.get(key), 48): return false
		if not race.get("creator_deity_id") in deity_ids or not race.get("traits") is Array or race["traits"].size() > 8: return false
		for trait_text in race["traits"]:
			if not valid_text(trait_text, 32): return false
		if not race.get("stature") in STATURES or not race.get("limbs") in LIMBS or not race.get("metabolism") in METABOLISMS: return false
		if not integer_between(race.get("lifespan_years"), 1, 10000) or not integer_between(race.get("base_alignment"), -1, 1) or not integer_between(race.get("military_bonus"), -100, 100): return false
		var rate = race.get("procreation_rate", 1.0)
		if not (rate is float or rate is int) or not is_finite(float(rate)) or rate < 0 or rate > 5: return false
		race_ids[race["id"]] = race
	var civ_ids: Dictionary = {}
	for civ in data["civilizations"]:
		if not civ is Dictionary or not valid_text(civ.get("id"), 100) or civ["id"] in civ_ids or not valid_text(civ.get("name"), 64): return false
		if not civ.get("race_id") in race_ids or not civ.get("creator_deity_id") in deity_ids or not integer_between(civ.get("alignment"), -1, 1): return false
		if not civ.get("color") is String or not Color.html_is_valid(civ["color"]) or not civ.get("heraldry") is Dictionary: return false
		for key in ["field", "secondary", "charge", "blazon"]:
			if not valid_text(civ["heraldry"].get(key), 150): return false
		if not civ.get("tech_tiers") is Dictionary: return false
		for branch in BRANCHES:
			if not integer_between(civ["tech_tiers"].get(branch), 1, 5): return false
		civ_ids[civ["id"]] = civ
	var city_ids: Dictionary = {}
	for city in data["cities"]:
		if not city is Dictionary or not valid_text(city.get("id"), 100) or city["id"] in city_ids or not valid_text(city.get("name"), 64): return false
		if not city.get("civ_id") in civ_ids or not integer_between(city.get("cell_index"), 0, cells.size() - 1) or not integer_between(city.get("population"), 0, 2147483647): return false
		if not city.get("is_ruined") is bool or not integer_between(city.get("wall_defense"), 0, 100) or not integer_between(city.get("founded_year"), 0, 2147483647): return false
		if not integer_between(city.get("last_growth", 0), 0, 2147483647): return false
		if not integer_between(city.get("wealth", 0), 0, 2147483647): return false
		var cell: Dictionary = cells[int(city["cell_index"])]
		if cell["city_id"] != city["id"] or cell.get("civ_id") != city["civ_id"] or cell["city_name"] != city["name"] or cell["population"] != city["population"]: return false
		if cell["terrain"] in ["deep_ocean", "ocean", "shallow_water"] or cell["elevation"] <= 0: return false
		city_ids[city["id"]] = city
	for civ in data["civilizations"]:
		if not civ.get("capital_city_id") in city_ids or city_ids[civ["capital_city_id"]]["civ_id"] != civ["id"]: return false
	for cell in cells:
		if not cell["city_id"].is_empty() and (not cell["city_id"] in city_ids or city_ids[cell["city_id"]]["cell_index"] != cell["index"]): return false
		if not cell.get("civ_id", "").is_empty() and not cell["civ_id"] in civ_ids: return false
	return true
