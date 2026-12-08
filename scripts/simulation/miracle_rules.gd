extends RefCounted
## Active effects are derived; expiry never restores an obsolete base value.
const TYPES = {
	"blessing_of_abundance": {"name": "Blessing of Abundance", "benefit": "Effective fertility becomes 1.0; base fertility stays unchanged."},
	"leyline_conflux": {"name": "Leyline Conflux", "benefit": "+10 city wealth per completed round, limited by the wealth cap."},
	"holy_sanctuary": {"name": "Holy Sanctuary", "benefit": "+2 local city defense, separate from technology, orders and walls."}
}
const WATER = ["deep_ocean", "ocean", "shallow_water"]
const MAX_ROUND = 2147483647

static func text_valid(value: Variant, maximum: int, empty: bool = false) -> bool:
	return value is String and (empty or not value.strip_edges().is_empty()) and value.length() <= maximum and not "\n" in value and not "\r" in value and not "\t" in value

static func integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and floor(float(value)) == float(value) and value >= minimum and value <= maximum

static func find(records: Variant, id: String) -> Dictionary:
	if records is Dictionary: return records.get(id, {})
	for record in records:
		if record["id"] == id: return record
	return {}

static func valid_location(record: Dictionary, cells: Array, civs: Variant, cities: Variant) -> bool:
	var index = int(record.get("cell_index", -1))
	if index < 0 or index >= cells.size() or not record.get("effect") in TYPES: return false
	var cell: Dictionary = cells[index]
	if cell["terrain"] in WATER or cell["elevation"] <= 0: return false
	var city: Dictionary = {}
	if not cell["city_id"].is_empty():
		city = find(cities, cell["city_id"])
		if city.is_empty() or city["is_ruined"] or city["population"] <= 0: return false
		var civ = find(civs, city["civ_id"])
		if civ.is_empty() or civ.get("is_extinct", false): return false
	if record["effect"] == "blessing_of_abundance": return record.get("city_id", "") == "" and record.get("civ_id", "") == ""
	return not city.is_empty() and record.get("city_id") == city["id"] and record.get("civ_id") == city["civ_id"] and int(city["cell_index"]) == index

static func effects(miracles: Array, cells: Array, civs: Variant, cities: Variant, index: int, round_number: int) -> Dictionary:
	var result = {"fertility_override": -1.0, "wealth_income": 0, "defense": 0}
	for record in miracles:
		if int(record["cell_index"]) != index or int(record["created_round"]) > round_number or int(record["expires_after_round"]) < round_number: continue
		if not valid_location(record, cells, civs, cities): continue
		match record["effect"]:
			"blessing_of_abundance": result["fertility_override"] = 1.0
			"leyline_conflux": result["wealth_income"] = 10
			"holy_sanctuary": result["defense"] = 2
	return result

static func validate(miracles: Variant, cells: Array, civs: Dictionary, cities: Dictionary, deity_ids: Array) -> bool:
	if not miracles is Array or miracles.size() > cells.size(): return false
	var ids: Dictionary = {}
	var occupied: Dictionary = {}
	for record in miracles:
		if not record is Dictionary or not text_valid(record.get("id"), 100) or not text_valid(record.get("name"), 80) or not text_valid(record.get("description"), 240, true): return false
		if ids.has(record["id"]) or not record.get("effect") in TYPES or not record.get("creator_deity_id") in deity_ids: return false
		if not integer(record.get("cell_index"), 0, cells.size() - 1) or occupied.has(int(record["cell_index"])): return false
		if not record.get("city_id") is String or not record.get("civ_id") is String: return false
		if not integer(record.get("created_round"), 1, MAX_ROUND) or not integer(record.get("duration_rounds"), 1, 3) or not integer(record.get("expires_after_round"), 1, MAX_ROUND): return false
		if record["expires_after_round"] != record["created_round"] + record["duration_rounds"] - 1: return false
		if not valid_location(record, cells, civs, cities): return false
		ids[record["id"]] = true
		occupied[int(record["cell_index"])] = true
	return true

static func summary(record: Dictionary) -> Dictionary:
	return {"id": record["id"], "name": record["name"], "effect": record["effect"], "cell_index": int(record["cell_index"])}

static func valid_removed(records: Variant) -> bool:
	if not records is Array or records.size() > 1152: return false
	var ids: Dictionary = {}
	for record in records:
		if not record is Dictionary or not text_valid(record.get("id"), 100) or not text_valid(record.get("name"), 80): return false
		if ids.has(record["id"]) or not record.get("effect") in TYPES or not integer(record.get("cell_index"), 0, 1151): return false
		ids[record["id"]] = true
	return true
