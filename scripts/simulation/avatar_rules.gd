extends RefCounted
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const FORMS = {"demigod": "Demigod", "archon": "Celestial Archon", "wyrm": "High Wyrm"}

static func validate(records: Variant, cells: Array, armies: Array, civs: Dictionary, patrons: Array) -> bool:
	if not records is Array or records.size() > 10000: return false
	var ids = {}
	var living = {}
	var hosts = {}
	for av in records:
		if not av is Dictionary: return false
		if not Common.text_valid(av.get("id"), 100) or ids.has(av["id"]): return false
		if not Common.text_valid(av.get("name"), 64) or not Common.text_valid(av.get("title"), 100, true): return false
		if not av.get("form") in FORMS or not av.get("deity_id") in patrons or not av.get("is_alive") is bool: return false
		if not Common.integer(av.get("cell_index"), 0, cells.size() - 1): return false
		if not Common.integer(av.get("created_round"), 1, Common.MAX_ROUND) or not Common.integer(av.get("last_command_round"), 0, Common.MAX_ROUND): return false
		if av["last_command_round"] != 0 and av["last_command_round"] < av["created_round"]: return false
		if not av.get("army_id") is String: return false
		if av["is_alive"]:
			if living.has(av["deity_id"]): return false
			living[av["deity_id"]] = true
		elif not av["army_id"].is_empty(): return false
		if not av["army_id"].is_empty():
			var host = Common.find(armies, av["army_id"])
			if host.is_empty() or hosts.has(host["id"]) or host["cell_index"] != av["cell_index"]: return false
			if civs.get(host["civ_id"], {}).get("creator_deity_id", "") != av["deity_id"] or av["last_command_round"] == 0: return false
			hosts[host["id"]] = true
		ids[av["id"]] = true
	return true

static func summary(av: Dictionary) -> Dictionary:
	return {"id": av["id"], "name": av["name"], "cell_index": int(av["cell_index"])}

static func valid_casualties(records: Variant) -> bool:
	if not records is Array or records.size() > 10000: return false
	var ids = {}
	for av in records:
		if not av is Dictionary or not Common.text_valid(av.get("id"), 100) or ids.has(av["id"]): return false
		if not Common.text_valid(av.get("name"), 64) or not Common.integer(av.get("cell_index"), 0, 1151): return false
		ids[av["id"]] = true
	return true
