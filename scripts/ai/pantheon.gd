extends RefCounted
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const Races = preload("res://scripts/simulation/race_synthesis.gd")
const ACTIONS = ["shape_land", "create_race", "advance_civ", "advance_race", "create_order", "custom_miracle", "create_avatar", "command_avatar"]
const BRANCHES = ["martial", "agriculture", "philosophy", "arcane", "naval"]
const STYLES = {"spender": "Spend on useful actions", "reserve": "Frugal · retain a reserve", "goal": "Patient · save for an avatar"}
const PRESETS = {
	"solaria": ["Solaria", "Lady of the Dawning Sun", "Light and Virtue", "fad94dff", "plains", "humans", "agriculture", 1],
	"ignis_khan": ["Ignis-Khan", "The Pyre Sovereign", "Volcanoes and Martial Fire", "e64026ff", "volcanic", "orcs", "martial", -1],
	"zephyros": ["Zephyros", "Lord of Roaring Winds", "Tempests and Exploration", "4db3f2ff", "plains", "humans", "naval", 0],
	"gorgoroth": ["Gorgoroth", "The World-Breaker", "Earthquakes and Destruction", "805933ff", "mountains", "dwarves", "martial", -1],
	"elysia": ["Elysia", "The Verdant Mother", "Flora and Primeval Life", "33cc59ff", "forest", "elves", "agriculture", 1],
	"nyxathor": ["Nyxathor", "The Void Gazer", "Shadow and Curses", "9933ccff", "swamp", "revenants", "arcane", -1]
}

static func preset(id: String) -> Dictionary:
	if not id in PRESETS: return {}
	var row: Array = PRESETS[id]
	var branches = BRANCHES.duplicate()
	branches.erase(row[6])
	branches.push_front(row[6])
	var weights = {}
	for age in [1, 2, 3]:
		weights[str(age)] = {}
		for action in ACTIONS: weights[str(age)][action] = 0
	weights["1"].shape_land = 100
	weights["2"].merge({"shape_land": 5, "create_race": 100, "advance_civ": 90, "advance_race": 40, "create_order": 30, "custom_miracle": 10, "create_avatar": 20, "command_avatar": 25}, true)
	weights["3"].merge({"shape_land": 10, "create_race": 100, "advance_civ": 90, "advance_race": 55, "create_order": 70, "custom_miracle": 30, "create_avatar": 65, "command_avatar": 75}, true)
	return {"id": id, "name": row[0], "title": row[1], "domain": row[2], "color": row[3], "ethos": "Shape a lasting world through " + str(row[2]).to_lower() + ".", "myth": "Their first followers remember a sign at the world's dawn.", "traits": ["Purposeful", "Curious"], "aggression": 75 if row[7] == -1 else 30, "patience": 50, "curiosity": 60, "terrain": row[4], "biomes": Races.archetype(row[5]).favored_biomes, "coastal": id == "zephyros", "archetype_id": row[5], "branches": branches, "alignment": row[7], "age_priorities": weights, "spending_style": "spender", "reserve_power": 0, "generation_seed": 0}

static func defaults() -> Array:
	var result = []
	for id in PRESETS: result.append(preset(id))
	return result

static func valid_profile(p: Variant) -> bool:
	if not p is Dictionary: return false
	for key in ["id", "name", "title", "domain"]:
		if not Common.text_valid(p.get(key), 64): return false
	if p.id == "player_deity" or not p.id.is_valid_identifier(): return false
	for key in ["ethos", "myth"]:
		if not Common.text_valid(p.get(key), 240, true): return false
	if not p.get("color") is String or not Color.html_is_valid(p.color): return false
	if not p.get("traits") is Array or p.traits.size() > 8: return false
	for word in p.traits:
		if not Common.text_valid(word, 32): return false
	for key in ["aggression", "patience", "curiosity"]:
		if not Common.integer(p.get(key), 0, 100): return false
	if not p.get("terrain") in Races.HABITATS or not p.get("archetype_id") in Races.ARCHETYPES or not p.get("coastal") is bool: return false
	if not p.get("biomes") is Array or p.biomes.is_empty() or p.biomes.size() > 8: return false
	var seen = {}
	for biome in p.biomes:
		if not biome in Races.HABITATS or seen.has(biome): return false
		seen[biome] = true
	if not p.get("branches") is Array or p.branches.size() != BRANCHES.size(): return false
	seen.clear()
	for branch in p.branches:
		if not branch in BRANCHES or seen.has(branch): return false
		seen[branch] = true
	if not Common.integer(p.get("alignment"), -1, 1) or not p.get("spending_style") in STYLES: return false
	if not Common.integer(p.get("reserve_power"), 0, 30) or not Common.integer(p.get("generation_seed"), 0, 2147483647): return false
	if not p.get("age_priorities") is Dictionary: return false
	for age in ["1", "2", "3"]:
		if not p.age_priorities.get(age) is Dictionary: return false
		for action in ACTIONS:
			if not Common.integer(p.age_priorities[age].get(action), 0, 100): return false
	return true

static func valid_roster(profiles: Variant) -> bool:
	if not profiles is Array or profiles.size() > 10: return false
	var ids = {}
	var names = {}
	for p in profiles:
		if not valid_profile(p) or ids.has(p.id) or names.has(p.name.strip_edges().to_lower()): return false
		ids[p.id] = true
		names[p.name.strip_edges().to_lower()] = true
	return true

static func generate(count: int, seed_value: int) -> Array:
	if count < 0 or count > 10: return []
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var ids = PRESETS.keys()
	var result = []
	for i in count:
		var p = preset(ids[rng.randi_range(0, ids.size() - 1)])
		var names = ["Aurel", "Vaelis", "Tharos", "Nerith", "Sylvara", "Kaelor", "Morwyn", "Ilyra"]
		p.id = "npc_%d_%d" % [seed_value & 2147483647, i]
		p.name = "%s %d" % [names[rng.randi_range(0, names.size() - 1)], i + 1]
		p.generation_seed = seed_value & 2147483647
		for key in ["aggression", "patience", "curiosity"]: p[key] = rng.randi_range(0, 100)
		p.traits = ["Bold" if p.aggression >= 60 else "Peaceable", "Inquisitive" if p.curiosity >= 50 else "Traditional"]
		p.spending_style = "reserve" if p.patience >= 75 else "goal" if p.patience >= 60 else "spender"
		p.reserve_power = rng.randi_range(3, 8) if p.spending_style == "reserve" else 0
		if p.spending_style != "spender": p.traits.append("Frugal" if p.spending_style == "reserve" else "Patient")
		p.color = Color.from_hsv(rng.randf(), 0.55, 0.9).to_html()
		p.ethos = "Seek " + ["enduring harmony", "lasting dominion", "hidden wisdom", "boundless horizons"][rng.randi_range(0, 3)] + "."
		p.myth = p.name + " arose when the first " + str(p.terrain) + " answered the call of creation."
		for age in ["2", "3"]:
			for action in ACTIONS:
				if p.age_priorities[age][action] > 0: p.age_priorities[age][action] = rng.randi_range(10, 100)
		result.append(p)
	return result

static func legacy_profile(deity: Dictionary) -> Dictionary:
	var p = preset(deity.id) if deity.id in PRESETS else generate(1, absi(str(deity.id).hash()) & 2147483647)[0]
	for key in ["id", "name", "title", "domain"]: p[key] = deity[key]
	p.color = deity.color.to_html() if deity.color is Color else deity.color
	return p

static func normalized(profile: Dictionary) -> Dictionary:
	var p = profile.duplicate(true)
	for key in ["aggression", "patience", "curiosity", "reserve_power", "generation_seed", "alignment"]: p[key] = int(p[key])
	for age in ["1", "2", "3"]:
		for action in ACTIONS: p.age_priorities[age][action] = int(p.age_priorities[age][action])
	return p

static func deity(p: Dictionary) -> Dictionary:
	return {"id": p.id, "name": p.name, "title": p.title, "domain": p.domain, "color": Color.html(p.color), "is_player": false, "power": 0, "thrift": 0, "last_roll": 7, "ai_profile": p.duplicate(true)}
