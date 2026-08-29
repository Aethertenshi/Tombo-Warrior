class_name WorldMap
extends RefCounted

const MAP_WIDTH: int = 20
const MAP_HEIGHT: int = 20

# 0: Empty space
# 1: Red Brick
# 2: Blue Stone
# 3: Moss Green Stone
# 4: Golden Tech Wall
# 5: Cyber Purple
# 6: Dark Iron Pillar
var grid: Array = [
	[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
	[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1],
	[1, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, 3, 0, 0, 4, 4, 4, 0, 0, 1],
	[1, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 3, 0, 0, 4, 0, 4, 0, 0, 1],
	[1, 0, 2, 2, 0, 0, 1, 0, 3, 0, 0, 3, 0, 0, 4, 4, 4, 0, 0, 1],
	[1, 0, 2, 2, 0, 0, 1, 0, 3, 3, 0, 3, 0, 0, 0, 0, 0, 0, 0, 1],
	[1, 1, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 0, 1],
	[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 5, 0, 1],
	[1, 0, 6, 0, 6, 0, 0, 0, 0, 6, 6, 0, 0, 0, 5, 0, 0, 5, 0, 1],
	[1, 0, 0, 0, 0, 0, 0, 0, 0, 6, 6, 0, 0, 0, 5, 5, 0, 5, 0, 1],
	[1, 0, 6, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1],
	[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 2, 0, 1],
	[1, 0, 0, 0, 0, 0, 4, 4, 4, 0, 0, 0, 0, 0, 2, 0, 0, 2, 0, 1],
	[1, 0, 5, 0, 5, 0, 4, 0, 4, 0, 0, 6, 0, 0, 2, 0, 0, 2, 0, 1],
	[1, 0, 0, 0, 0, 0, 4, 0, 4, 0, 0, 0, 0, 0, 2, 2, 0, 2, 0, 1],
	[1, 0, 5, 0, 5, 0, 4, 4, 4, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 1],
	[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, 3, 0, 1],
	[1, 0, 1, 1, 0, 0, 3, 3, 0, 0, 5, 5, 0, 0, 3, 0, 0, 0, 0, 1],
	[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1],
	[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
]

# Base colors for different wall types
var wall_colors: Dictionary = {
	1: Color(0.85, 0.28, 0.25), # Crimson / Red Brick
	2: Color(0.25, 0.55, 0.88), # Cobalt / Blue Stone
	3: Color(0.28, 0.75, 0.42), # Emerald / Moss Green
	4: Color(0.92, 0.72, 0.18), # Amber / Golden Tech
	5: Color(0.72, 0.35, 0.88), # Amethyst / Cyber Purple
	6: Color(0.65, 0.68, 0.72), # Steel / Silver Pillar
}

func get_cell(x: int, y: int) -> int:
	if x < 0 or x >= MAP_WIDTH or y < 0 or y >= MAP_HEIGHT:
		return 1 # Treat out-of-bounds as solid wall
	return grid[y][x]

func is_wall(x: int, y: int) -> bool:
	return get_cell(x, y) > 0

func get_wall_color(wall_id: int, is_side_y: bool, distance: float, max_dist: float, fog_color: Color) -> Color:
	var base_color: Color = wall_colors.get(wall_id, Color(0.7, 0.7, 0.7))
	
	# Directional shading: Y-side (horizontal grid lines) are shaded darker for depth
	if is_side_y:
		base_color = base_color.darkened(0.28)
	
	# Distance fog attenuation
	var fog_factor: float = clampf(distance / max_dist, 0.0, 1.0)
	fog_factor = pow(fog_factor, 1.3)
	
	return base_color.lerp(fog_color, fog_factor)
