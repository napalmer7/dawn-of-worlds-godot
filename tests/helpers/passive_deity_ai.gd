extends Node
## Isolate deterministic demographics fixtures from separately tested NPC choices.
func execute_turn(deity: Dictionary, _age: int) -> void:
	GameManager.end_turn(deity["id"])
