extends "res://tests/test_browsers.gd"
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://knowledge_tests_" + str(Time.get_ticks_usec())
	var f = await learning_fixture()
	check(current_scene.get_node("TechTree").has_method("research_knowledge"), "Knowledge exposes real node research commands")
	if current_scene.get_node("TechTree").has_method("research_knowledge"):
		await knowledge_commands()
		await knowledge_natural()
		await knowledge_effects()
		await unified_research()
		await knowledge_npc()
	print("Knowledge tree tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func knowledge_commands() -> void:
	var f = await learning_fixture()
	var civ = realm(f,700,"Readers")
	var other = realm(f,750,"Others","solaria")
	turn()
	var tech = current_scene.get_node("TechTree")
	var rules = load("res://scripts/simulation/knowledge_research.gd")
	check(rules.graph_valid() and rules.NODES.size() == 13 and rules.known(civ) == ["oral_traditions"], "Knowledge has connected writing, infrastructure and scholarship paths")
	var before = root.get_node("SessionController").capture_state()
	check(tech.knowledge_node_error(civ.id,"community").is_empty() and before == root.get_node("SessionController").capture_state(), "Knowledge node preview is pure")
	check(not tech.research_knowledge(civ.id,"logistics") and not tech.research_knowledge(other.id,"community") and not tech.research_knowledge(civ.id,"bad"), "unknown, skipped and foreign nodes rejected")
	var power = f.manager.get_deity_by_id("player_deity").power
	check(tech.research_knowledge(civ.id,"community") and f.manager.get_deity_by_id("player_deity").power == power-6 and civ.tech_tiers.philosophy == 1, "side node costs six without duplicating writing benefits")
	check(not tech.research_knowledge(civ.id,"community"), "repeat Knowledge purchase spends nothing")
	check(tech.set_knowledge_path(civ.id,"infrastructure") and tech.set_knowledge_policy(civ.id,"infrastructure"), "Community unlocks free owned Infrastructure policy")
	check(not tech.set_knowledge_policy(civ.id,"scholarship") and not tech.set_knowledge_path(other.id,"writing"), "Knowledge choice unlocks and ownership enforced")
	check(not tech.research_knowledge(civ.id,"roads"), "Roads needs real agriculture prerequisite")
	tech.research(civ.id,"agriculture","player_deity")
	check(tech.research_knowledge(civ.id,"roads") and not tech.research_knowledge(civ.id,"logistics"), "Logistics requires further agriculture")
	tech.research(civ.id,"agriculture","player_deity")
	check(tech.research_knowledge(civ.id,"logistics") and not tech.research_knowledge(civ.id,"imperial_networks"), "Imperial Networks requires naval development")
	for _i in 2: tech.research(civ.id,"naval","player_deity")
	check(tech.research_knowledge(civ.id,"imperial_networks"), "fully linked infrastructure completes")
	turn()
	check(tech.research_knowledge(civ.id,"inquiry") and not tech.research_knowledge(civ.id,"academies"), "Academies requires writing knowledge")
	var reentry = [true]
	root.get_node("EventBus").tech_researched.connect(func(_a,_b,_c,_d): reentry[0] = tech.research_knowledge(civ.id,"academies"), CONNECT_ONE_SHOT)
	check(tech.research_knowledge(civ.id,"clay_tablets") and not reentry[0], "primary node shares writing cache and blocks reentrant side purchase")
	check(tech.research_knowledge(civ.id,"academies") and not tech.research_knowledge(civ.id,"natural_philosophy"), "scholarship cross-link requires further writing")
	tech.research_knowledge(civ.id,"written_word")
	check(tech.research_knowledge(civ.id,"natural_philosophy") and not tech.research_knowledge(civ.id,"universal_scholarship"), "last scholarship node requires writing and Mage foundations")
	tech.research_knowledge(civ.id,"libraries")
	for _i in 2: tech.research(civ.id,"arcane","player_deity")
	check(tech.research_knowledge(civ.id,"universal_scholarship"), "Scholarship final node obeys all cross-links")
	turn("player_deity",100)
	f.manager.current_age = 3
	check(tech.research_knowledge(civ.id,"great_archives") and civ.tech_tiers.philosophy == 5 and f.manager.get_deity_by_id("player_deity").power == 96, "writing final node preserves existing income and Age3 price")
	f.manager.current_age = 1
	check(not tech.set_knowledge_path(civ.id,"writing"), "policy/path commands locked in Age1")
	f.manager.current_age = 2
	turn("solaria")
	check(not tech.set_knowledge_policy(civ.id,"writing"), "policy commands locked outside founder turn")
	var legacy = civ.duplicate(true)
	for key in ["knowledge_discoveries","knowledge_study_path","knowledge_study_progress","knowledge_policy"]: legacy.erase(key)
	check(rules.validate(legacy) and "great_archives" in rules.known(legacy) and rules.metadata(legacy).knowledge_policy == "writing", "old writing tiers migrate without new side benefits")
	for pair in [["knowledge_discoveries",["logistics"]],["knowledge_study_progress",{}],["knowledge_study_path","bad"],["knowledge_policy","bad"]]:
		var bad = civ.duplicate(true)
		bad[pair[0]] = pair[1]
		check(not rules.validate(bad), "Knowledge rejects malformed " + pair[0])

func knowledge_natural() -> void:
	var f = await learning_fixture()
	var civ = realm(f,700,"Natural Scholars")
	turn()
	var tech = current_scene.get_node("TechTree")
	var rules = load("res://scripts/simulation/knowledge_research.gd")
	tech.set_knowledge_path(civ.id,"scholarship")
	civ.knowledge_study_progress.inquiry = 99
	civ.knowledge_study_progress.academies = 159
	civ.learning_progress.philosophy = 37
	var plan: Dictionary = f.learning.preview(civ.id)
	check(plan.get("knowledge_target","") == "inquiry" and plan.progress_before.philosophy == 99, "natural Knowledge follows selected node and independent progress")
	var power = f.manager.get_deity_by_id("player_deity").power
	complete_learning_round(f)
	check("inquiry" in civ.knowledge_discoveries and civ.knowledge_study_progress.inquiry == 0 and civ.knowledge_study_progress.academies == 159 and rules.validate(civ), "natural discovery carries within accepted save bounds")
	check(civ.tech_tiers.philosophy == 1 and civ.learning_progress.philosophy == 37 and f.manager.get_deity_by_id("player_deity").power == power, "natural side study preserves writing work and spends no power")
	check(f.learning.preview(civ.id).gains.philosophy == 0, "unfulfilled writing prerequisite pauses scholarship")
	civ.learning_progress.philosophy = 99
	# Writing must be studied on its own path; side work cannot satisfy itself.
	tech.set_knowledge_path(civ.id,"writing")
	complete_learning_round(f)
	tech.set_knowledge_path(civ.id,"scholarship")
	check(civ.tech_tiers.philosophy == 2 and not "academies" in civ.knowledge_discoveries, "separate writing discovery does not grant side node in same round")
	complete_learning_round(f)
	check("academies" in civ.knowledge_discoveries, "later round uses fulfilled writing prerequisite")
	check(current_scene.get_node("Chronicler").history_log.any(func(entry): return entry.get("node_id","") == "academies" and "Academies" in entry.text), "natural Knowledge history uses its own node catalog")
	tech.set_knowledge_path(civ.id,"infrastructure")
	complete_learning_round(f)
	var partial = civ.knowledge_study_progress.community
	tech.set_knowledge_path(civ.id,"scholarship")
	check(partial > 0 and civ.knowledge_study_progress.community == partial, "path switching retains separate side work")
	check(tech.research_knowledge(civ.id,"community") and civ.knowledge_study_progress.community == 0, "paid Knowledge discovery clears only purchased work")
	var entities = f.registry.capture_entities()
	var session = root.get_node("SessionController")
	check(session.save_current_game() and session.load_game(session.current_save_id), "Knowledge state saves and reloads")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "Knowledge progress and choices roundtrip exactly")
	check(session.continue_game(), "Continue opens Knowledge world")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "Continue never replays Knowledge advancement")

func knowledge_effects() -> void:
	var f = await learning_fixture()
	var civ = realm(f,700,"Builders")
	turn()
	var tech = current_scene.get_node("TechTree")
	var geo = current_scene.get_node("Geopolitics")
	var race: Dictionary = f.registry.races[0]
	race.societal_behavior = "Communal Democracy"
	var rate = geo.growth_rate(f.grid.cells[700],race,civ)
	tech.research_knowledge(civ.id,"community")
	check(geo.growth_rate(f.grid.cells[700],race,civ) == rate, "inactive Infrastructure does not stack a growth bonus")
	tech.set_knowledge_policy(civ.id,"infrastructure")
	check(is_equal_approx(geo.growth_rate(f.grid.cells[700],race,civ),rate*1.04), "actual growth applies active policy and communal fit")
	tech.set_knowledge_policy(civ.id,"writing")
	check(is_equal_approx(geo.growth_rate(f.grid.cells[700],race,civ),rate), "writing policy restores ordinary growth")
	var normal: Dictionary = f.learning.preview(civ.id)
	tech.research_knowledge(civ.id,"inquiry")
	tech.set_knowledge_policy(civ.id,"scholarship")
	var study: Dictionary = f.learning.preview(civ.id)
	check(study.gains.arcane == normal.gains.arcane+3 and study.gains.philosophy == normal.gains.philosophy, "Scholarship and scholarly fit improve other disciplines without self-amplification")
	check("Scholarship" in "; ".join(study.causes.arcane), "natural forecast explains policy study gains")
	tech.set_knowledge_policy(civ.id,"infrastructure")
	tech.research(civ.id,"agriculture","player_deity")
	tech.research_knowledge(civ.id,"roads")
	land(f,[701,702])
	check(f.military.has_method("movement_steps"), "army service exposes shared route-based movement preview")
	if f.military.has_method("movement_steps"):
		check(f.military.movement_steps(civ,[700,701,702]) == 2, "Roads adds one step on entirely dry route")
		f.grid.cells[701].terrain = "shallow_water"
		f.grid.cells[701].elevation = -0.1
		check(f.military.movement_steps(civ,[700,701,702]) == 1, "a water cell disables land-route bonus")
		land(f,[701])
	var army = f.military.muster(f.registry.cities[0].id)
	f.military.order_march(army.id,702)
	complete_learning_round(f)
	check(army.cell_index == 702, "real march consumes same active Infrastructure steps")

func unified_research() -> void:
	var f = await learning_fixture()
	var civ = realm(f,700,"Unified Readers")
	turn()
	var hud = current_scene.get_node("HUD")
	hud._open_research()
	await settle()
	var screen = hud.research_dialog
	check(screen.get("integrated") == true, "Research opens connected trees directly instead of duplicate tier cards")
	if screen.get("integrated") != true: return
	check(screen.branch_buttons.size() == 5 and hud.get("warfare_dialog") == null and hud.get("arcane_dialog") == null, "all disciplines share one research window")
	check(screen.get("research_buttons") == null, "old purchasable tier list is removed")
	for branch in ["martial","arcane","philosophy","agriculture","naval"]:
		screen._select_branch(branch)
		await settle()

		check(screen.node_buttons.size() == (17 if branch in ["agriculture","naval"] else 13), "native node graph displayed for " + branch)
	screen._select_branch("philosophy")
	screen._select_node("community")
	var power = f.manager.get_deity_by_id("player_deity").power
	screen.purchase_button.pressed.emit()
	screen.study_button.pressed.emit()
	screen.doctrine_button.pressed.emit()
	check("community" in civ.knowledge_discoveries and civ.knowledge_study_path == "infrastructure" and civ.knowledge_policy == "infrastructure" and f.manager.get_deity_by_id("player_deity").power == power-6, "unified graph purchases and chooses actual Knowledge policy")
	screen.focus_button.pressed.emit()
	check(civ.learning_focus == "philosophy", "unified trees preserve free natural discipline focus")
	screen.clear_focus_button.pressed.emit()
	check(civ.learning_focus == "", "unified focus can be cleared")
	screen.hide()
	for dimensions in [Vector2i(1280,720),Vector2i(800,480)]:
		root.size = dimensions
		await settle()
		hud._open_research()
		screen._select_branch("philosophy")
		await settle()
		screen.node_buttons.universal_scholarship.grab_focus()
		await settle()
		check(screen.size.x <= dimensions.x-20 and screen.size.y <= dimensions.y-20 and screen.graph_scroll.get_global_rect().encloses(screen.node_buttons.universal_scholarship.get_global_rect()), "unified Knowledge tree fits and reveals focused nodes " + str(dimensions))
		check(screen.close_button.get_global_rect().end.y <= screen.size.y, "unified Close remains fixed")
		screen.hide()
		await settle()

func knowledge_npc() -> void:
	var f = await learning_fixture()
	var civ = realm(f,700,"Communal Readers","solaria")
	f.registry.races[0].societal_behavior = "Communal Democracy"
	turn("solaria",30)
	var ai = current_scene.get_node("NpcDeityAI")
	ai.set_script(load("res://scripts/ai/npc_deity_ai.gd"))
	var profile = f.manager.get_deity_by_id("solaria").ai_profile.duplicate(true)
	profile.branches = ["philosophy","martial","arcane","agriculture","naval"]
	var plan: Dictionary = ai._candidate("advance_civ","solaria",profile)
	check(plan.get("node_id","") == "community", "NPC culture prefers legal Infrastructure foundation")
	check(ai._apply(plan,"solaria") and civ.knowledge_study_path == "infrastructure" and civ.knowledge_policy == "infrastructure" and f.manager.get_deity_by_id("solaria").power == 24, "NPC pays shared cost and activates unlocked policy")
	plan = ai._candidate("advance_civ","solaria",profile)
	check(plan.get("node_id","") == "clay_tablets", "NPC falls back to legal Writing when Roads lacks agriculture")
	check(ai._apply(plan,"solaria") and civ.tech_tiers.philosophy == 2, "NPC fallback purchases actual Writing discovery")
	for key in profile.age_priorities["2"]: profile.age_priorities["2"][key] = 0
	f.manager.get_deity_by_id("solaria").ai_profile = profile
	f.manager.turn_order.assign(["solaria","player_deity"])
	turn("solaria",6)
	ai.execute_turn(f.manager.get_deity_by_id("solaria"),2)
	check(f.manager.get_deity_by_id("solaria").power == 6 and civ.knowledge_discoveries == ["community"], "disabled priorities prevent Knowledge spending")
	var rules = load("res://scripts/simulation/knowledge_research.gd")
	check(rules.preferences({"intelligence_level":"Scholastic"})[0] == "scholarship", "NPC scholarly cognition prefers Scholarship")
