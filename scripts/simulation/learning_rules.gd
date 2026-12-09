extends RefCounted
const Agriculture = preload("res://scripts/simulation/agriculture_research.gd")
const Naval = preload("res://scripts/simulation/naval_research.gd")
const Knowledge = preload("res://scripts/simulation/knowledge_research.gd")
const Arcane = preload("res://scripts/simulation/arcane_research.gd")
const Warfare = preload("res://scripts/simulation/warfare_research.gd")
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const Orders = preload("res://scripts/simulation/order_rules.gd")
const Miracles = preload("res://scripts/simulation/miracle_rules.gd")
const BRANCHES = ["martial", "agriculture", "philosophy", "arcane", "naval"]
const THRESHOLDS = {1: 100, 2: 160, 3: 240, 4: 340, 5: 0}
const COGNITION = {"scholastic": {"philosophy": 3}, "cunning": {"martial": 2, "philosophy": 1}, "instinctual": {"agriculture": 2}, "arcane network": {"arcane": 4}, "hive consciousness": {"agriculture": 2, "martial": 1}}
const SOCIETIES = {"feudal": {"martial": 1, "philosophy": 1}, "scholarly": {"philosophy": 3, "arcane": 1}, "mercantile": {"philosophy": 2, "naval": 2}, "militaristic": {"martial": 4}, "monastic": {"philosophy": 2, "arcane": 2}, "communal democracy": {"philosophy": 2, "agriculture": 2}, "tribal": {"agriculture": 1, "martial": 1}, "hive collective": {"agriculture": 3, "martial": 1}, "necrocracy": {"arcane": 3}, "survivalist": {"agriculture": 3}}
const TRAITS = {"arcane affinity": {"arcane": 3}, "master smiths": {"martial": 3}, "curious": {"philosophy": 2}, "organized": {"philosophy": 2}, "seafaring": {"naval": 3}, "cunning tinkerers": {"philosophy": 2}, "draconic blood": {"arcane": 2}, "hive solidarity": {"martial": 1}}
const ROLES = {"knightly": {"martial": 3}, "religious": {"arcane": 3, "philosophy": 1}, "arcane": {"arcane": 4}, "druidic": {"agriculture": 3}, "syndicate": {"philosophy": 3, "naval": 2}}

static func zero() -> Dictionary:
	var result = {}
	for branch in BRANCHES: result[branch] = 0
	return result

static func metadata(civ: Dictionary) -> Dictionary:
	var causes = {}
	for branch in BRANCHES: causes[branch] = []
	var result = {"learning_progress": civ.get("learning_progress", zero()).duplicate(true), "learning_focus": civ.get("learning_focus", ""), "learning_last_round": int(civ.get("learning_last_round", 0)), "learning_last_gains": civ.get("learning_last_gains", zero()).duplicate(true), "learning_last_causes": civ.get("learning_last_causes", causes).duplicate(true)}
	for branch in BRANCHES:
		result.learning_progress[branch] = int(result.learning_progress[branch])
		result.learning_last_gains[branch] = int(result.learning_last_gains[branch])
	return result

static func validate(civ: Dictionary, watermark: int) -> bool:
	var focus = civ.get("learning_focus", "")
	if not focus is String or (not focus.is_empty() and not focus in BRANCHES): return false
	if not Common.integer(civ.get("learning_last_round", 0), 0, watermark): return false
	for field in ["learning_progress", "learning_last_gains", "learning_last_causes"]:
		if not civ.has(field): continue
		if not civ[field] is Dictionary or civ[field].size() != BRANCHES.size(): return false
		for branch in BRANCHES:
			if not civ[field].has(branch): return false
			var value = civ[field][branch]
			if field == "learning_last_causes":
				if not value is Array or value.size() > 24: return false
				for cause in value:
					if not Common.text_valid(cause, 128): return false
			else:
				var maximum = 80 if field == "learning_last_gains" else maxi(0, int(THRESHOLDS[int(civ.tech_tiers[branch])]) - 1)
				if not Common.integer(value, 0, maximum): return false
	return true

static func neighbors(index: int) -> Array:
	var result = []
	var row = int(index / 48)
	var col = index % 48
	for dy in [-1, 0, 1]:
		if row + dy < 0 or row + dy >= 24: continue
		for dx in [-1, 0, 1]:
			if dx != 0 or dy != 0: result.append((row + dy) * 48 + posmod(col + dx, 48))
	return result

static func _add(points: Dictionary, causes: Dictionary, branch: String, amount: int, reason: String) -> void:
	points[branch] += amount
	causes[branch].append("%s (+%d)" % [reason, amount])

static func _bonuses(points: Dictionary, causes: Dictionary, values: Dictionary, reason: String) -> void:
	for branch in values: _add(points, causes, branch, int(values[branch]), reason)

static func forecast(civ: Dictionary, race: Dictionary, civs: Array, cities: Array, cells: Array, orders: Array, miracles: Array, profile: Dictionary, events: Array, round_number: int, age: int) -> Dictionary:
	var data = metadata(civ)
	var points = zero()
	var causes = {}
	var thresholds = {}
	for branch in BRANCHES:
		causes[branch] = []
		thresholds[branch] = THRESHOLDS[int(civ.tech_tiers[branch])]
	var active = cities.filter(func(city): return city.civ_id == civ.id and not city.is_ruined and city.population > 0)
	var eligible = age >= 2 and not civ.get("is_extinct", false) and not active.is_empty()
	var result = {"eligible": eligible, "gains": points, "causes": causes, "thresholds": thresholds, "progress_before": data.learning_progress.duplicate(true), "progress_after": data.learning_progress.duplicate(true), "tiers_after": civ.tech_tiers.duplicate(true), "upgrades": [], "focus": data.learning_focus, "disrupted": false}
	var studies = {}
	for definition in [{"branch":"martial","prefix":"warfare","rules":Warfare,"primary":"metallurgy"},{"branch":"arcane","prefix":"arcane","rules":Arcane,"primary":"mage"},{"branch":"philosophy","prefix":"knowledge","rules":Knowledge,"primary":"writing"},{"branch":"agriculture","prefix":"agriculture","rules":Agriculture,"primary":"cultivation"},{"branch":"naval","prefix":"naval","rules":Naval,"primary":"navigation"}]:
		var meta = definition.rules.metadata(civ)
		var prefix: String = definition.prefix
		var target = definition.rules.next_node(civ,meta[prefix + "_study_path"])
		var side = meta[prefix + "_study_path"] != definition.primary
		result[prefix + "_target"] = target
		result[prefix + "_study_progress"] = meta[prefix + "_study_progress"].duplicate(true)
		result[prefix + "_discoveries"] = meta[prefix + "_discoveries"].duplicate()
		if side:
			thresholds[definition.branch] = definition.rules.THRESHOLDS[definition.rules.NODES[target].depth] if not target.is_empty() else 0
			result.progress_before[definition.branch] = meta[prefix + "_study_progress"][target] if not target.is_empty() else 0
		studies[definition.branch] = {"rules":definition.rules,"prefix":prefix,"target":target,"metadata":meta,"side":side}
	if not eligible:
		for branch in BRANCHES: causes[branch].append("Learning begins in Age 2." if age < 2 else "Paused: no living inhabited settlement.")
		return result
	var population = 0
	var wealth = 0
	var resources = {}
	var coastal = false
	var favored = false
	var contacts = {}
	for city in active:
		population += int(city.population)
		wealth += int(city.get("wealth", 0))
		var cell: Dictionary = cells[int(city.cell_index)]
		if cell.terrain in race.get("favored_biomes", []): favored = true
		if not cell.resource_type.is_empty(): resources[cell.resource_type] = true
		for index in neighbors(int(city.cell_index)):
			if cells[index].terrain in Common.WATER: coastal = true
			var other = str(cells[index].get("civ_id", ""))
			if other != civ.id and not other.is_empty(): contacts[other] = true
	var foundation = (8 if age == 2 else 12) + mini(8, int(population / 500)) + mini(3, active.size() - 1)
	for branch in BRANCHES:
		_add(points,causes,branch,foundation,"Age, population and settlements")
		var policy_bonus = Knowledge.learning_bonus(civ,race,branch)
		if policy_bonus > 0: _add(points,causes,branch,policy_bonus,"Scholarship policy")
	_bonuses(points, causes, COGNITION.get(str(race.get("intelligence_level", "Scholastic")).to_lower(), {}), "Cognitive tradition")
	_bonuses(points, causes, SOCIETIES.get(str(race.get("societal_behavior", "Feudal")).to_lower(), {}), "Societal institutions")
	for word in race.get("traits", []): _bonuses(points, causes, TRAITS.get(str(word).to_lower(), {}), "Trait: " + str(word))
	if favored: _bonuses(points, causes, {"agriculture": 2, "philosophy": 1}, "Favored homeland")
	if coastal: _add(points, causes, "naval", 4, "Coastal experience")
	if resources.has("mana_springs"): _add(points, causes, "arcane", 5, "Mana springs")
	if resources.has("mithril") or resources.has("ore_gold"): _add(points, causes, "martial", 3, "Local metals")
	if resources.has("river_delta"): _add(points, causes, "agriculture", 3, "River delta")
	if wealth >= 100: _add(points, causes, "philosophy", 2, "Civic prosperity")
	var focus: String = data.learning_focus
	if focus.is_empty() and not profile.is_empty() and profile.age_priorities[str(age)].advance_civ > 0: focus = profile.branches[0]
	result.focus = focus
	if not focus.is_empty(): _add(points, causes, focus, 3, "Study focus")
	var roles = {}
	for order in orders:
		if order.civ_id == civ.id and Orders.active(order, civs, cities): roles[order.type] = true
	for role in roles: _bonuses(points, causes, ROLES.get(role, {}), "Active " + str(role) + " chapter")
	var gifts = {}
	for miracle in miracles:
		if miracle.created_round <= round_number and miracle.expires_after_round >= round_number and Miracles.valid_location(miracle, cells, civs, cities) and cells[int(miracle.cell_index)].get("civ_id", "") == civ.id: gifts[miracle.effect] = true
	if gifts.has("leyline_conflux"): _add(points, causes, "arcane", 4, "Living leyline blessing")
	if gifts.has("holy_sanctuary"): _bonuses(points, causes, {"martial": 1, "arcane": 2}, "Living sanctuary blessing")
	if gifts.has("blessing_of_abundance"): _add(points, causes, "agriculture", 2, "Living abundance blessing")
	var advanced = {}
	var contact = false
	for other in civs:
		if other.id == civ.id or other.get("is_extinct", false) or not contacts.has(other.id): continue
		if not cities.any(func(city): return city.civ_id == other.id and not city.is_ruined and city.population > 0): continue
		contact = true
		for branch in BRANCHES:
			if other.tech_tiers[branch] > civ.tech_tiers[branch]: advanced[branch] = true
	if contact:
		_add(points, causes, "philosophy", 3, "Neighboring culture contact")
		if coastal: _add(points, causes, "naval", 2, "Coastal cultural contact")
	for branch in advanced: _add(points, causes, branch, 2, "Advanced neighboring knowledge")
	var battles = 0
	var disrupted = false
	for entry in events:
		if entry.get("round", 0) != round_number: continue
		if entry.has("battle_report"):
			var report: Dictionary = entry.battle_report
			if civ.id in [report.get("attacker_civ_id", ""), report.get("defender_civ_id", ""), report.get("city_civ_id", "")]: battles += 1
			if report.get("city_civ_id", "") == civ.id and report.get("city_ruined", false): disrupted = true
		if entry.has("catastrophe_report"):
			for city in entry.catastrophe_report.get("city_changes", []):
				if city.civ_id == civ.id and (city.population_after < city.population_before or (city.is_ruined and not city.was_ruined)): disrupted = true
	if battles > 0: _bonuses(points, causes, {"martial": mini(16, battles * 8), "philosophy": 2}, "Experience of conflict")
	result.disrupted = disrupted
	var affinity = float(race.get("tech_affinity", 1.0))
	for branch in BRANCHES:
		var study: Dictionary = studies.get(branch,{})
		var side_study = study.get("side",false)
		var rules = study.get("rules",Warfare)
		var chosen: String = study.get("target","")
		var prefix: String = study.get("prefix","")
		var selected_data: Dictionary = study.get("metadata",{})
		var progress_key = prefix + "_study_progress"
		var discoveries_key = prefix + "_discoveries"
		var path_key = prefix + "_study_path"
		if side_study:
			var missing = rules.missing(civ, chosen) if not chosen.is_empty() else []
			if chosen.is_empty() or not missing.is_empty():
				points[branch] = 0
				causes[branch] = ["Path complete." if chosen.is_empty() else "Requires: " + ", ".join(missing)]
				continue
			var cognition = race.get("intelligence_level", "")
			if branch == "martial" and ((selected_data[path_key] == "ranged" and cognition == "Cunning") or (selected_data[path_key] == "mounted" and cognition == "Instinctual")): _add(points, causes, branch, 2, "Path cognitive fit")
		if side_study and branch in ["arcane","philosophy","agriculture","naval"] and rules.study_bonus(race,selected_data[path_key]) > 0: _add(points,causes,branch,rules.study_bonus(race,selected_data[path_key]),branch.capitalize() + " path fit")
		if not side_study and int(civ.tech_tiers[branch]) == 5:
			points[branch] = 0
			result.progress_after[branch] = 0
			causes[branch] = ["Fully researched."]
			continue
		points[branch] = clampi(roundi(points[branch] * affinity), 1, 80)
		causes[branch].append("Research affinity ×%.2f" % affinity)
		if disrupted:
			points[branch] = maxi(1, int(points[branch] / 2))
			causes[branch].append("Sack or disaster disrupted study (half gain).")
		causes[branch] = causes[branch].slice(0, 24)
		if side_study:
			var side_progress = int(selected_data[progress_key][chosen]) + int(points[branch])
			if side_progress >= int(thresholds[branch]):
				result[discoveries_key].append(chosen)
				result[progress_key][chosen] = 0
				result.upgrades.append({"branch": branch, "tier": rules.NODES[chosen].depth, "node_id": chosen})
				var after = civ.duplicate(true)
				after[discoveries_key] = result[discoveries_key]
				var following = rules.next_node(after, selected_data[path_key])
				if not following.is_empty():
					var maximum = int(rules.THRESHOLDS[rules.NODES[following].depth]) - 1
					result[progress_key][following] = mini(maximum, int(result[progress_key][following]) + side_progress - int(thresholds[branch]))
			else: result[progress_key][chosen] = side_progress
			continue
		var progress = int(data.learning_progress[branch]) + int(points[branch])
		if progress >= int(thresholds[branch]):
			progress -= int(thresholds[branch])
			result.tiers_after[branch] = int(civ.tech_tiers[branch]) + 1
			result.upgrades.append({"branch": branch, "tier": result.tiers_after[branch]})
			if result.tiers_after[branch] == 5: progress = 0
		result.progress_after[branch] = progress
	return result
