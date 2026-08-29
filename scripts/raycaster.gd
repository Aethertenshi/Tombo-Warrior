class_name Raycaster
extends Control

@export_category("Raycasting Settings")
@export var fov_degrees: float = 66.0
@export var ray_count: int = 320 # Number of vertical lines (e.g. 160 retro, 320 standard, 640 high)
@export var max_view_distance: float = 24.0
@export var wall_scale: float = 1.0

@export_category("Environment Colors")
@export var ceiling_color: Color = Color(0.12, 0.14, 0.20)
@export var ceiling_top_color: Color = Color(0.06, 0.07, 0.10)
@export var floor_color: Color = Color(0.18, 0.18, 0.20)
@export var floor_bottom_color: Color = Color(0.08, 0.08, 0.09)
@export var fog_color: Color = Color(0.05, 0.05, 0.07)

@export_category("Minimap")
@export var show_minimap: bool = true
@export var show_minimap_rays: bool = true
@export var minimap_tile_size: float = 7.0
@export var minimap_offset: Vector2 = Vector2(20, 20)

var world_map: WorldMap
var player: Player

# Store ray hits for minimap visualization
var _minimap_ray_hits: Array[Vector2] = []

func setup(p_world_map: WorldMap, p_player: Player) -> void:
	world_map = p_world_map
	player = p_player

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not world_map or not player:
		return

	var screen_size: Vector2 = size
	if screen_size.x <= 0 or screen_size.y <= 0:
		screen_size = get_viewport_rect().size

	var center_y: float = screen_size.y * 0.5
	var fov_rad: float = deg_to_rad(fov_degrees)
	var half_fov_tan: float = tan(fov_rad * 0.5)
	
	# Distance from player to projection plane for correct perspective scaling
	var dist_to_proj_plane: float = (screen_size.y * 0.5) / half_fov_tan

	# 1. Draw Ceiling & Floor Backgrounds
	_draw_ceiling_and_floor(screen_size, center_y)

	# 2. Raycasting Loop
	var rays: int = ray_count if ray_count > 0 else int(screen_size.x)
	var column_width: float = screen_size.x / float(rays)

	var dir: Vector2 = Vector2(cos(player.angle), sin(player.angle))
	var plane: Vector2 = Vector2(-sin(player.angle), cos(player.angle)) * half_fov_tan

	_minimap_ray_hits.clear()

	for i in range(rays):
		# Camera plane X coordinate: -1 (left edge) to +1 (right edge)
		var camera_x: float = (2.0 * float(i) / float(rays)) - 1.0
		var ray_dir: Vector2 = dir + (plane * camera_x)

		# Current map grid coordinates
		var map_x: int = int(player.position.x)
		var map_y: int = int(player.position.y)

		# Length of ray from one x or y side to next x or y side
		var delta_dist_x: float = absf(1.0 / ray_dir.x) if ray_dir.x != 0.0 else 1e30
		var delta_dist_y: float = absf(1.0 / ray_dir.y) if ray_dir.y != 0.0 else 1e30

		var step_x: int = 0
		var step_y: int = 0
		var side_dist_x: float = 0.0
		var side_dist_y: float = 0.0

		# Calculate step and initial side_dist
		if ray_dir.x < 0.0:
			step_x = -1
			side_dist_x = (player.position.x - float(map_x)) * delta_dist_x
		else:
			step_x = 1
			side_dist_x = (float(map_x) + 1.0 - player.position.x) * delta_dist_x

		if ray_dir.y < 0.0:
			step_y = -1
			side_dist_y = (player.position.y - float(map_y)) * delta_dist_y
		else:
			step_y = 1
			side_dist_y = (float(map_y) + 1.0 - player.position.y) * delta_dist_y

		# DDA Raycasting Step
		var hit: bool = false
		var side: int = 0 # 0 for X-side (vertical wall line), 1 for Y-side (horizontal wall line)
		var wall_id: int = 0
		var steps: int = 0
		const MAX_DDA_STEPS: int = 64

		while not hit and steps < MAX_DDA_STEPS:
			steps += 1
			if side_dist_x < side_dist_y:
				side_dist_x += delta_dist_x
				map_x += step_x
				side = 0
			else:
				side_dist_y += delta_dist_y
				map_y += step_y
				side = 1

			wall_id = world_map.get_cell(map_x, map_y)
			if wall_id > 0:
				hit = true

		if hit:
			# Calculate perpendicular distance (avoids fish-eye curvature)
			var perp_wall_dist: float
			if side == 0:
				perp_wall_dist = (float(map_x) - player.position.x + (1.0 - float(step_x)) * 0.5) / ray_dir.x
			else:
				perp_wall_dist = (float(map_y) - player.position.y + (1.0 - float(step_y)) * 0.5) / ray_dir.y

			perp_wall_dist = maxf(perp_wall_dist, 0.05)

			# Record hit point for minimap
			if show_minimap and show_minimap_rays and (i % 8 == 0 or i == 0 or i == rays - 1):
				var hit_point: Vector2 = player.position + (ray_dir.normalized() * perp_wall_dist)
				_minimap_ray_hits.append(hit_point)

			# Calculate height of vertical line on screen
			var line_height: float = (wall_scale / perp_wall_dist) * dist_to_proj_plane

			# Anchor vertical lines to the center of the screen
			var draw_start_y: float = center_y - (line_height * 0.5)

			# Get shaded wall color with lighting & depth fog
			var wall_color: Color = world_map.get_wall_color(
				wall_id,
				side == 1,
				perp_wall_dist,
				max_view_distance,
				fog_color
			)

			# Draw the vertical column (using draw_rect to prevent raster gaps between lines)
			var col_x: float = float(i) * column_width
			var rect: Rect2 = Rect2(col_x, draw_start_y, column_width + 0.5, line_height)
			draw_rect(rect, wall_color)

	# 3. Draw Crosshair in Center
	_draw_crosshair(screen_size)

	# 4. Draw 2D Minimap
	if show_minimap:
		_draw_minimap()

func _draw_ceiling_and_floor(screen_size: Vector2, center_y: float) -> void:
	# Ceiling rectangle
	var ceiling_rect: Rect2 = Rect2(0, 0, screen_size.x, center_y)
	draw_rect(ceiling_rect, ceiling_color)

	# Floor rectangle
	var floor_rect: Rect2 = Rect2(0, center_y, screen_size.x, screen_size.y - center_y)
	draw_rect(floor_rect, floor_color)

func _draw_crosshair(screen_size: Vector2) -> void:
	var center: Vector2 = screen_size * 0.5
	var color: Color = Color(1.0, 1.0, 1.0, 0.45)
	var size_ch: float = 6.0
	draw_line(center - Vector2(size_ch, 0), center + Vector2(size_ch, 0), color, 1.5)
	draw_line(center - Vector2(0, size_ch), center + Vector2(0, size_ch), color, 1.5)

func _draw_minimap() -> void:
	var tile_sz: float = minimap_tile_size
	var map_pixel_w: float = float(WorldMap.MAP_WIDTH) * tile_sz
	var map_pixel_h: float = float(WorldMap.MAP_HEIGHT) * tile_sz

	# Background container box
	var bg_rect: Rect2 = Rect2(minimap_offset.x - 4, minimap_offset.y - 4, map_pixel_w + 8, map_pixel_h + 8)
	draw_rect(bg_rect, Color(0.04, 0.04, 0.06, 0.85))
	draw_rect(bg_rect, Color(0.4, 0.45, 0.55, 0.6), false, 1.5) # Border

	# Draw grid tiles
	for y in range(WorldMap.MAP_HEIGHT):
		for x in range(WorldMap.MAP_WIDTH):
			var tile: int = world_map.get_cell(x, y)
			var tile_pos: Vector2 = minimap_offset + Vector2(x * tile_sz, y * tile_sz)
			var tile_rect: Rect2 = Rect2(tile_pos, Vector2(tile_sz - 0.5, tile_sz - 0.5))

			if tile > 0:
				var wall_c: Color = world_map.wall_colors.get(tile, Color(0.7, 0.7, 0.7))
				draw_rect(tile_rect, wall_c)
			else:
				draw_rect(tile_rect, Color(0.12, 0.12, 0.15, 0.6))

	# Draw raycast rays on minimap
	var player_mini_pos: Vector2 = minimap_offset + (player.position * tile_sz)
	if show_minimap_rays:
		for hit in _minimap_ray_hits:
			var hit_mini_pos: Vector2 = minimap_offset + (hit * tile_sz)
			draw_line(player_mini_pos, hit_mini_pos, Color(1.0, 0.9, 0.3, 0.25), 1.0)

	# Draw player on minimap
	draw_circle(player_mini_pos, tile_sz * 0.45, Color(1.0, 0.95, 0.2, 1.0))
	
	# Player direction arrow
	var dir_vec: Vector2 = Vector2(cos(player.angle), sin(player.angle)) * (tile_sz * 1.2)
	draw_line(player_mini_pos, player_mini_pos + dir_vec, Color(1.0, 0.2, 0.2, 1.0), 2.0)
