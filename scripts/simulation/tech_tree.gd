extends Node
## 5-Tier Technology Tree System (res://scripts/simulation/tech_tree.gd)
## Implements the full DEFAULT_TECH_TREE from the specification across all 5 branches.
var last_error = ""
var researching = false

func research(civ_id: String, category: String, deity_id: String) -> bool:
	if researching:
		last_error = "Research is already in progress."
		return false
	last_error = "Research requires your turn in Age 2 or later."
	if not GameManager.is_deity_turn(deity_id) or GameManager.current_age < 2: return false
	var registry = get_parent().get_node("CivilizationRegistry")
	var civilization: Dictionary = {}
	for civ in registry.civilizations:
		if civ["id"] == civ_id: civilization = civ
	last_error = "Choose a valid research branch in a realm you founded."
	if civilization.is_empty() or civilization["creator_deity_id"] != deity_id or not CATEGORIES.has(category): return false
	var active_city = false
	for city in registry.cities:
		if city["civ_id"] == civ_id and not city["is_ruined"] and city["population"] > 0: active_city = true
	last_error = "This realm has no active inhabited city."
	if not active_city: return false
	var current_tier = int(civilization["tech_tiers"][category])
	last_error = "This branch is already at tier 5."
	if current_tier >= 5: return false
	last_error = "Not enough power to advance civilization."
	researching = true
	if not GameManager.spend_power(deity_id, "advance_civ"):
		researching = false
		return false
	var next_tier = current_tier + 1
	civilization["tech_tiers"][category] = next_tier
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
			{ "tier": 3, "name": "Leyline Tapping & Arcanist Spires", "cost": 6, "mana": 2 },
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
			{ "tier": 5, "name": "Sky-Skiffs & Cloud Harbors", "cost": 10, "range": 99 }
		]
	}
}

func get_combat_tech_bonus(researched_tiers: Dictionary) -> Dictionary:
	var martial_tier = researched_tiers.get("martial", 1)
	var arcane_tier = researched_tiers.get("arcane", 1)
	var naval_tier = researched_tiers.get("naval", 1)

	var atk = 0
	var def = 0

	match martial_tier:
		5: atk += 5; def += 4
		4: atk += 3; def += 2
		3: atk += 2; def += 1
		2: atk += 1; def += 1

	if arcane_tier >= 5:
		atk += 4; def += 3
	elif arcane_tier >= 4:
		atk += 2
	elif arcane_tier >= 2:
		def += 1

	if naval_tier >= 4:
		atk += 1

	return { "atk": atk, "def": def }
