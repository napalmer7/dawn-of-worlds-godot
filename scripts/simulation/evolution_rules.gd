extends RefCounted
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const PRESETS = {
	"verdant": {"name": "Verdant Adaptation", "military": 1, "rate": 0.2, "trait": "Canopy Camouflage", "skin": "Barked Chlorophyll Skin"},
	"desert": {"name": "Desert Adaptation", "military": 1, "rate": 0.1, "trait": "Water-Wise", "skin": "Sun-Hardened Leathery Hide"},
	"magma": {"name": "Magma and Ash Adaptation", "military": 2, "rate": -0.1, "trait": "Obsidian Bones", "skin": "Basalt Plated Carapace"},
	"frost": {"name": "Frost Adaptation", "military": 1, "rate": 0.1, "trait": "Frost Resistance", "skin": "Dense Insulating Fur"},
	"delver": {"name": "Deep Delver Adaptation", "military": 1, "rate": 0.0, "trait": "Stonebound", "skin": "Weathered Leathery Hide"},
	"tidal": {"name": "Tidal Adaptation", "military": 0, "rate": 0.3, "trait": "Amphibious Grace", "skin": "Slime-Coated Amphibious Skin"}
}
const PROFILE_KEYS = ["name", "demonym", "military_bonus", "procreation_rate", "carapace_or_skin", "traits"]

static func snapshot(race: Dictionary) -> Dictionary:
	var result = {}
	for key in PROFILE_KEYS: result[key] = race.get(key, 1.0) if key == "procreation_rate" else race[key]
	return result.duplicate(true)

static func valid_profile(profile: Variant) -> bool:
	if not profile is Dictionary: return false
	for key in ["name", "demonym", "carapace_or_skin"]:
		if not Common.text_valid(profile.get(key), 48): return false
	if not Common.integer(profile.get("military_bonus"), -100, 100): return false
	var rate = profile.get("procreation_rate")
	if not (rate is float or rate is int) or not is_finite(float(rate)) or rate < 0 or rate > 5: return false
	if not profile.get("traits") is Array or profile["traits"].size() > 8: return false
	for trait_text in profile["traits"]:
		if not Common.text_valid(trait_text, 32): return false
	return true

static func adapted(before: Dictionary, preset: String, title: String, demonym: String) -> Dictionary:
	if not preset in PRESETS or not valid_profile(before): return {}
	if not Common.text_valid(title.strip_edges(), 48) or not Common.text_valid(demonym.strip_edges(), 48): return {}
	var option: Dictionary = PRESETS[preset]
	var after = before.duplicate(true)
	after["name"] = title.strip_edges()
	after["demonym"] = demonym.strip_edges()
	after["military_bonus"] = mini(100, int(before["military_bonus"]) + int(option["military"]))
	after["procreation_rate"] = snappedf(clampf(float(before["procreation_rate"]) + float(option["rate"]), 0.4, 5.0), 0.000001)
	if not option["trait"] in after["traits"]:
		if after["traits"].size() >= 8: return {}
		after["traits"].append(option["trait"])
	after["carapace_or_skin"] = option["skin"]
	if after["military_bonus"] <= before["military_bonus"] and after["procreation_rate"] <= before["procreation_rate"]: return {}
	return after

static func profiles_equal(first: Dictionary, second: Dictionary) -> bool:
	for key in PROFILE_KEYS:
		if key == "procreation_rate":
			if absf(float(first[key]) - float(second[key])) > 0.0000001: return false
		elif first[key] != second[key]: return false
	return true

static func validate(race: Dictionary) -> bool:
	var history = race.get("evolutions", [])
	if not history is Array or history.size() > PRESETS.size(): return false
	var used = {}
	var round_number = 0
	var previous = {}
	for entry in history:
		if not entry is Dictionary or not entry.get("preset") in PRESETS or used.has(entry["preset"]): return false
		if not Common.integer(entry.get("round"), 1, Common.MAX_ROUND) or entry["round"] <= round_number: return false
		if not Common.integer(entry.get("age"), 2, 3) or not Common.integer(entry.get("cost"), 6, 8): return false
		if entry["cost"] != 8: return false
		if not entry.get("deity_id") is String or entry["deity_id"] != race["creator_deity_id"]: return false
		if not valid_profile(entry.get("before")) or not valid_profile(entry.get("after")): return false
		if not previous.is_empty() and not profiles_equal(previous, entry["before"]): return false
		var expected = adapted(entry["before"], entry["preset"], entry["after"]["name"], entry["after"]["demonym"])
		if expected.is_empty() or not profiles_equal(expected, entry["after"]): return false
		used[entry["preset"]] = true
		round_number = int(entry["round"])
		previous = entry["after"]
	return history.is_empty() or profiles_equal(previous, snapshot(race))
