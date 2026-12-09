extends Node
const Rules = preload("res://scripts/simulation/learning_rules.gd")
const Common = preload("res://scripts/simulation/miracle_rules.gd")
@onready var registry = get_parent().get_node("CivilizationRegistry")
@onready var grid = get_parent().get_node("WorldGrid")
var busy = false
var last_error = ""

func preview(id: String, frozen_civs: Array = []) -> Dictionary:
	var civ = Common.find(registry.civilizations, id)
	if civ.is_empty(): return {}
	var race = Common.find(registry.races, civ.race_id)
	var deity = GameManager.get_deity_by_id(civ.creator_deity_id)
	var profile: Dictionary = deity.get("ai_profile", {})
	return Rules.forecast(civ, race, frozen_civs if not frozen_civs.is_empty() else registry.civilizations, registry.cities, grid.cells, registry.orders, registry.miracles, profile, get_parent().get_node("Chronicler").history_log, GameManager.current_round, GameManager.current_age)

func focus_error(id: String, branch: String, actor: String = "player_deity") -> String:
	var reason = get_parent().get_node("TechTree")._warfare_owner_error(id,actor)
	if not reason.is_empty(): return reason
	var civ = Common.find(registry.civilizations, id)
	if civ.is_empty() or civ.creator_deity_id != actor: return "Choose a realm you founded."
	if not branch.is_empty() and not branch in Rules.BRANCHES: return "Choose a valid study focus."
	if civ.get("is_extinct", false) or not registry.cities.any(func(city): return city.civ_id == id and not city.is_ruined and city.population > 0): return "A study focus needs a living inhabited settlement."
	return ""

func set_focus(id: String, branch: String, actor: String = "player_deity") -> bool:
	last_error = focus_error(id, branch, actor)
	if not last_error.is_empty(): return false
	Common.find(registry.civilizations, id).learning_focus = branch
	registry.entities_changed.emit()
	return true

func simulate_round(round_number: int, age: int, year: int) -> bool:
	if busy or not GameManager.is_game_active or round_number <= registry.last_learning_round: return false
	if round_number != GameManager.current_round or age != GameManager.current_age or year != GameManager.current_year or GameManager.active_deity_index < GameManager.turn_order.size(): return false
	if registry.last_military_round < round_number or registry.last_simulated_round < round_number: return false
	busy = true
	registry.last_learning_round = round_number
	var frozen_civs: Array = registry.civilizations.duplicate(true)
	# Calculate every plan before committing any tier; diffusion sees the same past.
	var plans = {}
	for civ in registry.civilizations: plans[civ.id] = preview(civ.id, frozen_civs)
	var discoveries = []
	for civ in registry.civilizations:
		var plan: Dictionary = plans[civ.id]
		civ.learning_progress = plan.progress_after.duplicate(true)
		civ.learning_last_round = round_number
		civ.learning_last_gains = plan.gains.duplicate(true)
		civ.learning_last_causes = plan.causes.duplicate(true)
		civ.tech_tiers = plan.tiers_after.duplicate(true)
		civ.warfare_study_progress = plan.warfare_study_progress.duplicate(true)
		civ.warfare_discoveries = plan.warfare_discoveries.duplicate()
		civ.arcane_study_progress = plan.arcane_study_progress.duplicate(true)
		civ.arcane_discoveries = plan.arcane_discoveries.duplicate()
		civ.knowledge_study_progress = plan.knowledge_study_progress.duplicate(true)
		civ.knowledge_discoveries = plan.knowledge_discoveries.duplicate()
		civ.agriculture_study_progress = plan.agriculture_study_progress.duplicate(true)
		civ.agriculture_discoveries = plan.agriculture_discoveries.duplicate()
		civ.naval_study_progress = plan.naval_study_progress.duplicate(true)
		civ.naval_discoveries = plan.naval_discoveries.duplicate()
		for upgrade in plan.upgrades: discoveries.append({"civ": civ, "upgrade": upgrade})
	for discovery in discoveries:
		var civ: Dictionary = discovery.civ
		var upgrade: Dictionary = discovery.upgrade
		var tree_rules = get_parent().get_node("TechTree").tree_definition(upgrade.branch).rules
		var name: String = tree_rules.NODES[upgrade.node_id].name if upgrade.has("node_id") else get_parent().get_node("TechTree").CATEGORIES[upgrade.branch].tiers[upgrade.tier - 1].name
		EventBus.tech_researched.emit(civ.id, upgrade.branch, upgrade.tier, name)
		EventBus.chronicle_entry_logged.emit({"text": "%s discovered %s through natural study (tier %d). %s" % [civ.name, name, upgrade.tier, "; ".join(civ.learning_last_causes[upgrade.branch])], "category": "research", "action": "natural_research", "cost": 0, "civ_id": civ.id, "branch": upgrade.branch, "tier": upgrade.tier, "node_id": upgrade.get("node_id", ""), "age": age, "round": round_number, "year": year})
	for civ in registry.civilizations:
		if plans[civ.id].disrupted: EventBus.chronicle_entry_logged.emit({"text": civ.name + " continued studying after destruction, with this round's learning halved.", "category": "research", "action": "learning_disrupted", "cost": 0, "civ_id": civ.id, "age": age, "round": round_number, "year": year})
	registry.entities_changed.emit()
	busy = false
	return true
