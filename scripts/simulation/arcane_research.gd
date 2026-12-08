extends RefCounted
## Mage tiers remain historical shared knowledge; side paths have saved discoveries.
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const PATHS = {"mage": "Mage", "druid": "Druid", "divine": "Divine / Pacts"}
const LANES = {
	"mage": ["arcane_weaving", "leyline_mastery", "high_wizardry", "astral_ascension"],
	"druid": ["naturalism", "druidcraft", "wild_magic", "worldsong"],
	"divine": ["apostate", "cleric", "covenant_wards", "eternal_pact"]
}
const THRESHOLDS = {2: 100, 3: 160, 4: 240, 5: 340}
const NODES = {
	"spiritualism": {"name":"Spiritualism", "path":"", "depth":1, "requires":[], "cross":{}, "benefit":"Shared starting rites for Mage, Druid and Divine/Pact paths."},
	"arcane_weaving": {"name":"Arcane Weaving", "path":"mage", "depth":2, "requires":["spiritualism"], "cross":{}, "benefit":"Shared Mage tier2: +1 technology defense."},
	"leyline_mastery": {"name":"Leyline Mastery", "path":"mage", "depth":3, "requires":["arcane_weaving"], "cross":{}, "benefit":"Shared Mage tier3: +1 defense and2 mana capacity; mana spending remains planned. Satisfies Runic Bows' Mage requirement."},
	"high_wizardry": {"name":"High Wizardry", "path":"mage", "depth":4, "requires":["leyline_mastery"], "cross":{}, "benefit":"Shared Mage tier4: +2 technology attack, replacing previous Mage tier effects."},
	"astral_ascension": {"name":"Astral Ascension", "path":"mage", "depth":5, "requires":["high_wizardry"], "cross":{}, "benefit":"Shared Mage tier5: +4 attack / +3 defense, replacing previous Mage tier effects."},
	"naturalism": {"name":"Naturalism", "path":"druid", "depth":2, "requires":["spiritualism"], "cross":{}, "benefit":"Unlock Druid tradition: growth ×1.03 on plains/forest/swamp; other terrain unchanged."},
	"druidcraft": {"name":"Druidcraft", "path":"druid", "depth":3, "requires":["naturalism"], "cross":{"agriculture":2}, "benefit":"Active Druid tradition: suitable-habitat growth ×1.06, replacing ×1.03."},
	"wild_magic": {"name":"Wild Magic", "path":"druid", "depth":4, "requires":["druidcraft"], "cross":{"agriculture":3}, "benefit":"Active Druid tradition: suitable-habitat growth ×1.09 and +1 defense in forest/swamp."},
	"worldsong": {"name":"Worldsong", "path":"druid", "depth":5, "requires":["wild_magic"], "cross":{"agriculture":3,"philosophy":3}, "benefit":"Active Druid tradition: suitable-habitat growth ×1.12 and +2 defense in forest/swamp, replacing prior Druid effects."},
	"apostate": {"name":"Apostate", "path":"divine", "depth":2, "requires":["spiritualism"], "cross":{}, "benefit":"Choose a new covenant rather than inherited rites. Unlock Cleric study; alignment and patron remain unchanged."},
	"cleric": {"name":"Cleric", "path":"divine", "depth":3, "requires":["apostate"], "cross":{"philosophy":2}, "benefit":"Unlock Divine/Pact tradition: +1 field and city defense."},
	"covenant_wards": {"name":"Covenant Wards", "path":"divine", "depth":4, "requires":["cleric"], "cross":{"philosophy":3}, "benefit":"Active Divine/Pact tradition: +2 inhabited-city defense; field defense remains +1."},
	"eternal_pact": {"name":"Eternal Pact", "path":"divine", "depth":5, "requires":["covenant_wards"], "cross":{"philosophy":4}, "benefit":"Active Divine/Pact tradition: +3 inhabited-city defense; field defense remains +1. No forced alignment."}
}
static func side_nodes() -> Array:
	return LANES.druid + LANES.divine

static func metadata(civ: Dictionary) -> Dictionary:
	var progress = {}
	for id in side_nodes(): progress[id] = int(civ.get("arcane_study_progress", {}).get(id, 0))
	return {"arcane_discoveries": civ.get("arcane_discoveries", []).duplicate(), "arcane_study_path": civ.get("arcane_study_path", "mage"), "arcane_study_progress": progress, "arcane_tradition": civ.get("arcane_tradition", "mage")}

static func known(civ: Dictionary) -> Array:
	var result = ["spiritualism"]
	for depth in range(2, int(civ.tech_tiers.arcane) + 1): result.append(LANES.mage[depth - 2])
	result.append_array(civ.get("arcane_discoveries", []))
	return result

static func next_node(civ: Dictionary, path: String) -> String:
	if not PATHS.has(path): return ""
	var learned = known(civ)
	for id in LANES[path]:
		if not id in learned: return id
	return ""

static func missing(civ: Dictionary, id: String) -> Array:
	var result = []
	if not NODES.has(id): return ["Unknown discovery"]
	var learned = known(civ)
	for parent in NODES[id].requires:
		if not parent in learned: result.append(NODES[parent].name)
	for branch in NODES[id].cross:
		if int(civ.tech_tiers[branch]) < NODES[id].cross[branch]: result.append(("Knowledge" if branch == "philosophy" else str(branch).capitalize()) + " tier " + str(NODES[id].cross[branch]))
	return result

static func tradition_unlocked(civ: Dictionary, tradition: String) -> bool:
	return tradition == "mage" or (tradition == "druid" and "naturalism" in known(civ)) or (tradition == "divine" and "cleric" in known(civ))

static func validate(civ: Dictionary) -> bool:
	var discoveries = civ.get("arcane_discoveries", [])
	if not discoveries is Array or discoveries.size() > 8: return false
	var seen = {}
	for id in discoveries:
		if not id is String or not id in side_nodes() or seen.has(id) or not missing(civ, id).is_empty(): return false
		seen[id] = true
	var path = civ.get("arcane_study_path", "mage")
	var tradition = civ.get("arcane_tradition", "mage")
	if not path is String or not PATHS.has(path) or not tradition is String or not tradition_unlocked(civ, tradition): return false
	var progress = civ.get("arcane_study_progress", {})
	if not progress is Dictionary: return false
	if civ.has("arcane_study_progress") and progress.size() != 8: return false
	for id in side_nodes():
		if civ.has("arcane_study_progress") and not progress.has(id): return false
		var maximum = 0 if id in discoveries else THRESHOLDS[NODES[id].depth] - 1
		if not Common.integer(progress.get(id, 0), 0, maximum): return false
	return true

static func graph_valid() -> bool:
	var visited = {"spiritualism": true}
	for path in LANES:
		for id in LANES[path]:
			if not NODES.has(id) or NODES[id].path != path: return false
			for parent in NODES[id].requires:
				if not visited.has(parent): return false
			visited[id] = true
	return visited.size() == NODES.size()


static func preferences(race: Dictionary) -> Array:
	if race.get("carapace_or_skin", "") in ["Photosynthetic Epidermis", "Amphibious Skin"] or race.get("intelligence_level", "") in ["Instinctual", "Hive Consciousness"]: return ["druid", "mage", "divine"]
	if race.get("societal_behavior", "") in ["Monastic", "Necrocracy"] or race.get("sensory", "") == "Life-Aura Blindsight": return ["divine", "mage", "druid"]
	return ["mage", "druid", "divine"]

static func study_bonus(race: Dictionary, path: String) -> int:
	if path == "druid" and race.get("intelligence_level", "") in ["Instinctual", "Hive Consciousness"]: return 2
	if path == "divine" and race.get("societal_behavior", "") in ["Monastic", "Necrocracy"]: return 2
	return 0

static func racial_fit(race: Dictionary) -> String:
	var parts = []
	if race.get("carapace_or_skin", "") == "Photosynthetic Epidermis": parts.append("Photosynthetic skin: Druid growth multiplier +0.02 on plains/forest.")
	if race.get("carapace_or_skin", "") == "Amphibious Skin": parts.append("Amphibious skin: Druid growth multiplier +0.02 in swamp.")
	if race.get("sensory", "") == "Life-Aura Blindsight": parts.append("Life-aura senses: +1 active Divine/Pact defense.")
	if study_bonus(race, "druid") > 0: parts.append("Instinctual/hive cognition: +2 base Druid study.")
	if study_bonus(race, "divine") > 0: parts.append("Monastic/necrocratic society: +2 base Divine study.")
	parts.append("Existing research affinity, cognitive and trait bonuses also apply.")
	return " ".join(parts)

static func growth_multiplier(civ: Dictionary, race: Dictionary, terrain: String) -> float:
	if civ.get("arcane_tradition", "mage") != "druid" or not terrain in ["plains", "forest", "swamp"]: return 1.0
	var learned = known(civ)
	if not "naturalism" in learned: return 1.0
	var multiplier = 1.12 if "worldsong" in learned else (1.09 if "wild_magic" in learned else (1.06 if "druidcraft" in learned else 1.03))
	if (race.get("carapace_or_skin", "") == "Photosynthetic Epidermis" and terrain in ["plains", "forest"]) or (race.get("carapace_or_skin", "") == "Amphibious Skin" and terrain == "swamp"): multiplier += 0.02
	return multiplier

static func defense(civ: Dictionary, race: Dictionary, terrain: String, inhabited_city: bool) -> Dictionary:
	var tradition = civ.get("arcane_tradition", "mage")
	var learned = known(civ)
	var bonus = 0
	var fit = 0
	if tradition == "druid" and terrain in ["forest", "swamp"]:
		bonus = 2 if "worldsong" in learned else (1 if "wild_magic" in learned else 0)
	elif tradition == "divine" and "cleric" in learned:
		bonus = (3 if "eternal_pact" in learned else (2 if "covenant_wards" in learned else 1)) if inhabited_city else 1
		if race.get("sensory", "") == "Life-Aura Blindsight": fit = 1
	return {"bonus": bonus, "fit": fit, "reason": "%s tradition on %s%s: defense %+d, racial fit %+d." % [PATHS.get(tradition, "Mage"), terrain, " in inhabited city" if inhabited_city else " in field", bonus, fit]}