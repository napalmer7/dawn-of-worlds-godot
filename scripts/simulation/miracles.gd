extends Node
## Paid weaving and completion-based expiry. All effects are queried from records.
const Rules = preload("res://scripts/simulation/miracle_rules.gd")
@onready var registry = get_parent().get_node("CivilizationRegistry")
@onready var grid = get_parent().get_node("WorldGrid")
var busy = false
var last_error = ""

func effects(index: int) -> Dictionary:
	return Rules.effects(registry.miracles, grid.cells, registry.civilizations, registry.cities, index, GameManager.current_round)

func _record(index: int, effect: String, title: String, duration: int, description: String, actor: String) -> Dictionary:
	var cell: Dictionary = grid.cells[index]
	return {"id": "", "name": title.strip_edges(), "description": description.strip_edges(), "effect": effect, "cell_index": index, "creator_deity_id": actor, "city_id": "" if effect == "blessing_of_abundance" else cell["city_id"], "civ_id": "" if effect == "blessing_of_abundance" else cell.get("civ_id", ""), "created_round": GameManager.current_round, "duration_rounds": duration, "expires_after_round": GameManager.current_round + duration - 1}

func _base_income(city: Dictionary) -> int:
	var civ = Rules.find(registry.civilizations, city["civ_id"])
	var tech = get_parent().get_node("TechTree").get_effects(civ["tech_tiers"])
	var orders = get_parent().get_node("Orders").effects(civ["id"], city["id"])
	return int(tech["wealth_per_city"]) + int(orders["wealth_income"])

func _form_error(index: int, effect: String, title: String, duration: Variant, description: String) -> String:
	if index < 0 or index >= grid.cells.size() or not effect in Rules.TYPES: return "Choose one valid atlas target and miracle effect."
	if not Rules.text_valid(title.strip_edges(), 80) or not Rules.text_valid(description, 240, true): return "Use a title of 1–80 characters and a single-line description of up to 240."
	if not Rules.integer(duration, 1, 3) or GameManager.current_round + int(duration) - 1 > Rules.MAX_ROUND: return "Choose a duration of 1–3 completed rounds."
	var record = _record(index, effect, title, int(duration), description, "player_deity")
	if not Rules.valid_location(record, grid.cells, registry.civilizations, registry.cities): return "This effect needs dry land; leyline and sanctuary also need an inhabited, unruined city."
	for active in registry.miracles:
		if int(active["cell_index"]) == index: return "This cell already has an active miracle. Wait for it to end."
	var cell: Dictionary = grid.cells[index]
	if effect == "blessing_of_abundance":
		var civ = Rules.find(registry.civilizations, cell.get("civ_id", ""))
		var fertility = get_parent().get_node("Geopolitics").effective_fertility(cell, civ)
		if fertility >= 1.0 or is_equal_approx(fertility, 1.0): return "Effective fertility is already at its limit."
	elif effect == "leyline_conflux":
		var city = Rules.find(registry.cities, cell["city_id"])
		if 2147483647 - int(city.get("wealth", 0)) <= _base_income(city): return "Existing income already fills this city's remaining wealth capacity."
	return ""

func _signature(index: int, effect: String, title: String, duration: int, description: String, actor: String) -> String:
	var form = [index, effect, title.strip_edges(), duration, description.strip_edges(), actor, GameManager.current_age, GameManager.current_round, GameManager.current_year]
	return (var_to_str(form) + var_to_str(grid.cells) + var_to_str(registry.capture_entities())).sha256_text()

func preview(index: int, effect: String, title: String, duration: Variant, description: String = "", actor: String = "player_deity") -> Dictionary:
	if not _form_error(index, effect, title, duration, description).is_empty() or GameManager.get_deity_by_id(actor).is_empty(): return {}
	var record = _record(index, effect, title, int(duration), description, actor)
	var cell: Dictionary = grid.cells[index]
	var civ = Rules.find(registry.civilizations, cell.get("civ_id", ""))
	var fertility = get_parent().get_node("Geopolitics").effective_fertility(cell, civ)
	var result = {"signature": _signature(index, effect, title, int(duration), description, actor), "name": record["name"], "effect": effect, "target_index": index, "duration_rounds": int(duration), "expires_after_round": record["expires_after_round"], "cost": 5, "fertility_before": fertility, "fertility_after": 1.0 if effect == "blessing_of_abundance" else fertility, "income_before": 0, "income_after": 0, "defense_before": 0, "defense_after": 2 if effect == "holy_sanctuary" else 0}
	if effect == "leyline_conflux":
		var city = Rules.find(registry.cities, cell["city_id"])
		var capacity = 2147483647 - int(city.get("wealth", 0))
		result["income_before"] = mini(capacity, _base_income(city))
		result["income_after"] = mini(capacity, _base_income(city) + 10)
	return result

func weaving_error(index: int, effect: String, title: String, duration: Variant, description: String = "", actor: String = "player_deity") -> String:
	if busy: return "A miracle action is already in progress."
	if not GameManager.is_deity_turn(actor): return "Wait for the acting deity's turn."
	var reason = _form_error(index, effect, title, duration, description)
	if not reason.is_empty(): return reason
	if GameManager.get_deity_by_id(actor)["power"] < 5: return "Weaving a miracle requires 5 power."
	return ""

func weave_miracle(index: int, effect: String, title: String, duration: Variant, description: String = "", actor: String = "player_deity", expected_signature: String = "") -> Dictionary:
	last_error = weaving_error(index, effect, title, duration, description, actor)
	if not last_error.is_empty(): return {}
	if not expected_signature.is_empty() and expected_signature != _signature(index, effect, title, int(duration), description, actor):
		last_error = "The form or world changed. Review the miracle again."
		return {}
	busy = true
	if not GameManager.spend_power(actor, "custom_miracle"):
		last_error = "The turn or available power changed."
		busy = false
		return {}
	var record = _commit_record(index, effect, title, int(duration), description, actor, 5)
	busy = false
	last_error = ""
	return record

func _commit_record(index: int, effect: String, title: String, duration: int, description: String, actor: String, cost: int) -> Dictionary:
	var record = _record(index, effect, title, duration, description, actor)
	record["id"] = "miracle_%d_%d" % [Time.get_ticks_usec(), randi()]
	registry.miracles.append(record)
	EventBus.chronicle_entry_logged.emit({"text": "%s wove %s (%s) at #%d for %d completed rounds, ending after round %d." % [GameManager.get_deity_by_id(actor)["name"], record["name"], Rules.TYPES[effect]["name"], index, int(duration), record["expires_after_round"]], "category": "miracle", "action": "custom_miracle", "cost": cost, "deity_id": actor, "miracle_id": record["id"], "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year})
	EventBus.miracle_woven.emit(index, effect, int(duration))
	registry.entities_changed.emit()
	grid.queue_redraw()
	return record

func expire_round(round_number: int, age: int, year: int) -> bool:
	if busy or not GameManager.is_game_active or round_number <= registry.last_miracle_round: return false
	if round_number != GameManager.current_round or age != GameManager.current_age or year != GameManager.current_year or GameManager.active_deity_index < GameManager.turn_order.size(): return false
	if registry.last_military_round < round_number or registry.last_simulated_round < round_number: return false
	busy = true
	registry.last_miracle_round = round_number
	var removed: Array = []
	for record in registry.miracles.duplicate():
		if int(record["expires_after_round"]) <= round_number:
			removed.append(record)
			registry.miracles.erase(record)
	_publish_ended(removed, "expired")
	registry.entities_changed.emit()
	grid.queue_redraw()
	busy = false
	return true

func cancel_invalid(reason: String = "target changed") -> Array:
	var removed: Array = registry.prune_miracles()
	_publish_ended(removed, reason)
	if not removed.is_empty():
		registry.entities_changed.emit()
		grid.queue_redraw()
	return removed

func _publish_ended(records: Array, reason: String) -> void:
	for record in records:
		EventBus.chronicle_entry_logged.emit({"text": "%s ended at #%d (%s)." % [record["name"], record["cell_index"], reason], "category": "miracle", "action": "miracle_expired" if reason == "expired" else "miracle_cancelled", "cost": 0, "miracle_id": record["id"], "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year})
