extends RefCounted
## Offline profile generation uses an isolated RNG; world simulation RNG is untouched.
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const CATEGORIES = {"civilized": "Civilized", "monstrous": "Monstrous", "aberration": "Aberration"}
const HABITATS = {"plains": "Fertile Plains", "forest": "Verdant Forests", "mountains": "High Mountains", "hills": "Rolling Hills", "desert": "Sun-scorched Desert", "tundra": "Frozen Tundra", "swamp": "Mires and Swamps", "volcanic": "Volcanic Crags"}
const SKINS = ["Normal Humanoid Skin", "Silken Epidermis", "Weathered Leathery Hide", "Dense Insulating Fur", "Scaled Reptilian Plates", "Chitinous Exoskeleton", "Amphibious Skin", "Basalt Plated Carapace", "Crystalline Shell", "Photosynthetic Epidermis", "Bioluminescent Scales", "Necrotic Flesh"]
const LOCOMOTION = ["Normal Bipedal Gait", "Agile Bipedal Stride", "Stocky Bipedal Gait", "Quadrupedal Gait", "Winged Flight", "Burrowing Limbs", "Webbed Gait", "Serpentine Slither", "Many-Limbed Scuttling", "Undead March"]
const SENSES = ["Normal Trichromatic Vision", "Low-Light Vision", "Infrared Darkvision", "Thermal Pit Organs", "Keen Predatory Senses", "Tremorsense", "Compound Eyes", "Life-Aura Blindsight", "Echolocation", "Arcane Perception"]
const COGNITION = ["Scholastic", "Cunning", "Instinctual", "Arcane Network", "Hive Consciousness"]
const SOCIETIES = ["Feudal", "Mercantile", "Scholarly", "Monastic", "Communal Democracy", "Militaristic", "Tribal", "Survivalist", "Necrocracy", "Hive Collective"]
# category, name, demonym, traits, skin, locomotion, senses, cognition, society,
# lifespan, military, growth, affinity, alignment, color, habitats, myth, culture
const ARCHETYPES = {
	"humans": ["civilized", "Humans", "Humanity", "Adaptable, Ambitious, Organized", "Normal Humanoid Skin", "Normal Bipedal Gait", "Normal Trichromatic Vision", "Scholastic", "Mercantile", 80, 1, 1.2, 1.25, 0, "60a5faff", ["plains", "hills", "forest"], "Their first ancestors kindled a common hearth beneath an unfamiliar sky, promising to build a home wherever their children wandered.", "Competing guilds and ambitious households share laws, markets and a talent for borrowing useful customs."],
	"elves": ["civilized", "High Elves", "Elvenkind", "Arcane Affinity, Immortal Memory, Forest Dwellers", "Silken Epidermis", "Agile Bipedal Stride", "Low-Light Vision", "Arcane Network", "Scholarly", 450, 1, 0.6, 1.4, 1, "34d399ff", ["forest", "hills"], "They remember an age when the stars were seeds and the eldest trees taught the first songs of naming.", "Long-lived councils preserve songs, magical study and gardens; decisions are weighed against generations yet unborn."],
	"dwarves": ["civilized", "Mountain Dwarves", "Dwarvenfolk", "Master Smiths, Stonebound, Magic Resistant", "Weathered Leathery Hide", "Stocky Bipedal Gait", "Infrared Darkvision", "Scholastic", "Monastic", 250, 2, 0.85, 1.3, 1, "fbbf24ff", ["mountains", "hills", "volcanic"], "Hammer echoes awoke their ancestors inside the world's foundations, each entrusted with a fragment of an unfinished design.", "Oath-bound workshops and ancestral halls honor patient craftsmanship, shared labor and the keeping of exact records."],
	"halflings": ["civilized", "Meadow Halflings", "Halflings", "Bountiful Harvest, Lucky and Elusive, Hospitality", "Normal Humanoid Skin", "Normal Bipedal Gait", "Normal Trichromatic Vision", "Scholastic", "Communal Democracy", 110, 0, 1.4, 1.1, 1, "a78bfaff", ["plains", "hills"], "A wandering guest blessed their first supper, leaving seeds that flourished wherever neighbors shared a meal.", "Village assemblies settle disputes over communal tables; harvest festivals bind distant families into enduring friendships."],
	"orcs": ["monstrous", "Steppe Orcs", "Orcish Clans", "Blood Fury, Iron Constitution, Honor Bound", "Scaled Reptilian Plates", "Stocky Bipedal Gait", "Keen Predatory Senses", "Cunning", "Militaristic", 65, 3, 1.8, 0.8, -1, "f87171ff", ["plains", "hills", "desert"], "Their ancestors rose where a fallen war-banner struck the earth, carrying the promise that no clan would kneel without a contest.", "War councils, fierce kinship and public trials of courage give every victory and broken oath a place in collective memory."],
	"goblins": ["monstrous", "Deep Goblins", "Goblinkind", "Prolific Breeders, Cunning Tinkerers, Subterranean", "Weathered Leathery Hide", "Agile Bipedal Stride", "Infrared Darkvision", "Cunning", "Tribal", 45, 0, 2.2, 1.15, -1, "a3e635ff", ["swamp", "mountains", "hills"], "The first goblins stole a spark from the dark and built a hundred unlikely devices before anyone could demand its return.", "Dense extended warrens reward invention, bargaining and audacious survival; an ingenious failure still makes a fine story."],
	"kobolds": ["monstrous", "Cavern Kobolds", "Kobolds", "Draconic Blood, Trap Masters, Pack Solidarity", "Scaled Reptilian Plates", "Agile Bipedal Stride", "Thermal Pit Organs", "Cunning", "Tribal", 60, 1, 1.6, 0.95, 0, "fb923cff", ["mountains", "volcanic", "desert"], "They claim kinship with a sleeping dragon whose scattered scales became their first clutch of eggs.", "Small clans practice coordinated engineering, guarded tunnel-making and ceremonies honoring draconic ancestors."],
	"lizardmen": ["monstrous", "Lizardmen", "Scaleclans", "Patient Hunters, Scaled Hide, Ancestral Keepers", "Scaled Reptilian Plates", "Webbed Gait", "Thermal Pit Organs", "Cunning", "Tribal", 120, 2, 1.1, 0.9, 0, "2dd4bfff", ["swamp", "forest", "plains"], "Warm stones beside the first waters cradled their eggs; the oldest scales still bear the marks of that remembered dawn.", "Seasonal gatherings, patient hunting and oral star calendars sustain clans that measure duty across many generations."],
	"troglodytes": ["monstrous", "Marsh Troglodytes", "Troglodytes", "Stench Aura, Venomous Strike, Bog Camouflage", "Amphibious Skin", "Normal Bipedal Gait", "Tremorsense", "Instinctual", "Survivalist", 50, 2, 1.3, 0.7, -1, "84cc16ff", ["swamp", "forest"], "They emerged from a hollow beneath the world's first marsh, guided by vibrations no surface-dweller could hear.", "Survival bands preserve hidden paths, communal hunting grounds and warnings carried through stone and water."],
	"revenants": ["aberration", "Graveborn Revenants", "The Undying", "Fearless Undead, Bound Memory, Unrelenting", "Necrotic Flesh", "Undead March", "Life-Aura Blindsight", "Arcane Network", "Necrocracy", 999, 3, 0.5, 1.1, -1, "cbd5e1ff", ["swamp", "desert", "tundra"], "An unfinished vow called the dead back to their names; now each remembered life lends a voice to their deathless procession.", "Memory-keepers and solemn custodians maintain rituals of remembrance. Their growth represents new awakenings rather than mortal births."],
	"chitin": ["aberration", "Demonic Chitin Brood", "The Brood-Swarm", "Hive Solidarity, Burrowing Assault, Acid Mandibles", "Chitinous Exoskeleton", "Many-Limbed Scuttling", "Compound Eyes", "Hive Consciousness", "Hive Collective", 40, 3, 2.0, 0.85, -1, "e11d48ff", ["volcanic", "mountains", "desert"], "A fissure in the deep veil released a demonic brood whose first shell held the echo of a thousand hungering minds.", "Brood chambers share labor, memory and purpose through a chittering collective, while chosen heralds negotiate beyond the hive."]
}
const DEFAULTS = {"category": "civilized", "archetype_id": "", "myth": "", "culture": "", "locomotion": "Normal Bipedal Gait", "sensory": "Normal Trichromatic Vision", "favored_biomes": [], "banner_color": "", "tech_affinity": 1.0, "context_cradle_index": -1}

static func metadata(profile: Dictionary) -> Dictionary:
	var result = DEFAULTS.duplicate(true)
	for key in DEFAULTS:
		if profile.has(key): result[key] = profile[key]
	return result.duplicate(true)

static func prose(value: Variant, limit: int) -> bool:
	return value is String and value.length() <= limit and not value.to_utf8_buffer().has(0)

static func numeric(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= low and value <= high

static func valid_metadata(profile: Dictionary) -> bool:
	var data = metadata(profile)
	if not data["category"] in CATEGORIES or not data["archetype_id"] is String or (not data["archetype_id"].is_empty() and not data["archetype_id"] in ARCHETYPES): return false
	if not prose(data["myth"], 2048) or not prose(data["culture"], 1024): return false
	for key in ["locomotion", "sensory"]:
		if not Common.text_valid(data[key], 48): return false
	if not data["favored_biomes"] is Array or data["favored_biomes"].size() > HABITATS.size(): return false
	var seen = {}
	for biome in data["favored_biomes"]:
		if not biome is String or not biome in HABITATS or seen.has(biome): return false
		seen[biome] = true
	if not data["banner_color"] is String or (not data["banner_color"].is_empty() and not Color.html_is_valid(data["banner_color"])): return false
	return numeric(data["tech_affinity"], 0.5, 2.0) and Common.integer(data["context_cradle_index"], -1, 1151)

static func profile_error(profile: Dictionary) -> String:
	if not valid_metadata(profile): return "Use valid category, lore, anatomy, habitats and banner values. Myth allows 2,048 characters; culture allows 1,024."
	for key in ["intelligence_level", "societal_behavior"]:
		if not Common.text_valid(profile.get(key, "Scholastic" if key == "intelligence_level" else "Feudal"), 48): return "Choose a valid cognitive matrix and society."
	if not Common.integer(profile.get("military_bonus", 0), 0, 6) or not numeric(profile.get("procreation_rate", 1.0), 0.4, 3.0): return "Founding military must be 0–6 and growth multiplier 0.4–3.0."
	return ""

static func archetype(id: String) -> Dictionary:
	if not id in ARCHETYPES: return {}
	var a: Array = ARCHETYPES[id]
	var p = {"category": a[0], "name": a[1], "demonym": a[2], "traits": a[3], "carapace_or_skin": a[4], "locomotion": a[5], "sensory": a[6], "intelligence_level": a[7], "societal_behavior": a[8], "lifespan_years": a[9], "military_bonus": a[10], "procreation_rate": a[11], "tech_affinity": a[12], "base_alignment": a[13], "banner_color": a[14], "favored_biomes": a[15].duplicate(), "myth": a[16], "culture": a[17], "archetype_id": id, "context_cradle_index": -1, "civilization_name": "", "city_name": "", "stature": "Small" if id in ["halflings", "goblins", "kobolds"] else "Medium", "limbs": "Many-limbed" if id == "chitin" else "Bipedal", "metabolism": "Magical" if a[0] == "aberration" else "Cold-blooded" if id in ["lizardmen", "kobolds", "troglodytes"] else "Warm-blooded"}
	p["civilization_name"] = realm_name(p, 1)
	p["city_name"] = p["name"] + " Cradle"
	return p

static func realm_name(profile: Dictionary, seed_value: int) -> String:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var forms = {"Mercantile": "League", "Scholarly": "Concord", "Monastic": "Holdfast", "Communal Democracy": "Commonwealth", "Militaristic": "Dominion", "Tribal": "Clans", "Survivalist": "Confederacy", "Necrocracy": "Covenant", "Hive Collective": "Brood"}
	return (str(["Dawn", "Silver", "Emerald", "Ember", "Moon", "Stone"][rng.randi_range(0, 5)]) + " " + str(forms.get(profile.get("societal_behavior", "Feudal"), "Realm")) + " of " + str(profile.get("demonym", "the Firstborn"))).left(64)

static func species_name(category: String, cell: Dictionary, seed_value: int) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var roots = {"forest": "Syl", "desert": "Sar", "mountains": "Dur", "hills": "Tor", "tundra": "Is", "swamp": "Mor", "volcanic": "Ash", "plains": "Aer"}
	var suffixes = ["ari", "en", "ori", "eth", "ani", "kin"] if category == "civilized" else ["gath", "rok", "ith", "lings", "kesh", "born"]
	var title = str(roots.get(cell.get("terrain", "plains"), "Aer")) + suffixes[rng.randi_range(0, suffixes.size() - 1)]
	return {"name": title, "demonym": title + " Folk"}

static func contextual_lore(profile: Dictionary, cell: Dictionary, seed_value: int) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var biome = str(cell.get("terrain", "plains"))
	var terrain = str(HABITATS.get(biome, biome.replace("_", " "))).to_lower()
	var myths = ["a voice beneath the first dawn called their ancestors together", "a wandering star left an ember in the hands of their ancestors", "a dream shared by the first families revealed a place to belong"]
	var customs = {"forest": "canopy gatherings, living gardens and trails marked by remembered songs", "desert": "water-sharing covenants, shaded markets and journeys guided by stars", "mountains": "stone archives, sheltered halls and ceremonies echoing between peaks", "hills": "terraced gardens, hilltop assemblies and cairns honoring their ancestors", "plains": "seasonal fairs, shared granaries and gatherings beneath the open sky", "swamp": "reed-built sanctuaries, guarded waterways and stories told through the mist", "tundra": "winter councils, communal stores and long vigils around the hearth", "volcanic": "ash-marked rites, forge gatherings and stories of the restless earth"}
	var location = "at %.1f° latitude, %.1f° longitude" % [float(cell.get("lat", 0)), float(cell.get("lon", 0))]
	var resource = str(cell.get("resource_type", ""))
	var detail = " Their earliest stories name the local %s as a sign of their calling." % resource.replace("_", " ") if not resource.is_empty() else ""
	if cell.get("coastal", false): detail += " The nearby coast brought tides and distant horizons into their founding songs."
	return {"myth": "Among the %s %s, %s. The %s remember this as the beginning of their people.%s" % [terrain, location, myths[rng.randi_range(0, myths.size() - 1)], profile.get("name", "Firstborn"), detail], "culture": "%s communities shaped by %s thought established %s. Around their cradle in the %s, their customs include %s. Their traditions honor %s." % [CATEGORIES.get(profile.get("category", "civilized"), "Civilized"), str(profile.get("intelligence_level", "Scholastic")).to_lower(), str(profile.get("societal_behavior", "Feudal")).to_lower() + " institutions", terrain, customs.get(biome, "seasonal gatherings"), str(profile.get("traits", "shared purpose")).to_lower()], "context_cradle_index": int(cell.get("index", -1))}

static func synthesize(category: String, cell: Dictionary, seed_value: int) -> Dictionary:
	if not category in CATEGORIES: return {}
	var pool = []
	for id in ARCHETYPES:
		if ARCHETYPES[id][0] == category: pool.append(id)
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var p = archetype(pool[rng.randi_range(0, pool.size() - 1)])
	p.merge(species_name(category, cell, rng.randi()), true)
	p["archetype_id"] = ""
	p["carapace_or_skin"] = SKINS[rng.randi_range(0, SKINS.size() - 1)]
	p["intelligence_level"] = COGNITION[rng.randi_range(0, COGNITION.size() - 1)]
	p["societal_behavior"] = SOCIETIES[rng.randi_range(0, SOCIETIES.size() - 1)]
	p["military_bonus"] = clampi(int(p["military_bonus"]) + rng.randi_range(-1, 1), 0, 6)
	p["procreation_rate"] = snappedf(clampf(float(p["procreation_rate"]) + rng.randf_range(-0.2, 0.2), 0.4, 3.0), 0.01)
	if cell.get("terrain", "") in HABITATS: p["favored_biomes"] = [cell["terrain"]]
	p["civilization_name"] = realm_name(p, rng.randi())
	p["city_name"] = p["name"] + " Cradle"
	p.merge(contextual_lore(p, cell, rng.randi()), true)
	return p
