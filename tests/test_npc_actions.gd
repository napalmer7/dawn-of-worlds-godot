extends SceneTree

var checks = 0
var failures = 0
var completed = false
const NPCS = ["solaria", "ignis_khan", "zephyros", "gorgoroth", "elysia", "nyxathor"]

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)

func _initialize() -> void:
	call_deferred("run_tests")

func settle() -> void:
	for n in range(5): await process_frame

func prepare_turn(id: String, age: int, power: int) -> void:
	var manager = root.get_node("GameManager")
	manager.current_age = age
	manager.turn_order.assign([id, "player_deity"])
	for other in NPCS:
		if other != id: manager.turn_order.append(other)
	manager.active_deity_index = 0
	manager.is_game_active = true
	manager.get_deity_by_id(id)["power"] = power

func run_tests() -> void:
	if OS.get_environment("DAWN_TEST_RUN") != "1":
		quit(1)
		return
	root.get_node("SaveManager").save_directory = "user://npc_actions_" + str(Time.get_ticks_usec())
	root.get_node("SessionController").new_game()
	await settle()
	await spending_scenarios()
	print("NPC tests: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func spending_scenarios() -> void:
	var gm = root.get_node("GameManager")
	var ai = current_scene.get_node("NpcDeityAI")
	var grid = current_scene.get_node("WorldGrid")
	var reg = current_scene.get_node("CivilizationRegistry")
	var log = current_scene.get_node("Chronicler")
	grid.selected_indices.assign([700, 701])
	grid.ripple_scope = "regional"
	for id in NPCS:
		prepare_turn(id, 1, 100)
		var before = grid.cells.duplicate(true)
		var p = ai.plan_action(gm.get_deity_by_id(id), 1)
		check(p.action == "shape_land" and grid.cells == before, "pure portfolio plan: " + id)
		var start = log.history_log.size()
		ai.execute_turn(gm.get_deity_by_id(id), 1)
		var spent = 0
		var actions = 0
		for entry in log.history_log.slice(start):
			if entry.get("deity_id") == id and entry.get("cost", 0) > 0:
				spent += int(entry.cost)
				actions += 1
		check(actions > 1 and gm.get_deity_by_id(id).power < 5, "NPC uses useful budget beyond one action: " + id)
		check(spent == 100 - gm.get_deity_by_id(id).power and gm.is_deity_turn("player_deity"), "actual charges and one handoff: " + id)
	check(grid.selected_indices == [700, 701] and grid.ripple_scope == "regional", "NPC spending preserves player targets and scope")
	for id in NPCS:
		prepare_turn(id, 2, 24)
		ai.execute_turn(gm.get_deity_by_id(id), 2)
		var owned = reg.civilizations.filter(func(civ): return civ.creator_deity_id == id)
		check(owned.size() == 1, "one living realm per NPC founding strategy: " + id)
		check(gm.get_deity_by_id(id).power < 6, "founding and research spend same-turn budget: " + id)
		if not owned.is_empty():
			var total = 0
			for tier in owned[0].tech_tiers.values(): total += int(tier)
			check(total > 5, "real technology follows founding: " + id)
	for id in NPCS:
		prepare_turn(id, 3, 20)
		ai.execute_turn(gm.get_deity_by_id(id), 3)
		check(gm.get_deity_by_id(id).power < 4, "Age3 uses canonical four-point research repeatedly: " + id)
	var d = gm.get_deity_by_id("elysia")
	var backup: Dictionary = d.ai_profile.duplicate(true)
	d.ai_profile.spending_style = "reserve"
	d.ai_profile.reserve_power = 7
	prepare_turn("elysia", 1, 100)
	ai.execute_turn(d, 1)
	check(d.power >= 7 and d.power < 12, "Frugal policy retains explicit reserve without one-action waste")
	d.ai_profile = backup.duplicate(true)
	d.ai_profile.spending_style = "goal"
	d.ai_profile.age_priorities["1"].create_avatar = 80
	prepare_turn("elysia", 1, 6)
	ai.execute_turn(d, 1)
	check(d.power == 6, "Patient saves toward enabled avatar goal")
	prepare_turn("elysia", 1, 12)
	ai.execute_turn(d, 1)
	check(d.power == 2 and reg.avatars.filter(func(av): return av.deity_id == "elysia" and av.is_alive).size() == 1, "saved goal becomes actual paid avatar when affordable")
	d.ai_profile = backup.duplicate(true)
	for action in d.ai_profile.age_priorities["1"]: d.ai_profile.age_priorities["1"][action] = 0
	prepare_turn("elysia", 1, 100)
	ai.execute_turn(d, 1)
	check(d.power == 100, "disabled weights stay disabled despite personality bonuses")
	d.ai_profile = backup
	prepare_turn("solaria", 1, 20)
	var attempts = [0]
	var cb = func(_id, _power, _delta):
		attempts[0] += 1
		ai.execute_turn(gm.get_deity_by_id("solaria"), 1)
		gm.end_turn("solaria")
	root.get_node("EventBus").deity_power_changed.connect(cb, CONNECT_ONE_SHOT)
	ai.execute_turn(gm.get_deity_by_id("solaria"), 1)
	check(attempts[0] == 1 and gm.get_deity_by_id("solaria").power < 5 and gm.is_deity_turn("player_deity"), "callbacks cannot nest turns or duplicate multi-action spending")
	prepare_turn("solaria", 1, 4)
	var unchanged = grid.cells.duplicate(true)
	ai.execute_turn(gm.get_deity_by_id("solaria"), 1)
	check(gm.get_deity_by_id("solaria").power == 4 and grid.cells == unchanged, "unaffordable actions conserve without world mutation")
	var before_power = gm.get_deity_by_id("solaria").power
	ai.execute_turn(gm.get_deity_by_id("solaria"), 1)
	check(gm.get_deity_by_id("solaria").power == before_power, "outgoing NPC cannot act again")
	check(root.get_node("SessionController").save_current_game(), "multi-action world and profiles save")