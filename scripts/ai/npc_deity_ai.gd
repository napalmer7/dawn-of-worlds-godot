extends Node
## Profile-driven legal candidates; replan until useful spending or deliberate saving ends.
const P = preload("res://scripts/ai/pantheon.gd")
const Races = preload("res://scripts/simulation/race_synthesis.gd")
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const Evolution = preload("res://scripts/simulation/evolution_rules.gd")
const OrderRules = preload("res://scripts/simulation/order_rules.gd")
var executing = false
var last_turn_result: Dictionary = {}

func _realms(id: String) -> Array:
	var reg = get_parent().get_node("CivilizationRegistry")
	return reg.civilizations.filter(func(civ): return civ.creator_deity_id == id and not civ.get("is_extinct", false) and reg.cities.any(func(city): return city.civ_id == civ.id and not city.is_ruined and city.population > 0))

func _cities(id: String) -> Array:
	var reg = get_parent().get_node("CivilizationRegistry")
	return reg.cities.filter(func(city): return not city.is_ruined and city.population > 0 and Common.find(reg.civilizations, city.civ_id).creator_deity_id == id)

func _site(id: String, p: Dictionary, mode: String) -> int:
	var grid = get_parent().get_node("WorldGrid")
	var reg = get_parent().get_node("CivilizationRegistry")
	var occupied = {}
	for army in reg.armies: occupied[int(army.cell_index)] = true
	var chosen = -1
	var best = -100000
	var offset = absi(id.hash()) % grid.cells.size()
	for cell in grid.cells:
		if not cell.city_id.is_empty() or not cell.get("civ_id", "").is_empty() or occupied.has(int(cell.index)): continue
		if mode in ["found", "avatar"] and (cell.elevation <= 0 or cell.terrain in Common.WATER): continue
		if mode == "shape" and cell.terrain == p.terrain: continue
		var rank = p.biomes.find(cell.terrain)
		var score = 30 - rank * 5 if rank >= 0 else 0
		if not cell.resource_type.is_empty(): score += 2
		if p.coastal:
			for neighbor in get_parent().get_node("Geopolitics").adjacent_indices(cell.index):
				if grid.cells[neighbor].terrain in Common.WATER:
					score += 15
					break
		var distance = posmod(int(cell.index) - offset, grid.cells.size())
		if score > best or (score == best and (chosen < 0 or distance < posmod(chosen - offset, grid.cells.size()))):
			best = score
			chosen = int(cell.index)
	return chosen

func _avatar_site(id: String, p: Dictionary) -> int:
	var cities = _cities(id)
	if not cities.is_empty(): return int(cities[0].cell_index)
	return _site(id, p, "avatar")

func _candidate(action: String, id: String, p: Dictionary) -> Dictionary:
	var reg = get_parent().get_node("CivilizationRegistry")
	var grid = get_parent().get_node("WorldGrid")
	match action:
		"shape_land":
			var site = _site(id, p, "shape")
			if site >= 0: return {"action": action, "target": site, "terrain": p.terrain}
		"create_race":
			if not _realms(id).is_empty(): return {}
			var site = _site(id, p, "found")
			if site >= 0 and reg.creation_error(site, id).is_empty():
				var profile = Races.archetype(p.archetype_id)
				var base_name = (p.name + " " + profile.name).left(42)
				var title = base_name
				var number = 1
				while reg.races.any(func(race): return race.name.to_lower() == title.to_lower()):
					number += 1
					title = base_name + " " + str(number)
				profile.name = title
				profile.demonym = title
				profile.civilization_name = (p.name + " Realm").left(64)
				profile.city_name = (p.name + " Cradle").left(64)
				profile.banner_color = p.color
				profile.base_alignment = p.alignment
				profile.merge(Races.contextual_lore(profile, grid.cells[site], p.generation_seed), true)
				return {"action": action, "target": site, "profile": profile}
		"advance_civ":
			for branch in p.branches:
				for civ in _realms(id):
					var tech = get_parent().get_node("TechTree")
					if branch in ["martial", "arcane", "philosophy"]:
						var race = Common.find(reg.races, civ.race_id)
						var tree_rules = tech.Knowledge if branch == "philosophy" else (tech.Arcane if branch == "arcane" else tech.Warfare)
						var prefix = "knowledge" if branch == "philosophy" else ("arcane" if branch == "arcane" else "warfare")
						for path in tree_rules.preferences(race):
							var node = tree_rules.next_node(civ, path)
							if not node.is_empty() and str(tech.call(prefix + "_node_error", civ.id, node, id)).is_empty(): return {"action": action, "civ_id": civ.id, "category": branch, "node_id": node}
					elif tech.research_error(civ.id, branch, id).is_empty(): return {"action": action, "civ_id": civ.id, "category": branch}
		"advance_race":
			var service = get_parent().get_node("RaceEvolution")
			for race in reg.races:
				if race.creator_deity_id != id: continue
				for preset in Evolution.PRESETS:
					if service.advancement_error(race.id, preset, race.name, race.demonym, id).is_empty(): return {"action": action, "race_id": race.id, "preset": preset, "name": race.name, "demonym": race.demonym}
		"create_order":
			var service = get_parent().get_node("Orders")
			var roles = OrderRules.TYPES.keys()
			if p.aggression >= 60:
				roles.erase("knightly")
				roles.push_front("knightly")
			for city in _cities(id):
				for role in roles:
					var base_title = p.name.left(32) + " " + str(role) + " " + str(city.id).sha256_text().left(12)
					var title = base_title
					var number = 1
					while reg.orders.any(func(order): return order.name.to_lower() == title.to_lower()):
						number += 1
						title = base_title + " " + str(number)
					if service.founding_error(city.id, role, title, "", id).is_empty(): return {"action": action, "city_id": city.id, "role": role, "title": title}
		"custom_miracle":
			var service = get_parent().get_node("Miracles")
			for city in _cities(id):
				for effect in ["leyline_conflux", "holy_sanctuary", "blessing_of_abundance"]:
					var title = (p.name + "'s " + str(effect).replace("_", " ")).left(80)
					if service.weaving_error(city.cell_index, effect, title, 3, "", id).is_empty(): return {"action": action, "target": city.cell_index, "effect": effect, "title": title}
		"create_avatar":
			var service = get_parent().get_node("Avatars")
			var site = _avatar_site(id, p)
			var title = (p.name + "'s Herald").left(64)
			if service.creation_error(site, title, "archon", "", id).is_empty(): return {"action": action, "target": site, "title": title}
		"command_avatar":
			var service = get_parent().get_node("Avatars")
			for av in reg.avatars:
				if not av.is_alive or av.deity_id != id: continue
				for command in ["lead", "leyline_conflux", "holy_sanctuary", "blessing_of_abundance"]:
					if service.command_error(av.id, command, av.cell_index, id).is_empty(): return {"action": action, "avatar_id": av.id, "command": command, "target": av.cell_index}
	return {}

func plan_action(deity: Dictionary, age: int) -> Dictionary:
	var id = deity.get("id", "")
	if not id is String: return {"action": "pass", "reason": "Invalid deity."}
	var actual = GameManager.get_deity_by_id(id)
	if actual.is_empty() or actual.is_player or not GameManager.is_deity_turn(id) or age != GameManager.current_age: return {"action": "pass", "reason": "It is not this deity's turn."}
	var p: Dictionary = actual.get("ai_profile", P.legacy_profile(actual))
	if not P.valid_profile(p): return {"action": "pass", "reason": "The deity profile is invalid."}
	var weights: Dictionary = p.age_priorities[str(age)]
	var reg = get_parent().get_node("CivilizationRegistry")
	var saving_goal = p.spending_style == "goal" and weights.create_avatar > 0 and not reg.avatars.any(func(av): return av.is_alive and av.deity_id == id) and _avatar_site(id, p) >= 0
	if saving_goal and actual.power < RulesEngine.get_power_cost("create_avatar", age): return {"action": "pass", "reason": "Patient policy: saving for an avatar (%d power)." % RulesEngine.get_power_cost("create_avatar", age)}
	var reserve = int(p.reserve_power) if p.spending_style == "reserve" else 0
	var best = {}
	var best_score = -1
	for action in P.ACTIONS:
		if weights[action] <= 0 or RulesEngine.get_power_cost(action, age) > actual.power - reserve: continue
		var candidate = _candidate(action, id, p)
		if candidate.is_empty(): continue
		var score = int(weights[action])
		if action in ["advance_civ", "advance_race"]: score += int(p.curiosity / 10)
		if action == "create_order": score += int(p.aggression / 20)
		if action == "shape_land": score += int((100 - p.patience) / 25)
		if action == "create_avatar": score += int(p.patience / 15) + (1000 if saving_goal else 0)
		if score > best_score:
			best_score = score
			best = candidate
	if best.is_empty(): return {"action": "pass", "reason": "Frugal policy: reserve retained; no enabled useful action fits the remaining budget." if reserve > 0 else "No enabled, useful, affordable action remains."}
	return best

func _apply(plan: Dictionary, id: String) -> bool:
	match plan.action:
		"shape_land":
			var targets: Array[int] = [int(plan.target)]
			var ok = get_parent().get_node("WorldGrid").shape_land(id, targets, plan.terrain, "pinpoint")
			if ok: EventBus.chronicle_entry_logged.emit({"text": "%s shaped %s at #%d." % [GameManager.get_deity_by_id(id).name, plan.terrain, plan.target], "deity_id": id, "action": "shape_land", "cost": RulesEngine.get_power_cost("shape_land", GameManager.current_age), "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year, "category": "creation"})
			return ok
		"create_race": return not get_parent().get_node("CivilizationRegistry").found_race(plan.profile, plan.target, id).is_empty()
		"advance_civ":
			var tech = get_parent().get_node("TechTree")
			if not plan.has("node_id"): return tech.research(plan.civ_id, plan.category, id)
			var prefix = "knowledge" if plan.category == "philosophy" else ("arcane" if plan.category == "arcane" else "warfare")
			var tree_rules = tech.Knowledge if plan.category == "philosophy" else (tech.Arcane if plan.category == "arcane" else tech.Warfare)
			if not tech.call("research_" + prefix, plan.civ_id, plan.node_id, id): return false
			var path = tree_rules.NODES[plan.node_id].path
			tech.call("set_" + prefix + "_path", plan.civ_id, path, id)
			var civ = Common.find(get_parent().get_node("CivilizationRegistry").civilizations, plan.civ_id)
			if prefix == "knowledge":
				if tree_rules.policy_unlocked(civ,path): tech.set_knowledge_policy(plan.civ_id,path,id)
			elif prefix == "arcane":
				if tree_rules.tradition_unlocked(civ, path): tech.set_arcane_tradition(plan.civ_id, path, id)
			elif tree_rules.doctrine_unlocked(civ, path): tech.set_warfare_doctrine(plan.civ_id, path, id)
			return true
		"advance_race": return get_parent().get_node("RaceEvolution").advance(plan.race_id, plan.preset, plan.name, plan.demonym, id)
		"create_order": return not get_parent().get_node("Orders").establish_order(plan.city_id, plan.role, plan.title, "", id).is_empty()
		"custom_miracle": return not get_parent().get_node("Miracles").weave_miracle(plan.target, plan.effect, plan.title, 3, "", id).is_empty()
		"create_avatar": return not get_parent().get_node("Avatars").manifest(plan.target, plan.title, "archon", "", id).is_empty()
		"command_avatar": return get_parent().get_node("Avatars").command(plan.avatar_id, plan.command, plan.target, id)
	return false

func execute_turn(deity: Dictionary, age: int) -> void:
	var id = deity.get("id", "")
	if executing or not id is String or not GameManager.is_deity_turn(id) or age != GameManager.current_age: return
	var actual = GameManager.get_deity_by_id(id)
	if actual.is_empty() or actual.is_player: return
	executing = true
	var initial = int(actual.power)
	var actions = 0
	var reason = "Turn safety limit reached. Remaining power carried forward."
	while actions < 4096 and GameManager.is_deity_turn(id) and age == GameManager.current_age:
		var plan = plan_action(actual, age)
		if plan.action == "pass":
			reason = plan.reason
			break
		var before = int(actual.power)
		if not _apply(plan, id) or actual.power >= before:
			reason = "The planned action became invalid; remaining power was retained."
			break
		actions += 1
	last_turn_result = {"deity_id": id, "actions": actions, "spent": initial - int(actual.power), "remaining": int(actual.power), "reason": reason}
	EventBus.chronicle_entry_logged.emit({"text": "%s spent %d power on %d actions; %d remains. %s" % [actual.name, last_turn_result.spent, actions, actual.power, reason], "deity_id": id, "action": "npc_turn_complete", "cost": 0, "age": age, "round": GameManager.current_round, "year": GameManager.current_year, "category": "pantheon"})
	executing = false
	GameManager.end_turn(id)
