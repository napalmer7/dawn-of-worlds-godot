extends Node
## 5-Tier Technology Tree System (res://scripts/simulation/tech_tree.gd)
## Implements the full DEFAULT_TECH_TREE from the specification across all 5 branches.
var last_error = ""
var researching = false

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
			{ "tier": 3, "name": "Iron Forging & Heavy Cavalry", "cost": 6, "atk": 2, "def": 1 },
			{ "tier": 4, "name": "Tempered Steel & Siege Engines", "cost": 8, "atk": 3, "def": 2 },
			{ "tier": 5, "name": "Mithril Warblades & Adamantine Armor", "cost": 10, "atk": 5, "def": 4 }
		]
	},
	"agriculture": {
		"name": "Agriculture & Foodways",
		"tiers": [
			{ "tier": 1, "name": "Foraging & Wild Grain Harvesters", "cost": 0, "pop_mod": 1.0 },
			{ "tier": 2, "name": "Terraced Canals & Silos", "cost": 4, "pop_mod": 1.1 },
			{ "tier": 3, "name": "Crop Rotation & Heavy Iron Plows", "cost": 6, "pop_mod": 1.2 },
			{ "tier": 4, "name": "Selective Breeding & Windmills", "cost": 8, "pop_mod": 1.3 },
			{ "tier": 5, "name": "Enchanted Aqueducts & Cornucopias", "cost": 10, "pop_mod": 1.5 }
		]
	},
	"philosophy": {
		"name": "Philosophy & Knowledge",
		"tiers": [
			{ "tier": 1, "name": "Oral Traditions & Elder Chants", "cost": 0, "wealth": 0 },
			{ "tier": 2, "name": "Clay Tablets & Pictographic Glyphs", "cost": 4, "wealth": 5 },
			{ "tier": 3, "name": "Papyrus Scrolls & Monastic Scriptor", "cost": 6, "wealth": 15 },
			{ "tier": 4, "name": "Movable Type Printing & Academies", "cost": 8, "wealth": 30 },
			{ "tier": 5, "name": "Grand Scholomance & Clockwork Orrery", "cost": 10, "wealth": 60 }
		]
	},
	"arcane": {
		"name": "Arcane & Sacred Arts",
		"tiers": [
			{ "tier": 1, "name": "Animist Totems & Spirit Whispers", "cost": 0, "def": 0 },
			{ "tier": 2, "name": "Elemental Runecraft & Warding Stones", "cost": 4, "def": 1 },
			{ "tier": 3, "name": "Leyline Tapping & Arcanist Spires", "cost": 6, "mana": 2, "def": 1 },
			{ "tier": 4, "name": "High Wizardry & Abjurations", "cost": 8, "atk": 2 },
			{ "tier": 5, "name": "Divine Ascension & Astral Conduits", "cost": 10, "atk": 4, "def": 3 }
		]
	},
	"naval": {
		"name": "Naval & Logistics",
		"tiers": [
			{ "tier": 1, "name": "Dugout Canoes & Coastal Rafts", "cost": 0, "range": 1 },
			{ "tier": 2, "name": "Lateen Caravels & Wayfinding Stars", "cost": 4, "range": 2 },
			{ "tier": 3, "name": "Paved Imperial Highways & Outposts", "cost": 6, "range": 3 },
			{ "tier": 4, "name": "Armored Galleons & Maritime Cannons", "cost": 8, "range": 4, "atk": 1 },
			{ "tier": 5, "name": "Sky-Skiffs & Cloud Harbors", "cost": 10, "range": 99, "atk": 1 }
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
