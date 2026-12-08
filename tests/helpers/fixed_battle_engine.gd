extends "res://scripts/simulation/combat_engine.gd"
## Deterministic dice for service tests, never selected by production.
var attacker_roll = 12
var defender_roll = 2
func resolve_battle(attacker: Dictionary, defender: Dictionary, cell: Dictionary) -> Dictionary:
	return calculate_battle(attacker, defender, cell, attacker_roll, defender_roll)
