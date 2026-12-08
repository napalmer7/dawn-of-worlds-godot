extends "res://tests/test_catastrophes.gd"
## Reuse isolated world/turn/settlement fixtures; run only the orders suite.
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://order_tests_" + str(Time.get_ticks_usec())
	var f = await order_fixture()
	check(f.orders != null, "world owns an authoritative orders service")
	if f.orders != null:
		await founding_scenarios()
		await command_scenarios_orders()
		await effects_and_saves()
		await edge_scenarios()
		await validation_and_ui()
		completed = true
	check(completed, "all order scenarios completed")
	print("Order tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func order_fixture() -> Dictionary:
	var f = await disaster_fixture()
	f["orders"] = current_scene.get_node_or_null("Orders")
	return f

func founding_scenarios() -> void:
	var f = await order_fixture()
	var civ = realm(f, 700, "Wardens")
	var city: Dictionary = f.registry.cities[0]
	turn()
	var before = f.registry.capture_entities()
	check(f.orders.founding_error(city.id, "knightly", "Sunwardens").is_empty() and before == f.registry.capture_entities(), "founding validation is pure")
	f.manager.current_age = 1
	check(f.orders.establish_order(city.id, "knightly", "Sunwardens").is_empty(), "Age1 cannot found orders")
	f.manager.current_age = 2
	turn("player_deity", 5)
	check(f.orders.establish_order(city.id, "knightly", "Sunwardens").is_empty(), "unaffordable founding rejected")
	turn("solaria")
	check(f.orders.establish_order(city.id, "knightly", "Sunwardens", "", "solaria").is_empty(), "foreign city cannot host an order")
	turn()
	for pair in [["unknown", "Valid"], ["knightly", " "], ["knightly", "x".repeat(81)], ["knightly", "Bad\nName"]]:
		check(f.orders.establish_order(city.id, pair[0], pair[1]).is_empty(), "invalid role/name rejected")
	var attempts = [0]
	var reentry = func(_id, _power, _delta):
		attempts[0] += 1
		f.orders.establish_order(city.id, "knightly", "Sunwardens")
	root.get_node("EventBus").deity_power_changed.connect(reentry, CONNECT_ONE_SHOT)
	for kind in ["knightly", "religious", "arcane", "druidic", "syndicate"]:
		var power = f.manager.get_deity_by_id("player_deity").power
		var wealth = city.wealth
		var order: Dictionary = f.orders.establish_order(city.id, kind, kind.capitalize() + " Circle", "Guard the realm")
		check(not order.is_empty() and order.civ_id == civ.id and order.city_id == city.id and order.creator_deity_id == "player_deity", kind + " has saved ownership/host links")
		check(f.manager.get_deity_by_id("player_deity").power == power - 6 and city.wealth == wealth + (35 if kind == "syndicate" else 15), kind + " costs six and grants actual founding wealth")
		check(f.orders.establish_order(city.id, kind, "Another " + kind).is_empty(), "one role per realm prevents stacking")
	check(attempts[0] == 1 and f.registry.orders.size() == 5, "callback cannot duplicate founding")
	check(city.wealth == 95 and city.wall_defense == 0, "five roles grant95 total wealth without copying passive wall stats")
	var other = realm(f, 701, "Neighbors")
	turn()
	check(f.orders.establish_order(f.registry.cities[1].id, "knightly", "KNIGHTLY CIRCLE").is_empty(), "case-insensitive order names are unique")
	f.manager.current_age = 3
	turn("player_deity", 4)
	check(not f.orders.establish_order(f.registry.cities[1].id, "knightly", "Second Host").is_empty() and f.manager.get_deity_by_id("player_deity").power == 0, "Age3 founding costs exactly four")

func command_scenarios_orders() -> void:
	for kind in ["knightly", "religious", "arcane", "druidic", "syndicate"]:
		var f = await order_fixture()
		var civ = realm(f, 700, "Wardens")
		var city: Dictionary = f.registry.cities[0]
		f.grid.cells[700].fertility = 0.5
		turn()
		var order: Dictionary = f.orders.establish_order(city.id, kind, kind + " Circle")
		var army: Dictionary = f.military.muster(city.id)
		army.fatigue = 2
		var target = army.id if kind == "knightly" else ""
		turn("player_deity", 2)
		check(not f.orders.command_order(order.id, target), kind + " command rejects insufficient power")
		turn()
		var before = f.registry.capture_entities()
		check(f.orders.command_error(order.id, target).is_empty() and before == f.registry.capture_entities(), kind + " command preview is pure")
		var wealth = city.wealth
		check(f.orders.command_order(order.id, target) and f.manager.get_deity_by_id("player_deity").power == 97 and order.last_command_round == f.manager.current_round, kind + " command costs3 and records cooldown")
		check(not f.orders.command_order(order.id, target) and f.manager.get_deity_by_id("player_deity").power == 97, kind + " command cannot repeat this round")
		if kind == "knightly": check(army.fatigue == 0 and army.last_moved_round == 0 and army.last_battle_round == 0, "Rally clears fatigue without resetting timing")
		if kind == "religious": check(civ.alignment == 1, "Consecrate shifts alignment by one")
		if kind == "arcane": check(city.wall_defense == 1, "Arcane command repairs base walls")
		if kind == "druidic": check(is_equal_approx(f.grid.cells[700].fertility, 0.6), "Restore grove increases base fertility")
		if kind == "syndicate": check(city.wealth == wealth + 15, "Trade mission adds actual wealth")
		f.manager.current_round += 1
		f.manager.current_age = 3
		turn("player_deity", 2)
		army.fatigue = 1
		civ.alignment = 0
		check(f.orders.command_order(order.id, target) and f.manager.get_deity_by_id("player_deity").power == 0, kind + " Age3 command costs exactly two")
		f.manager.current_round += 1
		turn()
		army.fatigue = 0
		civ.alignment = 1
		city.wall_defense = 3
		city.wealth = 2147483647
		f.grid.cells[700].fertility = 1.0
		check(not f.orders.command_order(order.id, target) and f.manager.get_deity_by_id("player_deity").power == 100, kind + " capped/no-effect command costs nothing")
		city.is_ruined = true
		check(not f.orders.command_order(order.id, target), kind + " ruined chapter cannot command")

func effects_and_saves() -> void:
	var f = await order_fixture()
	var civ = realm(f, 700, "Keepers")
	turn()
	var city: Dictionary = f.registry.cities[0]
	f.grid.cells[700].fertility = 0.5
	for kind in ["knightly", "religious", "arcane", "druidic", "syndicate"]: f.orders.establish_order(city.id, kind, kind + " Circle")
	var effects: Dictionary = f.orders.effects(civ.id, city.id)
	check(effects.attack == 1 and effects.defense == 2 and effects.city_defense == 2 and effects.fertility_multiplier == 1.3 and effects.wealth_income == 5, "all five active role effects are derived")
	var participant: Dictionary = f.military._participant(civ.id, {}, city, false)
	check(participant.get("order_bonus", -1) == 4, "host defense combines realm and chapter order bonuses")
	check(f.military._participant(civ.id, {}, {}, true).get("order_bonus", -1) == 1, "realm army attack uses knightly role")
	var report: Dictionary = f.combat.calculate_battle({"order_bonus": 1}, {"order_bonus": 4}, f.grid.cells[700], 7, 7)
	check(report.attacker_total == 8 and report.defender_total == 11 and report.get("attacker_orders", -1) == 1 and report.get("defender_orders", -1) == 4, "combat reports expose separate order terms")
	var geo = current_scene.get_node("Geopolitics")
	check(is_equal_approx(geo.growth_rate(f.grid.cells[700], f.registry.races[0], civ), 0.132), "druidic effective fertility feeds actual growth")
	var wealth = city.wealth
	f.manager.active_deity_index = f.manager.turn_order.size()
	geo.simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	check(city.wealth == wealth + 5 and city.last_growth == 66, "syndicate income and druidic growth occur at round completion")
	check(not geo.simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year) and city.wealth == wealth + 5, "repeat simulation cannot duplicate order income")
	f.manager.current_round += 1
	turn()
	var order: Dictionary = f.registry.orders[4]
	f.orders.command_order(order.id)
	var session = root.get_node("SessionController")
	check(session.save_current_game(), "orders, benefits and command cooldown save")
	var id = session.current_save_id
	var expected = f.registry.capture_entities()
	check(session.load_game(id), "orders reload")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == expected, "reload preserves records and never grants founding/command wealth again")
	check(session.return_to_menu(), "orders return to menu")
	await settle()
	check(session.continue_game(), "orders Continue")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == expected, "Continue preserves cooldown and wealth")
	f = await order_fixture()
	civ = realm(f, 700, "Remnants")
	add_city(f, civ, 800)
	turn()
	order = f.orders.establish_order(f.registry.cities[0].id, "knightly", "Lost Chapter")
	f.disaster.unleash_catastrophe(700, "deluge")
	effects = f.orders.effects(civ.id, f.registry.cities[0].id)
	check(effects.attack == 0 and effects.city_defense == 0 and not f.orders.is_active(order), "destroyed chapter becomes dormant despite surviving realm")
	check(not f.orders.command_order(order.id), "dormant historical order cannot command")
	check(session.save_current_game(), "dormant order in sunken ruins saves")

func validation_and_ui() -> void:
	var f = await order_fixture()
	var civ = realm(f, 700, "Writers")
	var foreign = realm(f, 701, "Sunfolk", "solaria")
	turn()
	var city: Dictionary = f.registry.cities[0]
	var order: Dictionary = f.orders.establish_order(city.id, "arcane", "First College")
	var Registry = load("res://scripts/simulation/civilization_registry.gd")
	var entities = f.registry.capture_entities()
	check(Registry.validate_entities(entities, f.grid.cells, f.manager.turn_order), "order records validate")
	for pair in [["type", "bad"], ["city_id", f.registry.cities[1].id], ["civ_id", foreign.id], ["creator_deity_id", "solaria"], ["last_command_round", -1], ["name", "x".repeat(81)], ["description", "bad\ncreed"]]:
		var bad = entities.duplicate(true)
		bad.orders[0][pair[0]] = pair[1]
		check(not Registry.validate_entities(bad, f.grid.cells, f.manager.turn_order), "invalid order field rejected: " + pair[0])
	var duplicate = entities.duplicate(true)
	duplicate.orders.append(duplicate.orders[0].duplicate(true))
	check(not Registry.validate_entities(duplicate, f.grid.cells, f.manager.turn_order), "duplicate orders rejected")
	var legacy = entities.duplicate(true)
	legacy.erase("orders")
	check(Registry.validate_entities(legacy, f.grid.cells, f.manager.turn_order), "old saves without orders remain valid")
	f.registry.restore_entities(legacy)
	check(f.registry.orders.is_empty(), "legacy restore produces empty orders")
	f.registry.restore_entities(entities)
	f.registry.orders[0].name = " First College "
	check(not f.orders.founding_error(city.id, "religious", "FIRST COLLEGE").is_empty(), "padded saved titles cannot bypass normalized duplicate checks")
	f.registry.orders[0].name = "First College"
	var state = root.get_node("SessionController").capture_state()
	state.entities.orders[0].last_command_round = f.manager.current_round + 1
	check(not root.get_node("SaveManager").validate_state(state), "future command cooldown is rejected")
	var attempts = [0]
	var callback = func(_id, _power, _delta):
		attempts[0] += 1
		f.orders.command_order(order.id)
	root.get_node("EventBus").deity_power_changed.connect(callback, CONNECT_ONE_SHOT)
	var power = f.manager.get_deity_by_id("player_deity").power
	check(f.orders.command_order(order.id) and attempts[0] == 1 and f.manager.get_deity_by_id("player_deity").power == power - 3 and f.registry.cities[0].wall_defense == 1, "callback cannot duplicate paid command")
	turn("solaria")
	check(not f.orders.command_order(order.id, "", "solaria"), "foreign actor cannot command an order")
	turn()
	var hud = current_scene.get_node("HUD")
	check(hud.get("orders_dialog") != null and hud.get("orders_button") != null, "HUD exposes orders management")
	if hud.get("orders_dialog") == null: return
	var panel = hud.orders_dialog
	var snapshot = root.get_node("SessionController").capture_state()
	hud.orders_button.pressed.emit()
	await settle()
	check(panel.visible and panel.city_picker.item_count == 1 and panel.order_picker.item_count == 1, "orders selectors expose only owned records")
	panel.close_button.pressed.emit()
	await settle()
	check(root.get_node("SessionController").capture_state() == snapshot, "free browsing and closing preserve all saved state")
	hud.orders_button.pressed.emit()
	await settle()
	panel.type_picker.select(1)
	panel.type_picker.item_selected.emit(1)
	panel.name_field.text = "The Sacred Dawn"
	panel.name_field.text_changed.emit(panel.name_field.text)
	check(not panel.found_button.disabled and panel.found_button.text.contains("6 Power"), "valid form enables canonical founding price")
	power = f.manager.get_deity_by_id("player_deity").power
	panel.found_button.pressed.emit()
	await settle()
	check(f.registry.orders.size() == 2 and f.manager.get_deity_by_id("player_deity").power == power - 6, "Found button commits actual order")
	check(panel.selected_order == f.registry.orders[1].id and not panel.command_button.disabled, "new order selected with its real command")
	check(panel.scroll.get_global_rect().encloses(panel.order_picker.get_global_rect()), "founding keeps the selected order visible in its command section")
	panel.command_button.pressed.emit()
	await settle()
	check(f.registry.civilizations[0].alignment == 1 and panel.command_button.disabled and panel.command_hint.text.contains("round"), "Command button changes state and displays cooldown")
	check(f.grid.selected_indices == [700] and f.grid.ripple_scope == "cascade", "order actions preserve map selection and scope")
	panel.type_picker.select(3)
	panel.type_picker.item_selected.emit(3)
	panel.name_field.text = "New Grove"
	panel.name_field.text_changed.emit(panel.name_field.text)
	turn("player_deity", 5)
	root.get_node("EventBus").deity_power_changed.emit("player_deity", 5, 0)
	await settle()
	check(panel.found_button.disabled and panel.founding_hint.text.contains("6 power"), "live power changes update form affordability")
	f.manager.current_age = 3
	turn("player_deity", 4)
	panel.refresh_state()
	check(not panel.found_button.disabled and panel.found_button.text.contains("4 Power") and panel.command_button.text.contains("2 Power"), "Age3 UI prices agree with shared costs")
	f.manager.is_game_active = false
	panel.refresh_state()
	check(panel.found_button.disabled and panel.command_button.disabled, "inactive world cannot found or command through UI")
	f.manager.is_game_active = true
	f.registry.orders[0].name = "W".repeat(80)
	f.registry.cities[0].name = "C".repeat(64)
	f.grid.cells[700].city_name = f.registry.cities[0].name
	for dimensions in [Vector2i(1280, 720), Vector2i(800, 480)]:
		panel.hide()
		root.size = dimensions
		await settle()
		hud.orders_button.pressed.emit()
		await settle()
		check(panel.size.x <= dimensions.x - 20 and panel.size.y <= dimensions.y - 20 and panel.close_button.get_global_rect().end.y <= panel.size.y, "order management fits " + str(dimensions))
		panel.close_button.grab_focus()
		check(panel.close_button.has_focus(), "keyboard reaches Close")
	panel.hide()
	await settle()
	root.size = Vector2i(1280, 720)
	hud.powers_panel.category_buttons["Miracles"].pressed.emit()
	hud.powers_panel.orders_button.pressed.emit()
	check(panel.visible, "Miracles opens orders management")
	panel.hide()

func edge_scenarios() -> void:
	var f = await order_fixture()
	var own = realm(f, 700, "Dawnfolk")
	var allied = realm(f, 701, "Moonfolk")
	turn()
	var own_army: Dictionary = f.military.muster(f.registry.cities[0].id)
	var allied_army: Dictionary = f.military.muster(f.registry.cities[1].id)
	allied_army.fatigue = 2
	var knights: Dictionary = f.orders.establish_order(f.registry.cities[0].id, "knightly", "Dawn Knights")
	check(not f.orders.command_order(knights.id, allied_army.id), "Rally cannot target another same-deity realm's army")
	check(not f.orders.command_order("missing") and not f.orders.command_order(knights.id, "missing"), "missing order and army rejected")
	f.manager.current_age = 1
	check(not f.orders.command_order(knights.id, own_army.id), "Age1 command locked")
	f.manager.current_age = 2
	# A defending allied army uses the actual host's chapter, not its origin realm.
	check(f.military._participant(allied.id, allied_army, f.registry.cities[0], false).order_bonus == 2, "allied garrison receives actual host-city chapter defense")
	check(f.military._participant(own.id, own_army, f.registry.cities[1], false).order_bonus == 0, "host-city chapter defense does not leak to another city")
	var host: Dictionary = f.registry.cities[0]
	host.wealth = 2147483642
	var syndicate: Dictionary = f.orders.establish_order(host.id, "syndicate", "Last Coin")
	check(host.wealth == 2147483647, "founding wealth saturates safely at integer cap")
	check(not f.orders.command_order(syndicate.id), "no-effect trade cannot charge at wealth cap")
	host.wealth = 2147483642
	check(f.orders.command_order(syndicate.id) and host.wealth == 2147483647, "trade grants actual remaining capacity without overflow")
	var druids: Dictionary = f.orders.establish_order(host.id, "druidic", "High Grove")
	f.grid.cells[700].fertility = 0.9
	check(is_equal_approx(current_scene.get_node("Geopolitics").growth_rate(f.grid.cells[700], f.registry.races[0], own), 0.16), "druidic fertility is capped before calculating growth")
	var reviewed: Dictionary = f.disaster.preview(700, "meteor")
	f.orders.command_order(druids.id)
	var power = f.manager.get_deity_by_id("player_deity").power
	check(f.disaster.unleash_catastrophe(700, "meteor", "player_deity", reviewed.signature).is_empty() and f.manager.get_deity_by_id("player_deity").power == power, "order command invalidates an earlier disaster forecast")
	# Actual march/battle consumes live order bonuses and records them.
	var foe = realm(f, 702, "Rivals", "solaria")
	turn()
	f.registry.armies.erase(allied_army)
	own_army.cell_index = 701
	f.military.order_march(own_army.id, 702)
	f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
	simulate(f)
	check(f.military.last_report.attacker_orders == 1 and f.military.last_report.attacker_total == 13, "actual battle uses and records knightly attack")
	var BattleReport = load("res://scripts/simulation/battle_report.gd")
	var legacy_report: Dictionary = f.military.last_report.duplicate(true)
	legacy_report.erase("attacker_orders")
	legacy_report.erase("defender_orders")
	check(BattleReport.is_valid(legacy_report), "earlier battle reports without order fields stay compatible")
	legacy_report["defender_orders"] = "bad"
	check(not BattleReport.is_valid(legacy_report), "malformed order bonus in a saved battle report rejected")
	turn()
	var wealth = host.wealth
	f.disaster.unleash_catastrophe(700, "deluge")
	f.manager.current_round += 1
	f.manager.active_deity_index = f.manager.turn_order.size()
	current_scene.get_node("Geopolitics").simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	check(host.wealth == wealth and f.orders.effects(own.id, host.id).wealth_income == 0, "ruined chapter earns no syndicate income")
