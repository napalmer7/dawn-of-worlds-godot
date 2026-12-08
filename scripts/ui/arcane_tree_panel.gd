extends "res://scripts/ui/warfare_tree_panel.gd"
## The same graph and focus controls render Arcane's rules and actions.
func _init() -> void:
	W = preload("res://scripts/simulation/arcane_research.gd")
	category = "arcane"
	prefix = "arcane"
	primary_path = "mage"
	root_node = "spiritualism"
	selected_node = "spiritualism"
	tree_name = "Arcane"
	choice_suffix = "tradition"
	choice_title = "Tradition"
	choice_hint = "Naturalism unlocks Druid; Cleric unlocks Divine/Pact. One active tradition."
	effect_note = "Mage tier effects stay shared. One active tradition adds contextual growth or defense; Warfare doctrine is independent. Druid growth needs plains/forest/swamp; Divine wards distinguish inhabited cities from field defense."