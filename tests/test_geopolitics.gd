extends SceneTree

var checks = 0
var failures = 0
var completed = false

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)

func _initialize() -> void:
	call_deferred("run_tests")

func settle() -> void:
	for n in range(5): await process_frame

func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://growth_tests_" + str(Time.get_ticks_usec())
	root.get_node("SessionController").new_game()
	await settle()
	check(current_scene.has_node("Geopolitics"), "round demographics service exists")
	if failures:
		quit(1)
		return
	current_scene.get_node("NpcDeityAI").set_script(load("res://tests/helpers/passive_deity_ai.gd"))
	await scenarios()
	check(completed, "all growth scenarios completed")
	print("Geopolitics tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func scenarios() -> void:
	var manager = root.get_node("GameManager")
	var session = root.get_node("SessionController")
	var saves = root.get_node("SaveManager")
	var registry = current_scene.get_node("CivilizationRegistry")
	var grid = current_scene.get_node("WorldGrid")
	var geo = current_scene.get_node("Geopolitics")
	manager.current_age = 2
	manager.current_round = 6
	manager.age_round = 1
	manager.current_year = 3000
	manager.get_deity_by_id("player_deity")["power"] = 30
	# A four-cell land corridor makes claim order and migration hand-checkable.
	for cell in grid.cells:
		cell["terrain"] = "deep_ocean"
		cell["elevation"] = -0.75
		cell["resource_type"] = ""
		cell["fertility"] = 0.0
	for index in [700, 701, 702, 703]:
		grid.cells[index]["terrain"] = "hills"
		grid.cells[index]["elevation"] = 0.4
	check(not registry.found_race({"name": "Aelori"}, 700).is_empty(), "growth fixture founded")
	var capital_id = registry.cities[0]["id"]
	check(registry.cities[0]["population"] == 500, "founding does not immediately grow")
	check(geo.adjacent_indices(48).has(95), "neighbors wrap longitude")
	check(not geo.adjacent_indices(0).has(1104), "neighbors do not wrap poles")
	manager.end_turn("player_deity")
	await settle()
	check(registry.cities[0]["population"] == 525 and grid.cells[700]["population"] == 525, "first complete round adds exactly five percent on zero-fertility hills")
	check(grid.cells[701].get("civ_id", "") == registry.civilizations[0]["id"], "realm claims adjacent land")
	check(registry.cities.size() == 1, "a small frontier does not immediately found towns")
	var checkpoint = session.capture_state()
	var before_year = manager.current_year
	manager.conclude_round()
	check(manager.current_year == before_year, "incomplete round cannot be concluded twice")
	geo.simulate_round(6, 2, manager.current_year)
	check(registry.cities[0]["population"] == 525, "simulation watermark rejects repeated completed round")
	check(session.save_current_game(), "grown realm saves")
	var save_id = session.current_save_id
	check(session.load_game(save_id), "grown realm reloads")
	await settle()
	current_scene.get_node("NpcDeityAI").set_script(load("res://tests/helpers/passive_deity_ai.gd"))
	registry = current_scene.get_node("CivilizationRegistry")
	grid = current_scene.get_node("WorldGrid")
	geo = current_scene.get_node("Geopolitics")
	check(registry.cities[0]["population"] == 525 and registry.last_simulated_round == 6, "load preserves population and simulation watermark")
	manager.end_turn("player_deity")
	await settle()
	check(registry.cities[0]["population"] == 551 and grid.cells[702].get("civ_id", "") == registry.civilizations[0]["id"], "second complete round grows once and expands one more cell")
	manager.end_turn("player_deity")
	await settle()
	check(registry.cities.size() == 2, "four connected territory cells support a new settlement")
	if registry.cities.size() < 2: return
	check(registry.cities[0]["population"] == 398 and registry.cities[1]["population"] == 180, "180 colonists migrate from 578 population without creating extra people")
	check(registry.civilizations[0]["capital_city_id"] == capital_id, "new town preserves the founding capital")
	check(registry.cities[1]["cell_index"] == 701 and grid.cells[701]["population"] == 180, "town uses a connected owned site with synchronized population")
	check(registry.cities[1]["founded_year"] == 3300, "new town uses completion year")
	manager.end_turn("player_deity")
	await settle()
	check(registry.cities[0]["population"] == 417 and registry.cities[1]["population"] == 189, "new town begins growing on the following round")
	check(registry.cities.size() == 2, "blocked frontier does not duplicate towns")
	var hud = current_scene.get_node("HUD")
	hud._show_civilizations()
	hud.entity_browser._select_entity(registry.civilizations[0].id)
	hud.entity_browser._show_details()
	check(hud.entity_browser.summary_text.contains("606") and hud.entity_browser.details_text.contains(registry.cities[1]["name"]), "inspector includes realm total and new settlement")
	hud.entity_browser.hide()
	check(session.save_current_game(), "expanded realm saves")
	var expanded = registry.capture_entities()
	check(session.return_to_menu(), "expanded realm can return to menu")
	await settle()
	check(session.continue_game(), "Continue opens expanded realm")
	await settle()
	current_scene.get_node("NpcDeityAI").set_script(load("res://tests/helpers/passive_deity_ai.gd"))
	registry = current_scene.get_node("CivilizationRegistry")
	grid = current_scene.get_node("WorldGrid")
	check(registry.capture_entities() == expanded, "Continue restores towns and growth without ticking")
	var bad = session.capture_state()
	bad["entities"]["last_simulated_round"] = manager.current_round + 1
	check(not saves.save_world_state(bad), "future simulation watermark rejected")
	bad = session.capture_state()
	bad["entities"]["races"][0]["procreation_rate"] = "invalid"
	check(not saves.save_world_state(bad), "invalid growth multiplier rejected")
	grid.selected_indices.assign([702])
	grid.ripple_scope = "pinpoint"
	manager.get_deity_by_id("player_deity")["power"] = 12
	check(grid.invoke_divine_power("sink_ocean", 5), "uninhabited frontier can be submerged")
	check(grid.cells[702].get("civ_id", "").is_empty(), "submergence clears an uninhabited claim")
	manager.end_turn("player_deity")
	await settle()
	check(manager.current_age == 3 and manager.current_year == 3500 and registry.last_simulated_round == 10, "age transition completes one final Age 2 simulation")
	check(registry.cities[0]["population"] == 437 and registry.cities[1]["population"] == 198, "epoch transition does not double-grow cities")
	var old_save = session.capture_state()
	old_save["id"] = "legacy_population"
	old_save["entities"].erase("last_simulated_round")
	for city in old_save["entities"]["cities"]: city.erase("last_growth")
	for cell in old_save["world"]["cells"]: cell.erase("fertility")
	check(saves.save_world_state(old_save) and session.load_game("legacy_population"), "older version-2 populated save without simulation fields remains loadable")
	await settle()
	current_scene.get_node("NpcDeityAI").set_script(load("res://tests/helpers/passive_deity_ai.gd"))
	registry = current_scene.get_node("CivilizationRegistry")
	check(registry.cities[0]["population"] == 437 and registry.cities[1]["population"] == 198 and registry.last_simulated_round == 0, "old save is not retrospectively simulated on load")
	manager.end_turn("player_deity")
	await settle()
	check(registry.cities[0]["population"] == 471 and registry.cities[1]["population"] == 213 and registry.last_simulated_round == 11, "old save uses fertility fallback and simulates only the next complete round")
	await edge_scenarios()
	completed = true

func fixture(land: Array) -> Dictionary:
	root.get_node("SessionController").new_game()
	await settle()
	current_scene.get_node("NpcDeityAI").set_script(load("res://tests/helpers/passive_deity_ai.gd"))
	var manager = root.get_node("GameManager")
	manager.current_age = 2
	manager.current_round = 6
	manager.age_round = 1
	manager.current_year = 3000
	manager.get_deity_by_id("player_deity")["power"] = 100
	var grid = current_scene.get_node("WorldGrid")
	for cell in grid.cells:
		cell["terrain"] = "deep_ocean"
		cell["elevation"] = -0.75
		cell["fertility"] = 0.0
		cell["resource_type"] = ""
	for index in land:
		grid.cells[index]["terrain"] = "hills"
		grid.cells[index]["elevation"] = 0.4
	return {"registry": current_scene.get_node("CivilizationRegistry"), "grid": grid, "geo": current_scene.get_node("Geopolitics"), "manager": manager}

func edge_scenarios() -> void:
	var f = await fixture([700, 701])
	f.registry.found_race({"name": "Growers"}, 700)
	f.grid.cells[700]["terrain"] = "plains"
	f.grid.cells[700]["fertility"] = 1.0
	f.registry.civilizations[0]["tech_tiers"]["agriculture"] = 2
	f.manager.end_turn("player_deity")
	await settle()
	check(f.registry.cities[0]["population"] == 588, "fertility, terrain and agriculture scale the growth rate")
	check(f.geo.fertility({"terrain": "forest"}) == 0.55, "old maps use documented terrain fertility defaults")
	var before = f.registry.capture_entities()
	f.geo.simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	check(f.registry.capture_entities() == before, "simulation cannot tick during an unfinished player turn")
	f = await fixture([700, 701, 702])
	f.registry.found_race({"name": "West"}, 700)
	f.registry.found_race({"name": "East"}, 702)
	var west = f.registry.civilizations[0]["id"]
	var east = f.registry.civilizations[1]["id"]
	f.manager.end_turn("player_deity")
	await settle()
	check(f.grid.cells[701]["civ_id"] == west, "first contested round awards the free site once")
	check(f.grid.cells[700]["civ_id"] == west and f.grid.cells[702]["civ_id"] == east, "rival cities are never overwritten")
	f.grid.cells[701]["civ_id"] = ""
	f.manager.end_turn("player_deity")
	await settle()
	check(f.grid.cells[701]["civ_id"] == east, "contested frontier priority rotates each round")
	f = await fixture([48, 95])
	f.registry.found_race({"name": "Seamfolk"}, 48)
	f.manager.end_turn("player_deity")
	await settle()
	check(f.grid.cells[95].get("civ_id", "") == f.registry.civilizations[0]["id"], "real frontier expansion crosses the longitude seam")
	f = await fixture([700, 703, 704])
	f.registry.found_race({"name": "Islanders"}, 700)
	f.grid.cells[703]["civ_id"] = f.registry.civilizations[0]["id"]
	f.manager.end_turn("player_deity")
	await settle()
	check(f.grid.cells[704].get("civ_id", "").is_empty(), "disconnected claims cannot seed new expansion across water")
	f = await fixture([700, 701, 702, 703])
	f.registry.found_race({"name": "Founders", "civilization_name": "A".repeat(64)}, 700)
	# The saved-entity contract permits a 100-character realm identifier.
	f.registry.civilizations[0]["id"] = "c".repeat(100)
	f.registry.cities[0]["civ_id"] = f.registry.civilizations[0]["id"]
	f.grid.cells[700]["civ_id"] = f.registry.civilizations[0]["id"]
	for round_index in range(3):
		f.manager.end_turn("player_deity")
		await settle()
	check(f.registry.cities.size() == 2 and f.registry.cities[1]["name"].length() <= 64 and f.registry.cities[1]["id"].length() <= 100, "generated town names and IDs fit the save contract")
	check(root.get_node("SessionController").save_current_game(), "long-name realm expansion remains saveable")
	f = await fixture([700, 710, 711, 712, 713, 714, 715, 716])
	f.registry.found_race({"name": "Splitrealm"}, 700)
	var isolated_town: Dictionary = f.registry.cities[0].duplicate(true)
	isolated_town.merge({"id": "city_isolated", "name": "Island Town", "cell_index": 710, "population": 180}, true)
	f.registry.cities.append(isolated_town)
	for index in [710, 711, 712, 713, 714, 715]: f.grid.cells[index]["civ_id"] = f.registry.civilizations[0]["id"]
	f.grid.cells[710].merge({"city_id": isolated_town["id"], "city_name": isolated_town["name"], "population": 180}, true)
	f.grid.cells[716]["resource_type"] = "ore_gold"
	f.manager.end_turn("player_deity")
	await settle()
	check(f.registry.cities.size() == 2 and f.registry.cities[0]["population"] == 525, "an isolated town cannot import settlers across water from its capital")
	check(f.grid.cells[716].get("civ_id", "") == f.registry.civilizations[0]["id"], "inhabited island may expand locally without sea migration")
	f = await fixture([700])
	f.registry.found_race({"name": "Immortals"}, 700)
	f.registry.cities[0]["population"] = 2147483647
	f.grid.cells[700]["population"] = 2147483647
	f.registry.races[0]["procreation_rate"] = 5.0
	f.manager.end_turn("player_deity")
	await settle()
	check(f.registry.cities[0]["population"] == 2147483647 and root.get_node("SessionController").save_current_game(), "population saturates at the save limit without overflow")
	for state in ["empty", "ruined", "infertile"]:
		f = await fixture([700, 701])
		f.registry.found_race({"name": "Resting"}, 700)
		if state == "empty":
			f.registry.cities[0]["population"] = 0
			f.grid.cells[700]["population"] = 0
		elif state == "ruined": f.registry.cities[0]["is_ruined"] = true
		else: f.registry.races[0]["procreation_rate"] = 0.0
		var initial_population = f.registry.cities[0]["population"]
		f.manager.end_turn("player_deity")
		await settle()
		check(f.registry.cities[0]["population"] == initial_population, state + " population does not grow")
		check(f.grid.cells[701].get("civ_id", "").is_empty(), state + " civilization does not expand")
