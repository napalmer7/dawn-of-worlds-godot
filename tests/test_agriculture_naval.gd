extends "res://tests/test_knowledge_tree.gd"
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://agriculture_naval_" + str(Time.get_ticks_usec())
	await learning_fixture()
	var tech = current_scene.get_node("TechTree")
	check(tech.has_method("research_agriculture") and tech.has_method("research_naval"), "Agriculture and Naval expose authoritative branching commands")
	if tech.has_method("research_agriculture") and tech.has_method("research_naval"):
		await branch_commands()
		await branch_completeness()
		await branch_learning()
		await branch_npc()
		await agriculture_effects()
		await naval_effects()
		await branch_interface()
	print("Agriculture Naval tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func branch_commands() -> void:
	for branch in ["agriculture","naval"]:
		var f = await learning_fixture()
		var civ = realm(f,700,"Branch Readers")
		var foreign = realm(f,750,"Other Readers","solaria")
		turn()
		var tech = current_scene.get_node("TechTree")
		var definition = tech.tree_definition(branch)
		var rules = definition.rules
		check(rules.graph_valid() and rules.NODES.size() == 17 and rules.PATHS.size() == 4, "four connected paths in " + branch)
		check(rules.known(civ) == [definition.root], "shared starting root only in " + branch)
		var before: Dictionary = root.get_node("SessionController").capture_state()
		var path = "irrigation" if branch == "agriculture" else "trade"
		var id = rules.LANES[path][0]
		check(tech.node_error(branch,civ.id,id).is_empty() and before == root.get_node("SessionController").capture_state(), "eligibility is pure for " + branch)
		var power = f.manager.get_deity_by_id("player_deity").power
		var focus_reentry = [true]
		root.get_node("EventBus").tech_researched.connect(func(_a,_b,_c,_d): focus_reentry[0] = f.learning.set_focus(civ.id,branch),CONNECT_ONE_SHOT)
		check(tech.research_node(branch,civ.id,id) and f.manager.get_deity_by_id("player_deity").power == power-6 and civ.tech_tiers[branch] == 1, "side node pays six without duplicating primary " + branch)
		check(not focus_reentry[0], "focus cannot change during research resolution " + branch)
		check(not tech.research_node(branch,civ.id,id) and not tech.research_node(branch,civ.id,"bad") and not tech.research_node(branch,foreign.id,rules.LANES[definition.primary][0]), "repeat unknown foreign nodes rejected in " + branch)
		check(tech.call("set_"+branch+"_path",civ.id,path) and tech.call("set_"+branch+"_policy",civ.id,path), "free owned unlocked choices for " + branch)
		check(not tech.call("set_"+branch+"_policy",civ.id,"pastoralism" if branch == "agriculture" else "warfare"), "locked policy rejected in " + branch)
		check(not tech.research_node(branch,civ.id,rules.LANES[path][1]), "cross prerequisite blocks " + branch)
		tech.research_knowledge(civ.id,"clay_tablets")
		check(tech.research_node(branch,civ.id,rules.LANES[path][1]), "real Writing discovery unlocks " + branch)
		var reentry = [true]
		root.get_node("EventBus").tech_researched.connect(func(_a,_b,_c,_d): reentry[0] = tech.research_node(branch,civ.id,rules.LANES[definition.primary][1]),CONNECT_ONE_SHOT)
		check(tech.research_node(branch,civ.id,rules.LANES[definition.primary][0]) and not reentry[0] and civ.tech_tiers[branch] == 2, "primary command preserves cache and guards reentry " + branch)
		var legacy = civ.duplicate(true)
		for suffix in ["discoveries","study_path","study_progress","policy"]: legacy.erase(branch+"_"+suffix)
		check(rules.validate(legacy) and rules.metadata(legacy)[branch+"_policy"] == definition.primary and rules.LANES[definition.primary][0] in rules.known(legacy), "legacy primary benefits migrate for " + branch)
		for pair in [["discoveries",[rules.LANES[path][3]]],["study_progress",{}],["study_path","bad"],["policy","bad"],["discoveries",[id,id]]]:
			var bad = civ.duplicate(true)
			bad[branch+"_"+pair[0]] = pair[1]
			check(not rules.validate(bad), "malformed metadata rejected " + branch + " " + pair[0])
		f.manager.current_age = 1
		check(not f.learning.set_focus(civ.id,branch), "natural focus is locked in Age1 " + branch)
		f.manager.current_age = 2
		f.military.busy = true
		check(not f.learning.set_focus(civ.id,branch), "natural focus is locked during battle resolution " + branch)
		f.military.busy = false
		f.manager.current_age = 1
		check(not tech.call("set_"+branch+"_path",civ.id,path), "Age1 choices locked " + branch)
		turn("solaria")
		check(not tech.call("set_"+branch+"_policy",civ.id,definition.primary), "other turn choices locked " + branch)
		turn("player_deity",100)
		f.manager.current_age = 3
		check(tech.research_node(branch,civ.id,rules.LANES[definition.primary][1]) and f.manager.get_deity_by_id("player_deity").power == 96, "Age3 charges four " + branch)

func branch_learning() -> void:
	for branch in ["agriculture","naval"]:
		var f = await learning_fixture()
		var civ = realm(f,700,"Natural Branch Readers")
		turn()
		var tech = current_scene.get_node("TechTree")
		var rules = tech.tree_definition(branch).rules
		var path = "irrigation" if branch == "agriculture" else "trade"
		tech.call("set_"+branch+"_path",civ.id,path)
		civ[branch+"_study_progress"][rules.LANES[path][0]] = 99
		civ[branch+"_study_progress"][rules.LANES[path][1]] = 159
		civ.learning_progress[branch] = 37
		var plan: Dictionary = f.learning.preview(civ.id)
		check(plan.get(branch+"_target","") == rules.LANES[path][0] and plan.progress_before[branch] == 99, "natural target is chosen side node " + branch)
		var power = f.manager.get_deity_by_id("player_deity").power
		complete_learning_round(f)
		check(rules.LANES[path][0] in civ[branch+"_discoveries"] and civ[branch+"_study_progress"][rules.LANES[path][1]] == 159 and rules.validate(civ), "bounded carry leaves accepted metadata " + branch)
		check(civ.tech_tiers[branch] == 1 and civ.learning_progress[branch] == 37 and f.manager.get_deity_by_id("player_deity").power == power, "side study preserves primary and costs no power " + branch)
		civ.learning_progress.philosophy = 99
		complete_learning_round(f)
		check(civ.tech_tiers.philosophy == 2 and not rules.LANES[path][1] in civ[branch+"_discoveries"], "same-round Writing cannot unlock side study " + branch)
		complete_learning_round(f)
		check(rules.LANES[path][1] in civ[branch+"_discoveries"], "next round uses fulfilled Writing prerequisite " + branch)
		var alternate = "pastoralism" if branch == "agriculture" else "shipbuilding"
		tech.call("set_"+branch+"_path",civ.id,alternate)
		complete_learning_round(f)
		var partial = civ[branch+"_study_progress"][rules.LANES[alternate][0]]
		tech.call("set_"+branch+"_path",civ.id,path)
		check(partial > 0 and civ[branch+"_study_progress"][rules.LANES[alternate][0]] == partial, "switch preserves independent side work " + branch)
		check(tech.research_node(branch,civ.id,rules.LANES[alternate][0]) and civ[branch+"_study_progress"][rules.LANES[alternate][0]] == 0, "paid side research clears only its own work " + branch)
		var entities = f.registry.capture_entities()
		var session = root.get_node("SessionController")
		check(session.save_current_game() and session.load_game(session.current_save_id), "new branching world saves and reloads " + branch)
		await settle()
		check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "JSON restores discoveries policies and progress without replay " + branch)
		check(session.continue_game(), "Continue accepts new branch save " + branch)
		await settle()
		check(current_scene.get_node("CivilizationRegistry").capture_entities() == entities, "Continue preserves new branch state exactly " + branch)

func branch_npc() -> void:
	for branch in ["agriculture","naval"]:
		var f = await learning_fixture()
		var civ = realm(f,700,"NPC Branch Readers","solaria")
		f.registry.races[0].societal_behavior = "Tribal" if branch == "agriculture" else "Mercantile"
		f.registry.races[0].favored_biomes = []
		turn("solaria",60)
		var ai = current_scene.get_node("NpcDeityAI")
		ai.set_script(load("res://scripts/ai/npc_deity_ai.gd"))
		var profile = f.manager.get_deity_by_id("solaria").ai_profile.duplicate(true)
		profile.branches.erase(branch)
		profile.branches.push_front(branch)
		var id = "pastoralism" if branch == "agriculture" else "fishing_boats"
		var plan: Dictionary = ai._candidate("advance_civ","solaria",profile)
		check(plan.get("node_id","") == id, "NPC chooses supported cultural path " + branch)
		check(ai._apply(plan,"solaria") and f.manager.get_deity_by_id("solaria").power == 54 and civ[branch+"_policy"] == ("pastoralism" if branch == "agriculture" else "trade"), "NPC pays canonical side cost and activates policy " + branch)
		if branch == "agriculture":
			plan = ai._candidate("advance_civ","solaria",profile)
			check(plan.get("node_id","") == "animal_husbandry" and ai._apply(plan,"solaria"), "NPC advances available pastoral follow-up")
		plan = ai._candidate("advance_civ","solaria",profile)
		check(plan.get("node_id","") == ("seed_keeping" if branch == "agriculture" else "coastal_sailing"), "NPC falls back to legal primary when cross-prerequisite blocks " + branch)
		for key in profile.age_priorities["2"]: profile.age_priorities["2"][key] = 0
		f.manager.get_deity_by_id("solaria").ai_profile = profile
		f.manager.turn_order.assign(["solaria","player_deity"])
		turn("solaria",6)
		ai.execute_turn(f.manager.get_deity_by_id("solaria"),2)
		check(f.manager.get_deity_by_id("solaria").power == 6, "disabled priorities prohibit new branch spending " + branch)

func agriculture_effects() -> void:
	var f = await learning_fixture()
	var civ = realm(f,700,"Farm Readers")
	turn()
	var tech = current_scene.get_node("TechTree")
	var geo = current_scene.get_node("Geopolitics")
	var race: Dictionary = f.registry.races[0]
	race.procreation_rate = 1.0
	race.favored_biomes = []
	var cell: Dictionary = f.grid.cells[700]
	cell.terrain = "desert"
	cell.erase("fertility")
	land(f,geo.adjacent_indices(700))
	var base = geo.growth_rate(cell,race,civ)
	tech.research_agriculture(civ.id,"irrigation")
	check(is_equal_approx(geo.growth_rate(cell,race,civ),base), "inactive Irrigation grants no growth")
	tech.set_agriculture_policy(civ.id,"irrigation")
	check(is_equal_approx(geo.growth_rate(cell,race,civ),base), "landlocked Irrigation grants no water benefit")
	f.grid.cells[701].terrain = "ocean"
	f.grid.cells[701].elevation = -0.2
	check(is_equal_approx(geo.growth_rate(cell,race,civ),base), "salt ocean does not qualify as freshwater")
	f.grid.cells[701].terrain = "shallow_water"
	check(is_equal_approx(geo.growth_rate(cell,race,civ),base+0.03*0.08+0.01), "actual growth consumes freshwater fertility and desert resilience")
	cell.fertility = 0.99
	check(geo.effective_fertility(cell,civ) == 1.0, "Irrigation fertility remains capped")
	cell.erase("fertility")
	var before = f.registry.cities[0].population
	var expected = int(floor(before*geo.growth_rate(cell,race,civ)))
	complete_learning_round(f)
	check(f.registry.cities[0].population == before+expected, "completed round matches Agriculture growth preview")
	turn()
	tech.research_agriculture(civ.id,"pastoralism")
	tech.research_agriculture(civ.id,"animal_husbandry")
	tech.set_agriculture_policy(civ.id,"cultivation")
	cell.terrain = "plains"
	base = geo.growth_rate(cell,race,civ)
	race.societal_behavior = "Tribal"
	race.locomotion = "Quadrupedal Gait"
	tech.set_agriculture_policy(civ.id,"pastoralism")
	check(is_equal_approx(geo.growth_rate(cell,race,civ),base*1.06), "pastoral growth includes one profile-fit bonus, not duplicate qualifiers")
	cell.terrain = "mountains"
	tech.set_agriculture_policy(civ.id,"cultivation")
	base = geo.growth_rate(cell,race,civ)
	tech.set_agriculture_policy(civ.id,"pastoralism")
	check(is_equal_approx(geo.growth_rate(cell,race,civ),base*0.98), "pastoral mountain penalty stays despite racial fit")
	tech.research_agriculture(civ.id,"foraging")
	tech.set_agriculture_policy(civ.id,"foraging")
	race.favored_biomes = ["forest"]
	race.carapace_or_skin = "Photosynthetic Epidermis"
	check(is_equal_approx(tech.Agriculture.growth_multiplier(civ,race,"forest"),1.04) and is_equal_approx(tech.Agriculture.growth_multiplier(civ,race,"desert"),0.98), "foraging habitat/skin fit and poor terrain tradeoff are bounded")

func naval_effects() -> void:
	var f = await learning_fixture()
	var civ = realm(f,700,"Coastal Readers")
	var enemy = realm(f,702,"Harbor Defenders","solaria")
	turn()
	var tech = current_scene.get_node("TechTree")
	var geo = current_scene.get_node("Geopolitics")
	var coast: Dictionary = f.grid.cells[700]
	var city: Dictionary = f.registry.cities[0]
	var race: Dictionary = f.registry.races[0]
	land(f,geo.adjacent_indices(700))
	var wealth = city.wealth
	tech.research_naval(civ.id,"fishing_boats")
	complete_learning_round(f)
	check(city.wealth == wealth, "inactive Trade does not pay wealth")
	tech.set_naval_policy(civ.id,"trade")
	complete_learning_round(f)
	check(city.wealth == wealth, "landlocked Trade does not pay wealth")
	f.grid.cells[701].terrain = "shallow_water"
	f.grid.cells[701].elevation = -0.2
	complete_learning_round(f)
	check(city.wealth == wealth+2, "completed round pays actual coastal Trade income")
	var again = city.wealth
	check(not geo.simulate_round(f.manager.current_round,f.manager.current_age,f.manager.current_year) and city.wealth == again, "same-round Trade income cannot replay")
	turn()
	civ.tech_tiers.merge({"martial":3,"philosophy":2,"arcane":4,"naval":3},true)
	civ.naval_discoveries.append_array(["boatbuilding","drydocks","reinforced_hulls","sky_skiffs"])
	tech.set_naval_policy(civ.id,"shipbuilding")
	var attacker = f.military.muster(city.id)
	var inspector = current_scene.get_node("HUD").army_dialog
	inspector.selected_army = attacker.id
	inspector.target_field.value = 701
	inspector.refresh_state()
	check("Route budget: 5 cells" in inspector.army_label.text, "army inspector uses the same route-specific Naval movement budget")
	check(f.military.movement_steps(civ,[700,701,702]) == 5, "Shipbuilding adds water-route march steps to shared navigation")
	check(f.military.movement_steps(civ,[700,702]) == 3, "Shipbuilding gives no dry-route speed")
	civ.tech_tiers.naval = 5
	check(f.military.movement_steps(civ,[700,701,702]) == f.grid.cells.size(), "historical global navigation remains the movement cap")
	civ.tech_tiers.naval = 3
	var specialized = civ.duplicate(true)
	specialized.tech_tiers.martial = 5
	specialized.naval_discoveries.append_array(["boarding_tactics","war_galleys","heavy_warships","mithrilclads"])
	specialized.naval_policy = "warfare"
	race.carapace_or_skin = "Amphibious Skin"
	var deep = {"terrain":"deep_ocean"}
	var shallow = {"terrain":"shallow_water"}
	check(tech.Naval.combat(specialized,race,deep,true).bonus == 3 and tech.Naval.combat(specialized,race,shallow,true).bonus == 2, "heavy naval attack loses one in shallows")
	check(tech.Naval.combat(specialized,race,deep,false).bonus == 2 and tech.Naval.combat(specialized,race,shallow,false).bonus == 1 and tech.Naval.combat(specialized,race,deep,false).fit == 1, "naval defense and Amphibious fit remain separate")
	check(tech.Naval.combat(specialized,race,{"terrain":"plains"},false).bonus == 0 and tech.Naval.combat(specialized,race,{"terrain":"plains"},false).fit == 0, "side Naval bonuses never affect inland battlefields")
	tech.research_naval(civ.id,"boarding_tactics")
	tech.set_naval_policy(civ.id,"warfare")
	race.military_bonus = 100
	turn("solaria")
	enemy.tech_tiers.philosophy = 2
	enemy.naval_discoveries.assign(["boatbuilding","drydocks"])
	tech.set_naval_policy(enemy.id,"shipbuilding","solaria")
	f.registry.races[1].carapace_or_skin = "Amphibious Skin"
	var defender = f.military.muster(f.registry.cities[1].id,"solaria")
	defender.cell_index = 701
	turn()
	check(f.military.order_march(attacker.id,701), "real naval encounter accepts existing shallow-water route")
	complete_learning_round(f)
	var report = f.military.last_report
	check(report.get("attacker_naval",0) == 1 and report.get("defender_naval",0) == 1 and report.get("defender_naval_fit",0) == 1, "real battle publishes Naval policy and racial modifiers")
	var validator = load("res://scripts/simulation/battle_report.gd")
	check(validator.is_valid(report), "new Naval battle report validates")
	var bad = report.duplicate(true)
	bad.defender_naval = 4
	check(not validator.is_valid(bad), "malformed Naval report bonus rejected")
	var legacy = report.duplicate(true)
	for side in ["attacker","defender"]:
		for suffix in ["_naval","_naval_fit","_naval_reason"]: legacy.erase(side+suffix)
	check(validator.is_valid(legacy), "historical battle reports remain accepted")
	var hud = current_scene.get_node("HUD")
	hud.battle_dialog.show_battle_result(report)
	check("Naval policy" in hud.battle_dialog.report_text.text, "battle view explains Naval contribution")
	hud.battle_dialog.hide()
	var session = root.get_node("SessionController")
	var entities = f.registry.capture_entities()
	check(session.save_current_game() and session.load_game(session.current_save_id), "world with water battle and Naval effects saves and loads")
	await settle()
	var restored = current_scene.get_node("CivilizationRegistry").capture_entities()
	var expected_report: Dictionary = JSON.parse_string(JSON.stringify(report))
	check(restored == entities and current_scene.get_node("Chronicler").history_log.any(func(entry): return entry.get("battle_report",{}) == expected_report), "water army and saved battle history persist without replay")

func branch_interface() -> void:
	var f = await learning_fixture()
	var civ = realm(f,700,"Branch Inspectors")
	civ.name = "W".repeat(64)
	var foreign = realm(f,750,"Unknown Sailors","solaria")
	turn()
	var hud = current_scene.get_node("HUD")
	for branch in ["agriculture","naval"]:
		hud._open_research()
		var dialog = hud.research_dialog
		dialog._select_branch(branch)
		await settle()
		check(dialog.node_buttons.size() == 17 and dialog.study_button.visible and dialog.doctrine_button.visible, "main UI has four real paths and choices " + branch)
		if dialog.node_buttons.size() != 17:
			dialog.hide()
			await settle()
			continue
		var first = "foraging" if branch == "agriculture" else "boatbuilding"
		var path = "foraging" if branch == "agriculture" else "shipbuilding"
		dialog._select_node(first)
		dialog.purchase_button.pressed.emit()
		dialog.study_button.pressed.emit()
		dialog.doctrine_button.pressed.emit()
		check(first in civ[branch+"_discoveries"] and civ[branch+"_study_path"] == path and civ[branch+"_policy"] == path, "UI purchases then chooses actual new study/policy " + branch)
		dialog.focus_button.pressed.emit()
		check(civ.learning_focus == branch, "natural focus uses selected discipline " + branch)
		dialog.hide()
		await settle()
		for dimensions in [Vector2i(1280,720),Vector2i(800,480)]:
			root.size = dimensions
			await settle()
			dialog.open_for_civilization(civ.id)
			dialog._select_branch(branch)
			await settle()
			var last = "sacred_groves" if branch == "agriculture" else "sky_skiffs"
			dialog.node_buttons[last].grab_focus()
			await settle()
			check(dialog.size.x <= dimensions.x-20 and dialog.size.y <= dimensions.y-20, "four-lane graph with long realm name fits " + branch + str(dimensions))
			if dimensions.x == 1280: check(dialog.graph_canvas.custom_minimum_size.x <= dialog.graph_scroll.size.x-12, "all four paths fit together at normal window size " + branch)
			check(dialog.graph_scroll.get_global_rect().encloses(dialog.node_buttons[last].get_global_rect()), "keyboard reveals fourth-lane final node " + branch + str(dimensions))
			check(dialog.close_button.get_global_rect().end.y <= dialog.size.y, "four-lane Close stays fixed " + branch)
			dialog.hide()
			await settle()
	var model = load("res://scripts/ui/browser_model.gd")
	var owned = model.civilization(civ.id,f.registry,f.grid.cells,f.manager.deities)
	check("Agriculture policy" in owned.private.status and "Naval policy" in owned.private.status and "Foraging" in owned.private.discoveries and "Boatbuilding" in owned.private.discoveries, "owned browser exposes policies and named side discoveries")
	check(model.civilization(foreign.id,f.registry,f.grid.cells,f.manager.deities).private.is_empty(), "foreign new research stays absent from private browser data")

func branch_completeness() -> void:
	var f = await learning_fixture()
	var civ = realm(f,700,"Complete Readers")
	turn("player_deity",500)
	var tech = current_scene.get_node("TechTree")
	for branch in tech.CATEGORIES: civ.tech_tiers[branch] = 5
	for branch in ["agriculture","naval"]:
		var rules = tech.tree_definition(branch).rules
		for path in rules.PATHS:
			if path == tech.tree_definition(branch).primary: continue
			for id in rules.LANES[path]:
				check(tech.research_node(branch,civ.id,id), "all cross-linked side nodes are purchasable: "+id)
			check(tech.call("set_"+branch+"_policy",civ.id,path) and rules.validate(civ), "completed side policy validates: "+branch+" "+path)
		check(rules.known(civ).size() == 17 and rules.validate(civ), "all seventeen discoveries persist without duplicate primary benefits "+branch)
		var broken = civ.duplicate(true)
		broken.erase(branch+"_policy")
		check(not rules.validate(broken), "partial new metadata group is rejected "+branch)
		broken = civ.duplicate(true)
		broken[branch+"_study_progress"][rules.side_nodes()[0]] = 1
		check(not rules.validate(broken), "learned side node cannot retain progress "+branch)
	var legacy: Dictionary = root.get_node("SessionController").capture_state()
	for old in legacy.entities.civilizations:
		for branch in ["agriculture","naval"]:
			for suffix in ["discoveries","study_path","study_progress","policy"]: old.erase(branch+"_"+suffix)
	check(root.get_node("SaveManager").validate_state(legacy), "full legacy state with existing primary technologies remains accepted")
	tech.set_agriculture_policy(civ.id,"irrigation")
	var geo = current_scene.get_node("Geopolitics")
	var race: Dictionary = f.registry.races[0]
	race.procreation_rate = 5.0
	f.grid.cells[700].fertility = 1.0
	check(geo.growth_rate(f.grid.cells[700],race,civ) == 0.5, "combined late Agriculture growth respects existing cap")
	tech.set_agriculture_path(civ.id,"pastoralism")
	tech.set_naval_path(civ.id,"trade")
	var plan: Dictionary = f.learning.preview(civ.id)
	check(plan.gains.agriculture == 0 and plan.gains.naval == 0, "completed side paths do not create new natural progress")
