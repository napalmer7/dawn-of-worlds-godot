extends RefCounted
const Core = preload("res://scripts/simulation/branching_research.gd")
const Common = Core.Common
const THRESHOLDS = Core.THRESHOLDS
const PATHS = {"cultivation":"Cultivation","irrigation":"Irrigation","pastoralism":"Pastoralism","foraging":"Foraging"}
const LANES = {"cultivation":["seed_keeping","crop_rotation","selective_breeding","living_granaries"],"irrigation":["irrigation","canals","reservoirs","watershed_stewardship"],"pastoralism":["pastoralism","animal_husbandry","managed_pastures","great_herds"],"foraging":["foraging","herbalism","agroforestry","sacred_groves"]}
const NODES = {
	"foodways": {"name":"Foodways","path":"","depth":1,"requires":[],"cross":{},"benefit":"Shared starting discovery for four paths."},
	"seed_keeping": {"name":"Seed Keeping","path":"cultivation","depth":2,"requires":["foodways"],"cross":{},"benefit":"Shared cultivation growth ×1.10."},
	"crop_rotation": {"name":"Crop Rotation","path":"cultivation","depth":3,"requires":["seed_keeping"],"cross":{},"benefit":"Shared cultivation growth ×1.20."},
	"selective_breeding": {"name":"Selective Breeding","path":"cultivation","depth":4,"requires":["crop_rotation"],"cross":{},"benefit":"Shared cultivation growth ×1.30."},
	"living_granaries": {"name":"Living Granaries","path":"cultivation","depth":5,"requires":["selective_breeding"],"cross":{},"benefit":"Shared cultivation growth ×1.50."},
	"irrigation": {"name":"Irrigation","path":"irrigation","depth":2,"requires":["foodways"],"cross":{},"benefit":"Unlock Irrigation policy: +0.03 fertility at owned inhabited freshwater-adjacent cities; +0.01 base growth in desert/tundra."},
	"canals": {"name":"Canals","path":"irrigation","depth":3,"requires":["irrigation"],"cross":{"philosophy":2},"benefit":"Active Irrigation: +0.06 fertility and +0.02 desert/tundra base growth, freshwater-adjacent cities only."},
	"reservoirs": {"name":"Reservoirs","path":"irrigation","depth":4,"requires":["canals"],"cross":{"philosophy":3},"benefit":"Active Irrigation: +0.09 fertility and +0.03 desert/tundra base growth, freshwater-adjacent cities only."},
	"watershed_stewardship": {"name":"Watershed Stewardship","path":"irrigation","depth":5,"requires":["reservoirs"],"cross":{"philosophy":4},"benefit":"Active Irrigation: +0.12 fertility and +0.04 desert/tundra base growth, freshwater-adjacent cities only. Fertility capped at 1."},
	"pastoralism": {"name":"Pastoralism","path":"pastoralism","depth":2,"requires":["foodways"],"cross":{},"benefit":"Unlock Pastoralism: growth ×1.02 on plains/hills; ×0.98 in forest/swamp/mountains."},
	"animal_husbandry": {"name":"Animal Husbandry","path":"pastoralism","depth":3,"requires":["pastoralism"],"cross":{},"benefit":"Active Pastoralism: plains/hills growth ×1.04; rough/wet woodland growth ×0.98."},
	"managed_pastures": {"name":"Managed Pastures","path":"pastoralism","depth":4,"requires":["animal_husbandry"],"cross":{"martial":2},"benefit":"Active Pastoralism: plains/hills growth ×1.06; forest/swamp/mountains ×0.98."},
	"great_herds": {"name":"Great Herds","path":"pastoralism","depth":5,"requires":["managed_pastures"],"cross":{"martial":3},"benefit":"Active Pastoralism: plains/hills growth ×1.08; forest/swamp/mountains ×0.98."},
	"foraging": {"name":"Foraging","path":"foraging","depth":2,"requires":["foodways"],"cross":{},"benefit":"Unlock Foraging: growth ×1.02 in forest/swamp; ×0.98 in desert/volcanic terrain."},
	"herbalism": {"name":"Herbalism","path":"foraging","depth":3,"requires":["foraging"],"cross":{},"benefit":"Active Foraging: forest/swamp growth ×1.04; desert/volcanic ×0.98. No medical immunity."},
	"agroforestry": {"name":"Agroforestry","path":"foraging","depth":4,"requires":["herbalism"],"cross":{"arcane":2},"benefit":"Active Foraging: forest/swamp growth ×1.06; desert/volcanic ×0.98."},
	"sacred_groves": {"name":"Sacred Groves","path":"foraging","depth":5,"requires":["agroforestry"],"cross":{"arcane":3},"benefit":"Active Foraging: forest/swamp growth ×1.08; desert/volcanic ×0.98."},
}
static func definition() -> Dictionary:
	return {"branch":"agriculture","primary":"cultivation","root":"foodways","paths":PATHS,"lanes":LANES,"nodes":NODES}
static func side_nodes() -> Array: return Core.side_nodes(definition())
static func metadata(civ: Dictionary) -> Dictionary: return Core.metadata(civ,definition())
static func known(civ: Dictionary) -> Array: return Core.known(civ,definition())
static func next_node(civ: Dictionary, path: String) -> String: return Core.next_node(civ,path,definition())
static func missing(civ: Dictionary, id: String) -> Array: return Core.missing(civ,id,definition())
static func policy_unlocked(civ: Dictionary, path: String) -> bool: return Core.policy_unlocked(civ,path,definition())
static func validate(civ: Dictionary) -> bool: return Core.validate(civ,definition())
static func graph_valid() -> bool: return Core.graph_valid(definition())
static func stage(civ: Dictionary, path: String) -> int: return Core.stage(civ,path,definition())

static func study_bonus(race: Dictionary, path: String) -> int:
	if path == "irrigation" and race.get("intelligence_level","") == "Scholastic": return 2
	if path == "pastoralism" and (race.get("societal_behavior","") == "Tribal" or race.get("locomotion","") == "Quadrupedal Gait"): return 2
	if path == "foraging" and ("forest" in race.get("favored_biomes",[]) or race.get("carapace_or_skin","") == "Photosynthetic Epidermis"): return 2
	return 0
static func preferences(race: Dictionary) -> Array:
	if study_bonus(race,"foraging") > 0: return ["foraging","cultivation","irrigation","pastoralism"]
	if study_bonus(race,"pastoralism") > 0: return ["pastoralism","cultivation","irrigation","foraging"]
	if study_bonus(race,"irrigation") > 0: return ["irrigation","cultivation","foraging","pastoralism"]
	return ["cultivation","irrigation","pastoralism","foraging"]
static func racial_fit(race: Dictionary) -> String:
	var text = "Cultivation growth stays shared; one Agriculture policy is active."
	for path in ["irrigation","pastoralism","foraging"]:
		if study_bonus(race,path) > 0: text += " " + PATHS[path] + ": +2 base study" + (" and +0.02 positive growth multiplier." if path != "irrigation" else ".")
	return text
static func freshwater(civ: Dictionary, cell: Dictionary, cells: Array) -> bool:
	return Core.inhabited(civ,cell) and Core.near_water(cell,cells,true)
static func fertility_bonus(civ: Dictionary, cell: Dictionary, cells: Array) -> float:
	return 0.03 * stage(civ,"irrigation") if civ.get("agriculture_policy","cultivation") == "irrigation" and freshwater(civ,cell,cells) else 0.0
static func resilience(civ: Dictionary, cell: Dictionary, cells: Array) -> float:
	return 0.01 * stage(civ,"irrigation") if cell.terrain in ["desert","tundra"] and fertility_bonus(civ,cell,cells) > 0 else 0.0
static func growth_multiplier(civ: Dictionary, race: Dictionary, terrain: String) -> float:
	var policy = civ.get("agriculture_policy","cultivation")
	if not policy in ["pastoralism","foraging"] or stage(civ,policy) == 0: return 1.0
	var favorable = ["plains","hills"] if policy == "pastoralism" else ["forest","swamp"]
	var poor = ["forest","swamp","mountains"] if policy == "pastoralism" else ["desert","volcanic"]
	if terrain in poor: return 0.98
	if not terrain in favorable: return 1.0
	return 1.0 + 0.02*stage(civ,policy) + (0.02 if study_bonus(race,policy) > 0 else 0.0)
