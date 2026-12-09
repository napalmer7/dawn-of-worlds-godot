extends Node
## Pure combat calculation; ArmySystem publishes reports after consequences commit.
func resolve_battle(attacker: Dictionary, defender: Dictionary, location_cell: Dictionary) -> Dictionary:
	return calculate_battle(attacker, defender, location_cell, RulesEngine.roll_2d6()["total"], RulesEngine.roll_2d6()["total"])

func calculate_battle(attacker: Dictionary, defender: Dictionary, cell: Dictionary, att_roll: int, def_roll: int) -> Dictionary:
	var terrain = 1 if cell["terrain"] in ["mountains", "hills"] else 0
	var walls = clampi(int(defender.get("wall_defense", 0)), 0, 3)
	var att_total = att_roll + int(attacker.get("tech_bonus", 0)) + int(attacker.get("order_bonus", 0)) + int(attacker.get("racial_bonus", 0)) - int(attacker.get("fatigue", 0))
	var def_total = def_roll + int(defender.get("tech_bonus", 0)) + int(defender.get("order_bonus", 0)) + int(defender.get("racial_bonus", 0)) + walls + terrain - int(defender.get("fatigue", 0))
	att_total += int(attacker.get("miracle_bonus", 0)) + int(attacker.get("avatar_bonus", 0))
	def_total += int(defender.get("miracle_bonus", 0)) + int(defender.get("avatar_bonus", 0))
	att_total += int(attacker.get("tactics_bonus", 0)) + int(attacker.get("fit_bonus", 0))
	def_total += int(defender.get("tactics_bonus", 0)) + int(defender.get("fit_bonus", 0))
	att_total += int(attacker.get("arcane_bonus", 0)) + int(attacker.get("arcane_fit", 0))
	def_total += int(defender.get("arcane_bonus", 0)) + int(defender.get("arcane_fit", 0))
	att_total += int(attacker.get("naval_bonus",0)) + int(attacker.get("naval_fit",0))
	def_total += int(defender.get("naval_bonus",0)) + int(defender.get("naval_fit",0))
	var margin = att_total - def_total
	return {
		"attacker_naval":int(attacker.get("naval_bonus",0)),"defender_naval":int(defender.get("naval_bonus",0)),
		"attacker_naval_fit":int(attacker.get("naval_fit",0)),"defender_naval_fit":int(defender.get("naval_fit",0)),
		"attacker_naval_reason":attacker.get("naval_reason",""),"defender_naval_reason":defender.get("naval_reason",""),
		"attacker_arcane": int(attacker.get("arcane_bonus", 0)), "defender_arcane": int(defender.get("arcane_bonus", 0)),
		"attacker_arcane_fit": int(attacker.get("arcane_fit", 0)), "defender_arcane_fit": int(defender.get("arcane_fit", 0)),
		"attacker_arcane_reason": attacker.get("arcane_reason", ""), "defender_arcane_reason": defender.get("arcane_reason", ""),
		"attacker_tactics": int(attacker.get("tactics_bonus", 0)), "defender_tactics": int(defender.get("tactics_bonus", 0)),
		"attacker_fit": int(attacker.get("fit_bonus", 0)), "defender_fit": int(defender.get("fit_bonus", 0)),
		"attacker_tactics_reason": attacker.get("tactics_reason", ""), "defender_tactics_reason": defender.get("tactics_reason", ""),
		"attacker_avatars": int(attacker.get("avatar_bonus", 0)), "defender_avatars": int(defender.get("avatar_bonus", 0)), "attacker_roll": att_roll, "defender_roll": def_roll,
		"attacker_tech": int(attacker.get("tech_bonus", 0)), "defender_tech": int(defender.get("tech_bonus", 0)),
		"attacker_racial": int(attacker.get("racial_bonus", 0)), "defender_racial": int(defender.get("racial_bonus", 0)),
		"attacker_orders": int(attacker.get("order_bonus", 0)), "defender_orders": int(defender.get("order_bonus", 0)),
		"attacker_miracles": int(attacker.get("miracle_bonus", 0)), "defender_miracles": int(defender.get("miracle_bonus", 0)),
		"attacker_fatigue": int(attacker.get("fatigue", 0)), "defender_fatigue": int(defender.get("fatigue", 0)),
		"defender_walls": walls, "defender_terrain": terrain,
		"attacker_total": att_total, "defender_total": def_total, "margin": margin,
		"outcome": "DECISIVE_VICTORY" if margin >= 5 else ("MARGINAL_VICTORY" if margin > 0 else ("STALEMATE" if margin == 0 else "DEFENDER_HOLDS")),
		"city_ruined": margin >= 5, "wall_damage": 3 if margin >= 5 else (1 if margin > 0 else 0),
		"location_index": int(cell["index"])
	}
