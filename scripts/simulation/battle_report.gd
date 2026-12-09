extends RefCounted
const AvatarRules = preload("res://scripts/simulation/avatar_rules.gd")
const MiracleRules = preload("res://scripts/simulation/miracle_rules.gd")
## Validate persisted reports before presentation; legacy plain history is unchanged.
static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and value >= minimum and value <= maximum

static func is_valid(data: Variant) -> bool:
	if not data is Dictionary: return false
	for side in ["attacker", "defender"]:
		if not _integer(data.get(side+"_naval",0),0,3) or not _integer(data.get(side+"_naval_fit",0),0,1): return false
		if not MiracleRules.text_valid(data.get(side+"_naval_reason",""),160,true): return false
		if not _integer(data.get(side + "_arcane", 0), 0, 3) or not _integer(data.get(side + "_arcane_fit", 0), 0, 1): return false
		if not MiracleRules.text_valid(data.get(side + "_arcane_reason", ""), 160, true): return false
		if not _integer(data.get(side + "_tactics", 0), -3, 3) or not _integer(data.get(side + "_fit", 0), -1, 1): return false
		if not MiracleRules.text_valid(data.get(side + "_tactics_reason", ""), 160, true): return false
		if not data.get(side + "_name") is String or data[side + "_name"].length() > 80: return false
		if not data.get(side + "_civ_id") is String: return false
		if not _integer(data.get(side + "_roll"), 2, 12): return false
		if not _integer(data.get(side + "_tech"), 0, 10) or not _integer(data.get(side + "_racial"), -100, 100): return false
		if not _integer(data.get(side + "_orders", 0), 0, 4): return false
		if not _integer(data.get(side + "_miracles", 0), 0, 2): return false
		if not _integer(data.get(side + "_avatars", 0), 0, 2): return false
		if not _integer(data.get(side + "_fatigue"), 0, 2147483647) or not _integer(data.get(side + "_total"), -2147484000, 2147484000): return false
		if not data.get(side + "_destroyed") is bool: return false
	for key in ["population_before", "population_after"]:
		if not _integer(data.get(key), 0, 2147483647): return false
	if not _integer(data.get("location_index"), 0, 1151) or not _integer(data.get("margin"), -4294968000, 4294968000): return false
	if not _integer(data.get("defender_walls"), 0, 3) or not _integer(data.get("defender_terrain"), 0, 1) or not _integer(data.get("wall_damage"), 0, 100): return false
	if not data.get("city_ruined") is bool or not data.get("extinguished") is bool or not data.get("relocated_to") is String: return false
	if not data.get("outcome") in ["DECISIVE_VICTORY", "MARGINAL_VICTORY", "STALEMATE", "DEFENDER_HOLDS"]: return false
	if not AvatarRules.valid_casualties(data.get("fallen_avatars", [])): return false
	if not MiracleRules.valid_removed(data.get("removed_miracles", [])): return false
	return true
