extends Node
const Rules = preload("res://scripts/simulation/evolution_rules.gd")
const Common = preload("res://scripts/simulation/miracle_rules.gd")
@onready var registry = get_parent().get_node("CivilizationRegistry")
@onready var grid = get_parent().get_node("WorldGrid")
var busy = false
var last_error = ""

func recipients(id: String) -> Array:
	var result = []
	for city in registry.cities:
		var civ = Common.find(registry.civilizations, city["civ_id"])
		if civ.get("race_id", "") == id and not civ.get("is_extinct", false) and not city["is_ruined"] and city["population"] > 0: result.append(city)
	return result

func _form_error(id: String, preset: String, title: String, demonym: String, actor: String) -> String:
	var race = Common.find(registry.races, id)
	if race.is_empty() or race["creator_deity_id"] != actor: return "Choose a race you created."
	if recipients(id).is_empty(): return "This people needs an inhabited, unruined settlement in a living realm."
	if not preset in Rules.PRESETS: return "Choose one adaptation."
	if not Common.text_valid(title.strip_edges(), 48) or not Common.text_valid(demonym.strip_edges(), 48): return "Use single-line race names and demonyms of 1–48 characters."
	for entry in race.get("evolutions", []):
		if entry["preset"] == preset: return "This race has already learned that adaptation."
		if entry["round"] >= GameManager.current_round: return "This race has already advanced this round."
	if Rules.adapted(Rules.snapshot(race), preset, title, demonym).is_empty(): return "This adaptation needs room for its trait and an uncapped military or growth benefit."
	return ""

func _signature(id: String, preset: String, title: String, demonym: String, actor: String) -> String:
	return (var_to_str([id, preset, title.strip_edges(), demonym.strip_edges(), actor, GameManager.current_age, GameManager.current_round, GameManager.current_year]) + var_to_str(grid.cells) + var_to_str(registry.capture_entities())).sha256_text()

func preview(id: String, preset: String, title: String, demonym: String, actor: String = "player_deity") -> Dictionary:
	if not _form_error(id, preset, title, demonym, actor).is_empty(): return {}
	var race = Common.find(registry.races, id)
	var before = Rules.snapshot(race)
	var after = Rules.adapted(before, preset, title, demonym)
	var affected = []
	var realms = {}
	var population = 0
	var proposed = race.duplicate(true)
	proposed.merge(after, true)
	var geo = get_parent().get_node("Geopolitics")
	for city in recipients(id):
		var civ = Common.find(registry.civilizations, city["civ_id"])
		var cell: Dictionary = grid.cells[int(city["cell_index"])]
		affected.append({"name": city["name"], "cell_index": city["cell_index"], "growth_before": geo.growth_rate(cell, race, civ), "growth_after": geo.growth_rate(cell, proposed, civ)})
		realms[civ["id"]] = true
		population += int(city["population"])
	return {"signature": _signature(id, preset, title, demonym, actor), "before": before, "after": after, "military_before": before["military_bonus"], "military_after": after["military_bonus"], "rate_before": before["procreation_rate"], "rate_after": after["procreation_rate"], "cities": affected, "realm_count": realms.size(), "population": population, "cost": RulesEngine.get_power_cost("advance_race", GameManager.current_age)}

func advancement_error(id: String, preset: String, title: String, demonym: String, actor: String = "player_deity") -> String:
	if busy: return "A race advancement is already in progress."
	if not GameManager.is_deity_turn(actor): return "Wait for the acting founder's turn."
	if GameManager.current_age < 2: return "Race advancement begins in Age 2."
	var reason = _form_error(id, preset, title, demonym, actor)
	if not reason.is_empty(): return reason
	if GameManager.get_deity_by_id(actor)["power"] < RulesEngine.get_power_cost("advance_race", GameManager.current_age): return "Not enough power to advance this race."
	return ""

func advance(id: String, preset: String, title: String, demonym: String, actor: String = "player_deity", expected_signature: String = "") -> bool:
	last_error = advancement_error(id, preset, title, demonym, actor)
	if not last_error.is_empty(): return false
	var plan = preview(id, preset, title, demonym, actor)
	if not expected_signature.is_empty() and expected_signature != plan["signature"]:
		last_error = "The race, form or world changed. Review the adaptation again."
		return false
	busy = true
	if not GameManager.spend_power(actor, "advance_race"):
		busy = false
		return false
	var race = Common.find(registry.races, id)
	if not race.has("evolutions"): race["evolutions"] = []
	var entry = {"preset": preset, "age": GameManager.current_age, "round": GameManager.current_round, "deity_id": actor, "cost": plan["cost"], "before": plan["before"].duplicate(true), "after": plan["after"].duplicate(true)}
	race.merge(plan["after"].duplicate(true), true)
	race["evolutions"].append(entry)
	EventBus.chronicle_entry_logged.emit({"text": "%s advanced %s into %s: %s. Racial military %+d → %+d; procreation %.2f → %.2f. %d inhabited settlements share the change; populations remain intact." % [GameManager.get_deity_by_id(actor)["name"], plan["before"]["name"], race["name"], Rules.PRESETS[preset]["name"], plan["military_before"], plan["military_after"], plan["rate_before"], plan["rate_after"], plan["cities"].size()], "category": "civilization", "action": "advance_race", "deity_id": actor, "race_id": id, "cost": plan["cost"], "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year})
	registry.entities_changed.emit()
	grid.queue_redraw()
	busy = false
	return true
