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
	root.get_node("SaveManager").save_directory = "user://civilization_tests_" + str(Time.get_ticks_usec())
	root.get_node("SessionController").new_game()
	await settle()
	check(current_scene.has_node("CivilizationRegistry"), "scene owns civilization entities")
	if failures:
		quit(1)
		return
	await scenarios()
	check(completed, "all founding scenarios completed")
	print("Civilization tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func scenarios() -> void:
	var manager = root.get_node("GameManager")
	var session = root.get_node("SessionController")
	var saves = root.get_node("SaveManager")
	var registry = current_scene.get_node("CivilizationRegistry")
	var grid = current_scene.get_node("WorldGrid")
	var hud = current_scene.get_node("HUD")
	var profile = {"name": "Aelori", "demonym": "Aelorian", "civilization_name": "Aelorian Concord", "city_name": "Firstlight", "traits": "Curious, Seafaring", "base_alignment": 1, "carapace_or_skin": "Scaled", "stature": "Medium", "limbs": "Bipedal", "lifespan_years": 160, "metabolism": "Warm-blooded"}
	manager.get_deity_by_id("player_deity")["power"] = 30
	manager.get_deity_by_id("player_deity")["power"] = 11
	check(registry.found_race(profile, 700).is_empty(), "Age 1 creation requires its doubled cost")
	check(manager.get_deity_by_id("player_deity")["power"] == 11 and registry.races.is_empty(), "unaffordable founding leaves power and entities untouched")
	manager.current_age = 2
	check(registry.found_race(profile, 0).is_empty(), "water target rejected")
	check(registry.found_race(profile, -1).is_empty(), "invalid cell rejected")
	var invalid = profile.duplicate()
	invalid["name"] = "   "
	check(registry.found_race(invalid, 700).is_empty(), "blank race name rejected")
	manager.get_deity_by_id("player_deity")["power"] = 5
	check(registry.found_race(profile, 700).is_empty(), "insufficient power rejected")
	manager.get_deity_by_id("player_deity")["power"] = 30
	manager.is_game_active = false
	check(registry.found_race(profile, 700).is_empty(), "inactive turn rejected")
	manager.is_game_active = true
	grid.selected_indices.assign([700])
	hud.refresh_state()
	check(not hud.powers_panel.category_buttons["Races"].disabled, "Races tab unlocks in Age 2")
	hud.powers_panel.category_buttons["Races"].pressed.emit()
	hud.powers_panel.create_race_button.pressed.emit()
	check(hud.race_dialog.visible, "Create Race opens the form without spending")
	check(manager.get_deity_by_id("player_deity")["power"] == 30, "opening form is free")
	hud.race_dialog.hide()
	check(registry.races.is_empty() and manager.get_deity_by_id("player_deity")["power"] == 30, "cancelling form leaves state unchanged")
	grid.selected_indices.assign([700, 701])
	hud.refresh_state()
	check(hud.powers_panel.create_race_button.disabled, "multiple targets disable founding")
	grid.selected_indices.assign([700])
	hud.refresh_state()
	hud.powers_panel.create_race_button.pressed.emit()
	hud.race_dialog.set_profile(profile)
	hud.race_dialog.submit_button.pressed.emit()
	check(registry.races.size() == 1 and registry.civilizations.size() == 1 and registry.cities.size() == 1, "form creates linked species, civilization and city")
	check(manager.get_deity_by_id("player_deity")["power"] == 24, "Age 2 charges exactly 6")
	var civ: Dictionary = registry.civilizations[0]
	var city: Dictionary = registry.cities[0]
	check(civ["race_id"] == registry.races[0]["id"] and civ["capital_city_id"] == city["id"], "capital and race references are correct")
	check(city["population"] == 500 and grid.cells[700]["city_id"] == city["id"] and grid.cells[700]["civ_id"] == civ["id"], "world cell reflects ownership and founding population")
	check(registry.races[0]["carapace_or_skin"] == "Scaled" and registry.races[0]["lifespan_years"] == 160, "custom race profile is retained")
	check(not civ["heraldry"]["blazon"].is_empty(), "founding generates heraldry")
	check(registry.found_race(profile, 700).is_empty(), "occupied cell cannot found a second city")
	check(manager.get_deity_by_id("player_deity")["power"] == 24, "duplicate founding does not charge")
	invalid = profile.duplicate()
	invalid["name"] = "Other people"
	invalid["lifespan_years"] = "forever"
	check(registry.found_race(invalid, 701).is_empty(), "invalid lifespan rejected without mutation")
	check(not grid.invoke_divine_power("sink_ocean", 5), "occupied settlement cannot be submerged without destruction rules")
	grid.selected_indices.assign([698])
	grid.ripple_scope = "cascade"
	check(not grid.invoke_divine_power("ocean", 5), "outer generic water ripple also protects settlements")
	grid.selected_indices.assign([700])
	hud._show_civilizations()
	hud.entity_browser._select_entity(registry.civilizations[0].id)
	check(hud.entity_browser.summary_text.contains("Firstlight") and hud.entity_browser.summary_text.contains("Aelorian Concord"), "inspector shows realm and capital")
	hud.entity_browser.hide()
	check(current_scene.get_node("Chronicler").history_log.back()["text"].contains("Firstlight"), "founding enters world history")
	check(session.save_current_game(), "populated world saves")
	var saved_id = session.current_save_id
	var entities = registry.capture_entities()
	var saved = session.capture_state()
	var bad = saved.duplicate(true)
	bad["entities"]["civilizations"][0]["capital_city_id"] = "missing"
	check(not saves.save_world_state(bad), "dangling capital rejected")
	bad = saved.duplicate(true)
	bad["world"]["cells"][700]["population"] = 123
	check(not saves.save_world_state(bad), "cell/entity population mismatch rejected")
	bad = saved.duplicate(true)
	bad["entities"]["races"][0]["traits"] = [null]
	check(not saves.save_world_state(bad), "malformed race profile rejected")
	session.new_game()
	await settle()
	check(current_scene.get_node("CivilizationRegistry").races.is_empty(), "new game resets entities")
	var legacy = session.capture_state()
	legacy["version"] = 1
	legacy.erase("entities")
	var legacy_id = legacy["id"]
	var file = FileAccess.open(saves.save_directory.path_join(legacy_id + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy, "", true, true))
	file.close()
	check(session.load_game(legacy_id), "version 1 empty-world save remains loadable")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").cities.is_empty(), "legacy migration creates empty registries")
	check(session.load_game(saved_id), "populated world reloads")
	await settle()
	registry = current_scene.get_node("CivilizationRegistry")
	check(registry.capture_entities() == entities, "all entity records survive save/load")
	check(manager.get_deity_by_id("player_deity")["power"] == 24 and manager.current_age == 2, "loading does not charge or advance")
	check(session.return_to_menu(), "populated world returns to menu")
	await settle()
	check(session.continue_game(), "Continue resumes populated world")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "Continue retains founding records")
	registry = current_scene.get_node("CivilizationRegistry")
	grid = current_scene.get_node("WorldGrid")
	hud = current_scene.get_node("HUD")
	manager.current_age = 3
	manager.get_deity_by_id("player_deity")["power"] = 12
	var second_profile = profile.duplicate()
	second_profile["name"] = "Durani"
	second_profile["city_name"] = "Stonehaven"
	second_profile["civilization_name"] = "Duran League"
	check(not registry.found_race(second_profile, 701).is_empty(), "a second independent realm can be founded")
	check(manager.get_deity_by_id("player_deity")["power"] == 3, "Age 3 charges exactly 9")
	check(registry.civilizations[0]["id"] != registry.civilizations[1]["id"], "realms have distinct identities")
	manager.get_deity_by_id("player_deity")["power"] = 12
	grid.selected_indices.assign([702])
	hud.refresh_state()
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(800, 480)
	await settle()
	hud._open_race_form()
	await settle()
	check(hud.race_dialog.size.y <= 440 and hud.race_dialog.submit_button.get_global_rect().end.y <= hud.race_dialog.size.y, "compact form keeps confirmation accessible")
	hud.race_dialog.hide()
	completed = true
