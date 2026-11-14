extends SceneTree

var checks = 0
var failures = 0
var completed = false
const NPCS = ["solaria", "ignis_khan", "zephyros", "gorgoroth", "elysia", "nyxathor"]

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)

func _initialize() -> void:
	call_deferred("run_tests")

func settle() -> void:
	for n in range(5): await process_frame

func prepare_turn(id: String, age: int, power: int) -> void:
	var manager = root.get_node("GameManager")
	manager.current_age = age
	manager.turn_order.assign([id, "player_deity"])
	for other in NPCS:
		if other != id: manager.turn_order.append(other)
	manager.active_deity_index = 0
	manager.is_game_active = true
	manager.get_deity_by_id(id)["power"] = power

func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://npc_tests_" + str(Time.get_ticks_usec())
	root.get_node("SessionController").new_game()
	await settle()
	var ai = current_scene.get_node("NpcDeityAI")
	check(ai.has_method("plan_action"), "NPC strategy plans validated world actions")
	if failures:
		quit(1)
		return
	await scenarios()
	check(completed, "all NPC scenarios completed")
	print("NPC tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func scenarios() -> void:
	var manager = root.get_node("GameManager")
	var session = root.get_node("SessionController")
	var ai = current_scene.get_node("NpcDeityAI")
	var grid = current_scene.get_node("WorldGrid")
	var registry = current_scene.get_node("CivilizationRegistry")
	var tech = current_scene.get_node("TechTree")
	grid.selected_indices.assign([700, 701])
	grid.ripple_scope = "regional"
	for id in NPCS:
		prepare_turn(id, 1, 12)
		var before = grid.cells.duplicate(true)
		var plan = ai.plan_action(manager.get_deity_by_id(id), 1)
		check(grid.cells == before and manager.get_deity_by_id(id)["power"] == 12, "planning has no effects: " + id)
		ai.execute_turn(manager.get_deity_by_id(id), 1)
		var changed = 0
		for index in grid.cells.size():
			if grid.cells[index] != before[index]: changed += 1
		check(changed == 1, "NPC actually shapes one cell: " + id)
		check(manager.get_deity_by_id(id)["power"] == 7, "terrain costs exactly five in Age 1: " + id)
		check(manager.is_deity_turn("player_deity"), "NPC hands off exactly once: " + id)
		check(grid.selected_indices == [700, 701] and grid.ripple_scope == "regional", "NPC preserves player selection and scope")
		var log = current_scene.get_node("Chronicler").history_log.back()
		check(log.get("deity_id") == id and log.get("cost") == 5, "history records a real paid NPC effect")
	prepare_turn("solaria", 1, 4)
	var before = grid.cells.duplicate(true)
	ai.execute_turn(manager.get_deity_by_id("solaria"), 1)
	check(grid.cells == before and manager.get_deity_by_id("solaria")["power"] == 4 and manager.is_deity_turn("player_deity"), "poor NPC conserves power and completes its turn")
	var round_before = manager.current_round
	ai.execute_turn(manager.get_deity_by_id("solaria"), 1)
	check(manager.current_round == round_before and manager.is_deity_turn("player_deity"), "wrong-turn repeated call cannot advance player")
	for id in NPCS:
		prepare_turn(id, 2, 20)
		ai.execute_turn(manager.get_deity_by_id(id), 2)
		check(registry.civilizations.size() == NPCS.find(id) + 1, "NPC founds a real realm: " + id)
		check(registry.civilizations.back()["creator_deity_id"] == id and registry.races.back()["creator_deity_id"] == id, "realm and race retain NPC ownership")
		check(manager.get_deity_by_id(id)["power"] == 14, "NPC founding charges exactly six")
	var solar_realm: Dictionary = registry.civilizations[0]
	prepare_turn("solaria", 2, 20)
	ai.execute_turn(manager.get_deity_by_id("solaria"), 2)
	check(solar_realm["tech_tiers"]["agriculture"] == 2 and manager.get_deity_by_id("solaria")["power"] == 14, "NPC research advances real agriculture for six power")
	check(is_equal_approx(current_scene.get_node("Geopolitics").growth_rate({"terrain": "hills", "fertility": 0.0}, registry.races[0], solar_realm), 0.055), "researched agriculture affects the actual population growth rate")
	check(registry.civilizations.size() == 6, "established NPC does not create unlimited races")
	prepare_turn("elysia", 2, 20)
	var elysian_realm: Dictionary = registry.civilizations[4]
	var nested_research: Array[int] = [0]
	var research_listener = func(id, _new_power, _delta):
		if id == "elysia" and nested_research[0] == 0:
			nested_research[0] = 1
			tech.research(elysian_realm["id"], "agriculture", "elysia")
	root.get_node("EventBus").deity_power_changed.connect(research_listener)
	tech.research(elysian_realm["id"], "agriculture", "elysia")
	root.get_node("EventBus").deity_power_changed.disconnect(research_listener)
	check(nested_research[0] == 1 and manager.get_deity_by_id("elysia")["power"] == 14 and elysian_realm["tech_tiers"]["agriculture"] == 2, "research transaction cannot charge twice through a signal callback")
	prepare_turn("solaria", 1, 20)
	check(not tech.research(solar_realm["id"], "agriculture", "solaria") and manager.get_deity_by_id("solaria")["power"] == 20, "research is locked in Age 1")
	prepare_turn("solaria", 2, 5)
	check(not tech.research(solar_realm["id"], "agriculture", "solaria") and solar_realm["tech_tiers"]["agriculture"] == 2, "unaffordable research has no effect")
	prepare_turn("solaria", 3, 12)
	check(tech.research(solar_realm["id"], "agriculture", "solaria"), "shared research service accepts own realm")
	check(solar_realm["tech_tiers"]["agriculture"] == 3 and manager.get_deity_by_id("solaria")["power"] == 8, "Age 3 research charges four and one tier")
	check(not tech.research(registry.civilizations[1]["id"], "martial", "solaria"), "cannot research another deity's realm")
	check(manager.get_deity_by_id("solaria")["power"] == 8, "rejected research never charges")
	check(not tech.research(solar_realm["id"], "unknown", "solaria"), "invalid research category rejected")
	check(not tech.research("missing", "martial", "solaria"), "unknown research target rejected")
	for category in tech.CATEGORIES: solar_realm["tech_tiers"][category] = 5
	check(not tech.research(solar_realm["id"], "agriculture", "solaria"), "research cap cannot be exceeded")
	manager.end_turn("solaria")
	check(session.save_current_game(), "NPC world is saveable")
	var saved_id = session.current_save_id
	var entities = registry.capture_entities()
	var history = current_scene.get_node("Chronicler").history_log.duplicate(true)
	var power = manager.get_deity_by_id("solaria")["power"]
	check(session.load_game(saved_id), "NPC world loads")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities and history_equal(current_scene.get_node("Chronicler").history_log, history), "load does not replay NPC turns or lose research")
	check(manager.get_deity_by_id("solaria")["power"] == power, "load does not spend or roll NPC power")
	ai = current_scene.get_node("NpcDeityAI")
	grid = current_scene.get_node("WorldGrid")
	registry = current_scene.get_node("CivilizationRegistry")
	tech = current_scene.get_node("TechTree")
	prepare_turn("solaria", 3, 20)
	check(ai.plan_action(manager.get_deity_by_id("solaria"), 3)["action"] == "shape_land", "maxed research falls back to a real terrain action")
	var reentries: Array[int] = [0]
	var listener = func(id, _new_power, _delta):
		if id == "solaria" and reentries[0] == 0:
			reentries[0] += 1
			ai.execute_turn(manager.get_deity_by_id(id), 3)
	root.get_node("EventBus").deity_power_changed.connect(listener)
	ai.execute_turn(manager.get_deity_by_id("solaria"), 3)
	root.get_node("EventBus").deity_power_changed.disconnect(listener)
	check(reentries[0] == 1 and manager.get_deity_by_id("solaria")["power"] == 12 and manager.is_deity_turn("player_deity"), "reentrant execution spends once and hands off once")
	prepare_turn("solaria", 3, 20)
	var handoff_round = manager.current_round
	var handoff_attempts: Array[int] = [0]
	var handoff_listener = func(id):
		if id == "solaria" and handoff_attempts[0] == 0:
			handoff_attempts[0] = 1
			ai.execute_turn(manager.get_deity_by_id(id), 3)
	root.get_node("EventBus").deity_turn_ended.connect(handoff_listener)
	ai.execute_turn(manager.get_deity_by_id("solaria"), 3)
	root.get_node("EventBus").deity_turn_ended.disconnect(handoff_listener)
	check(handoff_attempts[0] == 1 and manager.current_round == handoff_round and manager.get_deity_by_id("solaria")["power"] == 12 and manager.is_deity_turn("player_deity"), "handoff callbacks cannot replay NPC actions or skip the player")
	prepare_turn("solaria", 3, 3)
	before = grid.cells.duplicate(true)
	ai.execute_turn(manager.get_deity_by_id("solaria"), 3)
	check(grid.cells == before and manager.get_deity_by_id("solaria")["power"] == 3, "fully researched poor NPC conserves power")
	# A valid world where every cell is already owned has no shaping target.
	for cell in grid.cells:
		if cell.get("civ_id", "").is_empty():
			cell["civ_id"] = registry.civilizations[0]["id"]
			cell["terrain"] = "plains"
			cell["elevation"] = 0.2
	prepare_turn("solaria", 3, 100)
	before = grid.cells.duplicate(true)
	ai.execute_turn(manager.get_deity_by_id("solaria"), 3)
	check(grid.cells == before and manager.get_deity_by_id("solaria")["power"] == 100 and manager.is_deity_turn("player_deity"), "blocked NPC does not overwrite claimed land or stall")
	prepare_turn("solaria", 3, 12)
	var owned_target: Array[int] = [int(registry.cities[0]["cell_index"])]
	check(not grid.shape_land("solaria", owned_target, "forest", "pinpoint"), "shared NPC shaping also rejects claimed land")
	check(manager.get_deity_by_id("solaria")["power"] == 12, "rejected shared shaping never charges")
	var invalid_target: Array[int] = [-1]
	check(not grid.shape_land("solaria", invalid_target, "forest", "pinpoint"), "invalid explicit shaping target rejected")
	check(not grid.shape_land("solaria", owned_target, "forest", "invalid"), "invalid explicit scope rejected")
	session.new_game()
	await settle()
	ai = current_scene.get_node("NpcDeityAI")
	grid = current_scene.get_node("WorldGrid")
	registry = current_scene.get_node("CivilizationRegistry")
	for cell in grid.cells:
		cell["terrain"] = "deep_ocean"
		cell["elevation"] = -0.75
	prepare_turn("nyxathor", 2, 20)
	ai.execute_turn(manager.get_deity_by_id("nyxathor"), 2)
	check(registry.civilizations.is_empty() and manager.get_deity_by_id("nyxathor")["power"] == 14, "no-land NPC first raises a valid founding site for one paid action")
	manager.current_round += 1
	prepare_turn("nyxathor", 2, 20)
	ai.execute_turn(manager.get_deity_by_id("nyxathor"), 2)
	check(registry.civilizations.size() == 1 and registry.civilizations[0]["creator_deity_id"] == "nyxathor", "NPC founds a realm on a later turn after preparing land")
	# Run the real pantheon, without manual turn fixtures, through the ages.
	session.new_game()
	await settle()
	for round_index in range(11):
		manager.end_turn("player_deity")
		await settle()
	registry = current_scene.get_node("CivilizationRegistry")
	check(manager.current_round == 12 and manager.current_age == 3 and manager.is_deity_turn("player_deity"), "real pantheon turns advance through all ages without stalling")
	var owners: Dictionary = {}
	for civ in registry.civilizations: owners[civ["creator_deity_id"]] = true
	check(owners.size() == 6 and registry.races.size() == 6, "normal play produces six distinct NPC-owned realms")
	var researched = 0
	for civ in registry.civilizations:
		for category in civ["tech_tiers"]:
			if civ["tech_tiers"][category] > 1: researched += 1
	check(researched >= 6, "normal NPC research develops the living realms")
	check(session.return_to_menu(), "developed NPC world saves and returns to menu")
	await settle()
	check(session.continue_game(), "Continue opens developed NPC world")
	await settle()
	check(manager.current_round == 12 and current_scene.get_node("CivilizationRegistry").civilizations.size() == 6, "Continue does not execute another council round")
	completed = true

func history_equal(actual: Array, expected: Array) -> bool:
	# JSON restores numeric metadata as floats; compare their values, not
	# Dictionary's strict nested Variant storage types.
	if actual.size() != expected.size(): return false
	for index in actual.size():
		if actual[index].size() != expected[index].size(): return false
		for key in expected[index]:
			if not actual[index].has(key) or actual[index][key] != expected[index][key]: return false
	return true
