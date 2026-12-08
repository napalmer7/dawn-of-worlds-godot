extends RefCounted
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const THRESHOLDS = {2:100,3:160,4:240,5:340}
var NODES = {}
var PATHS = {}
var LANES = {}
var category: String
func _init(branch: String, data: Dictionary):
	category = branch
	PATHS[branch] = data.name
	LANES[branch] = []
	for index in range(5):
		var id = branch + "_" + str(index+1)
		var tier = data.tiers[index]
		var benefits = []
		if tier.has("pop_mod"): benefits.append("Population growth ×%.2f" % tier.pop_mod)
		if tier.has("range"): benefits.append("March: %s" % ("any legal route in one round" if index == 4 else str(tier.range) + " cells per round"))
		if branch == "naval": benefits.append("Deep ocean navigation" if index >= 2 else ("Ocean navigation" if index == 1 else "Land and shallow water"))
		if tier.has("atk"): benefits.append("+%d attack" % tier.atk)
		NODES[id] = {"name":tier.name,"path":"" if index == 0 else branch,"depth":index+1,"requires":[] if index == 0 else [branch+"_"+str(index)],"cross":{},"benefit":" · ".join(benefits)}
		if index > 0: LANES[branch].append(id)
func metadata(_civ: Dictionary) -> Dictionary:
	return {category+"_study_path":category,category+"_policy":category}
func known(civ: Dictionary) -> Array:
	var result = []
	for depth in range(1,int(civ.tech_tiers[category])+1): result.append(category+"_"+str(depth))
	return result
func next_node(civ: Dictionary, _path: String) -> String:
	var depth = int(civ.tech_tiers[category])+1
	return category+"_"+str(depth) if depth <= 5 else ""
func missing(civ: Dictionary, id: String) -> Array:
	var result = []
	for parent in NODES[id].requires:
		if not parent in known(civ): result.append(NODES[parent].name)
	return result
func racial_fit(race: Dictionary) -> String:
	return "Research affinity %.2f×" % race.get("tech_affinity",1.0)
