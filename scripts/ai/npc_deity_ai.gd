extends Node
## One validated portfolio-driven effect per NPC turn, then hand control on.
const PROFILES = {
	"solaria": {"terrain": "plains", "biomes": ["plains", "forest"], "branches": ["agriculture", "philosophy", "arcane", "martial", "naval"], "race": "Solarborn", "realm": "Solarian Dominion", "city": "Sunspire", "alignment": 1, "traits": "Radiant, Industrious"},
	"ignis_khan": {"terrain": "volcanic", "biomes": ["volcanic", "hills", "mountains"], "branches": ["martial", "arcane", "agriculture", "philosophy", "naval"], "race": "Emberkin", "realm": "Ember Dominion", "city": "Pyrehold", "alignment": -1, "traits": "Resolute, Fire-forged"},
	"zephyros": {"terrain": "plains", "biomes": ["plains", "forest"], "branches": ["naval", "philosophy", "agriculture", "arcane", "martial"], "race": "Tideborn", "realm": "Windward League", "city": "Galehaven", "alignment": 0, "traits": "Seafaring, Curious"},
	"gorgoroth": {"terrain": "mountains", "biomes": ["mountains", "hills"], "branches": ["martial", "naval", "agriculture", "arcane", "philosophy"], "race": "Stoneborn", "realm": "Stonebound Clans", "city": "Cragfast", "alignment": -1, "traits": "Stalwart, Fierce"},
	"elysia": {"terrain": "forest", "biomes": ["forest", "plains", "swamp"], "branches": ["agriculture", "arcane", "philosophy", "naval", "martial"], "race": "Grovefolk", "realm": "Verdant Concord", "city": "Elderbough", "alignment": 1, "traits": "Nurturing, Patient"},
	"nyxathor": {"terrain": "swamp", "biomes": ["swamp", "forest", "tundra"], "branches": ["arcane", "philosophy", "martial", "agriculture", "naval"], "race": "Duskborn", "realm": "Veiled Covenant", "city": "Duskmere", "alignment": -1, "traits": "Secretive, Watchful"}
}
var executing = false

func plan_action(deity: Dictionary, age: int) -> Dictionary:
	var id = deity.get("id", "")
	if not id is String or not PROFILES.has(id): return {"action": "pass", "reason": "No strategy is available."}
	var actual = GameManager.get_deity_by_id(id)
	if actual.is_empty() or actual["is_player"] or not GameManager.is_deity_turn(id) or age != GameManager.current_age: return {"action": "pass", "reason": "It is not this deity's turn."}
	var profile: Dictionary = PROFILES[id]
	var registry = get_parent().get_node("CivilizationRegistry")
	if age >= 2:
		var realms: Array = []
		for civ in registry.civilizations:
			if civ["creator_deity_id"] != id: continue
			for city in registry.cities:
				if city["civ_id"] == civ["id"] and not city["is_ruined"] and city["population"] > 0:
					realms.append(civ)
					break
		if realms.is_empty():
			if actual["power"] >= RulesEngine.get_power_cost("create_race", age):
				var site = choose_site(id, profile, true)
				if site >= 0: return {"action": "create_race", "target": site, "profile": founding_profile(profile, registry)}
		else:
			if actual["power"] >= RulesEngine.get_power_cost("advance_civ", age):
				for category in profile["branches"]:
					for civ in realms:
						if civ["tech_tiers"][category] < 5: return {"action": "advance_civ", "civ_id": civ["id"], "category": category}
	if actual["power"] >= RulesEngine.get_power_cost("shape_land", age):
		var site = choose_site(id, profile, false)
		if site >= 0: return {"action": "shape_land", "target": site, "terrain": profile["terrain"]}
	return {"action": "pass", "reason": "No affordable, valid world action is available."}

func choose_site(id: String, profile: Dictionary, founding: bool) -> int:
	var grid = get_parent().get_node("WorldGrid")
	var registry = get_parent().get_node("CivilizationRegistry")
	var chosen = -1
	var best_score = -1
	var offset = absi(id.hash()) % grid.cells.size()
	for cell in grid.cells:
		if not cell["city_id"].is_empty() or not cell.get("civ_id", "").is_empty(): continue
		if founding:
			if not registry.creation_error(cell["index"], id).is_empty(): continue
		elif cell["terrain"] == profile["terrain"]: continue
		var score = 0
		var biome_rank = profile["biomes"].find(cell["terrain"])
		if biome_rank >= 0: score += 30 - biome_rank * 5
		if not cell["resource_type"].is_empty(): score += 2
		if id == "zephyros":
			for neighbor in get_parent().get_node("Geopolitics").adjacent_indices(cell["index"]):
				if grid.TERRAIN_TYPES[grid.cells[neighbor]["terrain"]]["is_water"]:
					score += 15
					break
		# Same-score targets rotate across the map by portfolio, without RNG side effects.
		var rank = posmod(int(cell["index"]) - offset, grid.cells.size())
		var chosen_rank = posmod(chosen - offset, grid.cells.size()) if chosen >= 0 else grid.cells.size()
		if score > best_score or (score == best_score and rank < chosen_rank):
			chosen = int(cell["index"])
			best_score = score
	return chosen

func founding_profile(profile: Dictionary, registry: Node) -> Dictionary:
	var name: String = profile["race"]
	var number = 1
	var used: Dictionary = {}
	for race in registry.races: used[race["name"].to_lower()] = true
	while used.has(name.to_lower()):
		number += 1
		name = profile["race"] + " " + str(number)
	var suffix = "" if number == 1 else " " + str(number)
	return {"name": name, "demonym": name, "civilization_name": profile["realm"] + suffix, "city_name": profile["city"] + suffix, "traits": profile["traits"], "base_alignment": profile["alignment"]}

func execute_turn(deity: Dictionary, age: int) -> void:
	var id = deity.get("id", "")
	if executing or not id is String or not GameManager.is_deity_turn(id) or age != GameManager.current_age: return
	var actual = GameManager.get_deity_by_id(id)
	if actual.is_empty() or actual["is_player"]: return
	executing = true
	var plan = plan_action(actual, age)
	var succeeded = false
	match plan["action"]:
		"shape_land":
			var targets: Array[int] = [int(plan["target"])]
			var grid = get_parent().get_node("WorldGrid")
			succeeded = grid.shape_land(id, targets, plan["terrain"], "pinpoint")
			if succeeded:
				EventBus.chronicle_entry_logged.emit({"text": "%s shaped %s at cell #%d." % [actual["name"], grid.TERRAIN_TYPES[plan["terrain"]]["name"], plan["target"]], "deity_id": id, "action": "shape_land", "cost": RulesEngine.get_power_cost("shape_land", age), "age": age, "round": GameManager.current_round, "year": GameManager.current_year, "category": "creation"})
		"create_race":
			succeeded = not get_parent().get_node("CivilizationRegistry").found_race(plan["profile"], plan["target"], id).is_empty()
		"advance_civ":
			succeeded = get_parent().get_node("TechTree").research(plan["civ_id"], plan["category"], id)
	if not succeeded:
		EventBus.chronicle_entry_logged.emit({"text": actual["name"] + " conserved power. " + plan.get("reason", "The planned action was no longer valid."), "deity_id": id, "action": "pass", "cost": 0, "age": age, "round": GameManager.current_round, "year": GameManager.current_year, "category": "pantheon"})
	# Allow the next synchronous NPC; GameManager guards the outgoing handoff.
	executing = false
	GameManager.end_turn(id)
