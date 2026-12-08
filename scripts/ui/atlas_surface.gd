extends Control
## Rendering stays inside the atlas control and its scrolling ancestors.
var world_grid: Node2D

func _draw() -> void:
	if is_instance_valid(world_grid): world_grid.draw_atlas(self)
