extends RefCounted
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const PATHS = {"writing":"Writing","infrastructure":"Infrastructure","scholarship":"Scholarship"}
const LANES = {
	"writing":["clay_tablets","written_word","libraries","great_archives"],
	"infrastructure":["community","roads","logistics","imperial_networks"],
	"scholarship":["inquiry","academies","natural_philosophy","universal_scholarship"]
}
const THRESHOLDS = {2:100,3:160,4:240,5:340}
const NODES = {
	"oral_traditions":{"name":"Oral Traditions","path":"","depth":1,"requires":[],"cross":{},"benefit":"Shared memory and starting knowledge for three paths."},
	"clay_tablets":{"name":"Clay Tablets","path":"writing","depth":2,"requires":["oral_traditions"],"cross":{},"benefit":"Shared writing knowledge: +5 wealth per inhabited city each completed round."},
	"written_word":{"name":"Written Word","path":"writing","depth":3,"requires":["clay_tablets"],"cross":{},"benefit":"Shared writing knowledge: +15 city wealth per round, replacing +5."},
	"libraries":{"name":"Libraries","path":"writing","depth":4,"requires":["written_word"],"cross":{},"benefit":"Shared writing knowledge: +30 city wealth per round, replacing +15."},
	"great_archives":{"name":"Great Archives","path":"writing","depth":5,"requires":["libraries"],"cross":{},"benefit":"Shared writing knowledge: +60 city wealth per round, replacing +30."},
	"community":{"name":"Community","path":"infrastructure","depth":2,"requires":["oral_traditions"],"cross":{},"benefit":"Unlock Infrastructure policy: settlement growth ×1.02."},
	"roads":{"name":"Roads","path":"infrastructure","depth":3,"requires":["community"],"cross":{"agriculture":2},"benefit":"Active Infrastructure: growth ×1.04 and +1 army step on entirely dry-land routes."},
	"logistics":{"name":"Logistics","path":"infrastructure","depth":4,"requires":["roads"],"cross":{"agriculture":3},"benefit":"Active Infrastructure: growth ×1.06 and +2 dry-land army steps, replacing earlier effects."},
	"imperial_networks":{"name":"Imperial Networks","path":"infrastructure","depth":5,"requires":["logistics"],"cross":{"naval":3},"benefit":"Active Infrastructure: growth ×1.08 and +3 dry-land army steps. Water routes keep naval movement."},
	"inquiry":{"name":"Inquiry","path":"scholarship","depth":2,"requires":["oral_traditions"],"cross":{},"benefit":"Unlock Scholarship policy: +2 base natural study in the other four disciplines, never Knowledge itself."},
	"academies":{"name":"Academies","path":"scholarship","depth":3,"requires":["inquiry"],"cross":{"philosophy":2},"benefit":"Active Scholarship: +3 base other-discipline study, replacing +2."},
	"natural_philosophy":{"name":"Natural Philosophy","path":"scholarship","depth":4,"requires":["academies"],"cross":{"philosophy":3},"benefit":"Active Scholarship: +4 base other-discipline study, replacing +3."},
	"universal_scholarship":{"name":"Universal Scholarship","path":"scholarship","depth":5,"requires":["natural_philosophy"],"cross":{"philosophy":4,"arcane":3},"benefit":"Active Scholarship: +6 base other-discipline study, replacing +4. Existing affinity and caps still apply."}
}
static func side_nodes() -> Array:
	return LANES.infrastructure + LANES.scholarship

static func metadata(civ: Dictionary) -> Dictionary:
	var progress = {}
	for id in side_nodes(): progress[id] = int(civ.get("knowledge_study_progress", {}).get(id, 0))
	return {"knowledge_discoveries": civ.get("knowledge_discoveries", []).duplicate(), "knowledge_study_path": civ.get("knowledge_study_path", "writing"), "knowledge_study_progress": progress, "knowledge_policy": civ.get("knowledge_policy", "writing")}

static func known(civ: Dictionary) -> Array:
	var result = ["oral_traditions"]
	for depth in range(2, int(civ.tech_tiers.philosophy) + 1): result.append(LANES.writing[depth - 2])
	result.append_array(civ.get("knowledge_discoveries", []))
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

static func policy_unlocked(civ: Dictionary, policy: String) -> bool:
	return policy == "writing" or (policy == "infrastructure" and "community" in known(civ)) or (policy == "scholarship" and "inquiry" in known(civ))

static func validate(civ: Dictionary) -> bool:
	var discoveries = civ.get("knowledge_discoveries", [])
	if not discoveries is Array or discoveries.size() > 8: return false
	var seen = {}
	for id in discoveries:
		if not id is String or not id in side_nodes() or seen.has(id) or not missing(civ, id).is_empty(): return false
		seen[id] = true
	var path = civ.get("knowledge_study_path", "writing")
	var policy = civ.get("knowledge_policy", "writing")
	if not path is String or not PATHS.has(path) or not policy is String or not policy_unlocked(civ, policy): return false
	var progress = civ.get("knowledge_study_progress", {})
	if not progress is Dictionary: return false
	if civ.has("knowledge_study_progress") and progress.size() != 8: return false
	for id in side_nodes():
		if civ.has("knowledge_study_progress") and not progress.has(id): return false
		var maximum = 0 if id in discoveries else THRESHOLDS[NODES[id].depth] - 1
		if not Common.integer(progress.get(id, 0), 0, maximum): return false
	return true

static func graph_valid() -> bool:
	var visited = {"oral_traditions": true}
	for path in LANES:
		for id in LANES[path]:
			if not NODES.has(id) or NODES[id].path != path: return false
			for parent in NODES[id].requires:
				if not visited.has(parent): return false
			visited[id] = true
	return visited.size() == NODES.size()



static func preferences(race: Dictionary) -> Array:
	if race.get("societal_behavior","") in ["Communal Democracy","Hive Collective"]: return ["infrastructure","writing","scholarship"]
	if race.get("intelligence_level","") in ["Scholastic","Arcane Network"]: return ["scholarship","writing","infrastructure"]
	return ["writing","infrastructure","scholarship"]

static func study_bonus(race: Dictionary, path: String) -> int:
	if path == "infrastructure" and race.get("societal_behavior","") in ["Communal Democracy","Hive Collective"]: return 2
	if path == "scholarship" and race.get("intelligence_level","") in ["Scholastic","Arcane Network"]: return 2
	return 0

static func racial_fit(race: Dictionary) -> String:
	var text = "Writing income stays shared; only one Knowledge policy is active."
	if study_bonus(race,"infrastructure") > 0: text += " Communal/hive society: +2 Infrastructure study and +0.02 Infrastructure growth multiplier."
	if study_bonus(race,"scholarship") > 0: text += " Scholastic/arcane cognition: +2 Scholarship study and +1 active Scholarship learning bonus."
	return text

static func growth_multiplier(civ: Dictionary, race: Dictionary) -> float:
	if civ.get("knowledge_policy","writing") != "infrastructure": return 1.0
	var learned = known(civ)
	if not "community" in learned: return 1.0
	var result = 1.08 if "imperial_networks" in learned else (1.06 if "logistics" in learned else (1.04 if "roads" in learned else 1.02))
	if study_bonus(race,"infrastructure") > 0: result += 0.02
	return result

static func land_steps(civ: Dictionary) -> int:
	if civ.get("knowledge_policy","writing") != "infrastructure": return 0
	var learned = known(civ)
	return 3 if "imperial_networks" in learned else (2 if "logistics" in learned else (1 if "roads" in learned else 0))

static func learning_bonus(civ: Dictionary, race: Dictionary, branch: String) -> int:
	if branch == "philosophy" or civ.get("knowledge_policy","writing") != "scholarship": return 0
	var learned = known(civ)
	if not "inquiry" in learned: return 0
	var result = 6 if "universal_scholarship" in learned else (4 if "natural_philosophy" in learned else (3 if "academies" in learned else 2))
	if study_bonus(race,"scholarship") > 0: result += 1
	return result
