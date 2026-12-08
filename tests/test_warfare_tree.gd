extends "res://tests/test_learning.gd"
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://warfare_tests_" + str(Time.get_ticks_usec())
	var f = await learning_fixture()
	var tech = current_scene.get_node("TechTree")
	check(tech.has_method("research_warfare"), "research service supports branching Warfare nodes")
	if tech.has_method("research_warfare"):
		await graph_and_commands()
		await natural_paths()
		await carry_bounds()
		await warfare_combat_and_saves()
		await npc_warfare_paths()
		await warfare_tree_ui()
	print("Warfare tree tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
func graph_and_commands() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Branchers")
	var other = realm(f, 750, "Others", "solaria")
	turn()
	var tech = current_scene.get_node("TechTree")
	var graph = load("res://scripts/simulation/warfare_research.gd")
	check(graph.graph_valid() and graph.NODES.size() == 13, "three Warfare paths form a connected acyclic thirteen-node graph")
	var before = root.get_node("SessionController").capture_state()
	check(graph.known(civ) == ["stone"] and graph.next_node(civ, "ranged") == "archery", "new realms share Stone root with distinct next choices")
	check(tech.warfare_node_error(civ.id, "archery").is_empty() and before == root.get_node("SessionController").capture_state(), "node preview spends and mutates nothing")
	check(not tech.research_warfare(civ.id, "ironwood") and not tech.research_warfare(other.id, "archery") and not tech.research_warfare(civ.id, "bad"), "missing prerequisites, foreign and unknown nodes rejected")
	var power = f.manager.get_deity_by_id("player_deity").power
	var reentry = [true]
	var during_research = func(_a, _b, _c, _d): reentry[0] = tech.research_warfare(civ.id, "ironwood")
	root.get_node("EventBus").tech_researched.connect(during_research, CONNECT_ONE_SHOT)
	check(tech.research_warfare(civ.id, "archery") and f.manager.get_deity_by_id("player_deity").power == power - 6, "side discovery charges shared Age2 cost exactly once")
	check(not reentry[0] and not "ironwood" in civ.warfare_discoveries, "research callbacks cannot buy a second side node inside the transaction")
	check(not tech.research_warfare(civ.id, "archery") and civ.tech_tiers.martial == 1, "duplicate purchase does not upgrade equipment")
	check(tech.set_warfare_path(civ.id, "ranged") and tech.set_warfare_doctrine(civ.id, "ranged"), "owned path and unlocked doctrine selection is free")
	check(not tech.set_warfare_doctrine(civ.id, "mounted") and not tech.set_warfare_path(other.id, "mounted"), "doctrine locks and ownership enforced")
	check(tech.research_warfare(civ.id, "ironwood") and not tech.research_warfare(civ.id, "composite_bows"), "ranged cross-link requires Knowledge2")
	check(tech.research(civ.id, "philosophy", "player_deity") and tech.research_warfare(civ.id, "composite_bows"), "paid research can satisfy cross-discipline prerequisite")
	check(not tech.research_warfare(civ.id, "runic_bows"), "runic weapons require real Arcane3")
	for _step in 2: tech.research(civ.id, "arcane", "player_deity")
	check(tech.research_warfare(civ.id, "runic_bows"), "fully linked ranged path is purchasable")
	turn("player_deity", 100)
	f.manager.current_age = 3
	check(tech.research_warfare(civ.id, "bronze") and civ.tech_tiers.martial == 2 and f.manager.get_deity_by_id("player_deity").power == 96, "metallurgy graph advances existing shared tier at Age3 cost")
	f.manager.current_age = 1
	check(not tech.research_warfare(civ.id, "husbandry") and not tech.set_warfare_doctrine(civ.id, "metallurgy"), "new research commands stay locked in Age1")
	f.manager.current_age = 2
	turn("solaria")
	check(not tech.research_warfare(civ.id, "husbandry") and not tech.set_warfare_path(civ.id, "mounted"), "out-of-turn submissions rejected")
	turn()
	var legacy: Dictionary = civ.duplicate(true)
	for key in ["warfare_discoveries", "warfare_study_path", "warfare_study_progress", "warfare_doctrine"]: legacy.erase(key)
	check(graph.validate(legacy) and "bronze" in graph.known(legacy) and graph.metadata(legacy).warfare_doctrine == "metallurgy", "old tiers infer primary nodes with unchanged default doctrine")
	var bad = civ.duplicate(true)
	bad.warfare_discoveries = ["cavalry"]
	check(not graph.validate(bad), "save rejects disconnected discoveries")
	bad = civ.duplicate(true)
	bad.warfare_study_progress.archery = 1
	check(not graph.validate(bad), "learned nodes cannot retain unusable study progress")
func natural_paths() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Natural Archers")
	turn()
	var tech = current_scene.get_node("TechTree")
	check(tech.set_warfare_path(civ.id, "ranged"), "natural study accepts ranged path")
	civ.warfare_study_progress.archery = 99
	civ.learning_progress.martial = 37
	var forecast: Dictionary = f.learning.preview(civ.id)
	check(forecast.get("warfare_target", "") == "archery" and forecast.progress_before.martial == 99, "forecast explains selected side node and its independent progress")
	var power = f.manager.get_deity_by_id("player_deity").power
	complete_learning_round(f)
	check("archery" in civ.warfare_discoveries and civ.tech_tiers.martial == 1 and civ.learning_progress.martial == 37 and civ.warfare_study_progress.archery == 0, "natural side discovery leaves paid equipment and its progress intact")
	check(civ.warfare_study_progress.ironwood > 0 and f.manager.get_deity_by_id("player_deity").power == power, "natural side discovery carries remainder to next path node without power cost")
	var partial = civ.warfare_study_progress.ironwood
	tech.set_warfare_path(civ.id, "mounted")
	complete_learning_round(f)
	tech.set_warfare_path(civ.id, "ranged")
	check(civ.warfare_study_progress.ironwood == partial and civ.warfare_study_progress.husbandry > 0, "switching paths retains each node's partial study")
	check(tech.research_warfare(civ.id, "ironwood") and civ.warfare_study_progress.ironwood == 0, "paid side discovery clears only its own partial progress")
	civ.warfare_study_progress.composite_bows = 239
	var locked: Dictionary = f.learning.preview(civ.id)
	check(locked.gains.martial == 0 and "Requires" in "; ".join(locked.causes.martial), "locked cross-prerequisite pauses natural gains with a reason")
	civ.learning_progress.philosophy = 99
	complete_learning_round(f)
	check(civ.tech_tiers.philosophy == 2 and not "composite_bows" in civ.warfare_discoveries, "same-round Knowledge discovery cannot cascade into Warfare")
	complete_learning_round(f)
	check("composite_bows" in civ.warfare_discoveries, "next round uses the newly fulfilled cross-prerequisite")
	turn()
	tech.set_warfare_path(civ.id, "metallurgy")
	check(f.learning.preview(civ.id).progress_before.martial == 37, "metallurgy resumes its preserved linear progress")
	var rule = load("res://scripts/simulation/warfare_research.gd")
	check(rule.preferences({"sensory":"Low-Light Vision"})[0] == "ranged" and rule.preferences({"locomotion":"Quadrupedal Gait"})[0] == "mounted", "NPC path preferences follow racial features instead of names")

func carry_bounds() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Carry Bounds")
	turn()
	current_scene.get_node("TechTree").set_warfare_path(civ.id, "ranged")
	civ.warfare_study_progress.archery = 99
	civ.warfare_study_progress.ironwood = 159
	var graph = load("res://scripts/simulation/warfare_research.gd")
	check(graph.validate(civ), "independently bounded side progress is accepted before learning")
	complete_learning_round(f)
	check(graph.validate(civ) and civ.warfare_study_progress.ironwood == 159 and not "ironwood" in civ.warfare_discoveries, "carried remainder cannot overflow an already studied next node or skip a discovery")

func warfare_combat_and_saves() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Riders")
	var enemy = realm(f, 701, "Defenders", "solaria")
	turn()
	var tech = current_scene.get_node("TechTree")
	for id in ["husbandry", "scouting"]: check(tech.research_warfare(civ.id, id), "mounted prerequisite purchased: " + id)
	check(not tech.research_warfare(civ.id, "cavalry"), "Cavalry needs agricultural development")
	tech.research(civ.id, "agriculture", "player_deity")
	check(tech.research_warfare(civ.id, "cavalry") and tech.set_warfare_doctrine(civ.id, "mounted"), "mounted doctrine unlocks with cavalry")
	var rules = load("res://scripts/simulation/warfare_research.gd")
	var race: Dictionary = f.registry.races[0]
	race.locomotion = "Quadrupedal Gait"
	var open: Dictionary = rules.tactical(civ, race, "plains", true, 0)
	var rough: Dictionary = rules.tactical(civ, race, "mountains", true, 0)
	check(open.tactics == 2 and open.fit == 1 and rough.tactics == -3 and rough.fit == 0, "mounted strengths and mountain penalties apply separately from racial fit")
	var plain = f.combat.calculate_battle({"tactics_bonus":2,"fit_bonus":1}, {}, f.grid.cells[701], 7, 7)
	check(plain.attacker_total == 10 and plain.get("attacker_tactics", 0) == 2 and plain.get("attacker_fit", 0) == 1, "combat totals and reports include separate tactics and fit fields")
	var army = f.military.muster(f.registry.cities[0].id)
	f.grid.cells[701].terrain = "mountains"
	f.military.order_march(army.id, 701)
	f.combat.set_script(load("res://tests/helpers/fixed_battle_engine.gd"))
	f.manager.end_turn("player_deity")
	await settle()
	var report: Dictionary = f.military.last_report
	check(report.get("attacker_tactics", 0) == -3 and "mountains" in report.get("attacker_tactics_reason", ""), "real marching army uses battle destination and persists negative doctrine explanation")
	check(load("res://scripts/simulation/battle_report.gd").is_valid(report), "extended battle reports validate")
	var bad_report = report.duplicate(true)
	bad_report.attacker_tactics = "bad"
	check(not load("res://scripts/simulation/battle_report.gd").is_valid(bad_report), "malformed optional tactical report fields rejected")
	var session = root.get_node("SessionController")
	var entities = f.registry.capture_entities()
	check(session.save_current_game() and session.load_game(session.current_save_id), "Warfare discoveries and battle state save/load")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "side discoveries, doctrine and partial progress roundtrip exactly")
	check(session.continue_game(), "Continue accepts a world with specialized Warfare")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "Continue preserves specialized progress and doctrine without replay")
	var state: Dictionary = session.capture_state()
	for legacy_civ in state.entities.civilizations:
		for key in ["warfare_discoveries", "warfare_study_path", "warfare_study_progress", "warfare_doctrine"]: legacy_civ.erase(key)
	for event in state.history:
		if event.has("battle_report"):
			for side in ["attacker", "defender"]:
				for suffix in ["_tactics", "_fit", "_tactics_reason"]: event.battle_report.erase(side + suffix)
	check(root.get_node("SaveManager").validate_state(state), "old worlds and old battle reports remain valid")
func npc_warfare_paths() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "NPC Archers", "solaria")
	f.registry.races[0].sensory = "Low-Light Vision"
	turn("solaria", 12)
	var ai = current_scene.get_node("NpcDeityAI")
	ai.set_script(load("res://scripts/ai/npc_deity_ai.gd"))
	var profile = f.manager.get_deity_by_id("solaria").ai_profile.duplicate(true)
	profile.branches = ["martial", "philosophy", "agriculture", "arcane", "naval"]
	var plan: Dictionary = ai._candidate("advance_civ", "solaria", profile)
	check(plan.get("node_id", "") == "archery", "NPC chooses a legal racial-fit Warfare node")
	check(ai._apply(plan, "solaria") and f.manager.get_deity_by_id("solaria").power == 6 and civ.warfare_study_path == "ranged" and civ.warfare_doctrine == "ranged", "NPC pays shared cost and sets legal natural study/doctrine")
	turn("player_deity")
	check(not ai._apply(plan, "solaria"), "stale NPC plan cannot spend outside its turn")

func warfare_tree_ui() -> void:
	var f = await learning_fixture()
	var civ = realm(f, 700, "Tree Readers")
	turn()
	var hud = current_scene.get_node("HUD")
	hud._open_research()
	await settle()
	check(hud.research_dialog.get("warfare_button") != null, "Research links to connected Warfare paths")
	if hud.research_dialog.get("warfare_button") == null: return
	hud.research_dialog.warfare_button.pressed.emit()
	await settle()
	var dialog = hud.get("warfare_dialog")
	check(dialog != null and dialog.visible and dialog.node_buttons.size() == 13, "connected tree displays all thirteen selectable nodes")
	if dialog == null: return
	civ.learning_progress.martial = 37
	dialog._select_node("mithril")
	check("0/340" in dialog.info_label.text, "future equipment nodes do not claim the next equipment node's partial study")
	dialog._select_node("composite_bows")
	check("Knowledge tier 2" in dialog.info_label.text and dialog.purchase_button.disabled, "locked node explains cross-discipline prerequisite")
	dialog._select_node("archery")
	var power = f.manager.get_deity_by_id("player_deity").power
	dialog.purchase_button.pressed.emit()
	check("archery" in civ.warfare_discoveries and f.manager.get_deity_by_id("player_deity").power == power - 6, "tree purchase targets selected legal node")
	dialog.purchase_button.pressed.emit()
	check(f.manager.get_deity_by_id("player_deity").power == power - 6, "stale tree purchase cannot repeat charges")
	dialog.study_button.pressed.emit()
	dialog.doctrine_button.pressed.emit()
	check(civ.warfare_study_path == "ranged" and civ.warfare_doctrine == "ranged", "tree controls update free study path and available doctrine")
	dialog.hide()
	for dimensions in [Vector2i(1280,720), Vector2i(800,480)]:
		root.size = dimensions
		await settle()
		dialog.open_for_civilization(civ.id)
		await settle()
		check(dialog.visible and dialog.size.x <= dimensions.x - 20 and dialog.size.y <= dimensions.y - 20, "Warfare graph fits " + str(dimensions))
		dialog.node_buttons.war_beasts.grab_focus()
		await settle()
		var button_rect: Rect2 = dialog.node_buttons.war_beasts.get_global_rect()
		check(dialog.graph_scroll.get_global_rect().encloses(button_rect), "keyboard focus reveals distant tree node in both scroll directions")
		check(dialog.close_button.get_global_rect().end.y <= dialog.size.y, "tree Close remains fixed and reachable")
		dialog.hide()
		await settle()