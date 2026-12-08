extends "res://tests/test_evolution.gd"
func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://synthesis_tests_" + str(Time.get_ticks_usec())
	check(ResourceLoader.exists("res://scripts/simulation/race_synthesis.gd"), "race synthesizer catalog and generator exists")
	if ResourceLoader.exists("res://scripts/simulation/race_synthesis.gd"):
		await catalog_and_founding()
		await synthesis_controls()
		await synthesis_edges()
	print("Synthesis tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func catalog_and_founding() -> void:
	var S = load("res://scripts/simulation/race_synthesis.gd")
	check(S.ARCHETYPES.size() == 11, "all requested archetypes included")
	var counts = {"civilized": 0, "monstrous": 0, "aberration": 0}
	for id in S.ARCHETYPES:
		var profile: Dictionary = S.archetype(id)
		counts[profile.category] += 1
		check(S.profile_error(profile).is_empty(), "valid archetype: " + id)
		var f = await evolution_fixture()
		land(f, [700])
		turn()
		var civ: Dictionary = f.registry.found_race(profile, 700)
		check(not civ.is_empty() and f.registry.races[0].archetype_id == id, "archetype founds complete race: " + id)
		if civ.is_empty(): continue
		var race: Dictionary = f.registry.races[0]
		check(race.myth == profile.myth and race.culture == profile.culture and race.favored_biomes == profile.favored_biomes and race.sensory == profile.sensory and race.locomotion == profile.locomotion, "founding retains rich archetype data")
		check(race.military_bonus == profile.military_bonus and is_equal_approx(race.procreation_rate, profile.procreation_rate) and civ.color == profile.banner_color, "mechanical values and banner apply to world")
		check(root.get_node("SaveManager").validate_state(root.get_node("SessionController").capture_state()), "rich profile saves validly")
	check(counts == {"civilized": 4, "monstrous": 5, "aberration": 2}, "archetype categories match requested roster")
	var f = await evolution_fixture()
	land(f, [700, 701])
	f.grid.cells[700].terrain = "forest"
	f.grid.cells[701].terrain = "desert"
	var human: Dictionary = S.archetype("humans")
	var forest: Dictionary = S.contextual_lore(human, f.grid.cells[700], 10)
	var desert: Dictionary = S.contextual_lore(human, f.grid.cells[701], 10)
	check(forest.myth != desert.myth and "forest" in forest.myth.to_lower() and "desert" in desert.myth.to_lower(), "cradle terrain changes myth")
	check(forest.culture != desert.culture, "cradle changes cultural context")
	var rolled: Dictionary = S.synthesize("monstrous", f.grid.cells[700], 42)
	check(rolled == S.synthesize("monstrous", f.grid.cells[700], 42) and rolled.category == "monstrous" and S.profile_error(rolled).is_empty(), "seeded synthesis repeatable and valid")
func synthesis_controls() -> void:
	var f = await evolution_fixture()
	land(f, [700, 701])
	f.grid.selected_indices.assign([700])
	turn()
	var hud = current_scene.get_node("HUD")
	hud.race_dialog.open_for_cell(700)
	var dialog = hud.race_dialog
	check(dialog.has_method("load_archetype"), "creator supports loading archetypes into synthesizer")
	if not dialog.has_method("load_archetype"): return
	var power = f.manager.get_deity_by_id("player_deity").power
	dialog.load_archetype("lizardmen")
	var p: Dictionary = dialog.get_profile()
	check(p.name == "Lizardmen" and p.category == "monstrous" and p.sensory == "Thermal Pit Organs" and p.military_bonus == 2, "entire archetype profile loads")
	check(dialog.active_tab == "synthesizer" and f.registry.races.is_empty() and power == f.manager.get_deity_by_id("player_deity").power, "loading archetype edits freely")
	dialog.fields["name"].text = "Marsh Scions"
	dialog.fields["culture"].text = "Custom council of the old marsh."
	dialog._show_tab("archetypes")
	dialog._filter_category("aberration")
	check(dialog.archetype_cards["chitin"].visible and not dialog.archetype_cards["humans"].visible, "archetype category filtering")
	dialog._show_tab("synthesizer")
	check(dialog.get_profile().name == "Marsh Scions" and dialog.get_profile().culture == "Custom council of the old marsh.", "browsing tabs preserves custom work")
	dialog._adapt_context()
	p = dialog.get_profile()
	check(p.context_cradle_index == 700 and not p.myth.is_empty() and p.culture != "Custom council of the old marsh.", "explicit adaptation regenerates cradle myth and culture")
	var original = p.myth
	f.grid.selected_indices.assign([701])
	f.grid.cells[701].terrain = "desert"
	root.get_node("EventBus").cell_selected.emit(701, f.grid.cells[701])
	dialog._adapt_context()
	check(dialog.get_profile().context_cradle_index == 701 and dialog.get_profile().myth != original and "desert" in dialog.get_profile().myth.to_lower(), "new cradle regenerates relevant context")
	check(power == f.manager.get_deity_by_id("player_deity").power, "all browsing and synthesis are free")
	dialog.fields["name"].text = "Marsh Scions"
	dialog.submit_button.pressed.emit()
	check(f.registry.races.size() == 1 and f.registry.cities[0].cell_index == 701 and f.manager.get_deity_by_id("player_deity").power == power - 6, "actual creator submits current profile and cradle at real cost")
	check(f.registry.races[0].myth == dialog.get_profile().myth and f.registry.races[0].military_bonus == 2, "creator persists generated context and edited stats")
func synthesis_edges() -> void:
	var S = load("res://scripts/simulation/race_synthesis.gd")
	var f = await evolution_fixture()
	land(f, [700, 701])
	turn()
	var profile: Dictionary = S.archetype("chitin")
	profile.merge(S.contextual_lore(profile, f.grid.cells[700], 10), true)
	profile.myth += "\nA second verse remembers the first brood."
	var civ: Dictionary = f.registry.found_race(profile, 700)
	var session = root.get_node("SessionController")
	var snapshot: Dictionary = session.capture_state()
	var records: Dictionary = f.registry.capture_entities()
	check(session.save_current_game() and session.load_game(session.current_save_id), "synthesized world saves and loads")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").capture_entities() == records, "rich profiles roundtrip without mutation")
	check(session.continue_game(), "continue synthesized world")
	await settle()
	check(current_scene.get_node("CivilizationRegistry").races[0].myth == profile.myth, "continue keeps edited multiline myth")
	for pair in [["category", "bad"], ["archetype_id", "missing"], ["myth", "x".repeat(2049)], ["culture", "x".repeat(1025)], ["locomotion", 42], ["sensory", ""], ["favored_biomes", ["ocean"]], ["favored_biomes", ["forest", "forest"]], ["banner_color", "not-a-color"], ["tech_affinity", 3.0], ["context_cradle_index", 1152]]:
		var bad = snapshot.duplicate(true)
		bad.entities.races[0][pair[0]] = pair[1]
		check(not root.get_node("SaveManager").validate_state(bad), "malformed synthesis metadata rejected: " + str(pair[0]))
	var legacy = snapshot.duplicate(true)
	for key in S.DEFAULTS: legacy.entities.races[0].erase(key)
	check(root.get_node("SaveManager").validate_state(legacy), "older saves without synthesis metadata remain valid")
	current_scene.get_node("CivilizationRegistry").restore_entities(legacy.entities)
	check(current_scene.get_node("CivilizationRegistry").races[0].category == "civilized" and current_scene.get_node("CivilizationRegistry").races[0].myth == "", "legacy restore defaults new fields safely")
	var seeds = 0
	for category in S.CATEGORIES:
		for seed_value in range(12):
			var generated: Dictionary = S.synthesize(category, snapshot.world.cells[700], seed_value)
			if S.profile_error(generated).is_empty(): seeds += 1
	check(seeds == 36, "synthesis valid across category/seed combinations")
	seed(1234)
	var expected = randi()
	seed(1234)
	S.synthesize("civilized", snapshot.world.cells[700], 42)
	check(randi() == expected, "synthesis never consumes simulation RNG")
	f = await evolution_fixture()
	land(f, [700, 701])
	turn()
	f.grid.selected_indices.assign([700])
	var dialog = current_scene.get_node("HUD").race_dialog
	dialog.open_for_cell(700)
	dialog.load_archetype("humans")
	var power = f.manager.get_deity_by_id("player_deity").power
	f.grid.selected_indices.assign([701])
	dialog.submit_button.pressed.emit()
	check(f.registry.races.is_empty() and f.manager.get_deity_by_id("player_deity").power == power, "same-frame unnotified cradle change cannot spend or found")
	f.grid.selected_indices.assign([700])
	dialog._synthesize()
	check(not dialog.get_profile().name.is_empty() and dialog.get_profile().context_cradle_index == 700, "Generate Profile fills complete contextual form")
	var before = dialog.get_profile()
	dialog._roll_realm()
	check(dialog.get_profile().name == before.name and dialog.get_profile().myth == before.myth, "realm roll preserves species and prose")
	dialog._roll_species()
	check(dialog.get_profile().culture == before.culture, "species roll preserves manual culture")
	dialog._show_tab("archetypes")
	dialog._adapt_archetype("elves")
	dialog.load_archetype("elves")
	check(dialog.get_profile().context_cradle_index == 700 and not dialog.get_profile().culture.is_empty(), "card-context adaptation loads into synthesizer")
	for dimensions in [Vector2i(1280, 720), Vector2i(800, 480)]:
		dialog.hide()
		root.size = dimensions
		await settle()
		dialog.open_for_cell(700)
		dialog.load_archetype("humans")
		await settle()
		check(dialog.visible and dialog.size.x <= dimensions.x - 20 and dialog.size.y <= dimensions.y - 20, "creator fits " + str(dimensions))
		check(dialog.submit_button.get_global_rect().end.y <= dialog.size.y and dialog.close_button.get_global_rect().end.y <= dialog.size.y, "fixed creation and cancel stay accessible")
		dialog._show_tab("archetypes")
		await settle()
		check(dialog.card_grid.columns == (2 if dimensions.x >= 940 else 1), "archetype columns adapt to window")
		check(dialog.size.x <= dimensions.x - 20 and dialog.size.y <= dimensions.y - 20, "tab switch retains popup bounds")
	dialog.close_button.pressed.emit()
	check(not dialog.visible and f.registry.races.is_empty() and f.manager.get_deity_by_id("player_deity").power == power, "free edits and Cancel never spend")
	await settle()
	dialog.open_for_cell(700)
	dialog.load_archetype("humans")
	await settle()
	dialog.scroll.scroll_vertical = 0
	dialog.habitat_buttons.forest.grab_focus()
	await settle()
	var focus_rect: Rect2 = dialog.habitat_buttons.forest.get_global_rect()
	var view_rect: Rect2 = dialog.scroll.get_global_rect()
	check(focus_rect.position.y >= view_rect.position.y and focus_rect.end.y <= view_rect.end.y, "keyboard habitat focus scrolls into view")
	dialog._show_tab("archetypes")
	dialog._filter_category("civilized")
	await settle()
	dialog.scroll.scroll_vertical = 0
	dialog.archetype_load_buttons.halflings.grab_focus()
	await settle()
	focus_rect = dialog.archetype_load_buttons.halflings.get_global_rect()
	view_rect = dialog.scroll.get_global_rect()
	check(focus_rect.position.y >= view_rect.position.y and focus_rect.end.y <= view_rect.end.y, "keyboard archetype focus scrolls into view")