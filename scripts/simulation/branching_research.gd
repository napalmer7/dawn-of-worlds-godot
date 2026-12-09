extends RefCounted
## Shared optional metadata for the Agriculture and Naval graphs.
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const THRESHOLDS = {2:100,3:160,4:240,5:340}
static func side_nodes(d: Dictionary) -> Array:
	var result = []
	for path in d.lanes:
		if path != d.primary: result.append_array(d.lanes[path])
	return result
static func metadata(civ: Dictionary, d: Dictionary) -> Dictionary:
	var prefix = d.branch + "_"
	var points = {}
	for id in side_nodes(d): points[id] = int(civ.get(prefix+"study_progress",{}).get(id,0))
	return {prefix+"discoveries":civ.get(prefix+"discoveries",[]).duplicate(),prefix+"study_path":civ.get(prefix+"study_path",d.primary),prefix+"study_progress":points,prefix+"policy":civ.get(prefix+"policy",d.primary)}
static func known(civ: Dictionary, d: Dictionary) -> Array:
	var result = [d.root]
	for depth in range(2,int(civ.tech_tiers[d.branch])+1): result.append(d.lanes[d.primary][depth-2])
	result.append_array(civ.get(d.branch+"_discoveries",[]))
	return result
static func next_node(civ: Dictionary, path: String, d: Dictionary) -> String:
	if not d.paths.has(path): return ""
	var learned = known(civ,d)
	for id in d.lanes[path]:
		if not id in learned: return id
	return ""
static func missing(civ: Dictionary, id: String, d: Dictionary) -> Array:
	if not d.nodes.has(id): return ["Unknown discovery"]
	var result = []
	var learned = known(civ,d)
	for parent in d.nodes[id].requires:
		if not parent in learned: result.append(d.nodes[parent].name)
	for branch in d.nodes[id].cross:
		if int(civ.tech_tiers[branch]) < int(d.nodes[id].cross[branch]): result.append(("Knowledge" if branch == "philosophy" else str(branch).capitalize())+" tier "+str(d.nodes[id].cross[branch]))
	return result
static func policy_unlocked(civ: Dictionary, path: String, d: Dictionary) -> bool:
	return path == d.primary or (d.lanes.has(path) and d.lanes[path][0] in known(civ,d))
static func validate(civ: Dictionary, d: Dictionary) -> bool:
	var prefix = d.branch + "_"
	var fields = ["discoveries","study_path","study_progress","policy"]
	var present = 0
	for field in fields:
		if civ.has(prefix+field): present += 1
	if present != 0 and present != fields.size(): return false
	var discoveries = civ.get(prefix+"discoveries",[])
	if not discoveries is Array or discoveries.size() > side_nodes(d).size(): return false
	var seen = {}
	for id in discoveries:
		if not id is String or not id in side_nodes(d) or seen.has(id) or not missing(civ,id,d).is_empty(): return false
		seen[id] = true
	var path = civ.get(prefix+"study_path",d.primary)
	var policy = civ.get(prefix+"policy",d.primary)
	if not path is String or not d.paths.has(path) or not policy is String or not policy_unlocked(civ,policy,d): return false
	var progress = civ.get(prefix+"study_progress",{})
	if not progress is Dictionary: return false
	if present > 0 and progress.size() != side_nodes(d).size(): return false
	for id in side_nodes(d):
		if present > 0 and not progress.has(id): return false
		if not Common.integer(progress.get(id,0),0,0 if id in discoveries else THRESHOLDS[d.nodes[id].depth]-1): return false
	return true
static func graph_valid(d: Dictionary) -> bool:
	var visited = {d.root:true}
	for path in d.lanes:
		for id in d.lanes[path]:
			if not d.nodes.has(id) or d.nodes[id].path != path: return false
			for parent in d.nodes[id].requires:
				if not visited.has(parent): return false
			visited[id] = true
	return visited.size() == d.nodes.size()
static func stage(civ: Dictionary, path: String, d: Dictionary) -> int:
	var result = 0
	var learned = known(civ,d)
	for id in d.lanes[path]:
		if id in learned: result += 1
	return result
static func water(cell: Dictionary) -> bool:
	return cell.get("terrain","") in ["shallow_water","ocean","deep_ocean"]
static func inhabited(civ: Dictionary, cell: Dictionary) -> bool:
	return not cell.get("city_id","").is_empty() and cell.get("civ_id","") == civ.get("id","") and int(cell.get("population",0)) > 0
static func near_water(cell: Dictionary, cells: Array, shallow_only: bool = false) -> bool:
	var index = int(cell.get("index",-1))
	if index < 0 or index >= cells.size(): return false
	var row = int(index/48)
	var col = index%48
	for dy in [-1,0,1]:
		if row+dy < 0 or row+dy >= 24: continue
		for dx in [-1,0,1]:
			if dx == 0 and dy == 0: continue
			var other = cells[(row+dy)*48+posmod(col+dx,48)]
			if (other.terrain == "shallow_water" if shallow_only else water(other)): return true
	return false
