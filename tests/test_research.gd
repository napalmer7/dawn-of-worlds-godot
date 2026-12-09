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
	for n in 6: await process_frame

func player_turn(age: int = 2, power: int = 100) -> void:
	var manager = root.get_node("GameManager")
	manager.current_age = age
	manager.is_game_active = true
	manager.turn_order.assign(["player_deity", "solaria", "ignis_khan", "zephyros", "gorgoroth", "elysia", "nyxathor"])
	manager.active_deity_index = 0
	manager.get_deity_by_id("player_deity")["power"] = power

func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://research_tests_" + str(Time.get_ticks_usec())
	root.get_node("SessionController").new_game()
	await settle()
	var tech = current_scene.get_node("TechTree")
	check(tech.has_method("research_error") and tech.has_method("get_effects"), "research exposes pure eligibility and shared effects")
	if failures == 0: await scenarios()
	check(completed, "all research scenarios completed")
	print("Research tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func scenarios() -> void:
	var Registry = load("res://scripts/simulation/civilization_registry.gd")
	var manager = root.get_node("GameManager")
	var registry = current_scene.get_node("CivilizationRegistry")
	var grid = current_scene.get_node("WorldGrid")
	var tech = current_scene.get_node("TechTree")
	var geo = current_scene.get_node("Geopolitics")
	player_turn()
	grid.cells[700]["terrain"] = "hills"
	grid.cells[700]["elevation"] = 0.4
	grid.cells[700]["fertility"] = 0.0
	var civ: Dictionary = registry.found_race({"name": "Seekers"}, 700)
	check(not civ.is_empty(), "research fixture founds a player realm")
	var city: Dictionary = registry.cities[0]
	var before = registry.capture_entities()
	var power = manager.get_deity_by_id("player_deity")["power"]
	check(tech.research_error(civ["id"], "agriculture", "player_deity").is_empty(), "owned inhabited realm is eligible")
	check(registry.capture_entities() == before and manager.get_deity_by_id("player_deity")["power"] == power, "eligibility checks are pure")
	for tier in range(1, 6):
		var tiers = {"martial": tier, "agriculture": tier, "philosophy": tier, "arcane": tier, "naval": tier}
		var effect: Dictionary = tech.get_effects(tiers)
		check(effect["atk"] == [0, 1, 2, 6, 10][tier - 1] and effect["def"] == [0, 2, 2, 2, 7][tier - 1], "combat effects match established tier %d" % tier)
		check(is_equal_approx(effect["growth_multiplier"], [1.0, 1.1, 1.2, 1.3, 1.5][tier - 1]) and effect["wealth_per_city"] == [0, 5, 15, 30, 60][tier - 1], "demographic and wealth tier %d effects" % tier)
		check(effect["range"] == [1, 2, 3, 4, 99][tier - 1], "logistics range tier %d" % tier)
	check(city.get("wealth", -1) == 0, "new capitals start with zero research wealth")
	civ["tech_tiers"]["agriculture"] = 2
	check(is_equal_approx(geo.growth_rate(grid.cells[700], registry.races[0], civ), 0.055), "agriculture uses shared growth multiplier")
	# Block expansion to measure existing-city income independently.
	for cell in grid.cells:
		if cell["index"] != 700:
			cell["terrain"] = "ocean"
			cell["elevation"] = -0.4
	for tier in range(2, 6):
		civ["tech_tiers"]["philosophy"] = tier
		manager.current_round += 1
		manager.active_deity_index = manager.turn_order.size()
		var old_wealth = int(city["wealth"])
		check(geo.simulate_round(manager.current_round, manager.current_age, manager.current_year), "income runs in completed round")
		check(city["wealth"] == old_wealth + [0, 5, 15, 30, 60][tier - 1], "knowledge income applies once at tier %d" % tier)
		check(not geo.simulate_round(manager.current_round, manager.current_age, manager.current_year) and city["wealth"] == old_wealth + [0, 5, 15, 30, 60][tier - 1], "repeat simulation cannot duplicate wealth")
	var saved_entities = registry.capture_entities()
	check(Registry.validate_entities(saved_entities, grid.cells, manager.turn_order), "wealth saves validate")
	for invalid in [-1, 1.5, 2147483648, "gold"]:
		var corrupt = saved_entities.duplicate(true)
		corrupt["cities"][0]["wealth"] = invalid
		check(not Registry.validate_entities(corrupt, grid.cells, manager.turn_order), "invalid city wealth rejected: " + str(invalid))
	var legacy = saved_entities.duplicate(true)
	legacy["cities"][0].erase("wealth")
	check(Registry.validate_entities(legacy, grid.cells, manager.turn_order), "earlier saves without wealth remain valid")
	registry.restore_entities(legacy)
	check(registry.cities[0]["wealth"] == 0, "legacy wealth normalizes to integer zero")
	registry.restore_entities(saved_entities)
	city = registry.cities[0]
	city["is_ruined"] = true
	manager.current_round += 1
	manager.active_deity_index = manager.turn_order.size()
	geo.simulate_round(manager.current_round, manager.current_age, manager.current_year)
	check(city["wealth"] == 110, "ruined cities earn no knowledge income")
	city["is_ruined"] = false
	city["population"] = 0
	grid.cells[700]["population"] = 0
	manager.current_round += 1
	geo.simulate_round(manager.current_round, manager.current_age, manager.current_year)
	check(city["wealth"] == 110, "empty cities earn no knowledge income")
	await economy_scenarios()
	await ui_scenarios()
	completed = true

func economy_scenarios() -> void:
	var session = root.get_node("SessionController")
	var manager = root.get_node("GameManager")
	session.new_game()
	await settle()
	player_turn(2)
	var registry = current_scene.get_node("CivilizationRegistry")
	var geo = current_scene.get_node("Geopolitics")
	var grid = current_scene.get_node("WorldGrid")
	for cell in grid.cells:
		cell["terrain"] = "ocean"
		cell["elevation"] = -0.4
	for index in [700, 701, 702, 703]:
		grid.cells[index]["terrain"] = "plains"
		grid.cells[index]["elevation"] = 0.4
	var civ: Dictionary = registry.found_race({"name": "Scribes"}, 700)
	civ["tech_tiers"]["philosophy"] = 2
	for index in [701, 702, 703]: grid.cells[index]["civ_id"] = civ["id"]
	manager.active_deity_index = manager.turn_order.size()
	geo.simulate_round(manager.current_round, manager.current_age, manager.current_year)
	check(registry.cities.size() == 2 and registry.cities[0]["wealth"] == 5 and registry.cities[1]["wealth"] == 0, "new town earns no income in founding round")
	manager.current_round += 1
	geo.simulate_round(manager.current_round, manager.current_age, manager.current_year)
	check(registry.cities[0]["wealth"] == 10 and registry.cities[1]["wealth"] == 5, "all existing inhabited towns earn next round")
	registry.cities[0]["wealth"] = 2147483646
	manager.current_round += 1
	geo.simulate_round(manager.current_round, manager.current_age, manager.current_year)
	check(registry.cities[0]["wealth"] == 2147483647, "wealth saturates at save-safe integer maximum")
	manager.active_deity_index = 0
	manager.current_round += 1
	check(session.save_current_game(), "earned city wealth saves")
	var save_id = session.current_save_id
	var town_wealth = registry.cities[1]["wealth"]
	check(session.load_game(save_id), "earned wealth world reloads")
	await settle()
	registry = current_scene.get_node("CivilizationRegistry")
	check(registry.cities[0]["wealth"] is int and registry.cities[0]["wealth"] == 2147483647 and registry.cities[1]["wealth"] == town_wealth, "nonzero wealth restores as integers without new income")
	check(session.return_to_menu(), "wealth world returns to menu")
	await settle()
	check(session.continue_game(), "Continue resumes wealth world")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").cities[1]["wealth"] == town_wealth, "Continue awards no duplicate knowledge income")

func ui_scenarios() -> void:
	var session = root.get_node("SessionController")
	var manager = root.get_node("GameManager")
	session.new_game()
	await settle()
	var hud = current_scene.get_node("HUD")
	var screen = hud.research_dialog
	var registry = current_scene.get_node("CivilizationRegistry")
	var grid = current_scene.get_node("WorldGrid")
	var tech = current_scene.get_node("TechTree")
	var history = current_scene.get_node("Chronicler")
	player_turn(1)
	hud.research_button.pressed.emit()
	await settle()
	check(screen.visible and screen.purchase_button.disabled and screen.purchase_button.tooltip_text.contains("Age 2"), "Age 1 tree explains research lock")
	check(screen.realm_picker.item_count == 0, "empty world has no research targets")
	screen.hide()
	await settle()
	player_turn(2,200)
	for index in [700,701,702]:
		grid.cells[index].terrain = "plains"
		grid.cells[index].elevation = 0.4
	var first = registry.found_race({"name":"Readers"},700)
	var second = registry.found_race({"name":"Sailors","civilization_name":"W".repeat(64)},701)
	manager.active_deity_index = 1
	manager.get_deity_by_id("solaria").power = 20
	var foreign = registry.found_race({"name":"Sunfolk"},702,"solaria")
	player_turn(2,200)
	var power = manager.get_deity_by_id("player_deity").power
	grid.selected_indices.assign([700,701])
	grid.ripple_scope = "regional"
	hud.research_button.pressed.emit()
	await settle()
	check(screen.realm_picker.item_count == 2 and screen.selected_civ_id == first.id, "selector defaults to first owned realm and excludes foreign realms")
	check(screen.branch_buttons.size() == 5 and screen.node_buttons.size() == 13, "main research screen opens branching paths")
	check(manager.get_deity_by_id("player_deity").power == power, "browsing costs no power")
	screen.branch_buttons.agriculture.pressed.emit()
	screen._select_node("seed_keeping")
	check(screen.category == "agriculture" and "1.10" in screen.info_label.text, "foodways node shows actual growth benefit")
	check("Current forecast +" in screen.info_label.text and not "Choose this path" in screen.info_label.text, "single-chain natural study shows its automatic forecast without unavailable path controls")
	screen.purchase_button.pressed.emit()
	await settle()
	check(first.tech_tiers.agriculture == 2 and second.tech_tiers.agriculture == 1, "node researches selected realm only")
	check(manager.get_deity_by_id("player_deity").power == power-6, "Age 2 node charges six power")
	check(screen.visible and screen.selected_civ_id == first.id and screen.category == "agriculture", "purchase preserves context")
	check(screen.purchase_button.disabled and "Already researched" in screen.info_label.text, "purchased node remains selected and cannot double charge")
	screen._select_node("crop_rotation")
	check(not screen.purchase_button.disabled, "following discovery becomes available")
	check(history.history_log[-1].cost == 6 and history.history_log[-1].action == "advance_civ", "purchase records canonical history")
	check(grid.selected_indices == [700,701] and grid.ripple_scope == "regional", "research preserves map scope")
	var count = history.history_log.size()
	check(not tech.research_node("agriculture",first.id,"seed_keeping"), "stale node rejected")
	check(not tech.research_node("agriculture",first.id,"living_granaries"), "skipped node rejected")
	check(not tech.research_node("martial",foreign.id,"bronze"), "foreign node rejected")
	check(manager.get_deity_by_id("player_deity").power == power-6 and history.history_log.size() == count, "rejected nodes spend nothing")
	screen.realm_picker.select(1)
	screen.realm_picker.item_selected.emit(1)
	screen._select_branch("naval")
	screen._select_node("coastal_sailing")
	screen.purchase_button.pressed.emit()
	await settle()
	check(second.tech_tiers.naval == 2 and first.tech_tiers.naval == 1, "realm switch targets correct civilization")
	screen._select_node("navigation")
	manager.get_deity_by_id("player_deity").power = 5
	root.get_node("EventBus").deity_power_changed.emit("player_deity",5,0)
	await settle()
	check(screen.purchase_button.disabled and "6 power" in screen.purchase_button.tooltip_text, "affordability updates with explanation")
	player_turn(3,100)
	screen.refresh_state()
	check("4 Power" in screen.purchase_button.text, "Age 3 displays actual cost")
	screen.purchase_button.pressed.emit()
	check(second.tech_tiers.naval == 3 and manager.get_deity_by_id("player_deity").power == 96, "Age 3 charges four")
	screen._select_node("ocean_voyaging")
	manager.active_deity_index = 1
	root.get_node("EventBus").deity_turn_started.emit("solaria")
	await settle()
	check(screen.purchase_button.disabled and "turn" in screen.purchase_button.tooltip_text, "research locks outside own turn")
	player_turn(3,200)
	screen.refresh_state()
	for branch in tech.CATEGORIES:
		screen._select_branch(branch)
		while int(second.tech_tiers[branch]) < 5:
			var next = screen.W.next_node(second,screen.primary_path)
			var before = manager.get_deity_by_id("player_deity").power
			var depth = int(second.tech_tiers[branch])+1
			screen._select_node(next)
			screen.purchase_button.pressed.emit()
			await settle()
			check(second.tech_tiers[branch] == depth and manager.get_deity_by_id("player_deity").power == before-4, "primary path discovery purchased for "+branch)
			if second.tech_tiers[branch] != depth: return
		check(screen.purchase_button.disabled and "Already researched" in screen.info_label.text, "completed primary path has no duplicate purchase")
	screen.hide()
	for dimensions in [Vector2i(1280,720),Vector2i(800,480)]:
		root.size = dimensions
		await settle()
		screen.open_for_civilization(second.id)
		await settle()
		check(screen.size.x <= dimensions.x-20 and screen.size.y <= dimensions.y-20, "unified popup fits "+str(dimensions))
		check(screen.close_button.get_global_rect().end.y <= screen.size.y, "Close remains outside scroll content")
		screen.close_button.grab_focus()
		check(screen.close_button.has_focus(), "keyboard reaches Close")
		screen.hide()
	root.size = Vector2i(1280,720)
	hud.powers_panel.category_buttons.Races.pressed.emit()
	hud.powers_panel.research_button.pressed.emit()
	check(screen.visible, "Races powers opens unified trees")
	screen.hide()
	check(session.save_current_game(), "researched world saves")
	var save_id = session.current_save_id
	var expected = second.tech_tiers.duplicate(true)
	var expected_power = manager.get_deity_by_id("player_deity").power
	check(session.load_game(save_id), "tree world reloads")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").civilizations[1].tech_tiers == expected and manager.get_deity_by_id("player_deity").power == expected_power, "reload preserves research and power without replay")
	check(session.return_to_menu(), "tree world returns to menu")
	await settle()
	check(session.continue_game(), "Continue resumes tree world")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").civilizations[1].tech_tiers == expected, "Continue retains discoveries")
