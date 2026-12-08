extends RefCounted
## Shared role definitions and derived buffs; no copied bonuses or scene dependencies.
const MAX_WEALTH = 2147483647
const TYPES = {
	"knightly": {"name": "Knightly Chapter", "benefit": "+1 realm attack; +2 host-city defense", "wealth": 15, "command": "Rally Host", "effect": "Clear fatigue from one army of this realm."},
	"religious": {"name": "Holy Monastic Order", "benefit": "+1 realm defense", "wealth": 15, "command": "Consecrate Realm", "effect": "Alignment +1, up to +1."},
	"arcane": {"name": "Arcane College", "benefit": "+1 realm defense", "wealth": 15, "command": "Strengthen Wards", "effect": "Repair +1 base wall defense at the host, up to 3."},
	"druidic": {"name": "Druidic Circle", "benefit": "Host fertility ×1.3, capped at 1.0", "wealth": 15, "command": "Restore Grove", "effect": "Restore +0.1 base fertility at the host, up to 1.0."},
	"syndicate": {"name": "Shadow Syndicate", "benefit": "+5 host wealth per completed round", "wealth": 35, "command": "Trade Mission", "effect": "Gain up to 15 host wealth."}
}

static func find(records: Array, id: String) -> Dictionary:
	for item in records:
		if item["id"] == id: return item
	return {}

static func active(order: Dictionary, civilizations: Array, cities: Array) -> bool:
	var civ = find(civilizations, order.get("civ_id", ""))
	var host = find(cities, order.get("city_id", ""))
	return not civ.is_empty() and not civ.get("is_extinct", false) and not host.is_empty() and host["civ_id"] == civ["id"] and not host["is_ruined"] and host["population"] > 0

static func effects(orders: Array, civilizations: Array, cities: Array, civ_id: String, city_id: String = "") -> Dictionary:
	var result = {"attack": 0, "defense": 0, "city_defense": 0, "fertility_multiplier": 1.0, "wealth_income": 0}
	var civ = find(civilizations, civ_id)
	if civ.is_empty() or civ.get("is_extinct", false): return result
	for order in orders:
		if order["civ_id"] != civ_id: continue
		var host = find(cities, order["city_id"])
		if host.is_empty() or host["is_ruined"] or host["population"] <= 0: continue
		match order["type"]:
			"knightly":
				result["attack"] += 1
				if order["city_id"] == city_id: result["city_defense"] += 2
			"religious", "arcane": result["defense"] += 1
			"druidic":
				if order["city_id"] == city_id: result["fertility_multiplier"] = 1.3
			"syndicate":
				if order["city_id"] == city_id: result["wealth_income"] += 5
	return result

static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and value >= minimum and value <= maximum

static func valid_text(value: Variant, maximum: int, allow_empty: bool = false) -> bool:
	return value is String and (allow_empty or not value.strip_edges().is_empty()) and value.length() <= maximum and not "\n" in value and not "\r" in value and not "\t" in value

static func validate(orders: Variant, civs: Dictionary, cities: Dictionary, deity_ids: Array) -> bool:
	if not orders is Array or orders.size() > 5760: return false
	var ids: Dictionary = {}
	var titles: Dictionary = {}
	var roles: Dictionary = {}
	for order in orders:
		if not order is Dictionary or not valid_text(order.get("id"), 100) or not valid_text(order.get("name"), 80) or not valid_text(order.get("description"), 240, true): return false
		if ids.has(order["id"]) or titles.has(order["name"].strip_edges().to_lower()) or not order.get("type") in TYPES: return false
		if not order.get("civ_id") in civs or not order.get("city_id") in cities or not order.get("creator_deity_id") in deity_ids: return false
		if cities[order["city_id"]]["civ_id"] != order["civ_id"] or civs[order["civ_id"]]["creator_deity_id"] != order["creator_deity_id"]: return false
		if not _integer(order.get("founded_year"), 0, 2147483647) or not _integer(order.get("last_command_round"), 0, 2147483647): return false
		var role = order["civ_id"] + "|" + order["type"]
		if roles.has(role): return false
		ids[order["id"]] = true
		titles[order["name"].strip_edges().to_lower()] = true
		roles[role] = true
	return true
