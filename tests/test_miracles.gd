extends "res://tests/test_orders.gd"
## Reuse isolated world/turn fixtures; run only the miracle suite.
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://miracle_tests_" + str(Time.get_ticks_usec())
	var f = await miracle_fixture()
	check(f.miracles != null and f.miracles.has_method("preview"), "world owns real miracle weaving service")
	if f.miracles != null and f.miracles.has_method("preview"):
		await weaving_scenarios()
		await lifecycle_scenarios()
		await destruction_and_saves()
		await miracle_edge_scenarios()
		await validation_and_miracle_ui()
		completed = true
	check(completed, "all miracle scenarios completed")
	print("Miracle tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func miracle_fixture() -> Dictionary:
	var f = await order_fixture()
	f["miracles"] = current_scene.get_node_or_null("Miracles")
	return f

func finish_round(f: Dictionary) -> void:
	f.manager.active_deity_index = f.manager.turn_order.size()
	f.military.simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	current_scene.get_node("Geopolitics").simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	f.miracles.expire_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	f.manager.current_round += 1
	turn()

func weaving_scenarios() -> void:
	for age in [1, 2, 3]:
		var f = await miracle_fixture()
		land(f, [700])
		f.grid.cells[700].fertility = 0.2
		f.manager.current_age = age
		turn("player_deity", 5)
		var state = root.get_node("SessionController").capture_state()
		var preview: Dictionary = f.miracles.preview(700, "blessing_of_abundance", "Spring's Return", 3)
		check(not preview.is_empty() and state == root.get_node("SessionController").capture_state(), "preview is pure in age " + str(age))
		check(preview.fertility_before == 0.2 and preview.fertility_after == 1.0 and preview.expires_after_round == 8, "forecast shows fertility and exact expiry")
		var record: Dictionary = f.miracles.weave_miracle(700, "blessing_of_abundance", "Spring's Return", 3, "", "player_deity", preview.signature)
		check(not record.is_empty() and f.manager.get_deity_by_id("player_deity").power == 0 and f.registry.miracles.size() == 1, "cast costs exactly5 in age " + str(age))
		check(f.grid.cells[700].fertility == 0.2 and record.created_round == 6 and record.expires_after_round == 8, "miracle preserves base data and records lifetime")
	var f = await miracle_fixture()
	land(f, [700])
	f.grid.cells[700].fertility = 0.2
	for invalid in [[-1, "blessing_of_abundance", "Name", 1], [1152, "blessing_of_abundance", "Name", 1], [700, "bad", "Name", 1], [700, "blessing_of_abundance", " ", 1], [700, "blessing_of_abundance", "x".repeat(81), 1], [700, "blessing_of_abundance", "Name", 0], [700, "blessing_of_abundance", "Name", 4]]:
		check(f.miracles.weave_miracle(invalid[0], invalid[1], invalid[2], invalid[3]).is_empty(), "invalid miracle request rejected")
	check(f.miracles.weave_miracle(100, "blessing_of_abundance", "Sea Garden", 1).is_empty(), "underwater land blessing rejected")
	check(f.miracles.weave_miracle(700, "holy_sanctuary", "Ward", 1).is_empty() and f.miracles.weave_miracle(700, "leyline_conflux", "Leyline", 1).is_empty(), "city effects require a living settlement")
	turn("player_deity", 4)
	check(f.miracles.weave_miracle(700, "blessing_of_abundance", "Garden", 1).is_empty(), "unaffordable cast rejected")
	turn("solaria")
	check(f.miracles.weave_miracle(700, "blessing_of_abundance", "Garden", 1).is_empty(), "inactive actor cannot cast")
	turn()
	var p: Dictionary = f.miracles.preview(700, "blessing_of_abundance", "Garden", 1)
	check(f.miracles.weave_miracle(700, "blessing_of_abundance", "Other Name", 1, "", "player_deity", p.signature).is_empty(), "review binds custom title")
	check(f.miracles.weave_miracle(700, "blessing_of_abundance", "Garden", 2, "", "player_deity", p.signature).is_empty(), "review binds duration")
	var attempts = [0]
	var callback = func(_id, _power, _delta):
		attempts[0] += 1
		f.miracles.weave_miracle(700, "blessing_of_abundance", "Nested", 1)
		f.manager.end_turn("player_deity")
	root.get_node("EventBus").deity_power_changed.connect(callback, CONNECT_ONE_SHOT)
	var record: Dictionary = f.miracles.weave_miracle(700, "blessing_of_abundance", "Garden", 1)
	check(not record.is_empty() and attempts[0] == 1 and f.registry.miracles.size() == 1 and f.manager.get_deity_by_id("player_deity").power == 95 and f.manager.current_round == 6, "callbacks cannot duplicate cast or hand off turn")
	check(f.miracles.weave_miracle(700, "blessing_of_abundance", "Duplicate", 1).is_empty(), "active miracles cannot stack or renew")

func lifecycle_scenarios() -> void:
	for duration in [1, 2, 3]:
		var f = await miracle_fixture()
		var civ = realm(f, 700, "Growers")
		f.grid.cells[700].fertility = 0.2
		turn()
		var record: Dictionary = f.miracles.weave_miracle(700, "blessing_of_abundance", "Abundance", duration)
		var geo = current_scene.get_node("Geopolitics")
		check(is_equal_approx(geo.effective_fertility(f.grid.cells[700], civ), 1.0), "abundance enters actual fertility calculation")
		f.manager.active_deity_index = f.manager.turn_order.size()
		check(not f.miracles.expire_round(6, 2, 3000), "cannot expire before combat/demographic simulation")
		for n in duration:
			finish_round(f)
			check(f.registry.miracles.size() == (0 if n == duration - 1 else 1), "duration consumes one completed round")
		check(f.registry.cities[0].population > 500 and f.registry.cities[0].last_growth > 0, "blessing benefits final demographic round before expiry")
		check(f.grid.cells[700].fertility == 0.2 and is_equal_approx(geo.effective_fertility(f.grid.cells[700], civ), 0.2), "expiry removes only derived benefit")
	var f = await miracle_fixture()
	var civ = realm(f, 700, "Grovefolk")
	turn()
	f.grid.cells[700].fertility = 0.2
	var druids: Dictionary = f.orders.establish_order(f.registry.cities[0].id, "druidic", "Grovekeepers")
	f.miracles.weave_miracle(700, "blessing_of_abundance", "Blessing", 1)
	f.orders.command_order(druids.id)
	finish_round(f)
	check(is_equal_approx(f.grid.cells[700].fertility, 0.3) and is_equal_approx(current_scene.get_node("Geopolitics").effective_fertility(f.grid.cells[700], civ), 0.39), "expiry preserves a base-fertility change made during the blessing")
	f = await miracle_fixture()
	civ = realm(f, 700, "Scholars")
	turn()
	var city: Dictionary = f.registry.cities[0]
	f.miracles.weave_miracle(700, "leyline_conflux", "Arcane Exchange", 1)
	var wealth = city.wealth
	finish_round(f)
	check(city.wealth == wealth + 10 and f.registry.miracles.is_empty(), "leyline pays its final income before expiring")
	# Actual End Turn must place expiry after the battle using a rival city's gift.
	f = await miracle_fixture()
	realm(f, 700, "Invaders")
	realm(f, 701, "Rivals", "solaria")
	turn()
	var army: Dictionary = f.military.muster(f.registry.cities[0].id)
	check(not f.miracles.weave_miracle(701, "holy_sanctuary", "A Gift of Peace", 1).is_empty(), "positive gift can bless a rival city")
	f.military.order_march(army.id, 701)
	f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
	f.combat.attacker_roll = 7
	f.combat.defender_roll = 7
	f.manager.end_turn("player_deity")
	await settle()
	check(f.military.last_report.get("defender_miracles", -1) == 2 and f.military.last_report.defender_total == 9 and f.registry.armies.is_empty(), "real battle consumes sanctuary defense")
	check(f.registry.miracles.is_empty() and f.manager.current_round == 7, "one-round sanctuary expires after the battle")

func destruction_and_saves() -> void:
	var f = await miracle_fixture()
	var civ = realm(f, 700, "Keepers")
	turn()
	f.grid.cells[700].fertility = 0.2
	var record: Dictionary = f.miracles.weave_miracle(700, "blessing_of_abundance", "Three Springs", 3)
	var session = root.get_node("SessionController")
	check(session.save_current_game(), "active blessing saves")
	var id = session.current_save_id
	var expected = f.registry.capture_entities()
	check(session.load_game(id), "active blessing reloads")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == expected, "reload never consumes duration or grants effects twice")
	check(session.return_to_menu(), "blessing returns to menu")
	await settle()
	check(session.continue_game(), "blessing Continue")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").miracles[0].expires_after_round == 8, "Continue preserves expiry")
	f = await miracle_fixture()
	land(f, [700])
	f.grid.cells[700].fertility = 0.2
	f.miracles.weave_miracle(700, "blessing_of_abundance", "Shore Garden", 3)
	var targets: Array[int] = [700]
	check(f.grid.shape_land("player_deity", targets, "sink_ocean", "pinpoint") and f.registry.miracles.is_empty(), "submerging empty blessed land cancels its miracle")
	f = await miracle_fixture()
	civ = realm(f, 700, "Lastfolk")
	f.miracles.weave_miracle(700, "holy_sanctuary", "Last Ward", 3)
	var forecast: Dictionary = f.disaster.preview(700, "deluge")
	check(forecast.report.get("removed_miracles", []).size() == 1, "catastrophe forecast includes blessing cancellation")
	var report: Dictionary = f.disaster.unleash_catastrophe(700, "deluge")
	check(f.registry.miracles.is_empty() and report.get("removed_miracles", []).size() == 1, "catastrophe commits the reviewed cancellation")

func miracle_edge_scenarios() -> void:
	var f = await miracle_fixture()
	var civ = realm(f, 700, "Gardens")
	turn()
	f.grid.cells[700].fertility = 1.0
	check(f.miracles.weave_miracle(700, "blessing_of_abundance", "Unneeded Rain", 1).is_empty(), "fertility cap rejects a no-effect blessing")
	f.grid.cells[700].fertility = 0.9
	f.orders.establish_order(f.registry.cities[0].id, "druidic", "Full Grove")
	check(f.miracles.weave_miracle(700, "blessing_of_abundance", "Redundant Rain", 1).is_empty(), "existing druidic cap also prevents wasteful abundance")
	for invalid in [1.5, "2", true]: check(f.miracles.weave_miracle(700, "holy_sanctuary", "Bad Duration", invalid).is_empty(), "nonintegral/non-numeric duration rejected")
	var city: Dictionary = f.registry.cities[0]
	civ.tech_tiers.philosophy = 2
	city.wealth = 2147483644
	check(f.miracles.weave_miracle(700, "leyline_conflux", "Full Vault", 1).is_empty(), "existing income that fills capacity rejects redundant leyline")
	city.wealth = 2147483639
	var p: Dictionary = f.miracles.preview(700, "leyline_conflux", "Last Coins", 1)
	check(p.income_before == 5 and p.income_after == 8, "leyline forecast shows actual capacity-limited income")
	f.miracles.weave_miracle(700, "leyline_conflux", "Last Coins", 1)
	finish_round(f)
	check(city.wealth == 2147483647, "combined knowledge and miracle income saturate safely")
	f = await miracle_fixture()
	land(f, [700])
	f.grid.cells[700].fertility = 0.2
	f.miracles.weave_miracle(700, "blessing_of_abundance", "Land's Gift", 3)
	var recipient = realm(f, 700, "Newcomers", "solaria")
	check(is_equal_approx(current_scene.get_node("Geopolitics").effective_fertility(f.grid.cells[700], recipient), 1.0), "later settlers inherit an existing land blessing")
	var power = f.manager.get_deity_by_id("solaria").power
	check(f.miracles.weave_miracle(700, "holy_sanctuary", "Overwrite", 1, "", "solaria").is_empty() and f.manager.get_deity_by_id("solaria").power == power, "a different caster cannot overwrite an active cell blessing")
	turn()
	var Registry = load("res://scripts/simulation/civilization_registry.gd")
	check(Registry.validate_entities(f.registry.capture_entities(), f.grid.cells, f.manager.turn_order), "inherited land blessing retains valid unanchored links")
	f = await miracle_fixture()
	land(f, [700])
	f.grid.cells[700].fertility = 0.2
	f.manager.current_age = 1
	f.manager.current_round = 5
	f.manager.age_round = 5
	f.manager.current_year = 2500
	f.miracles.weave_miracle(700, "blessing_of_abundance", "Across the Ages", 3)
	f.manager.end_turn("player_deity")
	await settle()
	check(f.manager.current_age == 2 and f.manager.current_round == 6 and f.registry.miracles.size() == 1 and f.registry.miracles[0].expires_after_round == 7, "epoch transition does not reset or double-consume duration")
	finish_round(f)
	finish_round(f)
	check(f.registry.miracles.is_empty() and f.manager.current_round == 8, "cross-age miracle expires after its third completion")
	var count = current_scene.get_node("Chronicler").history_log.size()
	check(not f.miracles.expire_round(7, f.manager.current_age, f.manager.current_year) and current_scene.get_node("Chronicler").history_log.size() == count, "repeated expiry cannot repeat history or consume another round")
	f = await miracle_fixture()
	realm(f, 700, "Siegers")
	realm(f, 701, "Lastfolk", "solaria")
	turn()
	var army: Dictionary = f.military.muster(f.registry.cities[0].id)
	f.miracles.weave_miracle(701, "holy_sanctuary", "Last Ward", 3)
	f.military.order_march(army.id, 701)
	f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
	f.manager.end_turn("player_deity")
	await settle()
	check(f.registry.miracles.is_empty() and f.military.last_report.get("removed_miracles", []).size() == 1 and f.military.last_report.defender_miracles == 2, "city sack ends its sanctuary after applying it to battle")
	var BattleReport = load("res://scripts/simulation/battle_report.gd")
	var report: Dictionary = f.military.last_report.duplicate(true)
	report.erase("attacker_miracles")
	report.erase("defender_miracles")
	report.erase("removed_miracles")
	check(BattleReport.is_valid(report), "legacy battle reports without miracle terms remain valid")
	report["removed_miracles"] = [{}]
	check(not BattleReport.is_valid(report), "malformed battle cancellation details rejected")
	# Disasters cancel only unsuitable recipients, not every valid blessing in range.
	f = await miracle_fixture()
	land(f, [700])
	f.grid.cells[700].terrain = "forest"
	f.grid.cells[700].fertility = 0.2
	f.miracles.weave_miracle(700, "blessing_of_abundance", "Fireproof Promise", 3)
	var forecast: Dictionary = f.disaster.preview(700, "wildfire")
	check(forecast.report.get("removed_miracles", []).is_empty(), "forecast preserves abundance on land that stays suitable after wildfire")
	f.disaster.unleash_catastrophe(700, "wildfire")
	check(f.registry.miracles.size() == 1 and f.grid.cells[700].terrain == "plains" and f.grid.cells[700].fertility == 0.1 and f.miracles.effects(700).fertility_override == 1.0, "wildfire changes base terrain while a suitable blessing continues")
	f = await miracle_fixture()
	civ = realm(f, 703, "Fringefolk")
	add_city(f, civ, 800, 900)
	land(f, [700])
	turn()
	f.miracles.weave_miracle(703, "holy_sanctuary", "Harbor's Ward", 3)
	forecast = f.disaster.preview(700, "wildfire")
	check(forecast.report.get("removed_miracles", []).is_empty(), "forecast preserves sanctuary in a surviving fringe city")
	f.disaster.unleash_catastrophe(700, "wildfire")
	check(f.registry.miracles.size() == 1 and not f.registry.cities[0].is_ruined and f.miracles.effects(703).defense == 2, "surviving recipient keeps its ward for remaining duration")

func validation_and_miracle_ui() -> void:
	var f = await miracle_fixture()
	var civ = realm(f, 700, "Wardens")
	turn()
	f.grid.cells[700].fertility = 0.2
	var record: Dictionary = f.miracles.weave_miracle(700, "holy_sanctuary", "Sunward", 3)
	var Registry = load("res://scripts/simulation/civilization_registry.gd")
	var entities = f.registry.capture_entities()
	check(Registry.validate_entities(entities, f.grid.cells, f.manager.turn_order), "active miracle validates")
	for pair in [["effect", "bad"], ["cell_index", -1], ["city_id", "missing"], ["civ_id", "missing"], ["creator_deity_id", "missing"], ["duration_rounds", 4], ["expires_after_round", 7], ["name", " "], ["description", "bad\ntext"]]:
		var bad = entities.duplicate(true)
		bad.miracles[0][pair[0]] = pair[1]
		check(not Registry.validate_entities(bad, f.grid.cells, f.manager.turn_order), "invalid miracle field rejected: " + pair[0])
	var duplicate = entities.duplicate(true)
	duplicate.miracles.append(duplicate.miracles[0].duplicate(true))
	check(not Registry.validate_entities(duplicate, f.grid.cells, f.manager.turn_order), "duplicate cell blessings rejected")
	var state = root.get_node("SessionController").capture_state()
	state.entities.miracles[0].created_round = 7
	state.entities.miracles[0].expires_after_round = 9
	check(not root.get_node("SaveManager").validate_state(state), "future miracle rejected by saved-round validation")
	state = root.get_node("SessionController").capture_state()
	state.entities.miracles[0].created_round = 1
	state.entities.miracles[0].expires_after_round = 3
	check(not root.get_node("SaveManager").validate_state(state), "already expired miracle cannot survive a load")
	var legacy = entities.duplicate(true)
	legacy.erase("miracles")
	legacy.erase("last_miracle_round")
	check(Registry.validate_entities(legacy, f.grid.cells, f.manager.turn_order), "older saves need no miracle fields")
	f.registry.restore_entities(legacy)
	check(f.registry.miracles.is_empty() and f.registry.last_miracle_round == 0, "legacy restore has no synthetic blessings")
	var hud = current_scene.get_node("HUD")
	check(hud.get("miracle_dialog") != null and hud.get("miracles_button") != null, "HUD exposes miracle weaving controls")
	if hud.get("miracle_dialog") == null: return
	var panel = hud.miracle_dialog
	f.grid.selected_indices.assign([700])
	f.grid.ripple_scope = "regional"
	var snapshot = root.get_node("SessionController").capture_state()
	hud.miracles_button.pressed.emit()
	await settle()
	panel.name_field.text = "Garden of Dawn"
	panel.name_field.text_changed.emit(panel.name_field.text)
	check(panel.visible and panel.weave_button.disabled, "weaving requires explicit preview review")
	panel.review_button.pressed.emit()
	check(not panel.weave_button.disabled and panel.forecast_label.text.contains("1.00"), "review shows actual abundance effect")
	panel.close_button.pressed.emit()
	await settle()
	check(snapshot == root.get_node("SessionController").capture_state() and f.grid.miracle_preview_index == -1, "cancel clears preview without mutation")
	hud.miracles_button.pressed.emit()
	await settle()
	panel.review_button.pressed.emit()
	panel.name_field.text = "Changed Name"
	panel.weave_button.pressed.emit()
	check(f.registry.miracles.is_empty() and f.manager.get_deity_by_id("player_deity").power == 95, "same-frame unnotified form change cannot spend")
	panel.name_field.text_changed.emit(panel.name_field.text)
	panel.review_button.pressed.emit()
	f.grid.selected_indices.assign([701])
	f.grid.emit_selection_signal()
	panel.weave_button.pressed.emit()
	check(f.registry.miracles.is_empty(), "same-frame selection race cannot cast at reviewed old target")
	f.grid.selected_indices.assign([700])
	panel.refresh_state()
	panel.review_button.pressed.emit()
	panel.weave_button.pressed.emit()
	await settle()
	check(f.registry.miracles.size() == 1 and f.manager.get_deity_by_id("player_deity").power == 90 and not panel.visible, "Weave button creates a real five-power blessing")
	check(f.grid.selected_indices == [700] and f.grid.ripple_scope == "regional" and f.grid.miracle_preview_index == -1, "weaving preserves map controls and clears transient preview")
	hud.miracles_button.pressed.emit()
	await settle()
	check(panel.roster_label.text.contains("Changed Name") and panel.weave_button.disabled, "active roster shows saved blessing and duplicate lock")
	for dimensions in [Vector2i(1280, 720), Vector2i(800, 480)]:
		panel.hide()
		root.size = dimensions
		await settle()
		hud.miracles_button.pressed.emit()
		await settle()
		check(panel.size.x <= dimensions.x - 20 and panel.size.y <= dimensions.y - 20 and panel.close_button.get_global_rect().end.y <= panel.size.y, "miracle panel fits " + str(dimensions))
		panel.close_button.grab_focus()
		check(panel.close_button.has_focus(), "keyboard reaches miracle Close")
	panel.hide()
	await settle()
	root.size = Vector2i(1280, 720)
	hud.powers_panel.category_buttons["Miracles"].pressed.emit()
	hud.powers_panel.weave_button.pressed.emit()
	check(panel.visible, "Miracles powers opens the weaving panel")
	panel.hide()
