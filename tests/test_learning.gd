extends "res://tests/test_pantheons.gd"
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://learning_tests_" + str(Time.get_ticks_usec())
	var f = await learning_fixture()
	check(f.learning != null and f.learning.has_method("preview"), "world owns organic learning service")
	if f.learning != null and f.learning.has_method("preview"):
		await learning_basics()
		await learning_effects()
		await learning_limits()
		await learning_events_and_saves()
		await learning_controls()
	print("Learning tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
func learning_fixture() -> Dictionary:
	var f = await evolution_fixture()
	f["learning"] = current_scene.get_node_or_null("OrganicLearning")
	for cell in f.grid.cells: cell.resource_type = ""
	return f
func complete_learning_round(f: Dictionary) -> void:
	f.manager.active_deity_index = f.manager.turn_order.size()
	f.military.simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	current_scene.get_node("Geopolitics").simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	f.learning.simulate_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	f.miracles.expire_round(f.manager.current_round, f.manager.current_age, f.manager.current_year)
	f.manager.current_round += 1
	turn()
func learning_basics() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Students")
	turn()
	var before = root.get_node("SessionController").capture_state()
	var plan: Dictionary = f.learning.preview(civ.id)
	check(not plan.is_empty() and before == root.get_node("SessionController").capture_state(), "natural forecast is pure")
	check(plan.gains.philosophy > 0 and plan.thresholds.philosophy == 100, "inhabited realm forecasts gradual knowledge progress")
	var power = f.manager.get_deity_by_id("player_deity").power
	check(not f.learning.simulate_round(6, 2, 3000), "cannot learn before round completes")
	civ.learning_progress.philosophy = 99
	var tiers = civ.tech_tiers.duplicate(true)
	complete_learning_round(f)
	check(civ.tech_tiers.philosophy == 2 and civ.learning_progress.philosophy > 0 and civ.learning_progress.philosophy < 100, "natural threshold grants one tier and retains remainder")
	check(f.manager.get_deity_by_id("player_deity").power == power and civ.tech_tiers.martial == tiers.martial, "learning spends no divine points or unrelated tier")
	check(not f.learning.simulate_round(6, 2, 3000), "completed round cannot repeat learning")
	check(f.registry.cities[0].wealth == 0, "new natural knowledge grants no retroactive income")
	complete_learning_round(f)
	check(f.registry.cities[0].wealth == 5, "new tier earns real income starting next round")
	var metadata: Dictionary = f.registry.capture_entities()
	check(metadata.last_learning_round == 7 and civ.learning_last_round == 7, "learning timing persists with actual gains")
func learning_effects() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Students")
	var other = realm(f, 750, "Others", "solaria")
	f.manager.get_deity_by_id("solaria").ai_profile.age_priorities["2"].advance_civ = 0
	turn()
	var normal: Dictionary = f.learning.preview(civ.id)
	var npc: Dictionary = f.learning.preview(other.id)
	check(normal.gains == npc.gains, "player and NPC receive identical learning rules without focus")
	var race: Dictionary = f.registry.races[0]
	race.tech_affinity = 2.0
	var high: Dictionary = f.learning.preview(civ.id)
	race.tech_affinity = 0.5
	check(high.gains.philosophy > f.learning.preview(civ.id).gains.philosophy, "racial affinity affects real learning pace")
	race.tech_affinity = 1.0
	race.intelligence_level = "Arcane Network"
	race.societal_behavior = "Scholarly"
	race.traits.assign(["Arcane Affinity"])
	f.grid.cells[700].resource_type = "mana_springs"
	var magic: Dictionary = f.learning.preview(civ.id)
	check(magic.gains.arcane > normal.gains.arcane and "Mana springs" in "; ".join(magic.causes.arcane), "culture, traits and resources explain branch-specific gains")
	check(f.learning.set_focus(civ.id, "arcane") and f.learning.preview(civ.id).gains.arcane == magic.gains.arcane + 3, "free owned focus improves one chosen discipline")
	check(not f.learning.set_focus(other.id, "martial") and not f.learning.set_focus(civ.id, "bad"), "focus respects ownership and branch validity")
	f = await learning_fixture()
	civ = realm(f, 700, "Paid Learners")
	turn()
	civ.learning_progress.philosophy = 95
	check(current_scene.get_node("TechTree").research(civ.id, "philosophy", "player_deity") and civ.learning_progress.philosophy == 95, "paid advancement preserves partial learning for next tier")
	complete_learning_round(f)
	check(civ.tech_tiers.philosophy == 2 and civ.learning_progress.philosophy > 95, "natural study reads live paid tier rather than rediscovering it")
	turn()
	civ.tech_tiers.philosophy = 4
	civ.learning_progress.philosophy = 339
	check(current_scene.get_node("TechTree").research(civ.id, "philosophy", "player_deity") and civ.learning_progress.philosophy == 0, "paid max tier clears unusable progress")
	f = await learning_fixture()
	civ = realm(f, 700, "Ascenders")
	turn()
	for branch in civ.tech_tiers:
		civ.tech_tiers[branch] = 4
		civ.learning_progress[branch] = 339
	var attempts = [0]
	var callback = func(_civ, _branch, _tier, _name):
		attempts[0] += 1
		f.learning.simulate_round(6, 2, 3000)
	root.get_node("EventBus").tech_researched.connect(callback, CONNECT_ONE_SHOT)
	complete_learning_round(f)
	check(attempts[0] == 1 and civ.tech_tiers.values().all(func(tier): return tier == 5) and civ.learning_progress.values().all(func(value): return value == 0), "natural caps and callbacks cannot skip tiers or duplicate completion")
	check(f.learning.preview(civ.id).gains.values().all(func(value): return value == 0), "maxed disciplines stop gaining useless progress")
	f = await learning_fixture()
	civ = realm(f, 700, "Lost Students")
	turn()
	civ.learning_progress.arcane = 99
	f.registry.cities[0].is_ruined = true
	f.registry.reconcile_civilization(civ.id)
	complete_learning_round(f)
	check(civ.tech_tiers.arcane == 1 and civ.learning_progress.arcane == 99 and civ.learning_last_gains.arcane == 0, "ruined/extinct realms pause learning without erasing knowledge")
	f = await learning_fixture()
	civ = realm(f, 700, "Neighbors")
	other = realm(f, 701, "Teachers", "solaria")
	turn()
	other.tech_tiers.philosophy = 3
	var contact: Dictionary = f.learning.preview(civ.id)
	check("Advanced neighboring" in "; ".join(contact.causes.philosophy), "living advanced neighbor creates bounded diffusion")
	other.tech_tiers.philosophy = 1
	for realm_record in [civ, other]: realm_record.learning_progress.philosophy = 99
	complete_learning_round(f)
	check(civ.tech_tiers.philosophy == 2 and other.tech_tiers.philosophy == 2 and not "Advanced neighboring" in "; ".join(other.learning_last_causes.philosophy), "all learning plans use frozen neighboring tiers")

func learning_events_and_saves() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Survivors")
	add_city(f, civ, 900)
	turn()
	var normal: Dictionary = f.learning.preview(civ.id)
	f.disaster.unleash_catastrophe(700, "wildfire")
	var damaged: Dictionary = f.learning.preview(civ.id)
	check(damaged.eligible and damaged.disrupted and damaged.gains.philosophy < normal.gains.philosophy, "surviving disaster victims study at reduced pace with a recorded cause")
	f.manager.current_round += 1
	check(not f.learning.preview(civ.id).disrupted, "old disasters do not repeatedly penalize learning")
	f = await learning_fixture()
	civ = realm(f, 700, "Distant Survivors")
	add_city(f, civ, 900)
	f.registry.cities[0].is_ruined = true
	f.registry.cities[0].population = 0
	f.registry.reconcile_civilization(civ.id)
	turn()
	check(not f.disaster.unleash_catastrophe(700, "wildfire").is_empty(), "catastrophe may revisit an abandoned ruin")
	check(not f.learning.preview(civ.id).disrupted, "unchanged empty ruins do not disrupt distant living scholars")
	f = await learning_fixture()
	civ = realm(f, 700, "Siegers")
	var enemy = realm(f, 701, "Defenders", "solaria")
	add_city(f, enemy, 900)
	turn()
	var army: Dictionary = f.military.muster(f.registry.cities[0].id)
	f.military.order_march(army.id, 701)
	f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
	f.manager.end_turn("player_deity")
	await settle()
	check("Experience of conflict" in "; ".join(civ.learning_last_causes.martial), "actual completed battle contributes martial experience")
	check("Sack or disaster" in "; ".join(enemy.learning_last_causes.philosophy), "sacked surviving realm records learning disruption")
	var session = root.get_node("SessionController")
	var entities = f.registry.capture_entities()
	check(session.save_current_game() and session.load_game(session.current_save_id), "learning state saves and loads")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "progress and causes roundtrip without replay")
	check(session.continue_game(), "Continue resumes learned world")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "Continue preserves learning without extra points")
	var saved: Dictionary = session.capture_state()
	var legacy: Dictionary = saved.duplicate(true)
	legacy.entities.erase("last_learning_round")
	for realm_record in legacy.entities.civilizations:
		for key in ["learning_progress", "learning_focus", "learning_last_round", "learning_last_gains", "learning_last_causes"]: realm_record.erase(key)
	check(root.get_node("SaveManager").validate_state(legacy), "older worlds without learning fields remain valid")
	for pair in [["learning_progress", {"bad": 1}], ["learning_focus", "bad"], ["learning_last_round", 9999], ["learning_last_gains", {"bad": 1}], ["learning_last_causes", []]]:
		var bad: Dictionary = saved.duplicate(true)
		bad.entities.civilizations[0][pair[0]] = pair[1]
		check(not root.get_node("SaveManager").validate_state(bad), "malformed learning data rejected: " + pair[0])
	var bad: Dictionary = saved.duplicate(true)
	bad.entities.civilizations[0].learning_progress.martial = 9999
	check(not root.get_node("SaveManager").validate_state(bad), "over-threshold stored progress rejected")
func learning_limits() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Patient Students")
	turn()
	f.manager.current_age = 1
	check(f.learning.preview(civ.id).gains.values().all(func(value): return value == 0), "Age 1 founding does not start natural research early")
	f.manager.current_age = 2
	var second_age: Dictionary = f.learning.preview(civ.id)
	f.manager.current_age = 3
	check(f.learning.preview(civ.id).gains.martial > second_age.gains.martial, "later age increases natural learning foundation")
	f.manager.current_age = 2
	var race: Dictionary = f.registry.races[0]
	race.tech_affinity = 100.0
	check(f.learning.preview(civ.id).gains.values().all(func(value): return value == 80), "forecast caps even extreme learning inputs")
	race.tech_affinity = 1.0
	var saved: Dictionary = root.get_node("SessionController").capture_state()
	check(root.get_node("SaveManager").validate_state(saved), "unfinished round fixture is a valid save before timing mutation")
	saved.entities.last_learning_round = saved.manager.current_round
	check(not root.get_node("SaveManager").validate_state(saved), "save cannot claim learning for an unfinished round")

func learning_controls() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Scholars")
	turn()
	var hud = current_scene.get_node("HUD")
	hud._open_research()
	await settle()
	var dialog = hud.research_dialog
	check(dialog.get("learning_label") != null, "research screen exposes natural progress")
	if dialog.get("learning_label") == null: return
	check("100" in dialog.learning_label.text and "forecast" in dialog.learning_label.text.to_lower(), "research explains threshold and expected gains")
	var power = f.manager.get_deity_by_id("player_deity").power
	dialog.focus_button.pressed.emit()
	check(civ.learning_focus == "martial" and power == f.manager.get_deity_by_id("player_deity").power, "UI focus is free and uses selected branch")
	dialog.clear_focus_button.pressed.emit()
	check(civ.learning_focus == "", "UI can clear natural study focus")
	dialog.hide()
	await settle()
	hud._show_civilizations()
	hud.entity_browser._select_entity(civ.id)
	hud.entity_browser._show_details()
	hud.entity_browser.private_button.pressed.emit()
	await settle()
	check("Natural learning" in hud.entity_browser.details_text, "civilization inspection exposes owned natural learning after expansion")
	hud.entity_browser.hide()
	for dimensions in [Vector2i(1280,720), Vector2i(800,480)]:
		root.size = dimensions
		await settle()
		hud._open_research()
		await settle()
		check(dialog.visible and dialog.size.x <= dimensions.x - 20 and dialog.size.y <= dimensions.y - 20, "learning research UI fits " + str(dimensions))
		check(dialog.close_button.get_global_rect().end.y <= dialog.size.y, "Close stays reachable with learning details")
		dialog.hide()
		await settle()
