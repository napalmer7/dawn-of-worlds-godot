extends Node
## Authoritative research commands and definitions for the unified node interface.
## Historical primary-path tier caches retain saved effects and cross-links.
const Agriculture = preload("res://scripts/simulation/agriculture_research.gd")
const Naval = preload("res://scripts/simulation/naval_research.gd")
var last_error = ""
var researching = false

func tree_definition(branch: String) -> Dictionary:
	match branch:
		"martial": return {"rules":Warfare,"prefix":"warfare","primary":"metallurgy","root":"stone","name":"Warfare","choice":"doctrine"}
		"arcane": return {"rules":Arcane,"prefix":"arcane","primary":"mage","root":"spiritualism","name":"Arcane","choice":"tradition"}
		"philosophy": return {"rules":Knowledge,"prefix":"knowledge","primary":"writing","root":"oral_traditions","name":"Knowledge","choice":"policy"}
		"agriculture": return {"rules":Agriculture,"prefix":"agriculture","primary":"cultivation","root":"foodways","name":"Agriculture","choice":"policy"}
		"naval": return {"rules":Naval,"prefix":"naval","primary":"navigation","root":"watercraft","name":"Naval","choice":"policy"}
	return {}

func node_error(branch: String, civ_id: String, id: String, actor: String = "player_deity") -> String:
	if not CATEGORIES.has(branch): return "Choose a valid discipline."
	if branch in ["martial","arcane","philosophy"]: return call(tree_definition(branch).prefix+"_node_error",civ_id,id,actor)
	return _branch_node_error(branch,civ_id,id,actor)

func research_node(branch: String, civ_id: String, id: String, actor: String = "player_deity") -> bool:
	last_error = node_error(branch,civ_id,id,actor)
	if not last_error.is_empty(): return false
	if branch in ["martial","arcane","philosophy"]: return call("research_"+tree_definition(branch).prefix,civ_id,id,actor)
	return _research_branch(branch,civ_id,id,actor)

func research_error(civ_id: String, category: String, deity_id: String) -> String:
	if researching: return "Research is already in progress."
	if GameManager.current_age < 2: return "Research unlocks in Age 2."
	if not GameManager.is_deity_turn(deity_id): return "Wait for your turn to research."
	var registry = get_parent().get_node("CivilizationRegistry")
	var civilization: Dictionary = {}
	for civ in registry.civilizations:
		if civ["id"] == civ_id: civilization = civ
	if civilization.is_empty() or civilization["creator_deity_id"] != deity_id or not CATEGORIES.has(category): return "Choose a valid research branch in a realm you founded."
	var active_city = false
	for city in registry.cities:
		if city["civ_id"] == civ_id and not city["is_ruined"] and city["population"] > 0: active_city = true
	if not active_city: return "This realm has no active inhabited city."
	if int(civilization["tech_tiers"][category]) >= 5: return "This branch is already at tier 5."
	var cost = RulesEngine.get_power_cost("advance_civ", GameManager.current_age)
	if GameManager.get_deity_by_id(deity_id)["power"] < cost: return "Research requires %d power." % cost
	return ""

func research(civ_id: String, category: String, deity_id: String) -> bool:
	last_error = research_error(civ_id, category, deity_id)
	if not last_error.is_empty(): return false
	var registry = get_parent().get_node("CivilizationRegistry")
	var civilization: Dictionary = {}
	for civ in registry.civilizations:
		if civ["id"] == civ_id: civilization = civ
	var current_tier = int(civilization["tech_tiers"][category])
	researching = true
	if not GameManager.spend_power(deity_id, "advance_civ"):
		last_error = "The turn or available power changed. Please try again."
		researching = false
		return false
	var next_tier = current_tier + 1
	civilization["tech_tiers"][category] = next_tier
	if next_tier == 5 and civilization.has("learning_progress"): civilization["learning_progress"][category] = 0
	var technology_name: String = CATEGORIES[category]["tiers"][next_tier - 1]["name"]
	var cost = RulesEngine.get_power_cost("advance_civ", GameManager.current_age)
	EventBus.tech_researched.emit(civ_id, category, next_tier, technology_name)
	EventBus.chronicle_entry_logged.emit({"text": "%s granted %s to %s (tier %d)." % [GameManager.get_deity_by_id(deity_id)["name"], technology_name, civilization["name"], next_tier], "deity_id": deity_id, "action": "advance_civ", "cost": cost, "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year, "category": "research"})
	registry.entities_changed.emit()
	last_error = ""
	researching = false
	return true

const CATEGORIES = {
	"martial": {
		"name": "Martial & Warfare",
		"tiers": [
			{ "tier": 1, "name": "Stone Weapons & Wooden Clubs", "cost": 0, "atk": 0, "def": 0 },
			{ "tier": 2, "name": "Bronze Armaments & Tower Shields", "cost": 4, "atk": 1, "def": 1 },
			{ "tier": 3, "name": "Iron Forging & Heavy Armaments", "cost": 6, "atk": 2, "def": 1 },
			{ "tier": 4, "name": "Tempered Steel & Siege Engines", "cost": 8, "atk": 3, "def": 2 },
			{ "tier": 5, "name": "Mithril Warblades & Adamantine Armor", "cost": 10, "atk": 5, "def": 4 }
		]
	},
	"agriculture": {
		"name": "Agriculture & Foodways",
		"tiers": [
			{ "tier": 1, "name": "Foodways", "cost": 0, "pop_mod": 1.0 },
			{ "tier": 2, "name": "Seed Keeping", "cost": 4, "pop_mod": 1.1 },
			{ "tier": 3, "name": "Crop Rotation", "cost": 6, "pop_mod": 1.2 },
			{ "tier": 4, "name": "Selective Breeding", "cost": 8, "pop_mod": 1.3 },
			{ "tier": 5, "name": "Living Granaries", "cost": 10, "pop_mod": 1.5 }
		]
	},
	"philosophy": {
		"name": "Philosophy & Knowledge",
		"tiers": [
			{ "tier": 1, "name": "Oral Traditions & Elder Chants", "cost": 0, "wealth": 0 },
			{ "tier": 2, "name": "Clay Tablets", "cost": 4, "wealth": 5 },
			{ "tier": 3, "name": "Written Word", "cost": 6, "wealth": 15 },
			{ "tier": 4, "name": "Libraries", "cost": 8, "wealth": 30 },
			{ "tier": 5, "name": "Great Archives", "cost": 10, "wealth": 60 }
		]
	},
	"arcane": {
		"name": "Arcane & Sacred Arts",
		"tiers": [
			{ "tier": 1, "name": "Animist Totems & Spirit Whispers", "cost": 0, "def": 0 },
			{ "tier": 2, "name": "Arcane Weaving & Warding Stones", "cost": 4, "def": 1 },
			{ "tier": 3, "name": "Leyline Mastery & Arcanist Spires", "cost": 6, "mana": 2, "def": 1 },
			{ "tier": 4, "name": "High Wizardry & Abjurations", "cost": 8, "atk": 2 },
			{ "tier": 5, "name": "Astral Ascension & Astral Conduits", "cost": 10, "atk": 4, "def": 3 }
		]
	},
	"naval": {
		"name": "Naval & Logistics",
		"tiers": [
			{ "tier": 1, "name": "Watercraft", "cost": 0, "range": 1 },
			{ "tier": 2, "name": "Coastal Sailing", "cost": 4, "range": 2 },
			{ "tier": 3, "name": "Navigation", "cost": 6, "range": 3 },
			{ "tier": 4, "name": "Ocean Voyaging", "cost": 8, "range": 4, "atk": 1 },
			{ "tier": 5, "name": "Celestial Navigation", "cost": 10, "range": 99, "atk": 1 }
		]
	}
}

func branch_effects(category: String, tier: int) -> Dictionary:
	if not CATEGORIES.has(category) or tier < 1 or tier > 5: return {}
	return CATEGORIES[category]["tiers"][tier - 1].duplicate(true)

func get_effects(researched_tiers: Dictionary) -> Dictionary:
	var effects = {"atk": 0, "def": 0, "growth_multiplier": 1.0, "wealth_per_city": 0, "mana": 0, "range": 1}
	for category in CATEGORIES:
		var tier = clampi(int(researched_tiers.get(category, 1)), 1, 5)
		var data = branch_effects(category, tier)
		effects["atk"] += int(data.get("atk", 0))
		effects["def"] += int(data.get("def", 0))
		if category == "agriculture": effects["growth_multiplier"] = float(data["pop_mod"])
		if category == "philosophy": effects["wealth_per_city"] = int(data["wealth"])
		if category == "arcane": effects["mana"] = int(data.get("mana", 0))
		if category == "naval": effects["range"] = int(data["range"])
	return effects

func get_combat_tech_bonus(researched_tiers: Dictionary) -> Dictionary:
	var effects = get_effects(researched_tiers)
	return {"atk": effects["atk"], "def": effects["def"]}

# Branch commands share existing costs and ownership; side nodes never duplicate equipment.
const Warfare = preload("res://scripts/simulation/warfare_research.gd")
func _warfare_owner_error(civ_id: String, actor: String) -> String:
	if researching or get_parent().get_node("OrganicLearning").busy or get_parent().get_node("ArmySystem").busy: return "Research or battle is resolving."
	if GameManager.current_age < 2: return "Research unlocks in Age 2."
	if not GameManager.is_deity_turn(actor): return "Wait for the founder's turn."
	var reg = get_parent().get_node("CivilizationRegistry")
	var civ = Warfare.Common.find(reg.civilizations, civ_id)
	if civ.is_empty() or civ.creator_deity_id != actor: return "Choose a realm you founded."
	if civ.get("is_extinct", false) or not reg.cities.any(func(city): return city.civ_id == civ_id and not city.is_ruined and city.population > 0): return "This realm has no living inhabited settlement."
	return ""

func warfare_node_error(civ_id: String, id: String, actor: String = "player_deity") -> String:
	var reason = _warfare_owner_error(civ_id, actor)
	if not reason.is_empty(): return reason
	if not Warfare.NODES.has(id): return "Choose a known Warfare node."
	var civ = Warfare.Common.find(get_parent().get_node("CivilizationRegistry").civilizations, civ_id)
	if id in Warfare.known(civ): return "Already researched."
	var requirements = Warfare.missing(civ, id)
	if not requirements.is_empty(): return "Requires: " + ", ".join(requirements)
	var cost = RulesEngine.get_power_cost("advance_civ", GameManager.current_age)
	if GameManager.get_deity_by_id(actor).power < cost: return "Research requires %d power." % cost
	return ""

func research_warfare(civ_id: String, id: String, actor: String = "player_deity") -> bool:
	last_error = warfare_node_error(civ_id, id, actor)
	if not last_error.is_empty(): return false
	if Warfare.NODES[id].path == "metallurgy": return research(civ_id, "martial", actor)
	var reg = get_parent().get_node("CivilizationRegistry")
	var civ = Warfare.Common.find(reg.civilizations, civ_id)
	researching = true
	if not GameManager.spend_power(actor, "advance_civ"):
		researching = false
		return false
	civ.warfare_discoveries.append(id)
	civ.warfare_study_progress[id] = 0
	var cost = RulesEngine.get_power_cost("advance_civ", GameManager.current_age)
	EventBus.tech_researched.emit(civ_id, "martial", Warfare.NODES[id].depth, Warfare.NODES[id].name)
	EventBus.chronicle_entry_logged.emit({"text": "%s granted %s to %s through the %s path." % [GameManager.get_deity_by_id(actor).name, Warfare.NODES[id].name, civ.name, Warfare.PATHS[Warfare.NODES[id].path]], "deity_id": actor, "action": "advance_civ", "cost": cost, "node_id": id, "civ_id": civ_id, "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year, "category": "research"})
	reg.entities_changed.emit()
	researching = false
	return true

func set_warfare_path(civ_id: String, path: String, actor: String = "player_deity") -> bool:
	last_error = _warfare_owner_error(civ_id, actor)
	if not last_error.is_empty(): return false
	if not Warfare.PATHS.has(path):
		last_error = "Choose a valid Warfare study path."
		return false
	var reg = get_parent().get_node("CivilizationRegistry")
	Warfare.Common.find(reg.civilizations, civ_id).warfare_study_path = path
	reg.entities_changed.emit()
	return true

func set_warfare_doctrine(civ_id: String, doctrine: String, actor: String = "player_deity") -> bool:
	last_error = _warfare_owner_error(civ_id, actor)
	if not last_error.is_empty(): return false
	var reg = get_parent().get_node("CivilizationRegistry")
	var civ = Warfare.Common.find(reg.civilizations, civ_id)
	if not Warfare.doctrine_unlocked(civ, doctrine):
		last_error = "Research Archery for Ranged or Cavalry for Mounted doctrine."
		return false
	civ.warfare_doctrine = doctrine
	reg.entities_changed.emit()
	return true
const Arcane = preload("res://scripts/simulation/arcane_research.gd")
func _arcane_owner_error(civ_id: String, actor: String) -> String:
	return _warfare_owner_error(civ_id, actor)

func arcane_node_error(civ_id: String, id: String, actor: String = "player_deity") -> String:
	var reason = _arcane_owner_error(civ_id, actor)
	if not reason.is_empty(): return reason
	if not Arcane.NODES.has(id): return "Choose a known Arcane node."
	var civ = Arcane.Common.find(get_parent().get_node("CivilizationRegistry").civilizations, civ_id)
	if id in Arcane.known(civ): return "Already researched."
	var requirements = Arcane.missing(civ, id)
	if not requirements.is_empty(): return "Requires: " + ", ".join(requirements)
	var cost = RulesEngine.get_power_cost("advance_civ", GameManager.current_age)
	if GameManager.get_deity_by_id(actor).power < cost: return "Research requires %d power." % cost
	return ""

func research_arcane(civ_id: String, id: String, actor: String = "player_deity") -> bool:
	last_error = arcane_node_error(civ_id, id, actor)
	if not last_error.is_empty(): return false
	if Arcane.NODES[id].path == "mage": return research(civ_id, "arcane", actor)
	var reg = get_parent().get_node("CivilizationRegistry")
	var civ = Arcane.Common.find(reg.civilizations, civ_id)
	researching = true
	if not GameManager.spend_power(actor, "advance_civ"):
		researching = false
		return false
	civ.arcane_discoveries.append(id)
	civ.arcane_study_progress[id] = 0
	var cost = RulesEngine.get_power_cost("advance_civ", GameManager.current_age)
	EventBus.tech_researched.emit(civ_id, "arcane", Arcane.NODES[id].depth, Arcane.NODES[id].name)
	EventBus.chronicle_entry_logged.emit({"text": "%s granted %s to %s through the %s path." % [GameManager.get_deity_by_id(actor).name, Arcane.NODES[id].name, civ.name, Arcane.PATHS[Arcane.NODES[id].path]], "deity_id": actor, "action": "advance_civ", "cost": cost, "node_id": id, "civ_id": civ_id, "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year, "category": "research"})
	reg.entities_changed.emit()
	researching = false
	return true

func set_arcane_path(civ_id: String, path: String, actor: String = "player_deity") -> bool:
	last_error = _arcane_owner_error(civ_id, actor)
	if not last_error.is_empty(): return false
	if not Arcane.PATHS.has(path):
		last_error = "Choose a valid Arcane study path."
		return false
	var reg = get_parent().get_node("CivilizationRegistry")
	Arcane.Common.find(reg.civilizations, civ_id).arcane_study_path = path
	reg.entities_changed.emit()
	return true

func set_arcane_tradition(civ_id: String, tradition: String, actor: String = "player_deity") -> bool:
	last_error = _arcane_owner_error(civ_id, actor)
	if not last_error.is_empty(): return false
	var reg = get_parent().get_node("CivilizationRegistry")
	var civ = Arcane.Common.find(reg.civilizations, civ_id)
	if not Arcane.tradition_unlocked(civ, tradition):
		last_error = "Research Naturalism for Druid or Cleric for Divine/Pact tradition."
		return false
	civ.arcane_tradition = tradition
	reg.entities_changed.emit()
	return true
const Knowledge = preload("res://scripts/simulation/knowledge_research.gd")
func _knowledge_owner_error(civ_id: String, actor: String) -> String:
	return _warfare_owner_error(civ_id, actor)

func knowledge_node_error(civ_id: String, id: String, actor: String = "player_deity") -> String:
	var reason = _knowledge_owner_error(civ_id, actor)
	if not reason.is_empty(): return reason
	if not Knowledge.NODES.has(id): return "Choose a known Knowledge node."
	var civ = Knowledge.Common.find(get_parent().get_node("CivilizationRegistry").civilizations, civ_id)
	if id in Knowledge.known(civ): return "Already researched."
	var requirements = Knowledge.missing(civ, id)
	if not requirements.is_empty(): return "Requires: " + ", ".join(requirements)
	var cost = RulesEngine.get_power_cost("advance_civ", GameManager.current_age)
	if GameManager.get_deity_by_id(actor).power < cost: return "Research requires %d power." % cost
	return ""

func research_knowledge(civ_id: String, id: String, actor: String = "player_deity") -> bool:
	last_error = knowledge_node_error(civ_id, id, actor)
	if not last_error.is_empty(): return false
	if Knowledge.NODES[id].path == "writing": return research(civ_id, "philosophy", actor)
	var reg = get_parent().get_node("CivilizationRegistry")
	var civ = Knowledge.Common.find(reg.civilizations, civ_id)
	researching = true
	if not GameManager.spend_power(actor, "advance_civ"):
		researching = false
		return false
	civ.knowledge_discoveries.append(id)
	civ.knowledge_study_progress[id] = 0
	var cost = RulesEngine.get_power_cost("advance_civ", GameManager.current_age)
	EventBus.tech_researched.emit(civ_id, "philosophy", Knowledge.NODES[id].depth, Knowledge.NODES[id].name)
	EventBus.chronicle_entry_logged.emit({"text": "%s granted %s to %s through the %s path." % [GameManager.get_deity_by_id(actor).name, Knowledge.NODES[id].name, civ.name, Knowledge.PATHS[Knowledge.NODES[id].path]], "deity_id": actor, "action": "advance_civ", "cost": cost, "node_id": id, "civ_id": civ_id, "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year, "category": "research"})
	reg.entities_changed.emit()
	researching = false
	return true

func set_knowledge_path(civ_id: String, path: String, actor: String = "player_deity") -> bool:
	last_error = _knowledge_owner_error(civ_id, actor)
	if not last_error.is_empty(): return false
	if not Knowledge.PATHS.has(path):
		last_error = "Choose a valid Knowledge study path."
		return false
	var reg = get_parent().get_node("CivilizationRegistry")
	Knowledge.Common.find(reg.civilizations, civ_id).knowledge_study_path = path
	reg.entities_changed.emit()
	return true

func set_knowledge_policy(civ_id: String, policy: String, actor: String = "player_deity") -> bool:
	last_error = _knowledge_owner_error(civ_id, actor)
	if not last_error.is_empty(): return false
	var reg = get_parent().get_node("CivilizationRegistry")
	var civ = Knowledge.Common.find(reg.civilizations, civ_id)
	if not Knowledge.policy_unlocked(civ, policy):
		last_error = "Research Community for Infrastructure or Inquiry for Scholarship policy."
		return false
	civ.knowledge_policy = policy
	reg.entities_changed.emit()
	return true

func _branch_node_error(branch: String, civ_id: String, id: String, actor: String) -> String:
	var reason = _warfare_owner_error(civ_id,actor)
	if not reason.is_empty(): return reason
	var rules = tree_definition(branch).rules
	var civ = rules.Common.find(get_parent().get_node("CivilizationRegistry").civilizations,civ_id)
	if not rules.NODES.has(id): return "Choose a known discovery."
	if id in rules.known(civ): return "Already researched."
	if not rules.missing(civ,id).is_empty(): return "Requires: " + ", ".join(rules.missing(civ,id))
	var cost = RulesEngine.get_power_cost("advance_civ",GameManager.current_age)
	return "Research requires %d power." % cost if GameManager.get_deity_by_id(actor).power < cost else ""

func _research_branch(branch: String, civ_id: String, id: String, actor: String) -> bool:
	last_error = _branch_node_error(branch,civ_id,id,actor)
	if not last_error.is_empty(): return false
	var definition = tree_definition(branch)
	var rules = definition.rules
	if rules.NODES[id].path == definition.primary: return research(civ_id,branch,actor)
	var reg = get_parent().get_node("CivilizationRegistry")
	var civ = rules.Common.find(reg.civilizations,civ_id)
	researching = true
	if not GameManager.spend_power(actor,"advance_civ"):
		researching = false
		last_error = "The turn or available power changed."
		return false
	civ[branch+"_discoveries"].append(id)
	civ[branch+"_study_progress"][id] = 0
	var cost = RulesEngine.get_power_cost("advance_civ",GameManager.current_age)
	EventBus.tech_researched.emit(civ_id,branch,rules.NODES[id].depth,rules.NODES[id].name)
	EventBus.chronicle_entry_logged.emit({"text":"%s granted %s to %s through the %s path." % [GameManager.get_deity_by_id(actor).name,rules.NODES[id].name,civ.name,rules.PATHS[rules.NODES[id].path]],"deity_id":actor,"action":"advance_civ","cost":cost,"node_id":id,"civ_id":civ_id,"age":GameManager.current_age,"round":GameManager.current_round,"year":GameManager.current_year,"category":"research"})
	reg.entities_changed.emit()
	researching = false
	return true

func _set_branch_choice(branch: String, civ_id: String, path: String, choice: String, actor: String) -> bool:
	last_error = _warfare_owner_error(civ_id,actor)
	if not last_error.is_empty(): return false
	var rules = tree_definition(branch).rules
	var reg = get_parent().get_node("CivilizationRegistry")
	var civ = rules.Common.find(reg.civilizations,civ_id)
	if not rules.PATHS.has(path) or (choice == "policy" and not rules.policy_unlocked(civ,path)):
		last_error = "Research this path's foundation before choosing its policy."
		return false
	civ[branch+"_"+choice] = path
	reg.entities_changed.emit()
	return true

func research_agriculture(civ_id: String, id: String, actor: String = "player_deity") -> bool:
	return _research_branch("agriculture",civ_id,id,actor)
func research_naval(civ_id: String, id: String, actor: String = "player_deity") -> bool:
	return _research_branch("naval",civ_id,id,actor)
func agriculture_node_error(civ_id: String, id: String, actor: String = "player_deity") -> String:
	return _branch_node_error("agriculture",civ_id,id,actor)
func naval_node_error(civ_id: String, id: String, actor: String = "player_deity") -> String:
	return _branch_node_error("naval",civ_id,id,actor)
func set_agriculture_path(civ_id: String, path: String, actor: String = "player_deity") -> bool:
	return _set_branch_choice("agriculture",civ_id,path,"study_path",actor)
func set_naval_path(civ_id: String, path: String, actor: String = "player_deity") -> bool:
	return _set_branch_choice("naval",civ_id,path,"study_path",actor)
func set_agriculture_policy(civ_id: String, path: String, actor: String = "player_deity") -> bool:
	return _set_branch_choice("agriculture",civ_id,path,"policy",actor)
func set_naval_policy(civ_id: String, path: String, actor: String = "player_deity") -> bool:
	return _set_branch_choice("naval",civ_id,path,"policy",actor)
