extends RefCounted
const Core = preload("res://scripts/simulation/branching_research.gd")
const Common = Core.Common
const THRESHOLDS = Core.THRESHOLDS
const PATHS = {"navigation":"Navigation","trade":"Trade","warfare":"Naval Warfare","shipbuilding":"Shipbuilding"}
const LANES = {"navigation":["coastal_sailing","navigation","ocean_voyaging","celestial_navigation"],"trade":["fishing_boats","trade_galleys","merchant_fleets","maritime_networks"],"warfare":["boarding_tactics","war_galleys","heavy_warships","mithrilclads"],"shipbuilding":["boatbuilding","drydocks","reinforced_hulls","sky_skiffs"]}
const NODES = {
	"watercraft": {"name":"Watercraft","path":"","depth":1,"requires":[],"cross":{},"benefit":"Shared starting discovery for four paths."},
	"coastal_sailing": {"name":"Coastal Sailing","path":"navigation","depth":2,"requires":["watercraft"],"cross":{},"benefit":"Shared travel: 2 cells per round; ocean navigation."},
	"navigation": {"name":"Navigation","path":"navigation","depth":3,"requires":["coastal_sailing"],"cross":{},"benefit":"Shared travel: 3 cells per round; deep ocean navigation."},
	"ocean_voyaging": {"name":"Ocean Voyaging","path":"navigation","depth":4,"requires":["navigation"],"cross":{},"benefit":"Shared travel: 4 cells per round and existing +1 global attack."},
	"celestial_navigation": {"name":"Celestial Navigation","path":"navigation","depth":5,"requires":["ocean_voyaging"],"cross":{},"benefit":"Shared travel: any legal route in one round; existing +1 global attack. No new flying units."},
	"fishing_boats": {"name":"Fishing Boats","path":"trade","depth":2,"requires":["watercraft"],"cross":{},"benefit":"Unlock Trade policy: +2 wealth per inhabited coastal city each completed round."},
	"trade_galleys": {"name":"Trade Galleys","path":"trade","depth":3,"requires":["fishing_boats"],"cross":{"philosophy":2},"benefit":"Active Trade: +4 coastal city wealth per completed round."},
	"merchant_fleets": {"name":"Merchant Fleets","path":"trade","depth":4,"requires":["trade_galleys"],"cross":{"philosophy":3},"benefit":"Active Trade: +6 coastal city wealth per completed round."},
	"maritime_networks": {"name":"Maritime Networks","path":"trade","depth":5,"requires":["merchant_fleets"],"cross":{"philosophy":4,"naval":3},"benefit":"Active Trade: +8 coastal city wealth per completed round. No landlocked income."},
	"boarding_tactics": {"name":"Boarding Tactics","path":"warfare","depth":2,"requires":["watercraft"],"cross":{},"benefit":"Unlock Naval Warfare: +1 attack on water battlefields."},
	"war_galleys": {"name":"War Galleys","path":"warfare","depth":3,"requires":["boarding_tactics"],"cross":{"martial":2},"benefit":"Active Naval Warfare: +1 attack and +1 defense on water."},
	"heavy_warships": {"name":"Heavy Warships","path":"warfare","depth":4,"requires":["war_galleys"],"cross":{"martial":3},"benefit":"Active Naval Warfare: +2 attack/+1 defense on water; subtract 1 from both in shallow water (minimum 0)."},
	"mithrilclads": {"name":"Mithrilclads","path":"warfare","depth":5,"requires":["heavy_warships"],"cross":{"martial":5},"benefit":"Active Naval Warfare: +3 attack/+2 defense on water; subtract 1 from both in shallow water."},
	"boatbuilding": {"name":"Boatbuilding","path":"shipbuilding","depth":2,"requires":["watercraft"],"cross":{},"benefit":"Unlock Shipbuilding policy. Further hull discoveries improve water defense and movement."},
	"drydocks": {"name":"Drydocks","path":"shipbuilding","depth":3,"requires":["boatbuilding"],"cross":{"philosophy":2},"benefit":"Active Shipbuilding: +1 defense on water."},
	"reinforced_hulls": {"name":"Reinforced Hulls","path":"shipbuilding","depth":4,"requires":["drydocks"],"cross":{"martial":3},"benefit":"Active Shipbuilding: +2 water defense and +1 march step on routes containing water."},
	"sky_skiffs": {"name":"Sky-Skiffs","path":"shipbuilding","depth":5,"requires":["reinforced_hulls"],"cross":{"arcane":4,"naval":3},"benefit":"Active Shipbuilding: +3 water defense and +2 march steps on routes containing water. Enchanted hulls do not unlock flight or deeper water."},
}
static func definition() -> Dictionary:
	return {"branch":"naval","primary":"navigation","root":"watercraft","paths":PATHS,"lanes":LANES,"nodes":NODES}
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
	if path == "trade" and race.get("societal_behavior","") == "Mercantile": return 2
	if path == "warfare" and race.get("societal_behavior","") == "Militaristic": return 2
	if path == "shipbuilding" and race.get("carapace_or_skin","") == "Amphibious Skin": return 2
	return 0
static func preferences(race: Dictionary) -> Array:
	for path in ["trade","warfare","shipbuilding"]:
		if study_bonus(race,path) > 0: return [path,"navigation"] + (["warfare","shipbuilding"] if path == "trade" else (["trade","shipbuilding"] if path == "warfare" else ["trade","warfare"]))
	return ["navigation","trade","shipbuilding","warfare"]
static func racial_fit(race: Dictionary) -> String:
	var text = "Navigation remains shared; one Naval policy is active. Side policies do not add inland combat bonuses."
	for path in ["trade","warfare","shipbuilding"]:
		if study_bonus(race,path) > 0: text += " " + PATHS[path] + ": +2 base study."
	if race.get("carapace_or_skin","") == "Amphibious Skin": text += " Amphibious skin: +1 active Warfare/Shipbuilding water defense."
	return text
static func wealth_income(civ: Dictionary, cell: Dictionary, cells: Array) -> int:
	return 2*stage(civ,"trade") if civ.get("naval_policy","navigation") == "trade" and Core.inhabited(civ,cell) and Core.near_water(cell,cells) else 0
static func water_steps(civ: Dictionary) -> int:
	return maxi(0,stage(civ,"shipbuilding")-2) if civ.get("naval_policy","navigation") == "shipbuilding" else 0
static func combat(civ: Dictionary, race: Dictionary, cell: Dictionary, attacking: bool) -> Dictionary:
	var result = {"bonus":0,"fit":0,"reason":"Naval side policies apply on water battlefields only."}
	if not Core.water(cell): return result
	var policy = civ.get("naval_policy","navigation")
	if not policy in ["warfare","shipbuilding"]: return result
	var level = stage(civ,policy)
	if level == 0: return result
	if policy == "warfare":
		result.bonus = [0,1,1,2,3][level] if attacking else [0,0,1,1,2][level]
		if level >= 3 and cell.terrain == "shallow_water": result.bonus = maxi(0,int(result.bonus)-1)
		result.reason = "Naval Warfare on water; heavy hulls lose 1 attack/defense in shallows." if level >= 3 else "Naval Warfare on water."
	elif not attacking:
		result.bonus = level-1
		result.reason = "Shipbuilding hull defense on water."
	if not attacking and race.get("carapace_or_skin","") == "Amphibious Skin":
		result.fit = 1
		result.reason += " Amphibious defense +1."
	return result
