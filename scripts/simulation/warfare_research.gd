extends RefCounted
## Branch definitions are pure; equipment nodes are inferred from historical tiers.
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const PATHS = {"metallurgy": "Metallurgy", "ranged": "Ranged", "mounted": "Mounted"}
const LANES = {
	"metallurgy": ["bronze", "iron", "steel", "mithril"],
	"ranged": ["archery", "ironwood", "composite_bows", "runic_bows"],
	"mounted": ["husbandry", "scouting", "cavalry", "war_beasts"]
}
const THRESHOLDS = {2: 100, 3: 160, 4: 240, 5: 340}
const NODES = {
	"stone": {"name": "Stone", "path": "", "depth": 1, "requires": [], "cross": {}, "benefit": "Shared foundation for three Warfare paths."},
	"bronze": {"name": "Bronze", "path": "metallurgy", "depth": 2, "requires": ["stone"], "cross": {}, "benefit": "Existing equipment: +1 attack / +1 defense."},
	"iron": {"name": "Iron", "path": "metallurgy", "depth": 3, "requires": ["bronze"], "cross": {}, "benefit": "Existing equipment: +2 attack / +1 defense."},
	"steel": {"name": "Steel", "path": "metallurgy", "depth": 4, "requires": ["iron"], "cross": {}, "benefit": "Existing equipment: +3 attack / +2 defense."},
	"mithril": {"name": "Mithril", "path": "metallurgy", "depth": 5, "requires": ["steel"], "cross": {}, "benefit": "Existing equipment: +5 attack / +4 defense."},
	"archery": {"name": "Archery", "path": "ranged", "depth": 2, "requires": ["stone"], "cross": {}, "benefit": "Unlock Ranged doctrine: +1 attack against unwalled targets; -1 attacking walls; +1 defense in forest."},
	"ironwood": {"name": "Ironwood", "path": "ranged", "depth": 3, "requires": ["archery"], "cross": {}, "benefit": "Unlock Composite Bows; Ranged doctrine retains +1 unwalled attack and forest defense."},
	"composite_bows": {"name": "Composite Bows", "path": "ranged", "depth": 4, "requires": ["ironwood"], "cross": {"philosophy": 2}, "benefit": "Ranged doctrine: +2 attack against unwalled targets, replacing +1."},
	"runic_bows": {"name": "Runic Bows", "path": "ranged", "depth": 5, "requires": ["composite_bows"], "cross": {"arcane": 3}, "benefit": "Requires Mage tier3 (Leyline Mastery). Ranged doctrine: +3 attack against unwalled targets, replacing +2. No mana spending."},
	"husbandry": {"name": "Husbandry", "path": "mounted", "depth": 2, "requires": ["stone"], "cross": {}, "benefit": "Unlock Scouting, the prerequisite for Cavalry."},
	"scouting": {"name": "Scouting", "path": "mounted", "depth": 3, "requires": ["husbandry"], "cross": {}, "benefit": "Unlock Cavalry once Agriculture2 is known. No movement bonus."},
	"cavalry": {"name": "Cavalry", "path": "mounted", "depth": 4, "requires": ["scouting"], "cross": {"agriculture": 2}, "benefit": "Unlock Mounted doctrine: +2 attack / +1 defense on plains/desert; attack -2 hills/forest/swamp, -3 mountains; rough-terrain defense -1."},
	"war_beasts": {"name": "War Beasts", "path": "mounted", "depth": 5, "requires": ["cavalry"], "cross": {"agriculture": 3}, "benefit": "Mounted doctrine: +3 open-ground attack, replacing +2; rough-terrain penalties remain."}
}

static func side_nodes() -> Array:
	return LANES.ranged + LANES.mounted

static func metadata(civ: Dictionary) -> Dictionary:
	var progress = {}
	for id in side_nodes(): progress[id] = int(civ.get("warfare_study_progress", {}).get(id, 0))
	return {"warfare_discoveries": civ.get("warfare_discoveries", []).duplicate(), "warfare_study_path": civ.get("warfare_study_path", "metallurgy"), "warfare_study_progress": progress, "warfare_doctrine": civ.get("warfare_doctrine", "metallurgy")}

static func known(civ: Dictionary) -> Array:
	var result = ["stone"]
	for depth in range(2, int(civ.tech_tiers.martial) + 1): result.append(LANES.metallurgy[depth - 2])
	result.append_array(civ.get("warfare_discoveries", []))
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
		if int(civ.tech_tiers[branch]) < NODES[id].cross[branch]: result.append(("Knowledge" if branch == "philosophy" else ("Mage" if branch == "arcane" else str(branch).capitalize())) + " tier " + str(NODES[id].cross[branch]))
	return result

static func doctrine_unlocked(civ: Dictionary, doctrine: String) -> bool:
	return doctrine == "metallurgy" or (doctrine == "ranged" and "archery" in known(civ)) or (doctrine == "mounted" and "cavalry" in known(civ))

static func validate(civ: Dictionary) -> bool:
	var discoveries = civ.get("warfare_discoveries", [])
	if not discoveries is Array or discoveries.size() > 8: return false
	var seen = {}
	for id in discoveries:
		if not id is String or not id in side_nodes() or seen.has(id) or not missing(civ, id).is_empty(): return false
		seen[id] = true
	var path = civ.get("warfare_study_path", "metallurgy")
	var doctrine = civ.get("warfare_doctrine", "metallurgy")
	if not path is String or not PATHS.has(path) or not doctrine is String or not doctrine_unlocked(civ, doctrine): return false
	var progress = civ.get("warfare_study_progress", {})
	if not progress is Dictionary: return false
	if civ.has("warfare_study_progress") and progress.size() != 8: return false
	for id in side_nodes():
		if civ.has("warfare_study_progress") and not progress.has(id): return false
		var maximum = 0 if id in discoveries else THRESHOLDS[NODES[id].depth] - 1
		if not Common.integer(progress.get(id, 0), 0, maximum): return false
	return true

static func graph_valid() -> bool:
	var visited = {"stone": true}
	for path in LANES:
		for id in LANES[path]:
			if not NODES.has(id) or NODES[id].path != path: return false
			for parent in NODES[id].requires:
				if not visited.has(parent): return false
			visited[id] = true
	return visited.size() == NODES.size()

static func preferences(race: Dictionary) -> Array:
	if race.get("sensory", "") in ["Low-Light Vision", "Keen Predatory Senses"] or race.get("intelligence_level", "") == "Cunning": return ["ranged", "metallurgy", "mounted"]
	if race.get("locomotion", "") in ["Agile Bipedal Stride", "Quadrupedal Gait"] or race.get("intelligence_level", "") == "Instinctual": return ["mounted", "metallurgy", "ranged"]
	return ["metallurgy", "ranged", "mounted"]

static func racial_fit(race: Dictionary) -> String:
	var parts = []
	if race.get("sensory", "") in ["Low-Light Vision", "Keen Predatory Senses"]: parts.append("Keen/low-light senses: +1 Ranged attack against unwalled targets.")
	if race.get("locomotion", "") in ["Agile Bipedal Stride", "Quadrupedal Gait"]: parts.append("Agile/quadrupedal gait: +1 Mounted open-ground attack.")
	if race.get("locomotion", "") in ["Serpentine Slither", "Many-Limbed Scuttling"]: parts.append("Slithering/scuttling gait: -1 Mounted open-ground attack.")
	if race.get("intelligence_level", "") == "Cunning": parts.append("Cunning cognition: +2 base natural Ranged study.")
	if race.get("intelligence_level", "") == "Instinctual": parts.append("Instinctual cognition: +2 base natural Mounted study.")
	return " ".join(parts) if not parts.is_empty() else "No additional Warfare fit modifier for this profile."

static func tactical(civ: Dictionary, race: Dictionary, terrain: String, attacking: bool, walls: int) -> Dictionary:
	var doctrine = civ.get("warfare_doctrine", "metallurgy")
	var learned = known(civ)
	var bonus = 0
	var fit = 0
	if doctrine == "ranged" and "archery" in learned:
		if attacking:
			if walls > 0: bonus = -1
			else:
				bonus = 3 if "runic_bows" in learned else (2 if "composite_bows" in learned else 1)
				if race.get("sensory", "") in ["Low-Light Vision", "Keen Predatory Senses"]: fit = 1
		elif terrain == "forest": bonus = 1
	elif doctrine == "mounted" and "cavalry" in learned:
		if terrain in ["plains", "desert"]:
			bonus = (3 if "war_beasts" in learned else 2) if attacking else 1
			if attacking:
				if race.get("locomotion", "") in ["Agile Bipedal Stride", "Quadrupedal Gait"]: fit = 1
				elif race.get("locomotion", "") in ["Serpentine Slither", "Many-Limbed Scuttling"]: fit = -1
		elif terrain in ["mountains", "hills", "forest", "swamp"]: bonus = (-3 if terrain == "mountains" else -2) if attacking else -1
	return {"doctrine": doctrine, "tactics": bonus, "fit": fit, "reason": "%s doctrine on %s%s: tactics %+d, racial fit %+d." % [PATHS.get(doctrine, "Metallurgy"), terrain, " against walls" if attacking and walls > 0 else "", bonus, fit]}