extends "res://tests/test_armies.gd"
## Reuse isolated world/turn helpers; override the army suite entry point.
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://catastrophe_tests_" + str(Time.get_ticks_usec())
	var f = await disaster_fixture()
	check(f.disaster.has_method("preview"), "catastrophes expose real effect previews")
	if f.disaster.has_method("preview"):
		await effect_scenarios()
		await survival_scenarios()
		await validation_scenarios()
		await report_and_water_scenarios()
		await disaster_ui_scenarios()
		completed = true
	check(completed, "all catastrophe scenarios completed")
	print("Catastrophe tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func disaster_fixture() -> Dictionary:
	var f = await fixture()
	f["disaster"] = current_scene.get_node("CatastropheSystem")
	return f

func add_city(f: Dictionary, civ: Dictionary, index: int, population: int = 500) -> Dictionary:
	land(f, [index])
	var city = {"id": "refuge_" + str(index), "name": "Refuge " + str(index), "civ_id": civ.id, "cell_index": index, "population": population, "is_ruined": false, "wall_defense": 3, "founded_year": 3000, "wealth": 15}
	f.registry.cities.append(city)
	f.grid.cells[index].merge({"city_id": city.id, "city_name": city.name, "population": population, "civ_id": civ.id}, true)
	return city

func effect_scenarios() -> void:
	for kind in ["meteor", "supervolcano", "deluge", "wildfire"]:
		var f = await disaster_fixture()
		var civ = realm(f, 700, "Settlers")
		var fringe = add_city(f, civ, 703)
		var refuge = add_city(f, civ, 800, 900)
		var capital: Dictionary = f.registry.cities[0]
		capital.wall_defense = 3
		turn()
		var army: Dictionary = f.military.muster(capital.id)
		land(f, [701])
		f.grid.cells[701].terrain = "forest"
		f.grid.cells[701].fertility = 0.7
		var state = root.get_node("SessionController").capture_state()
		var p: Dictionary = f.disaster.preview(700, kind)
		check(not p.is_empty() and root.get_node("SessionController").capture_state() == state, kind + " preview is free and pure")
		check(700 in p.report.affected_indices and 703 in p.report.affected_indices and not 704 in p.report.affected_indices and not 800 in p.report.affected_indices, "radius3.8 correctly separates affected/outside cells")
		check(p.report.population_lost == 800 and p.report.removed_armies.size() == 1, kind + " preview predicts casualties and army loss")
		var report: Dictionary = f.disaster.unleash_catastrophe(700, kind, "player_deity", p.signature)
		check(not report.is_empty() and report.population_lost == p.report.population_lost, kind + " result matches reviewed preview")
		check(f.manager.get_deity_by_id("player_deity").power == 86, kind + " costs exactly ten after muster")
		check(capital.population == 50 and capital.is_ruined and capital.wall_defense == 0 and f.grid.cells[700].population == 50, kind + " core ruin stays synchronized")
		check(fringe.population == 150 and fringe.is_ruined == (kind == "deluge"), kind + " fringe survival follows terrain")
		check(civ.capital_city_id == refuge.id and not civ.get("is_extinct", false) and report.relocations.size() == 1, kind + " surviving outside city receives capital")
		check(f.registry.armies.is_empty() and report.removed_armies[0].id == army.id, kind + " destroys affected army")
		if kind == "meteor": check(f.grid.cells[700].terrain == "deep_ocean" and f.grid.cells[700].elevation == -0.5, "meteor leaves flooded crater")
		if kind == "supervolcano": check(f.grid.cells[700].terrain == "volcanic" and f.grid.cells[700].elevation == 0.85, "volcano raises coherent land")
		if kind == "deluge": check(f.grid.cells[703].terrain == "shallow_water" and f.grid.cells[703].elevation <= -0.1, "deluge submerges outer settlements too")
		if kind == "wildfire": check(f.grid.cells[701].terrain == "plains" and is_equal_approx(f.grid.cells[701].fertility, 0.1), "wildfire burns forest and reduces fertility")
		var Registry = load("res://scripts/simulation/civilization_registry.gd")
		check(Registry.validate_entities(f.registry.capture_entities(), f.grid.cells, f.manager.turn_order), kind + " aftermath satisfies entity invariants")
	var f = await disaster_fixture()
	land(f, [48, 95, 94, 1104])
	var p: Dictionary = f.disaster.preview(48, "wildfire")
	check(95 in p.report.affected_indices and 94 in p.report.affected_indices and not 1104 in p.report.affected_indices, "blast wraps longitude and never wraps poles")
	check(f.disaster.preview(-1, "meteor").is_empty() and f.disaster.preview(1152, "meteor").is_empty() and f.disaster.preview(700, "unknown").is_empty(), "invalid preview targets/types rejected")
	check(f.disaster.preview(100, "wildfire").is_empty(), "wildfire with no dry-land effects is unavailable")

func survival_scenarios() -> void:
	var f = await disaster_fixture()
	var civ = realm(f, 700, "Lastfolk")
	var fringe = add_city(f, civ, 703)
	var capital: Dictionary = f.registry.cities[0]
	turn()
	var army: Dictionary = f.military.muster(capital.id)
	land(f, [900, 704])
	army.cell_index = 900
	f.grid.cells[704].civ_id = civ.id
	var report: Dictionary = f.disaster.unleash_catastrophe(700, "supervolcano")
	check(civ.is_extinct and fringe.is_ruined and fringe.population == 150, "realm collapses if no active city survives outside blast")
	check(f.registry.armies.is_empty() and f.grid.cells[704].civ_id == "", "extinction removes remote army and releases remote claims")
	check(report.extinguished_civs.size() == 1 and report.removed_armies.size() == 1, "report includes remote disbanding and extinction")
	var session = root.get_node("SessionController")
	check(session.save_current_game(), "extinct aftermath saves")
	var id = session.current_save_id
	check(session.load_game(id), "aftermath reloads")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").civilizations[0].is_extinct and current_scene.get_node("CivilizationRegistry").cities[1].population == 150, "load restores extinction and survivor counts without replay")
	check(session.return_to_menu(), "aftermath returns to menu")
	await settle()
	check(session.continue_game(), "aftermath continues")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").cities[0].population == 50, "Continue never applies disaster again")
	# Sunken ruins must save, but an active underwater city remains invalid.
	f = await disaster_fixture()
	civ = realm(f, 700, "Floodfolk")
	f.disaster.unleash_catastrophe(700, "deluge")
	var Registry = load("res://scripts/simulation/civilization_registry.gd")
	check(Registry.validate_entities(f.registry.capture_entities(), f.grid.cells, f.manager.turn_order), "sunken ruins are valid historical records")
	var bad = f.registry.capture_entities()
	bad.cities[0].is_ruined = false
	check(not Registry.validate_entities(bad, f.grid.cells, f.manager.turn_order), "active underwater cities remain rejected")
	check(session.save_current_game(), "sunken city saves through existing schema")
	id = session.current_save_id
	check(session.load_game(id), "sunken city reloads")
	await settle()
	check(current_scene.get_node("WorldGrid").cells[700].terrain == "shallow_water" and current_scene.get_node("CivilizationRegistry").cities[0].is_ruined, "submerged ruin persists on map and registry")

func validation_scenarios() -> void:
	var f = await disaster_fixture()
	var civ = realm(f, 700, "Safehands")
	add_city(f, civ, 800)
	for age in [1, 2, 3]:
		f.manager.current_age = age
		turn("player_deity", 9)
		check(f.disaster.unleash_catastrophe(700, "meteor").is_empty() and f.manager.get_deity_by_id("player_deity").power == 9, "unaffordable catastrophe rejected in age " + str(age))
	f.manager.current_age = 2
	turn()
	var p: Dictionary = f.disaster.preview(700, "meteor")
	f.grid.cells[701].resource_type = "ore_gold"
	check(f.disaster.unleash_catastrophe(700, "meteor", "player_deity", p.signature).is_empty() and f.manager.get_deity_by_id("player_deity").power == 100, "stale reviewed state refuses before charge")
	p = f.disaster.preview(700, "meteor")
	check(f.disaster.unleash_catastrophe(700, "deluge", "player_deity", p.signature).is_empty(), "review is bound to disaster type")
	p = f.disaster.preview(700, "meteor")
	check(f.disaster.unleash_catastrophe(701, "meteor", "player_deity", p.signature).is_empty(), "review is bound to target cell")
	turn("solaria")
	check(f.disaster.unleash_catastrophe(700, "meteor").is_empty(), "inactive actor cannot cast")
	turn()
	var original_round = f.manager.current_round
	var attempts = [0]
	var reentry = func(_id, _power, _delta):
		attempts[0] += 1
		f.disaster.unleash_catastrophe(700, "meteor")
		f.manager.end_turn("player_deity")
	root.get_node("EventBus").deity_power_changed.connect(reentry, CONNECT_ONE_SHOT)
	var result: Dictionary = f.disaster.unleash_catastrophe(700, "meteor")
	check(not result.is_empty() and attempts[0] == 1 and f.manager.current_round == original_round and f.manager.is_deity_turn("player_deity") and f.manager.get_deity_by_id("player_deity").power == 90, "power callbacks cannot replay cast or end its turn")
	for age in [1, 2, 3]:
		f = await disaster_fixture()
		land(f, [700])
		f.manager.current_age = age
		turn("player_deity", 10)
		check(not f.disaster.unleash_catastrophe(700, "meteor").is_empty() and f.manager.get_deity_by_id("player_deity").power == 0, "successful catastrophe costs ten in age " + str(age))

func report_and_water_scenarios() -> void:
	var f = await disaster_fixture()
	var civ = realm(f, 700, "Islanders")
	add_city(f, civ, 800)
	add_city(f, civ, 703)
	turn()
	var water_army: Dictionary = f.military.muster(f.registry.cities[0].id)
	water_army.cell_index = 699
	f.grid.cells[699].terrain = "shallow_water"
	f.grid.cells[699].elevation = -0.05
	var land_army: Dictionary = f.military.muster(f.registry.cities[1].id)
	land(f, [702])
	land_army.cell_index = 702
	var water_before: Dictionary = f.grid.cells[699].duplicate(true)
	var report: Dictionary = f.disaster.unleash_catastrophe(700, "wildfire")
	check(f.registry.armies.has(water_army) and not f.registry.armies.has(land_army) and f.grid.cells[699] == water_before, "wildfire spares water and fleets while destroying land forces")
	check(report.removed_armies.size() == 1 and report.removed_armies[0].id == land_army.id, "wildfire report names only actual army loss")
	var Report = load("res://scripts/simulation/catastrophe_report.gd")
	check(Report.is_valid(report), "committed consequence report validates")
	var state = root.get_node("SessionController").capture_state()
	check(root.get_node("SaveManager").validate_state(state), "world and report validate together")
	for key_value in [["population_lost", "bad"], ["relocations", "bad"], ["disaster_type", "unknown"], ["affected_indices", [1152]], ["removed_armies", [{}]], ["city_changes", [{}]]]:
		var bad = state.duplicate(true)
		bad.history[-1].catastrophe_report[key_value[0]] = key_value[1]
		check(not root.get_node("SaveManager").validate_state(bad), "malformed report field rejected: " + key_value[0])
	check(Report.describe({"disaster_type": "wildfire"}) == "This report is unavailable.", "direct report presentation safely handles malformed data")
	# Distance exactly2 is fringe, including a surviving capital that must move outside.
	f = await disaster_fixture()
	civ = realm(f, 702, "Fringefolk")
	add_city(f, civ, 800, 900)
	land(f, [700])
	turn()
	f.disaster.unleash_catastrophe(700, "supervolcano")
	check(f.registry.cities[0].population == 150 and not f.registry.cities[0].is_ruined and civ.capital_city_id == "refuge_800", "distance2 is fringe, and an affected capital moves outside")
	f = await disaster_fixture()
	f.grid.cells[700].merge({"terrain": "deep_ocean", "elevation": -0.5, "resource_type": "", "fertility": 0.0}, true)
	check(f.disaster.preview(700, "meteor").is_empty() and f.disaster.unleash_catastrophe(700, "meteor").is_empty() and f.manager.get_deity_by_id("player_deity").power == 100, "already-empty crater does not spend power on ownership metadata")

func disaster_ui_scenarios() -> void:
	var f = await disaster_fixture()
	var civ = realm(f, 700, "Readers")
	add_city(f, civ, 800)
	turn()
	var hud = current_scene.get_node("HUD")
	check(hud.get("catastrophe_dialog") != null and hud.get("catastrophes_button") != null, "HUD exposes catastrophe review controls")
	if hud.get("catastrophe_dialog") == null: return
	var panel = hud.catastrophe_dialog
	f.grid.selected_indices.assign([700])
	f.grid.ripple_scope = "regional"
	var state = root.get_node("SessionController").capture_state()
	hud.catastrophes_button.pressed.emit()
	await settle()
	check(panel.visible and not f.grid.catastrophe_preview.is_empty() and panel.cast_button.disabled, "opening previews atlas but requires explicit review")
	check(root.get_node("SessionController").capture_state() == state, "opening overlay and browsing do not mutate saved state")
	panel.review_button.pressed.emit()
	check(not panel.cast_button.disabled and panel.summary.text.contains("800"), "review shows actual impact and arms the cast")
	panel.close_button.pressed.emit()
	await settle()
	check(f.grid.catastrophe_preview.is_empty() and root.get_node("SessionController").capture_state() == state, "cancel clears transient preview without spending")
	hud.catastrophes_button.pressed.emit()
	await settle()
	panel.review_button.pressed.emit()
	f.grid.cells[701].resource_type = "ore_gold"
	panel.cast_button.pressed.emit()
	check(f.manager.get_deity_by_id("player_deity").power == 100 and panel.visible and panel.cast_button.disabled, "stale UI review cannot charge")
	panel.type_picker.select(2)
	panel.type_picker.item_selected.emit(2)
	check(panel.cast_button.disabled and panel.selected_type == "deluge", "changing type invalidates review")
	panel.review_button.pressed.emit()
	panel.cast_button.pressed.emit()
	await settle()
	check(not panel.visible and f.grid.catastrophe_preview.is_empty() and f.registry.cities[0].is_ruined and f.grid.cells[700].terrain == "shallow_water", "cast button commits reviewed deluge and clears overlay")
	check(f.manager.get_deity_by_id("player_deity").power == 90 and f.grid.selected_indices == [700] and f.grid.ripple_scope == "regional", "UI charges ten and preserves selection/scope")
	var session = root.get_node("SessionController")
	check(session.save_current_game(), "reviewed catastrophe world saves")
	var id = session.current_save_id
	check(session.load_game(id), "reviewed catastrophe world reloads")
	await settle()
	hud = current_scene.get_node("HUD")
	hud.catastrophes_button.pressed.emit()
	await settle()
	panel = hud.catastrophe_dialog
	check(not panel.report_button.disabled, "last catastrophe report remains available after load")
	panel.report_button.pressed.emit()
	check(hud.dialog.visible and hud.dialog_text.text.contains("Deluge") and hud.dialog_text.text.contains("50"), "saved report reopens actual consequences")
	hud.dialog.hide()
	panel.hide()
	await settle()
	hud.catastrophes_button.pressed.emit()
	await settle()
	panel.review_button.pressed.emit()
	current_scene.get_node("WorldGrid").selected_indices.assign([800])
	current_scene.get_node("WorldGrid").emit_selection_signal()
	panel.cast_button.pressed.emit()
	check(root.get_node("GameManager").get_deity_by_id("player_deity").power == 90 and panel.cast_button.disabled, "target change cannot race deferred refresh and cast at old selection")
	panel.hide()
	await settle()
	for dimensions in [Vector2i(1280, 720), Vector2i(800, 480)]:
		root.size = dimensions
		await settle()
		hud.catastrophes_button.pressed.emit()
		await settle()
		check(panel.size.x <= dimensions.x - 20 and panel.size.y <= dimensions.y - 20 and panel.close_button.get_global_rect().end.y <= panel.size.y, "catastrophe controls fit " + str(dimensions))
		panel.close_button.grab_focus()
		check(panel.close_button.has_focus(), "keyboard can reach Close")
		panel.hide()
		await settle()
	root.size = Vector2i(1280, 720)
	hud.powers_panel.category_buttons["Miracles"].pressed.emit()
	hud.powers_panel.catastrophe_button.pressed.emit()
	check(panel.visible, "Miracles category opens catastrophe controls")
	var grid = current_scene.get_node("WorldGrid")
	grid.selected_indices.assign([700, 701])
	panel.refresh_state()
	check(panel.cast_button.disabled and panel.review_button.disabled and grid.catastrophe_preview.is_empty(), "multiple targets cannot arm a catastrophe")
	grid.selected_indices.assign([700])
	turn("player_deity", 9)
	panel.refresh_state()
	panel.review_button.pressed.emit()
	check(panel.cast_button.disabled and panel.summary.text.contains("10 power"), "unaffordable UI cast remains locked after review")
	turn("solaria")
	panel.refresh_state()
	check(panel.cast_button.disabled and panel.summary.text.contains("turn"), "out-of-turn UI cannot cast")
	turn()
	panel.hide()
