extends SceneTree
var checks = 0
var failures = 0
var completed = false

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: " + message)

func _initialize() -> void:
	call_deferred("run_tests")

func settle() -> void:
	for frame in 6: await process_frame

func turn(actor: String = "player_deity", power: int = 100) -> void:
	var manager = root.get_node("GameManager")
	manager.is_game_active = true
	manager.active_deity_index = manager.turn_order.find(actor)
	manager.get_deity_by_id(actor)["power"] = power

func fixture() -> Dictionary:
	root.get_node("SessionController").new_game()
	await settle()
	current_scene.get_node("NpcDeityAI").set_script(load("res://tests/helpers/passive_deity_ai.gd"))
	var manager = root.get_node("GameManager")
	manager.current_age = 2
	manager.current_round = 6
	manager.age_round = 1
	manager.current_year = 3000
	manager.turn_order.assign(["player_deity", "solaria", "ignis_khan", "zephyros", "gorgoroth", "elysia", "nyxathor"])
	turn()
	var grid = current_scene.get_node("WorldGrid")
	for cell in grid.cells:
		cell["terrain"] = "deep_ocean"
		cell["elevation"] = -0.75
	return {"manager": manager, "grid": grid, "registry": current_scene.get_node("CivilizationRegistry"), "military": current_scene.get_node_or_null("ArmySystem"), "combat": current_scene.get_node("CombatEngine")}

func land(f: Dictionary, indices: Array) -> void:
	for index in indices:
		f.grid.cells[index]["terrain"] = "plains"
		f.grid.cells[index]["elevation"] = 0.4

func realm(f: Dictionary, index: int, name: String, actor: String = "player_deity") -> Dictionary:
	land(f, [index])
	turn(actor)
	return f.registry.found_race({"name": name}, index, actor)

func simulate(f: Dictionary) -> bool:
	f.manager.active_deity_index = f.manager.turn_order.size()
	return f.military.simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)

func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://army_tests_" + str(Time.get_ticks_usec())
	var f = await fixture()
	check(f.military != null, "game owns an authoritative army service")
	if f.military != null:
		await command_scenarios(f)
		await battle_scenarios()
		await combat_edges()
		await route_edges()
		await review_regressions()
		await ui_scenarios()
		completed = true
	check(completed, "all army scenarios completed")
	print("Army tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func command_scenarios(f: Dictionary) -> void:
	var civ = realm(f, 700, "Wardens")
	var city: Dictionary = f.registry.cities[0]
	turn()
	var before = f.registry.capture_entities()
	check(f.military.muster_error(city.id, "player_deity").is_empty() and f.registry.capture_entities() == before, "muster preview is pure")
	f.manager.current_age = 1
	check(f.military.muster(city.id).is_empty(), "Age 1 cannot muster")
	f.manager.current_age = 2
	turn("player_deity", 3)
	check(f.military.muster(city.id).is_empty(), "unaffordable muster rejected")
	turn()
	check(f.military.muster("missing").is_empty(), "invalid city rejected")
	turn("solaria")
	check(f.military.muster(city.id, "solaria").is_empty(), "foreign city rejected")
	turn()
	var attempts = [0]
	var nested = func(_id, _power, _delta):
		attempts[0] += 1
		f.military.muster(city.id)
	root.get_node("EventBus").deity_power_changed.connect(nested, CONNECT_ONE_SHOT)
	var army: Dictionary = f.military.muster(city.id)
	check(attempts[0] == 1 and f.registry.armies.size() == 1 and f.manager.get_deity_by_id("player_deity").power == 96, "muster charges exactly four and blocks callback replay")
	check(army.civ_id == civ.id and army.origin_city_id == city.id and army.cell_index == 700 and army.target_index == -1, "army links its owner, origin and location")
	var water_targets: Array[int] = [700]
	check(not f.grid.shape_land("player_deity", water_targets, "sink_ocean", "pinpoint"), "water shaping protects occupied cities")
	army.cell_index = 699
	land(f, [699])
	water_targets.assign([699])
	check(not f.grid.shape_land("player_deity", water_targets, "sink_ocean", "pinpoint"), "water shaping cannot strand an army on empty land")
	army.cell_index = 700
	check(f.military.muster(city.id).is_empty(), "one army per origin")
	land(f, [701, 702, 703])
	check(f.military.order_march(army.id, 703), "owned army receives reachable destination")
	check(simulate(f) and army.cell_index == 701, "tier 1 marches one step in completed round")
	check(not simulate(f) and army.cell_index == 701, "duplicate simulation cannot move twice")
	f.manager.current_round += 1
	civ.tech_tiers.naval = 2
	check(simulate(f) and army.cell_index == 703 and army.target_index == -1, "tier 2 marches two steps and stops on arrival")
	turn()
	check(not f.military.order_march(army.id, -1) and not f.military.order_march(army.id, 1152), "invalid destinations rejected")
	check(not f.military.order_march(army.id, 100), "unreachable ocean route rejected")
	check(f.military.order_march(army.id, 700) and f.military.hold(army.id) and army.target_index == -1, "Hold clears a march without spending")
	turn("solaria")
	check(not f.military.order_march(army.id, 701, "solaria") and not f.military.hold(army.id, "solaria"), "foreign deity cannot command army")
	turn()
	for tier in range(1, 6):
		civ.tech_tiers.naval = tier
		f.grid.cells[702].terrain = "shallow_water"
		f.grid.cells[702].elevation = -0.05
		check(not f.military.find_route(army, 700).is_empty(), "all tiers permit shallow crossing")
		f.grid.cells[702].terrain = "ocean"
		check(f.military.find_route(army, 700).is_empty() == (tier == 1), "ocean requires tier 2")
		f.grid.cells[702].terrain = "deep_ocean"
		check(f.military.find_route(army, 700).is_empty() == (tier < 3), "deep ocean requires tier 3")
	civ.tech_tiers.naval = 1
	army.cell_index = 48
	land(f, [48, 95])
	check(f.military.find_route(army, 95) == [48, 95], "routes wrap east/west")
	check(f.military.find_route(army, 1104).is_empty(), "routes never wrap over poles")
	var entities = f.registry.capture_entities()
	var Registry = load("res://scripts/simulation/civilization_registry.gd")
	check(Registry.validate_entities(entities, f.grid.cells, f.manager.turn_order), "army records validate")
	for key_value in [["origin_city_id", "missing"], ["civ_id", "missing"], ["cell_index", -1], ["target_index", 1152], ["fatigue", -1], ["last_moved_round", 1.5]]:
		var invalid = entities.duplicate(true)
		invalid.armies[0][key_value[0]] = key_value[1]
		check(not Registry.validate_entities(invalid, f.grid.cells, f.manager.turn_order), "invalid army field rejected: " + key_value[0])
	var duplicate = entities.duplicate(true)
	duplicate.armies.append(duplicate.armies[0].duplicate(true))
	check(not Registry.validate_entities(duplicate, f.grid.cells, f.manager.turn_order), "duplicate armies rejected")
	var legacy = entities.duplicate(true)
	legacy.erase("armies")
	legacy.erase("last_military_round")
	check(Registry.validate_entities(legacy, f.grid.cells, f.manager.turn_order), "older entity saves need no army fields")
	f.registry.restore_entities(legacy)
	check(f.registry.armies.is_empty() and f.registry.last_military_round == 0, "old save restores empty army state")
	f.manager.current_age = 3
	turn("player_deity", 3)
	check(not f.military.muster(city.id).is_empty() and f.manager.get_deity_by_id("player_deity").power == 0, "Age 3 muster charges exactly three power")

func battle_scenarios() -> void:
	var f = await fixture()
	var civ = realm(f, 700, "Guardians")
	var enemy = realm(f, 701, "Rivals", "solaria")
	turn()
	f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
	for margin in [-1, 0, 1, 4, 5]:
		var report: Dictionary = f.combat.calculate_battle({}, {}, f.grid.cells[701], 7 + margin, 7)
		check(report.margin == margin and report.city_ruined == (margin >= 5) and report.wall_damage == (3 if margin >= 5 else (1 if margin > 0 else 0)), "combat threshold at margin " + str(margin))
	var army: Dictionary = f.military.muster(f.registry.cities[0].id)
	var defending_city: Dictionary = f.registry.cities[1]
	defending_city.wall_defense = 3
	f.combat.attacker_roll = 12
	f.combat.defender_roll = 2
	var observed = [false]
	var observer = func(_report):
		var Registry = load("res://scripts/simulation/civilization_registry.gd")
		observed[0] = Registry.validate_entities(f.registry.capture_entities(), f.grid.cells, f.manager.turn_order) and not simulate(f)
	root.get_node("EventBus").battle_resolved.connect(observer, CONNECT_ONE_SHOT)
	check(f.military.order_march(army.id, 701), "attack order accepted")
	simulate(f)
	check(defending_city.is_ruined and defending_city.population == 150 and defending_city.wall_defense == 0, "decisive sack applies real city consequences")
	check(observed[0], "battle callbacks observe committed valid state and cannot replay simulation")
	check(f.grid.cells[701].population == 150 and f.grid.cells[701].city_id == defending_city.id, "ruin cell agrees with city record")
	check(enemy.get("is_extinct", false) and f.registry.armies.size() == 1, "last active city loss extinguishes realm")
	check(army.cell_index == 701 and army.target_index == -1 and army.fatigue == 1, "victor enters ruins and stops")
	check(f.military.last_report.attacker_roll == 12 and f.military.last_report.defender_roll == 2 and f.military.last_report.defender_walls == 3, "report records actual rolls and wall bonus")
	var duplicates = 0
	for entry in current_scene.get_node("Chronicler").history_log:
		if str(entry.get("text", "")).begins_with("A clash occurred:"): duplicates += 1
	check(duplicates == 0, "battle commits one truthful history entry without generic duplicate")
	var Registry = load("res://scripts/simulation/civilization_registry.gd")
	var inconsistent = f.registry.capture_entities()
	inconsistent.civilizations[0]["is_extinct"] = true
	check(not Registry.validate_entities(inconsistent, f.grid.cells, f.manager.turn_order), "save rejects extinction flag on an inhabited realm")
	inconsistent = f.registry.capture_entities()
	inconsistent.civilizations[1]["is_extinct"] = false
	check(not Registry.validate_entities(inconsistent, f.grid.cells, f.manager.turn_order), "save rejects explicitly living realm with no active cities")
	var session = root.get_node("SessionController")
	f.manager.current_round += 1
	turn()
	check(session.save_current_game(), "postbattle state saves")
	var id = session.current_save_id
	check(session.load_game(id), "postbattle world reloads")
	await settle()
	var registry = current_scene.get_node("CivilizationRegistry")
	check(registry.armies[0].cell_index == 701 and registry.cities[1].is_ruined and registry.civilizations[1].is_extinct, "load preserves army, ruin and extinction without battle replay")
	check(session.return_to_menu(), "battle world returns to menu")
	await settle()
	check(session.continue_game(), "battle world continues")
	await settle()
	var has_report = false
	for entry in current_scene.get_node("Chronicler").history_log:
		if entry.has("battle_report"): has_report = true
	check(current_scene.get_node("CivilizationRegistry").armies[0].fatigue == 1 and has_report, "Continue preserves fatigue and historical report without replay")

func combat_edges() -> void:
	for margin in [-1, 0, 1, 4, 5]:
		var f = await fixture()
		realm(f, 700, "Guardians")
		var enemy = realm(f, 701, "Rivals", "solaria")
		turn()
		var attacker: Dictionary = f.military.muster(f.registry.cities[0].id)
		turn("solaria")
		var defender: Dictionary = f.military.muster(f.registry.cities[1].id, "solaria")
		f.military.order_march(defender.id, 700, "solaria")
		turn()
		var city: Dictionary = f.registry.cities[1]
		city.wall_defense = 2
		f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
		f.combat.attacker_roll = 12
		f.combat.defender_roll = 10 - margin
		f.military.order_march(attacker.id, 701)
		simulate(f)
		check(f.military.last_report.margin == margin, "actual battle margin " + str(margin))
		check(f.registry.armies.has(attacker) == (margin >= 0) and f.registry.armies.has(defender) == (margin <= 0), "field army casualties follow margin " + str(margin))
		check(city.wall_defense == (0 if margin >= 5 else (1 if margin > 0 else 2)), "real wall damage at margin " + str(margin))
		check(city.population == (150 if margin >= 5 else 500) and city.is_ruined == (margin >= 5), "population and ruin threshold at margin " + str(margin))
		check(attacker.cell_index == (701 if margin >= 5 else 700), "attacker enters only a defeated city at margin " + str(margin))
		if margin <= 0:
			check(defender.cell_index == 701 and defender.last_battle_round == f.manager.current_round, "defender cannot march after fighting in same round")
		if margin == 0:
			check(defender.target_index == -1 and attacker.target_index == -1, "a clash stops both march orders")
			f.manager.current_round += 1
			simulate(f)
			check(defender.fatigue == 0 and attacker.fatigue == 0, "idle round recovers fatigue")
	var f = await fixture()
	var own = realm(f, 700, "Guardians")
	var enemy = realm(f, 701, "Rivals", "solaria")
	var capital: Dictionary = f.registry.cities[1]
	land(f, [800, 801])
	for index in [800, 801]:
		var city = {"id": "refuge_" + str(index), "name": "Refuge " + str(index), "civ_id": enemy.id, "cell_index": index, "population": 900 if index == 800 else 800, "wall_defense": 0, "is_ruined": false, "founded_year": 3000, "wealth": 0}
		f.registry.cities.append(city)
		f.grid.cells[index].merge({"city_id": city.id, "city_name": city.name, "civ_id": enemy.id, "population": city.population}, true)
	turn()
	var army: Dictionary = f.military.muster(f.registry.cities[0].id)
	f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
	f.military.order_march(army.id, 701)
	simulate(f)
	check(capital.is_ruined and enemy.capital_city_id == "refuge_800" and not enemy.get("is_extinct", false), "surviving realm relocates capital to largest inhabited city")
	check(f.military.last_report.relocated_to == "Refuge 800", "battle report names relocated capital")
	var Registry = load("res://scripts/simulation/civilization_registry.gd")
	var corrupt = f.registry.capture_entities()
	corrupt.civilizations[1].capital_city_id = capital.id
	check(not Registry.validate_entities(corrupt, f.grid.cells, f.manager.turn_order), "save rejects ruined capital while an active city survives")
	# Live modifiers must come from each realm, not copied into armies at muster.
	f.manager.current_round += 1
	army.cell_index = 700
	army.fatigue = 2
	capital.is_ruined = false
	capital.wall_defense = 8
	capital.population = 500
	f.grid.cells[701].population = 500
	f.grid.cells[701].terrain = "hills"
	own.tech_tiers.martial = 5
	own.tech_tiers.arcane = 5
	own.tech_tiers.naval = 4
	enemy.tech_tiers.martial = 3
	enemy.tech_tiers.arcane = 2
	f.registry.races[0].military_bonus = 3
	f.registry.races[1].military_bonus = -1
	f.combat.attacker_roll = 2
	f.combat.defender_roll = 12
	turn()
	f.military.order_march(army.id, 701)
	simulate(f)
	var report: Dictionary = f.military.last_report
	check(report.attacker_tech == 10 and report.defender_tech == 2 and report.attacker_racial == 3 and report.defender_racial == -1, "battle reads live research and racial bonuses")
	check(report.attacker_fatigue == 2 and report.defender_terrain == 1 and report.defender_walls == 3 and report.attacker_total == 13 and report.defender_total == 17, "fatigue, high ground and capped walls contribute exact totals")

func route_edges() -> void:
	for tier in [3, 4, 5]:
		var f = await fixture()
		var civ = realm(f, 700, "Voyagers")
		civ.tech_tiers.naval = tier
		var army: Dictionary = f.military.muster(f.registry.cities[0].id)
		var route: Array = f.military.find_route(army, 711)
		check(f.military.order_march(army.id, 711), "ocean route order at tier " + str(tier))
		simulate(f)
		check(army.cell_index == (711 if tier == 5 else route[tier]), "actual movement speed at tier " + str(tier))
		check(army.target_index == (-1 if tier == 5 else 711), "global / partial march state at tier " + str(tier))
	var f = await fixture()
	var civ = realm(f, 700, "Marchers")
	land(f, [701, 702, 703, 704])
	var other = realm(f, 703, "Neighbors")
	turn()
	var first: Dictionary = f.military.muster(f.registry.cities[0].id)
	civ.tech_tiers.naval = 1
	f.military.order_march(first.id, 704)
	simulate(f)
	check(first.cell_index == 701, "first step respects terrain route")
	f.manager.current_round += 1
	simulate(f)
	check(first.cell_index == 702, "march continues next round")
	turn()
	var second: Dictionary = f.military.muster(f.registry.cities[1].id)
	f.manager.current_round += 1
	simulate(f)
	check(first.cell_index == 702 and first.target_index == 704 and second.cell_index == 703, "friendly occupancy blocks without stacking or combat")
	turn()
	f.grid.cells[701].terrain = "deep_ocean"
	f.grid.cells[701].elevation = -0.75
	check(not f.military.order_march(first.id, 700), "newly unreachable route cannot be ordered")
	first.target_index = 700
	f.manager.current_round += 1
	simulate(f)
	check(first.cell_index == 702 and first.target_index == -1, "terrain change cancels unreachable existing march")
	# Extinction removes remote forces and releases only non-city territory.
	f.registry.cities[0].is_ruined = true
	first.cell_index = 701
	land(f, [701])
	f.grid.cells[704].civ_id = civ.id
	var consequences: Dictionary = f.registry.reconcile_civilization(civ.id)
	check(consequences.extinguished and not f.registry.armies.has(first) and f.grid.cells[704].civ_id == "" and f.grid.cells[700].civ_id == civ.id, "extinction removes remote army and releases claims while retaining ruins")

func review_regressions() -> void:
	var f = await fixture()
	var owner = realm(f, 700, "Settlers")
	var foe = realm(f, 901, "Watchers", "solaria")
	var sentry: Dictionary = f.military.muster(f.registry.cities[1].id, "solaria")
	land(f, [701, 702, 703])
	sentry.cell_index = 701
	turn()
	check(f.registry.found_race({"name": "Intruders"}, 701).is_empty(), "race founding cannot place a city beneath an army")
	for index in [701, 702, 703]:
		f.grid.cells[index].civ_id = owner.id
		f.grid.cells[index].fertility = 1.0 if index == 701 else 0.0
	f.manager.active_deity_index = f.manager.turn_order.size()
	current_scene.get_node("Geopolitics").simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	check(f.grid.cells[701].city_id == "" and f.registry.cities.size() == 3, "automatic towns choose an unoccupied site instead of a foreign army cell")
	f = await fixture()
	realm(f, 700, "First")
	var first: Dictionary = f.military.muster(f.registry.cities[0].id)
	realm(f, 701, "Second")
	var blocker: Dictionary = f.military.muster(f.registry.cities[1].id)
	land(f, [702, 749])
	check(f.military.find_route(first, 702) == [700, 749, 702], "BFS chooses legal detour around friendly army")
	f.military.order_march(first.id, 702)
	simulate(f)
	check(first.cell_index == 749 and blocker.cell_index == 701, "march actually takes friendly detour")
	f = await fixture()
	var session = root.get_node("SessionController")
	var malformed = session.capture_state()
	malformed.history.append({"text": "bad report", "battle_report": {"wall_damage": "bad"}})
	check(not root.get_node("SaveManager").validate_state(malformed), "save validation rejects malformed structured battle reports")
	var battle_dialog = current_scene.get_node("HUD").battle_dialog
	battle_dialog.show_battle_result({"wall_damage": "bad"})
	check(not battle_dialog.visible, "report UI rejects malformed direct input without runtime error")
	# An allied garrison can belong to a different realm than the city it defends.
	var city_owner = realm(f, 701, "Dawnfolk", "solaria")
	var army_owner = realm(f, 901, "Dayfolk", "solaria")
	var garrison: Dictionary = f.military.muster(f.registry.cities[1].id, "solaria")
	garrison.cell_index = 701
	realm(f, 700, "Invaders")
	var invader: Dictionary = f.military.muster(f.registry.cities[2].id)
	f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
	f.military.order_march(invader.id, 701)
	simulate(f)
	check(city_owner.get("is_extinct", false) and not army_owner.get("is_extinct", false) and not f.registry.cities[1].is_ruined, "sack reconciles actual city owner instead of allied army owner")

func ui_scenarios() -> void:
	var f = await fixture()
	realm(f, 700, "Wardens")
	realm(f, 701, "Rivals", "solaria")
	turn()
	var hud = current_scene.get_node("HUD")
	check(hud.get("army_dialog") != null and hud.get("armies_button") != null, "HUD exposes military controls")
	if hud.get("army_dialog") == null: return
	var panel = hud.army_dialog
	f.grid.selected_indices.assign([701])
	hud.refresh_state()
	hud.armies_button.pressed.emit()
	await settle()
	check(panel.visible and panel.city_picker.item_count == 1, "Armies opens with only owned cities available to muster")
	check(panel.muster_button.text.contains("4 Power") and not panel.muster_button.disabled, "mobilize shows actual Age 2 price")
	var before_power = f.manager.get_deity_by_id("player_deity").power
	panel.muster_button.pressed.emit()
	await settle()
	check(f.registry.armies.size() == 1 and f.manager.get_deity_by_id("player_deity").power == before_power - 4, "Muster button creates a real paid army")
	check(panel.army_picker.item_count == 1 and panel.muster_button.disabled, "new force is selected and duplicate muster disabled")
	check(int(panel.target_field.value) == 701 and not panel.march_button.disabled, "selected atlas target is ready for an order")
	panel.march_button.pressed.emit()
	check(f.registry.armies[0].target_index == 701 and f.registry.armies[0].cell_index == 700, "March button issues order without immediate movement")
	panel.hold_button.pressed.emit()
	check(f.registry.armies[0].target_index == -1, "Hold button clears destination")
	panel.march_button.pressed.emit()
	panel.close_button.pressed.emit()
	await settle()
	f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
	f.manager.end_turn("player_deity")
	await settle()
	check(f.registry.cities[1].is_ruined and f.registry.armies[0].cell_index == 701, "real End Turn runs march and battle before round resumes")
	hud.armies_button.pressed.emit()
	await settle()
	check(not panel.report_button.disabled, "last battle is available")
	panel.report_button.pressed.emit()
	await settle()
	check(hud.battle_dialog.visible and hud.battle_dialog.report_text.text.contains("12") and hud.battle_dialog.report_text.text.contains("150"), "battle report shows rolls and actual population consequences")
	hud.battle_dialog.hide()
	panel.hide()
	await settle()
	for window_size in [Vector2i(1280, 720), Vector2i(800, 480)]:
		root.size = window_size
		await settle()
		panel.open_panel()
		await settle()
		check(panel.size.x <= window_size.x - 20 and panel.size.y <= window_size.y - 20 and panel.close_button.get_global_rect().end.y <= panel.size.y, "army controls fit " + str(window_size))
		panel.hide()
		await settle()
	root.size = Vector2i(1280, 720)
	hud.powers_panel.category_buttons["Cities"].pressed.emit()
	hud.powers_panel.armies_button.pressed.emit()
	check(panel.visible, "Cities powers opens army controls")
	panel.hide()
	await settle()
	var session = root.get_node("SessionController")
	check(session.save_current_game(), "UI battle world saves")
	var id = session.current_save_id
	check(session.load_game(id), "UI battle reloads")
	await settle()
	hud = current_scene.get_node("HUD")
	hud.armies_button.pressed.emit()
	await settle()
	check(not hud.army_dialog.report_button.disabled, "historical report remains available after loading")
	hud.army_dialog.report_button.pressed.emit()
	check(hud.battle_dialog.visible and hud.battle_dialog.report_text.text.contains("150"), "reopened report uses saved battle data")
