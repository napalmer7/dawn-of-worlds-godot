extends "res://tests/test_warfare_tree.gd"
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://arcane_tests_" + str(Time.get_ticks_usec())
	var f = await learning_fixture()
	var tech = current_scene.get_node("TechTree")
	check(tech.has_method("research_arcane"), "research supports connected Arcane discoveries")
	if tech.has_method("research_arcane"):
		await arcane_commands()
		await arcane_natural()
		await arcane_effects_and_persistence()
		await arcane_npc()
		await arcane_ui()
	print("Arcane tree tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func arcane_commands() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Arcanists")
	var other = realm(f, 750, "Others", "solaria")
	turn()
	var tech = current_scene.get_node("TechTree")
	var rules = load("res://scripts/simulation/arcane_research.gd")
	check(rules.graph_valid() and rules.NODES.size() == 13 and rules.known(civ) == ["spiritualism"], "Arcane graph has shared Spiritualism root and thirteen connected nodes")
	var before = root.get_node("SessionController").capture_state()
	check(tech.arcane_node_error(civ.id, "naturalism").is_empty() and before == root.get_node("SessionController").capture_state(), "Arcane eligibility preview is pure")
	check(not tech.research_arcane(civ.id, "wild_magic") and not tech.research_arcane(other.id, "naturalism") and not tech.research_arcane(civ.id, "bad"), "Arcane rejects skipped, foreign and unknown discoveries")
	var reentry = [true]
	var callback = func(_a,_b,_c,_d): reentry[0] = tech.research_arcane(civ.id, "apostate")
	root.get_node("EventBus").tech_researched.connect(callback, CONNECT_ONE_SHOT)
	var power = f.manager.get_deity_by_id("player_deity").power
	check(tech.research_arcane(civ.id, "naturalism") and f.manager.get_deity_by_id("player_deity").power == power - 6 and not reentry[0], "Arcane purchase pays shared cost and guards callback reentry")
	check(not tech.research_arcane(civ.id, "naturalism") and civ.tech_tiers.arcane == 1, "side discoveries do not duplicate Mage tiers or charges")
	check(tech.set_arcane_path(civ.id, "druid") and tech.set_arcane_tradition(civ.id, "druid"), "Naturalism unlocks free Druid study and active tradition")
	check(not tech.set_arcane_tradition(civ.id, "divine") and not tech.set_arcane_path(other.id, "divine"), "tradition unlock and ownership enforced")
	check(not tech.research_arcane(civ.id, "druidcraft"), "Druidcraft requires Agriculture2")
	tech.research(civ.id, "agriculture", "player_deity")
	check(tech.research_arcane(civ.id, "druidcraft") and not tech.research_arcane(civ.id, "wild_magic"), "Wild Magic requires Agriculture3")
	tech.research(civ.id, "agriculture", "player_deity")
	check(tech.research_arcane(civ.id, "wild_magic") and not tech.research_arcane(civ.id, "worldsong"), "Worldsong also requires Knowledge3")
	for _n in 2: tech.research(civ.id, "philosophy", "player_deity")
	check(tech.research_arcane(civ.id, "worldsong"), "cross-linked Druid path can be completed")
	turn()
	for id in ["apostate", "cleric", "covenant_wards"]: check(tech.research_arcane(civ.id, id), "Divine node respects fulfilled prerequisites: " + id)
	check(not tech.research_arcane(civ.id, "eternal_pact"), "Eternal Pact requires Knowledge4")
	tech.research(civ.id, "philosophy", "player_deity")
	check(tech.research_arcane(civ.id, "eternal_pact") and tech.set_arcane_tradition(civ.id, "divine"), "Divine path completes without forced alignment")
	f.manager.current_age = 3
	power = f.manager.get_deity_by_id("player_deity").power
	check(tech.research_arcane(civ.id, "arcane_weaving") and civ.tech_tiers.arcane == 2 and f.manager.get_deity_by_id("player_deity").power == power - 4, "Mage lane shares legacy tier and Age3 cost")
	f.manager.current_age = 1
	check(not tech.set_arcane_path(civ.id, "mage") and not tech.research_arcane(civ.id, "leyline_mastery"), "Arcane commands remain locked in Age1")
	f.manager.current_age = 2
	turn("solaria")
	check(not tech.set_arcane_tradition(civ.id, "mage") and not tech.research_arcane(civ.id, "leyline_mastery"), "Arcane commands require founder's active turn")
	var legacy = civ.duplicate(true)
	for key in ["arcane_discoveries", "arcane_study_path", "arcane_study_progress", "arcane_tradition"]: legacy.erase(key)
	check(rules.validate(legacy) and "arcane_weaving" in rules.known(legacy) and rules.metadata(legacy).arcane_tradition == "mage", "older tiers infer Mage knowledge with neutral default tradition")
	for pair in [["arcane_discoveries", ["wild_magic"]], ["arcane_study_path", "bad"], ["arcane_tradition", "bad"], ["arcane_study_progress", {}], ["arcane_discoveries", ["apostate","apostate"]]]:
		var bad = civ.duplicate(true)
		bad[pair[0]] = pair[1]
		check(not rules.validate(bad), "Arcane save rejects malformed " + pair[0])
func arcane_natural() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Natural Druids")
	turn()
	var tech = current_scene.get_node("TechTree")
	var rules = load("res://scripts/simulation/arcane_research.gd")
	tech.set_arcane_path(civ.id, "druid")
	civ.arcane_study_progress.naturalism = 99
	civ.arcane_study_progress.druidcraft = 159
	civ.learning_progress.arcane = 37
	civ.warfare_study_progress.archery = 41
	var plan: Dictionary = f.learning.preview(civ.id)
	check(plan.get("arcane_target", "") == "naturalism" and plan.progress_before.arcane == 99, "Arcane forecast follows independent selected node")
	var power = f.manager.get_deity_by_id("player_deity").power
	complete_learning_round(f)
	check("naturalism" in civ.arcane_discoveries and civ.arcane_study_progress.naturalism == 0 and civ.arcane_study_progress.druidcraft == 159 and rules.validate(civ), "natural Arcane discovery and capped carry preserve save bounds")
	check(civ.tech_tiers.arcane == 1 and civ.learning_progress.arcane == 37 and civ.warfare_study_progress.archery == 41 and f.manager.get_deity_by_id("player_deity").power == power, "side Arcane study leaves Mage and Warfare progress and power independent")
	check(not f.learning.simulate_round(6, 2, 3000), "Arcane cannot repeat a completed learning round")
	check(current_scene.get_node("Chronicler").history_log.any(func(entry): return entry.get("node_id", "") == "naturalism" and "Naturalism" in entry.text), "natural Arcane history names the proper Arcane discovery")
	plan = f.learning.preview(civ.id)
	check(plan.gains.arcane == 0 and "Agriculture" in "; ".join(plan.causes.arcane), "locked Druidcraft pauses with its actual cross-prerequisite")
	civ.learning_progress.agriculture = 99
	complete_learning_round(f)
	check(civ.tech_tiers.agriculture == 2 and not "druidcraft" in civ.arcane_discoveries, "same-round Agriculture discovery cannot cascade into Arcane")
	complete_learning_round(f)
	check("druidcraft" in civ.arcane_discoveries and civ.arcane_study_progress.druidcraft == 0, "subsequent round unlocks and completes Druidcraft")
	tech.set_arcane_path(civ.id, "divine")
	complete_learning_round(f)
	var partial = civ.arcane_study_progress.apostate
	tech.set_arcane_path(civ.id, "mage")
	check(partial > 0 and f.learning.preview(civ.id).progress_before.arcane == 37, "switching Arcane paths retains independent partial research")
	check(tech.research_arcane(civ.id, "apostate") and civ.arcane_study_progress.apostate == 0, "paid side discovery clears only its own partial study")
	civ.tech_tiers.arcane = 5
	civ.learning_progress.arcane = 0
	tech.set_arcane_path(civ.id, "divine")
	check(f.learning.preview(civ.id).gains.arcane == 0, "side cross-lock remains truthful after Mage reaches max tier")
	tech.research(civ.id, "philosophy", "player_deity")
	check(f.learning.preview(civ.id).gains.arcane > 0, "side natural study can continue after Mage is complete")
	var race: Dictionary = f.registry.races[0]
	race.societal_behavior = "Monastic"
	var monastic: Dictionary = f.learning.preview(civ.id)
	check("Arcane path fit" in "; ".join(monastic.causes.arcane), "supported societal fit contributes explained natural Arcane study")
	f.registry.cities[0].is_ruined = true
	f.registry.reconcile_civilization(civ.id)
	var paused = civ.arcane_study_progress.duplicate(true)
	complete_learning_round(f)
	check(civ.arcane_study_progress == paused and civ.learning_last_gains.arcane == 0, "extinct realms retain Arcane work while paused")

func arcane_effects_and_persistence() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Growthkeepers")
	var enemy = realm(f, 701, "Warded", "solaria")
	turn()
	var tech = current_scene.get_node("TechTree")
	var rules = load("res://scripts/simulation/arcane_research.gd")
	var geo = current_scene.get_node("Geopolitics")
	var race: Dictionary = f.registry.races[0]
	race.carapace_or_skin = "Photosynthetic Epidermis"
	var baseline = geo.growth_rate(f.grid.cells[700], race, civ)
	tech.research_arcane(civ.id, "naturalism")
	check(geo.growth_rate(f.grid.cells[700], race, civ) == baseline, "unselected Druid discovery does not silently change growth")
	tech.set_arcane_tradition(civ.id, "druid")
	check(is_equal_approx(geo.growth_rate(f.grid.cells[700], race, civ), baseline * 1.05), "actual settlement growth consumes Druid tradition and racial skin modifier")
	check(rules.growth_multiplier(civ, race, "desert") == 1.0 and rules.defense(civ, race, "forest", false).bonus == 0, "early Druid growth stays terrain-limited and does not invent defense")
	var before_population = f.registry.cities[0].population
	var expected = int(floor(before_population * geo.growth_rate(f.grid.cells[700], race, civ)))
	complete_learning_round(f)
	check(f.registry.cities[0].population == before_population + expected, "completed demographics applies the previewed Druid growth")
	tech.set_arcane_tradition(civ.id, "mage")
	check(is_equal_approx(geo.growth_rate(f.grid.cells[700], race, civ), baseline), "switching back to Mage removes Druid growth effect")
	turn()
	for id in ["naturalism", "druidcraft", "wild_magic", "worldsong"]: enemy.arcane_discoveries.append(id)
	enemy.tech_tiers.agriculture = 3
	enemy.tech_tiers.philosophy = 3
	turn("solaria")
	tech.set_arcane_tradition(enemy.id, "druid", "solaria")
	check(rules.defense(enemy, f.registry.races[1], "forest", true).bonus == 2 and rules.defense(enemy, f.registry.races[1], "plains", true).bonus == 0, "Worldsong defense applies only to forest/swamp")
	enemy.arcane_discoveries.assign(["apostate", "cleric", "covenant_wards", "eternal_pact"])
	enemy.tech_tiers.philosophy = 4
	f.registry.races[1].sensory = "Life-Aura Blindsight"
	check(tech.set_arcane_tradition(enemy.id, "divine", "solaria"), "fulfilled Divine tradition can be selected")
	check(rules.defense(enemy, f.registry.races[1], "plains", true).bonus == 3 and rules.defense(enemy, f.registry.races[1], "plains", false).bonus == 1, "pact defenses distinguish inhabited city from field")
	turn()
	var army = f.military.muster(f.registry.cities[0].id)
	f.military.order_march(army.id, 701)
	f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
	f.manager.end_turn("player_deity")
	await settle()
	var report: Dictionary = f.military.last_report
	check(report.get("defender_arcane", 0) == 3 and report.get("defender_arcane_fit", 0) == 1 and "Divine" in report.get("defender_arcane_reason", ""), "real city battle reports separate tradition defense and racial fit")
	check(report.defender_total == report.defender_roll + report.defender_tech + report.defender_racial + report.defender_orders + report.defender_miracles + report.defender_avatars + report.defender_terrain + report.defender_walls + report.defender_tactics + report.defender_fit + 4 - report.defender_fatigue, "Arcane defense enters the actual battle total")
	var validator = load("res://scripts/simulation/battle_report.gd")
	var bad = report.duplicate(true)
	bad.defender_arcane = "bad"
	check(not validator.is_valid(bad), "malformed optional Arcane battle fields rejected")
	var session = root.get_node("SessionController")
	var entities = f.registry.capture_entities()
	check(session.save_current_game() and session.load_game(session.current_save_id), "Arcane world saves and loads")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "Arcane discoveries, traditions and partial work roundtrip without replay")
	check(session.continue_game(), "Continue accepts specialized Arcane world")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "Continue retains Arcane state exactly")
	var legacy: Dictionary = session.capture_state()
	for record in legacy.entities.civilizations:
		for key in ["arcane_discoveries", "arcane_study_path", "arcane_study_progress", "arcane_tradition"]: record.erase(key)
	for entry in legacy.history:
		if entry.has("battle_report"):
			for side in ["attacker", "defender"]:
				for suffix in ["_arcane", "_arcane_fit", "_arcane_reason"]: entry.battle_report.erase(side + suffix)
	check(root.get_node("SaveManager").validate_state(legacy), "older worlds and older reports remain valid without Arcane specialization fields")
func arcane_npc() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Pactkeepers", "solaria")
	f.registry.races[0].societal_behavior = "Monastic"
	turn("solaria", 12)
	var ai = current_scene.get_node("NpcDeityAI")
	ai.set_script(load("res://scripts/ai/npc_deity_ai.gd"))
	var profile = f.manager.get_deity_by_id("solaria").ai_profile.duplicate(true)
	profile.branches = ["arcane", "martial", "philosophy", "agriculture", "naval"]
	var plan: Dictionary = ai._candidate("advance_civ", "solaria", profile)
	check(plan.get("node_id", "") == "apostate", "NPC picks legal Arcane path from supported culture")
	check(ai._apply(plan, "solaria") and f.manager.get_deity_by_id("solaria").power == 6 and civ.arcane_study_path == "divine" and civ.arcane_tradition == "mage", "NPC pays Arcane price and cannot select still-locked Divine tradition")
	for key in profile.age_priorities["2"]: profile.age_priorities["2"][key] = 0
	f.manager.get_deity_by_id("solaria").ai_profile = profile
	f.manager.turn_order.assign(["solaria", "player_deity"])
	turn("solaria", 6)
	ai.execute_turn(f.manager.get_deity_by_id("solaria"), 2)
	check(f.manager.get_deity_by_id("solaria").power == 6 and civ.arcane_discoveries == ["apostate"], "disabled NPC action priorities prevent Arcane purchases")
	var rules = load("res://scripts/simulation/arcane_research.gd")
	check(rules.preferences({"carapace_or_skin":"Photosynthetic Epidermis"})[0] == "druid" and rules.preferences({"societal_behavior":"Necrocracy"})[0] == "divine", "NPC Arcane choices use profile features rather than race names")

func arcane_ui() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Tree Mystics")
	turn()
	var hud = current_scene.get_node("HUD")
	hud._open_research()
	await settle()
	check(hud.research_dialog.get("arcane_button") != null, "Research links to connected Arcane paths")
	if hud.research_dialog.get("arcane_button") == null: return
	hud.research_dialog.arcane_button.pressed.emit()
	await settle()
	var dialog = hud.get("arcane_dialog")
	check(dialog != null and dialog.visible and dialog.node_buttons.size() == 13, "Arcane tree reuses connected layout with correct root and thirteen nodes")
	if dialog == null: return
	civ.learning_progress.arcane = 37
	dialog._select_node("astral_ascension")
	check("0/340" in dialog.info_label.text, "future Mage node cannot claim next Mage node's partial work")
	dialog._select_node("druidcraft")
	check("Agriculture tier 2" in dialog.info_label.text and dialog.purchase_button.disabled, "Arcane locked node explains its cross-prerequisite")
	dialog._select_node("naturalism")
	var power = f.manager.get_deity_by_id("player_deity").power
	dialog.purchase_button.pressed.emit()
	check("naturalism" in civ.arcane_discoveries and f.manager.get_deity_by_id("player_deity").power == power - 6, "Arcane tree purchase targets Arcane service")
	dialog.purchase_button.pressed.emit()
	check(f.manager.get_deity_by_id("player_deity").power == power - 6, "stale Arcane UI submission cannot repeat charge")
	dialog.study_button.pressed.emit()
	dialog.doctrine_button.pressed.emit()
	check(civ.arcane_study_path == "druid" and civ.arcane_tradition == "druid" and civ.warfare_doctrine == "metallurgy", "tree updates Arcane study/tradition independently of Warfare")
	dialog.hide()
	for dimensions in [Vector2i(1280,720), Vector2i(800,480)]:
		root.size = dimensions
		await settle()
		dialog.open_for_civilization(civ.id)
		await settle()
		check(dialog.size.x <= dimensions.x - 20 and dialog.size.y <= dimensions.y - 20, "Arcane graph fits " + str(dimensions))
		dialog.node_buttons.eternal_pact.grab_focus()
		await settle()
		check(dialog.graph_scroll.get_global_rect().encloses(dialog.node_buttons.eternal_pact.get_global_rect()), "Arcane keyboard reveals distant node")
		check(dialog.close_button.get_global_rect().end.y <= dialog.size.y, "Arcane Close remains fixed and reachable")
		dialog.hide()
		await settle()
	hud._show_civilizations()
	hud.entity_browser._select_entity(civ.id)
	hud.entity_browser._show_details()
	hud.entity_browser.private_button.pressed.emit()
	check("Arcane tradition" in hud.entity_browser.details_text, "civilization inspector exposes Arcane tradition")
	hud.entity_browser.hide()