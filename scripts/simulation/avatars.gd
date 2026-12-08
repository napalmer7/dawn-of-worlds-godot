extends Node
const Rules = preload("res://scripts/simulation/avatar_rules.gd")
const Common = preload("res://scripts/simulation/miracle_rules.gd")
@onready var registry = get_parent().get_node("CivilizationRegistry")
@onready var grid = get_parent().get_node("WorldGrid")
@onready var miracles = get_parent().get_node("Miracles")
var busy = false
var last_error = ""

func _turn_error(actor: String) -> String:
	if busy: return "An avatar action is already in progress."
	if not GameManager.is_deity_turn(actor): return "Wait for the acting patron's turn."
	return ""

func creation_error(index: int, title: String, form: String, epithet: String = "", actor: String = "player_deity") -> String:
	var reason = _turn_error(actor)
	if not reason.is_empty(): return reason
	if not Common.text_valid(title.strip_edges(), 64) or not Common.text_valid(epithet, 100, true) or not form in Rules.FORMS: return "Choose a form, a name of 1–64 characters and an optional single-line title up to 100."
	if index < 0 or index >= grid.cells.size(): return "Select one dry-land cell."
	if grid.cells[index]["terrain"] in Common.WATER or grid.cells[index]["elevation"] <= 0: return "Manifestations begin on dry land."
	if registry.avatars.size() >= 10000: return "The world's manifestation record is full."
	for av in registry.avatars:
		if av["is_alive"] and av["deity_id"] == actor: return "Your living avatar must fall before another can manifest."
	if GameManager.get_deity_by_id(actor)["power"] < RulesEngine.get_power_cost("create_avatar", GameManager.current_age): return "Not enough power to manifest an avatar."
	return ""

func manifest(index: int, title: String, form: String, epithet: String = "", actor: String = "player_deity") -> Dictionary:
	last_error = creation_error(index, title, form, epithet, actor)
	if not last_error.is_empty(): return {}
	busy = true
	if not GameManager.spend_power(actor, "create_avatar"):
		busy = false
		return {}
	var av = {"id": "avatar_%d_%d" % [Time.get_ticks_usec(), randi()], "name": title.strip_edges(), "title": epithet.strip_edges(), "form": form, "deity_id": actor, "cell_index": index, "is_alive": true, "army_id": "", "created_round": GameManager.current_round, "last_command_round": 0}
	registry.avatars.append(av)
	_log("%s manifested %s (%s) at #%d." % [GameManager.get_deity_by_id(actor)["name"], av["name"], Rules.FORMS[form], index], "create_avatar", actor, RulesEngine.get_power_cost("create_avatar", GameManager.current_age))
	_changed()
	busy = false
	return av

func _form_error(id: String, action: String, target: int, actor: String) -> String:
	var av = Common.find(registry.avatars, id)
	if av.is_empty() or not av["is_alive"] or av["deity_id"] != actor: return "Choose your living avatar."
	if av["last_command_round"] >= GameManager.current_round: return "This avatar has already acted this round."
	if target < 0 or target >= grid.cells.size(): return "Select one valid atlas cell."
	if action == "move":
		if not target in get_parent().get_node("Geopolitics").adjacent_indices(av["cell_index"]): return "Move to one neighboring cell; avatars can fly over water."
	elif action == "lead":
		if target != av["cell_index"]: return "Lead a host at the avatar's own location."
		var host = get_parent().get_node("ArmySystem").army_at(target)
		if host.is_empty() or Common.find(registry.civilizations, host["civ_id"])["creator_deity_id"] != actor: return "A host of your patron must share this location."
	elif action in Common.TYPES:
		if target != av["cell_index"]: return "Blessings are woven at the avatar's own location."
		return miracles._form_error(target, action, av["name"] + "'s Gift", 1, "")
	else: return "Choose Move, Lead Host or a blessing."
	return ""

func _signature(id: String, action: String, target: int, actor: String) -> String:
	return (var_to_str([id, action, target, actor, GameManager.current_age, GameManager.current_round, GameManager.current_year]) + var_to_str(grid.cells) + var_to_str(registry.capture_entities())).sha256_text()

func preview(id: String, action: String, target: int, actor: String = "player_deity") -> Dictionary:
	if not _form_error(id, action, target, actor).is_empty(): return {}
	var av = Common.find(registry.avatars, id)
	var detail = "Fly from #%d to neighboring #%d." % [av["cell_index"], target]
	if action == "lead": detail = "Lead the host here: +2 attack and defense through round %d. Follow its march; fall if the host is lost." % GameManager.current_round
	elif action in Common.TYPES: detail = Common.TYPES[action]["benefit"] + " Lasts through this completed round; no additional miracle charge."
	return {"signature": _signature(id, action, target, actor), "description": detail, "cost": RulesEngine.get_power_cost("command_avatar", GameManager.current_age)}

func command_error(id: String, action: String, target: int, actor: String = "player_deity") -> String:
	var reason = _turn_error(actor)
	if not reason.is_empty(): return reason
	reason = _form_error(id, action, target, actor)
	if not reason.is_empty(): return reason
	if GameManager.get_deity_by_id(actor)["power"] < RulesEngine.get_power_cost("command_avatar", GameManager.current_age): return "Not enough power to command this avatar."
	return ""

func command(id: String, action: String, target: int, actor: String = "player_deity", expected_signature: String = "") -> bool:
	last_error = command_error(id, action, target, actor)
	if not last_error.is_empty(): return false
	if not expected_signature.is_empty() and expected_signature != _signature(id, action, target, actor):
		last_error = "The target, command or world changed. Review again."
		return false
	busy = true
	if not GameManager.spend_power(actor, "command_avatar"):
		busy = false
		return false
	var av = Common.find(registry.avatars, id)
	av["last_command_round"] = GameManager.current_round
	av["army_id"] = ""
	if action == "move": av["cell_index"] = target
	elif action == "lead": av["army_id"] = get_parent().get_node("ArmySystem").army_at(target)["id"]
	else: miracles._commit_record(target, action, av["name"] + "'s Gift", 1, "", actor, 0)
	_log("%s obeyed %s at #%d." % [av["name"], action.replace("_", " "), target], "command_avatar", actor, RulesEngine.get_power_cost("command_avatar", GameManager.current_age))
	_changed()
	busy = false
	return true

func army_bonus(id: String) -> int:
	if id.is_empty(): return 0
	for av in registry.avatars:
		if av["is_alive"] and av["army_id"] == id and av["last_command_round"] == GameManager.current_round: return 2
	return 0

func sync_hosts() -> Array:
	var fallen = []
	for av in registry.avatars:
		if not av["is_alive"] or av["army_id"].is_empty(): continue
		var host = Common.find(registry.armies, av["army_id"])
		if host.is_empty():
			fallen.append(Rules.summary(av))
			av["is_alive"] = false
			av["army_id"] = ""
		else: av["cell_index"] = int(host["cell_index"])
	return fallen

func finish_round(round_number: int) -> void:
	if round_number != GameManager.current_round or registry.last_military_round < round_number: return
	sync_hosts()
	for av in registry.avatars: av["army_id"] = ""
	_changed()

func _changed() -> void:
	registry.entities_changed.emit()
	grid.queue_redraw()

func _log(message: String, action: String, actor: String, cost: int) -> void:
	EventBus.chronicle_entry_logged.emit({"text": message, "category": "avatar", "action": action, "deity_id": actor, "cost": cost, "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year})
