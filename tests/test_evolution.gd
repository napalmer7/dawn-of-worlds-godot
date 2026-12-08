extends "res://tests/test_avatars.gd"
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://evolution_tests_" + str(Time.get_ticks_usec())
	var f = await evolution_fixture()
	check(f.evolution != null and f.evolution.has_method("advance"), "world owns race evolution service")
	if f.evolution != null and f.evolution.has_method("advance"):
		await evolution_service()
		await evolution_effects_saves()
		await evolution_controls()
		await age_cost_modifiers()
	completed = true
	print("Evolution tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func evolution_fixture() -> Dictionary:
	var f = await avatar_fixture()
	f["evolution"] = current_scene.get_node_or_null("RaceEvolution")
	return f

func evolution_service() -> void:
	for age in [2, 3]:
		var f = await evolution_fixture()
		var civ = realm(f, 700, "Firstfolk")
		var race: Dictionary = f.registry.races[0]
		var cities = f.registry.cities.duplicate(true)
		var realms = f.registry.civilizations.duplicate(true)
		var cells = f.grid.cells.duplicate(true)
		f.manager.current_age = age
		turn("player_deity", 8)
		var before = root.get_node("SessionController").capture_state()
		var p: Dictionary = f.evolution.preview(race.id, "verdant", "Greenfolk", "Greenkind")
		check(not p.is_empty() and root.get_node("SessionController").capture_state() == before, "evolution preview is pure")
		check(p.military_before == 0 and p.military_after == 1 and is_equal_approx(p.rate_after, 1.2) and p.cities.size() == 1 and p.cities[0].growth_after > p.cities[0].growth_before, "preview shows actual shared profile and city growth")
		check(f.evolution.advance(race.id, "verdant", "Greenfolk", "Greenkind", "player_deity", p.signature), "reviewed advance succeeds")
		check(f.manager.get_deity_by_id("player_deity").power == 0 and race.name == "Greenfolk" and race.demonym == "Greenkind" and race.military_bonus == 1 and is_equal_approx(race.procreation_rate, 1.2), "canonical cost updates live race in age " + str(age))
		check(f.registry.races.size() == 1 and f.registry.cities == cities and f.registry.civilizations == realms and f.grid.cells == cells and civ.race_id == race.id, "advance preserves race identity and complete world records")
		check(race.evolutions.size() == 1 and race.evolutions[0].preset == "verdant", "bounded evolution history recorded")
		turn()
		check(not f.evolution.advance(race.id, "desert", race.name, race.demonym), "one advancement per race per round")
		f.manager.current_round += 1
		check(not f.evolution.advance(race.id, "verdant", "Renamed", race.demonym), "same preset cannot be reused by renaming")
		check(f.evolution.advance(race.id, "magma", race.name, race.demonym) and race.military_bonus == 3 and is_equal_approx(race.procreation_rate, 1.1), "later adaptation applies bounded tradeoff")
	var f = await evolution_fixture()
	realm(f, 700, "Firstfolk")
	var race: Dictionary = f.registry.races[0]
	for args in [["missing", "verdant", "Name", "People"], [race.id, "bad", "Name", "People"], [race.id, "verdant", " ", "People"], [race.id, "verdant", "x".repeat(49), "People"], [race.id, "verdant", "Name", "Bad\nKind"]]:
		check(not f.evolution.advance(args[0], args[1], args[2], args[3]), "invalid evolution form rejected")
	f.manager.current_age = 1
	check(not f.evolution.advance(race.id, "verdant", race.name, race.demonym), "Age1 locked")
	f.manager.current_age = 2
	turn("player_deity", 7)
	check(not f.evolution.advance(race.id, "verdant", race.name, race.demonym), "unaffordable advancement rejected")
	turn("solaria")
	check(not f.evolution.advance(race.id, "verdant", race.name, race.demonym, "solaria"), "foreign founder rejected")
	turn()
	f.registry.cities[0].is_ruined = true
	check(not f.evolution.advance(race.id, "verdant", race.name, race.demonym), "race without live recipients cannot advance")
func evolution_effects_saves() -> void:
	for preset in ["verdant", "desert", "magma", "frost", "delver", "tidal"]:
		var f = await evolution_fixture()
		var civ = realm(f, 700, "Firstfolk")
		var race: Dictionary = f.registry.races[0]
		turn()
		check(f.evolution.advance(race.id, preset, race.name, race.demonym), "preset executes: " + preset)
		check(root.get_node("SaveManager").validate_state(root.get_node("SessionController").capture_state()), "preset leaves valid saved chain: " + preset)
	var f = await evolution_fixture()
	var civ = realm(f, 700, "Firstfolk")
	var race: Dictionary = f.registry.races[0]
	turn()
	var army: Dictionary = f.military.muster(f.registry.cities[0].id)
	var plan: Dictionary = f.evolution.preview(race.id, "magma", race.name, race.demonym)
	var count = current_scene.get_node("Chronicler").history_log.size()
	f.evolution.advance(race.id, "magma", race.name, race.demonym)
	check(f.military._participant(civ.id, army, {}, true).racial_bonus == 2 and f.military._participant(civ.id, army, f.registry.cities[0], false).racial_bonus == 2, "existing armies and garrisons read evolved racial bonus")
	check(f.registry.cities[0].population == 500 and current_scene.get_node("Chronicler").history_log.size() == count + 1, "advancing creates one chronicle entry without immediate growth")
	var geo = current_scene.get_node("Geopolitics")
	check(is_equal_approx(geo.growth_rate(f.grid.cells[700], race, civ), plan.cities[0].growth_after), "growth uses same result as forecast")
	f.manager.end_turn("player_deity")
	await settle()
	check(f.registry.cities[0].population == 500 + int(floor(500 * plan.cities[0].growth_after)), "completed round applies evolved population growth")
	var session = root.get_node("SessionController")
	var saved: Dictionary = session.capture_state()
	check(session.save_current_game(), "evolved people save")
	var history = f.registry.races[0].evolutions.duplicate(true)
	var population = f.registry.cities[0].population
	check(session.load_game(session.current_save_id), "evolved people load")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").races[0].evolutions == history and current_scene.get_node("CivilizationRegistry").cities[0].population == population, "load restores evolution without replaying demographic effects")
	check(session.continue_game(), "continue evolved world")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").races[0].evolutions == history, "continue preserves adaptation history")
	for key in ["before", "after", "preset", "round", "age", "cost", "deity_id"]:
		var bad: Dictionary = saved.duplicate(true)
		bad.entities.races[0].evolutions[0][key] = "bad"
		check(not root.get_node("SaveManager").validate_state(bad), "malformed evolution field rejected: " + key)
	var bad: Dictionary = saved.duplicate(true)
	bad.entities.races[0].evolutions[0].round = saved.manager.current_round + 1
	check(not root.get_node("SaveManager").validate_state(bad), "future evolution round rejected")
	bad = saved.duplicate(true)
	bad.entities.races[0].military_bonus = 5
	check(not root.get_node("SaveManager").validate_state(bad), "profile must match last recorded evolution")
	bad = saved.duplicate(true)
	bad.entities.races[0].evolutions.append(bad.entities.races[0].evolutions[0].duplicate(true))
	check(not root.get_node("SaveManager").validate_state(bad), "repeated adaptation history rejected")
	bad = saved.duplicate(true)
	bad.entities.races[0].erase("evolutions")
	check(root.get_node("SaveManager").validate_state(bad), "legacy race record without evolution history remains valid")
	f = await evolution_fixture()
	realm(f, 700, "Caps")
	race = f.registry.races[0]
	turn()
	race.military_bonus = 100
	race.procreation_rate = 5.0
	var power = f.manager.get_deity_by_id("player_deity").power
	check(not f.evolution.advance(race.id, "verdant", race.name, race.demonym) and f.manager.get_deity_by_id("player_deity").power == power, "fully capped adaptation cannot spend")
	check(not f.evolution.advance(race.id, "magma", race.name, race.demonym), "magma cannot charge for a growth penalty alone")
	race.military_bonus = 99
	check(f.evolution.advance(race.id, "magma", race.name, race.demonym) and race.military_bonus == 100 and is_equal_approx(race.procreation_rate, 4.9), "partial military cap shows actual bounded benefit")
	f = await evolution_fixture()
	realm(f, 700, "Full Traits")
	race = f.registry.races[0]
	turn()
	race.traits.assign(["A", "B", "C", "D", "E", "F", "G", "H"])
	check(not f.evolution.advance(race.id, "verdant", race.name, race.demonym) and race.traits.size() == 8, "full trait list preserved instead of dropping ancestors")
	f = await evolution_fixture()
	civ = realm(f, 700, "Shared")
	var other = realm(f, 705, "Other", "solaria")
	other.race_id = civ.race_id
	race = f.registry.races[0]
	turn()
	plan = f.evolution.preview(race.id, "verdant", race.name, race.demonym)
	check(plan.realm_count == 2 and plan.cities.size() == 2 and plan.population == 1000, "preview includes every realm and inhabited settlement of shared race")
	var attempts = [0]
	var callback = func(_id, _power, _delta):
		attempts[0] += 1
		f.evolution.advance(race.id, "desert", race.name, race.demonym)
		f.manager.end_turn("player_deity")
	root.get_node("EventBus").deity_power_changed.connect(callback, CONNECT_ONE_SHOT)
	check(f.evolution.advance(race.id, "verdant", race.name, race.demonym) and attempts[0] == 1 and race.evolutions.size() == 1 and f.manager.current_round == 6, "spend callbacks cannot duplicate advancement or end turn")

func evolution_controls() -> void:
	var f = await evolution_fixture()
	realm(f, 700, "Firstfolk")
	turn()
	var hud = current_scene.get_node("HUD")
	check(hud.has_method("_open_evolution"), "HUD opens evolution controls")
	if not hud.has_method("_open_evolution"): return
	hud._open_evolution()
	await settle()
	var dialog = hud.evolution_dialog
	var race: Dictionary = f.registry.races[0]
	var power = f.manager.get_deity_by_id("player_deity").power
	check(dialog.visible and not dialog.review_button.disabled and dialog.advance_button.disabled, "evolution needs explicit review")
	dialog.review_button.pressed.emit()
	check(not dialog.advance_button.disabled and f.manager.get_deity_by_id("player_deity").power == power, "review is free")
	dialog.name_field.text = "Unreviewed Name"
	dialog.advance_button.pressed.emit()
	check(race.name == "Firstfolk" and f.manager.get_deity_by_id("player_deity").power == power, "unnotified name edit cannot reuse review")
	dialog.refresh_state()
	dialog.review_button.pressed.emit()
	dialog.preset_picker.select(1)
	dialog.advance_button.pressed.emit()
	check(race.name == "Firstfolk" and f.manager.get_deity_by_id("player_deity").power == power, "unnotified preset edit cannot reuse review")
	dialog.preset_picker.select(0)
	dialog.refresh_state()
	dialog.review_button.pressed.emit()
	dialog.advance_button.pressed.emit()
	check(race.name == "Unreviewed Name" and f.manager.get_deity_by_id("player_deity").power == power - 8 and race.evolutions.size() == 1, "UI advancement updates selected race at exact cost")
	dialog.hide()
	await settle()
	hud._show_civilizations()
	hud.entity_browser._select_entity(f.registry.civilizations[0].id)
	hud.entity_browser._show_details()
	await settle()
	check("Verdant" in hud.entity_browser.details_text, "civilization inspection shows adaptations")
	hud.entity_browser.hide()
	await settle()
	hud._open_evolution()
	await settle()
	for dimensions in [Vector2i(1280, 720), Vector2i(800, 480)]:
		root.size = dimensions
		await settle()
		check(dialog.size.x <= dimensions.x - 20 and dialog.size.y <= dimensions.y - 20, "evolution fits " + str(dimensions))
		check(dialog.close_button.get_global_rect().end.y <= dialog.size.y, "Close remains inside evolution popup")
	dialog.close_button.pressed.emit()
	check(not dialog.visible, "evolution Close is free")
func age_cost_modifiers() -> void:
	var rules = root.get_node("RulesEngine")
	for age in [1, 2, 3]:
		check(rules.get_power_cost("shape_land", age) == [5, 8, 10][age - 1], "land shaping uses age multiplier and rounds up")
		check(rules.get_power_cost("create_race", age) == [12, 6, 9][age - 1], "race creation uses age multiplier")
		if age >= 2:
			check(rules.get_power_cost("advance_race", age) == 8 and rules.get_power_cost("create_subrace", age) == 6 and rules.get_power_cost("curse_race", age) == 6, "evolution and corruption keep base cost in later ages")
		var f = await evolution_fixture()
		land(f, [700])
		f.manager.current_age = age
		turn("player_deity", 100)
		var founded: Dictionary = f.registry.found_race({"name": "Agefolk"}, 700)
		check(not founded.is_empty() and f.manager.get_deity_by_id("player_deity").power == 100 - [12, 6, 9][age - 1], "actual race creation matches multiplier in age " + str(age))
		turn("player_deity", 100)
		var targets: Array[int] = [900]
		check(f.grid.shape_land("player_deity", targets, "plains", "pinpoint") and f.manager.get_deity_by_id("player_deity").power == 100 - [5, 8, 10][age - 1], "actual terrain spending matches displayed age cost")
	var f = await evolution_fixture()
	realm(f, 700, "Historyfolk")
	turn()
	var race: Dictionary = f.registry.races[0]
	f.evolution.advance(race.id, "verdant", race.name, race.demonym)
	var state: Dictionary = root.get_node("SessionController").capture_state()
	state.entities.races[0].evolutions[0].deity_id = 42
	check(not root.get_node("SaveManager").validate_state(state), "non-text evolution patron rejects without script error")
	f = await evolution_fixture()
	realm(f, 700, "Legacyfolk")
	turn()
	state = root.get_node("SessionController").capture_state()
	state.entities.races[0].erase("procreation_rate")
	check(root.get_node("SaveManager").validate_state(state), "legacy race with defaulted procreation remains valid")
	f.registry.restore_entities(state.entities)
	race = f.registry.races[0]
	var p: Dictionary = f.evolution.preview(race.id, "verdant", race.name, race.demonym)
	check(not p.is_empty() and p.rate_before == 1.0, "legacy procreation default can preview evolution")