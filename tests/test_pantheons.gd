extends "res://tests/test_synthesis.gd"
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://pantheon_tests_" + str(Time.get_ticks_usec())
	check(ResourceLoader.exists("res://scripts/ai/pantheon.gd"), "pure pantheon model exists")
	if ResourceLoader.exists("res://scripts/ai/pantheon.gd"):
		await profiles_and_sessions()
		await profile_edges()
		await setup_controls()
		await persistence_edges()
		await order_name_edges()
	print("Pantheon tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
func profiles_and_sessions() -> void:
	var P = load("res://scripts/ai/pantheon.gd")
	var profiles: Array = P.generate(3, 42)
	check(profiles == P.generate(3, 42) and profiles.size() == 3 and P.valid_roster(profiles), "seeded generated pantheon is stable and valid")
	check(P.valid_roster([]) and P.defaults().size() == 6, "solo world and existing six presets supported")
	var session = root.get_node("SessionController")
	check(session.new_game(profiles), "custom pantheon starts")
	await settle()
	var gm = root.get_node("GameManager")
	check(gm.deities.size() == 4 and gm.turn_order.size() == 4, "custom council has player and selected NPCs")
	var saved_profiles: Array = []
	for deity in gm.deities:
		if not deity.is_player: saved_profiles.append(deity.ai_profile.duplicate(true))
	check(saved_profiles == profiles, "generated profiles enter live world unchanged")
	check(session.save_current_game() and session.load_game(session.current_save_id), "custom pantheon saves and loads")
	await settle()
	check(gm.deities.size() == 4 and gm.deities[1].ai_profile == profiles[0], "load preserves identities and preferences")
	check(session.continue_game(), "continue custom world")
	await settle()
	check(gm.deities[1].ai_profile == profiles[0], "continue never rerolls personalities")
	check(session.new_game([]), "solo world starts")
	await settle()
	check(gm.deities.size() == 1 and session.save_current_game(), "solo world saves with player-only initiative")
func profile_edges() -> void:
	var P = load("res://scripts/ai/pantheon.gd")
	var session = root.get_node("SessionController")
	var gm = root.get_node("GameManager")
	var p: Dictionary = P.generate(1, 77)[0]
	for pair in [["id", "player_deity"], ["name", ""], ["color", "not-a-color"], ["aggression", 101], ["patience", "bad"], ["traits", [42]], ["biomes", ["ocean"]], ["branches", ["martial"]], ["age_priorities", {}], ["spending_style", "bad"], ["reserve_power", -1], ["archetype_id", "missing"]]:
		var bad = p.duplicate(true)
		bad[pair[0]] = pair[1]
		check(not P.valid_profile(bad), "invalid NPC profile rejected: " + pair[0])
	check(not P.valid_roster([p, p.duplicate(true)]), "duplicate NPC identities rejected")
	var before = session.current_save_id
	check(not session.new_game([{}]) and session.current_save_id == before, "invalid new-world setup cannot replace session")
	seed(1234)
	var expected = randi()
	seed(1234)
	P.generate(10, 44)
	check(randi() == expected, "profile generator leaves simulation RNG untouched")
	p.spending_style = "spender"
	for age in p.age_priorities:
		for action in P.ACTIONS: p.age_priorities[age][action] = 0
	p.age_priorities["2"].create_race = 100
	session.new_game([p])
	await settle()
	var ai = current_scene.get_node("NpcDeityAI")
	var d = gm.get_deity_by_id(p.id)
	var reg = current_scene.get_node("CivilizationRegistry")
	gm.current_age = 2
	gm.turn_order.assign([p.id, "player_deity"])
	gm.active_deity_index = 0
	d.power = 100
	ai.execute_turn(d, 2)
	check(reg.civilizations.size() == 1 and reg.civilizations[0].creator_deity_id == p.id, "generated deity acts without hardcoded ID")
	check(reg.races[0].archetype_id == p.archetype_id, "NPC founding uses actual preferred racial archetype")
	for action in ["advance_civ", "advance_race", "create_order", "custom_miracle", "create_avatar", "command_avatar"]:
		for key in P.ACTIONS: d.ai_profile.age_priorities["2"][key] = 0
		d.ai_profile.age_priorities["2"][action] = 100
		gm.active_deity_index = 0
		d.power = 100
		if action == "command_avatar": reg.miracles.clear()
		ai.execute_turn(d, 2)
		check(d.power < 100 and ai.last_turn_result.actions >= 1, "configured priority executes shared service: " + action)
	var state: Dictionary = session.capture_state()
	check(root.get_node("SaveManager").validate_state(state), "custom profiles and real actions remain valid together")
	for deity in state.manager.deities: deity.erase("ai_profile")
	check(root.get_node("SaveManager").validate_state(state), "legacy council without optional profiles accepted")
	check(session.save_current_game(), "NPC effects save without replay")
	var entities = reg.capture_entities()
	session.load_game(session.current_save_id)
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "loading never re-executes NPC spending")

func setup_controls() -> void:
	check(ResourceLoader.exists("res://scripts/ui/pantheon_setup.gd"), "new-world pantheon editor exists")
	if not ResourceLoader.exists("res://scripts/ui/pantheon_setup.gd"): return
	var session = root.get_node("SessionController")
	check(session.return_to_menu(), "return to start menu for setup")
	await settle()
	var menu = current_scene
	menu.new_button.pressed.emit()
	await settle()
	check(menu.setup_dialog.visible and menu.setup_dialog.profiles.size() == 6, "New Game opens editable preset council")
	var setup = menu.setup_dialog
	var old_id = session.current_save_id
	setup.seed_field.value = 42
	setup.count_field.value = 3
	setup._generate()
	check(setup.profiles == load("res://scripts/ai/pantheon.gd").generate(3, 42), "editor generation matches selected seed/count")
	setup.fields.name.text = "My Deity"
	setup._store_current()
	check(setup.profiles[0].name == "My Deity", "manual edits enter draft profile")
	setup.close_button.pressed.emit()
	check(not setup.visible and session.current_save_id == old_id, "Cancel changes no saved world")
	setup.open_panel()
	setup._add_generated()
	check(setup.profiles.size() == 7, "can add NPC to existing presets")
	setup._remove()
	check(setup.profiles.size() == 6, "can remove NPC")
	for dimensions in [Vector2i(1280,720), Vector2i(800,480)]:
		setup.hide()
		root.size = dimensions
		await settle()
		setup.open_panel()
		await settle()
		check(setup.visible and setup.size.x <= dimensions.x - 20 and setup.size.y <= dimensions.y - 20, "setup fits " + str(dimensions))
		check(setup.start_button.get_global_rect().end.y <= setup.size.y and setup.close_button.get_global_rect().end.y <= setup.size.y, "Start/Cancel stay accessible")
	setup.count_field.value = 0
	setup._generate()
	setup.start_button.pressed.emit()
	await settle()
	check(root.get_node("GameManager").deities.size() == 1, "editor Start creates chosen solo council")
func persistence_edges() -> void:
	var P = load("res://scripts/ai/pantheon.gd")
	var session = root.get_node("SessionController")
	var gm = root.get_node("GameManager")
	var profiles: Array = P.generate(10, 44)
	check(P.valid_roster(profiles), "maximum generated roster validates")
	session.new_game(profiles)
	await settle()
	check(gm.deities.size() == 11 and session.save_current_game(), "maximum roster plays and saves")
	var state: Dictionary = session.capture_state()
	for pair in [["aggression", "bad"], ["reserve_power", 1000], ["age_priorities", null], ["traits", [null]], ["branches", []], ["name", "Another Name"]]:
		var bad = state.duplicate(true)
		bad.manager.deities[1].ai_profile[pair[0]] = pair[1]
		check(not root.get_node("SaveManager").validate_state(bad), "malformed or mismatched saved profile rejected: " + pair[0])
	var legacy = state.duplicate(true)
	for deity in legacy.manager.deities: deity.erase("ai_profile")
	check(root.get_node("SaveManager").validate_state(legacy), "legacy arbitrary IDs and variable council accepted")
	check(root.get_node("SaveManager").save_world_state(legacy), "legacy council can be stored")
	check(session.load_game(session.current_save_id), "legacy council loads")
	await settle()
	check(gm.deities[1].id == profiles[0].id and P.valid_profile(gm.deities[1].ai_profile), "legacy profile migration preserves ID with valid fallback")
	var log = current_scene.get_node("Chronicler").history_log.duplicate(true)
	check(session.continue_game(), "continue migrated council")
	await settle()
	check(current_scene.get_node("Chronicler").history_log == log, "migration and Continue never replay NPC turns")
	var setup_type = load("res://scripts/ui/pantheon_setup.gd")
	var setup = setup_type.new()
	current_scene.get_node("HUD").add_child(setup)
	root.size = Vector2i(800,480)
	await settle()
	setup.open_panel()
	await settle()
	setup.scroll.scroll_vertical = 0
	setup.age_fields["3"].command_avatar.get_line_edit().grab_focus()
	await settle()
	var rect: Rect2 = setup.age_fields["3"].command_avatar.get_global_rect()
	var view: Rect2 = setup.scroll.get_global_rect()
	check(rect.position.y >= view.position.y and rect.end.y <= view.end.y, "keyboard reaches offscreen age controls")
	setup.profiles[1].name = setup.profiles[0].name
	var before = session.current_save_id
	setup.start_button.pressed.emit()
	check(session.current_save_id == before and setup.visible, "duplicate-name council cannot start")
	setup.hide()
	setup.queue_free()

func order_name_edges() -> void:
	var f = await evolution_fixture()
	var old = realm(f, 700, "Old Realm", "solaria")
	var d = f.manager.get_deity_by_id("solaria")
	d.name = "A".repeat(64)
	d.ai_profile.name = d.name
	turn("solaria", 100)
	var ai = current_scene.get_node("NpcDeityAI")
	ai.set_script(load("res://scripts/ai/npc_deity_ai.gd"))
	for role in load("res://scripts/simulation/order_rules.gd").TYPES:
		var title = (d.name + " " + role + " " + f.registry.cities[0].id).left(80)
		f.orders.establish_order(f.registry.cities[0].id, role, title, "", "solaria")
	f.registry.cities[0].is_ruined = true
	f.registry.reconcile_civilization(old.id)
	realm(f, 702, "New Realm", "solaria")
	turn("solaria", 100)
	check(f.orders.founding_error(f.registry.cities[1].id, "syndicate", "Unique Syndicate", "", "solaria").is_empty(), "replacement realm can legally found a new chapter")
	var candidate: Dictionary = ai._candidate("create_order", "solaria", d.ai_profile)
	check(not candidate.is_empty(), "long deity names do not block chapters in replacement realms")