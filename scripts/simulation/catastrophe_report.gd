extends RefCounted
const AvatarRules = preload("res://scripts/simulation/avatar_rules.gd")
const MiracleRules = preload("res://scripts/simulation/miracle_rules.gd")
const NAMES = {"meteor": "Meteor", "supervolcano": "Supervolcano", "deluge": "Deluge", "wildfire": "Wildfire"}
static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and floor(float(value)) == float(value) and value >= minimum and value <= maximum

static func _text(value: Variant, maximum: int = 100) -> bool:
	return value is String and not value.is_empty() and value.length() <= maximum and not "\n" in value and not "\r" in value

static func is_valid(data: Variant) -> bool:
	if not data is Dictionary or not data.get("disaster_type") in NAMES: return false
	if not _integer(data.get("epicenter_index"), 0, 1151) or data.get("cost") != 10: return false
	if not _integer(data.get("age"), 1, 3) or not _integer(data.get("round"), 1, 2147483647) or not _integer(data.get("year"), 0, 2147483647): return false
	if not _integer(data.get("cell_changes_count"), 0, 1152) or not _integer(data.get("population_lost"), 0, 2473901161344): return false
	if data.has("deity_id") and not _text(data["deity_id"]): return false
	for key in ["affected_indices", "city_changes", "removed_armies", "extinguished_civs", "relocations"]:
		if not data.get(key) is Array or data[key].size() > 1152: return false
	var indices: Dictionary = {}
	for index in data["affected_indices"]:
		if not _integer(index, 0, 1151) or indices.has(int(index)): return false
		indices[int(index)] = true
	var lost = 0
	var seen: Dictionary = {}
	for city in data["city_changes"]:
		if not city is Dictionary or not _text(city.get("id")) or seen.has(city["id"]) or not _text(city.get("name"), 64) or not _text(city.get("civ_id")): return false
		seen[city["id"]] = true
		if not _integer(city.get("cell_index"), 0, 1151) or not indices.has(int(city["cell_index"])): return false
		for key in ["population_before", "population_after"]:
			if not _integer(city.get(key), 0, 2147483647): return false
		if city["population_after"] > city["population_before"]: return false
		lost += int(city["population_before"]) - int(city["population_after"])
		for key in ["was_ruined", "is_ruined"]:
			if not city.get(key) is bool: return false
		for key in ["walls_before", "walls_after"]:
			if not _integer(city.get(key), 0, 100): return false
	if lost != data["population_lost"]: return false
	for army in data["removed_armies"]:
		if not army is Dictionary or not _text(army.get("id")) or not _text(army.get("name"), 80) or not _text(army.get("civ_id")) or not _integer(army.get("cell_index"), 0, 1151): return false
	for civ in data["extinguished_civs"]:
		if not civ is Dictionary or not _text(civ.get("id")) or not _text(civ.get("name"), 64): return false
	for move in data["relocations"]:
		if not move is Dictionary or not _text(move.get("civ_id")) or not _text(move.get("city_id")) or not _text(move.get("city_name"), 64): return false
	if not AvatarRules.valid_casualties(data.get("fallen_avatars", [])): return false
	if not MiracleRules.valid_removed(data.get("removed_miracles", [])): return false
	return true

static func describe(data: Dictionary) -> String:
	if not is_valid(data): return "This report is unavailable."
	var forces = "%d %s" % [data["removed_armies"].size(), "army" if data["removed_armies"].size() == 1 else "armies"]
	var text = "%s · Cell #%d · 10 Power\nAge %d · Round %d · Year %d\n\n%d affected cells · %d cell changes\n%d people lost · %s lost\n\n" % [NAMES[data["disaster_type"]], data["epicenter_index"], data["age"], data["round"], data["year"], data["affected_indices"].size(), data["cell_changes_count"], data["population_lost"], forces]
	for city in data["city_changes"]:
		text += "%s (#%d): %d → %d people\n%s · Walls %d → %d\n\n" % [city["name"], city["cell_index"], city["population_before"], city["population_after"], "Ruined" if city["is_ruined"] else "Active fringe settlement", city["walls_before"], city["walls_after"]]
	for move in data["relocations"]: text += "Capital relocates to %s.\n" % move["city_name"]
	for civ in data["extinguished_civs"]: text += "%s becomes extinct; no active city survived outside the blast.\n" % civ["name"]
	for army in data["removed_armies"]: text += "%s lost at #%d.\n" % [army["name"], army["cell_index"]]
	for av in data.get("fallen_avatars", []): text += "%s falls at #%d.\n" % [av["name"], av["cell_index"]]
	for miracle in data.get("removed_miracles", []): text += "%s ends at #%d.\n" % [miracle["name"], miracle["cell_index"]]
	return text
