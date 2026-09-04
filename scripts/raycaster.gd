class_name Raycaster
extends Control

const Boss = preload("res://scripts/boss.gd")

@export_category("Raycasting Settings")
@export var fov_degrees: float = 66.0
@export var ray_count: int = 320 # Number of vertical lines (e.g. 160 retro, 320 standard, 640 high)
@export var max_view_distance: float = 24.0
@export var wall_scale: float = 1.0

@export_category("Enemy Placeholder")
@export var enemy_texture: Texture2D
@export var enemy_world_height: float = 1.15
@export var enemy_world_width: float = 0.72
@export var enemy_placeholder_color: Color = Color(0.82, 0.12, 0.16)

@export_category("Boss Placeholder")
@export var boss_world_height: float = 1.85
@export var boss_world_width: float = 1.25
@export var boss_placeholder_color: Color = Color(0.50, 0.12, 0.72)
@export var boss_enraged_color: Color = Color(0.92, 0.16, 0.06)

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
var enemy: Enemy
var boss: Boss

# Store ray hits for minimap visualization
var _minimap_ray_hits: Array[Vector2] = []
var _z_buffer: PackedFloat32Array = PackedFloat32Array()

func setup(p_world_map: WorldMap, p_player: Player, p_enemy: Enemy, p_boss: Boss) -> void:
	world_map = p_world_map
	player = p_player
	enemy = p_enemy
	boss = p_boss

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
	if _z_buffer.size() != rays:
		_z_buffer.resize(rays)

	var dir: Vector2 = Vector2(cos(player.angle), sin(player.angle))
	var plane: Vector2 = Vector2(-sin(player.angle), cos(player.angle)) * half_fov_tan

	_minimap_ray_hits.clear()

	for i in range(rays):
		_z_buffer[i] = max_view_distance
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
			_z_buffer[i] = perp_wall_dist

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
			if world_map.is_door_tile(wall_id):
				var wall_hit_coordinate: float = (
					player.position.y + perp_wall_dist * ray_dir.y
					if side == 0
					else player.position.x + perp_wall_dist * ray_dir.x
				)
				var door_u: float = wall_hit_coordinate - floorf(wall_hit_coordinate)
				_draw_door_details(
					col_x,
					column_width,
					draw_start_y,
					line_height,
					door_u,
					perp_wall_dist,
					wall_id == WorldMap.CORRECT_DOOR_TILE,
					wall_id == WorldMap.ESCAPE_DOOR_TILE
				)

	# 3. Draw enemy billboard after walls so the Z-buffer can mask hidden columns.
	_draw_enemy_billboard(screen_size, center_y, dist_to_proj_plane, dir, plane, rays, column_width)
	_draw_boss_billboard(screen_size, center_y, dist_to_proj_plane, dir, plane, rays, column_width)

	# 4. Draw Crosshair in Center
	_draw_crosshair(screen_size)

	# 5. Draw 2D Minimap
	if show_minimap:
		_draw_minimap()


func _draw_enemy_billboard(
	screen_size: Vector2,
	center_y: float,
	dist_to_proj_plane: float,
	dir: Vector2,
	plane: Vector2,
	rays: int,
	column_width: float
) -> void:
	if not enemy or not enemy.active:
		return

	var relative_position: Vector2 = enemy.position - player.position
	var determinant: float = plane.x * dir.y - dir.x * plane.y
	if absf(determinant) < 0.00001:
		return

	var inverse_determinant: float = 1.0 / determinant
	var camera_x: float = inverse_determinant * (dir.y * relative_position.x - dir.x * relative_position.y)
	var depth: float = inverse_determinant * (-plane.y * relative_position.x + plane.x * relative_position.y)
	if depth <= 0.05 or depth > max_view_distance:
		return

	var sprite_center_x: float = screen_size.x * 0.5 + (camera_x / depth) * dist_to_proj_plane
	var sprite_height: float = enemy_world_height * dist_to_proj_plane / depth
	var sprite_width: float = enemy_world_width * dist_to_proj_plane / depth
	var sprite_left: float = sprite_center_x - sprite_width * 0.5
	var sprite_top: float = center_y - sprite_height * 0.5
	var start_ray: int = maxi(0, int(floor(sprite_left / column_width)))
	var end_ray: int = mini(rays - 1, int(ceil((sprite_left + sprite_width) / column_width)))
	if start_ray > end_ray:
		return

	var fog_factor: float = pow(clampf(depth / max_view_distance, 0.0, 1.0), 1.3)
	var enemy_base_color: Color = Color(0.24, 0.52, 0.88) if enemy.is_stunned() else enemy_placeholder_color
	var body_color: Color = enemy_base_color.lerp(fog_color, fog_factor)
	var dark_color: Color = enemy_base_color.darkened(0.35).lerp(fog_color, fog_factor)

	for ray_index: int in range(start_ray, end_ray + 1):
		if depth >= _z_buffer[ray_index]:
			continue

		var draw_x: float = float(ray_index) * column_width
		var texture_u: float = clampf((draw_x + column_width * 0.5 - sprite_left) / sprite_width, 0.0, 1.0)
		if enemy_texture:
			var texture_size: Vector2 = enemy_texture.get_size()
			var source_x: float = minf(floor(texture_u * texture_size.x), texture_size.x - 1.0)
			var destination: Rect2 = Rect2(draw_x, sprite_top, column_width + 0.5, sprite_height)
			var source: Rect2 = Rect2(source_x, 0.0, 1.0, texture_size.y)
			draw_texture_rect_region(enemy_texture, destination, source)
		else:
			_draw_placeholder_enemy_column(draw_x, column_width, sprite_top, sprite_height, texture_u, body_color, dark_color)


func _draw_boss_billboard(
	screen_size: Vector2,
	center_y: float,
	dist_to_proj_plane: float,
	dir: Vector2,
	plane: Vector2,
	rays: int,
	column_width: float
) -> void:
	if not boss or not boss.active:
		return

	var relative_position: Vector2 = boss.position - player.position
	var determinant: float = plane.x * dir.y - dir.x * plane.y
	if absf(determinant) < 0.00001:
		return

	var inverse_determinant: float = 1.0 / determinant
	var camera_x: float = inverse_determinant * (dir.y * relative_position.x - dir.x * relative_position.y)
	var depth: float = inverse_determinant * (-plane.y * relative_position.x + plane.x * relative_position.y)
	if depth <= 0.05 or depth > max_view_distance:
		return

	var sprite_center_x: float = screen_size.x * 0.5 + (camera_x / depth) * dist_to_proj_plane
	var windup_pulse: float = boss.get_windup_pulse()
	var pulse_scale: float = 1.0 + windup_pulse * 0.10
	var sprite_height: float = boss_world_height * pulse_scale * dist_to_proj_plane / depth
	var sprite_width: float = boss_world_width * pulse_scale * dist_to_proj_plane / depth
	var sprite_left: float = sprite_center_x - sprite_width * 0.5
	var sprite_top: float = center_y - sprite_height * 0.5
	var start_ray: int = maxi(0, int(floor(sprite_left / column_width)))
	var end_ray: int = mini(rays - 1, int(ceil((sprite_left + sprite_width) / column_width)))
	if start_ray > end_ray:
		return

	var fog_factor: float = pow(clampf(depth / max_view_distance, 0.0, 1.0), 1.3)
	var boss_base_color: Color = boss_enraged_color if boss.is_enraged() else boss_placeholder_color
	if boss.is_winding_up():
		boss_base_color = boss_base_color.lerp(Color(1.0, 0.92, 0.45), 0.35 + windup_pulse * 0.60)
	var body_color: Color = boss_base_color.lerp(fog_color, fog_factor)
	var dark_color: Color = boss_base_color.darkened(0.38).lerp(fog_color, fog_factor)
	for ray_index: int in range(start_ray, end_ray + 1):
		if depth >= _z_buffer[ray_index]:
			continue

		var draw_x: float = float(ray_index) * column_width
		var texture_u: float = clampf((draw_x + column_width * 0.5 - sprite_left) / sprite_width, 0.0, 1.0)
		_draw_placeholder_enemy_column(
			draw_x,
			column_width,
			sprite_top,
			sprite_height,
			texture_u,
			body_color,
			dark_color
		)


func _draw_placeholder_enemy_column(
	draw_x: float,
	column_width: float,
	sprite_top: float,
	sprite_height: float,
	texture_u: float,
	body_color: Color,
	dark_color: Color
) -> void:
	var normalized_x: float = absf(texture_u - 0.5) * 2.0
	var start_ratio: float = 1.0
	if normalized_x <= 0.58:
		start_ratio = 0.0
	elif normalized_x <= 0.86:
		start_ratio = 0.34
	else:
		return

	var column_top: float = sprite_top + sprite_height * start_ratio
	var column_height: float = sprite_height * (1.0 - start_ratio)
	var color: Color = dark_color if normalized_x > 0.58 else body_color
	draw_rect(Rect2(draw_x, column_top, column_width + 0.5, column_height), color)

	var is_eye_column: bool = (texture_u > 0.30 and texture_u < 0.42) or (texture_u > 0.58 and texture_u < 0.70)
	if is_eye_column:
		var eye_top: float = sprite_top + sprite_height * 0.22
		draw_rect(Rect2(draw_x, eye_top, column_width + 0.5, maxf(1.5, sprite_height * 0.055)), Color(1.0, 0.9, 0.2))


func _draw_door_details(
	draw_x: float,
	column_width: float,
	draw_start_y: float,
	line_height: float,
	door_u: float,
	distance: float,
	is_correct: bool,
	is_escape: bool
) -> void:
	var fog_amount: float = pow(clampf(distance / max_view_distance, 0.0, 1.0), 1.3)
	var trim_base_color: Color = Color(0.58, 1.0, 0.68) if is_escape else Color(0.82, 0.58, 0.18)
	var trim_color: Color = trim_base_color.lerp(fog_color, fog_amount)
	var inset_base_color: Color = Color(0.12, 0.30, 0.16) if is_escape else Color(0.22, 0.08, 0.025)
	var inset_color: Color = inset_base_color.lerp(fog_color, fog_amount)
	if door_u < 0.09 or door_u > 0.91:
		var frame_warp: float = 0.0
		if not is_correct and not is_escape:
			frame_warp = sin(door_u * 41.0) * line_height * 0.012
		draw_rect(
			Rect2(draw_x, draw_start_y + frame_warp, column_width + 0.5, line_height - absf(frame_warp)),
			trim_color
		)
		return

	var rail_height: float = maxf(1.0, line_height * 0.035)
	var panel_warp: float = 0.0
	if not is_correct and not is_escape:
		panel_warp = sin(door_u * 19.0) * line_height * 0.012
	draw_rect(Rect2(draw_x, draw_start_y + line_height * 0.14 + panel_warp, column_width + 0.5, rail_height), trim_color)
	draw_rect(Rect2(draw_x, draw_start_y + line_height * 0.82 - panel_warp, column_width + 0.5, rail_height), trim_color)
	if door_u > 0.47 and door_u < 0.53:
		draw_rect(Rect2(draw_x, draw_start_y, column_width + 0.5, line_height), inset_color)
	elif door_u > 0.72 and door_u < 0.78:
		var handle_size: float = maxf(2.0, line_height * 0.045)
		draw_rect(Rect2(draw_x, draw_start_y + line_height * 0.53, column_width + 0.5, handle_size), trim_color)

	if not is_correct and not is_escape:
		var crack_color: Color = Color(0.035, 0.02, 0.015).lerp(fog_color, fog_amount)
		if door_u > 0.12 and door_u < 0.56:
			var upper_crack_y: float = draw_start_y + line_height * (0.24 + (door_u - 0.12) * 0.55)
			draw_rect(Rect2(draw_x, upper_crack_y, column_width + 0.5, maxf(1.0, line_height * 0.018)), crack_color)
		if door_u > 0.48 and door_u < 0.88:
			var lower_crack_y: float = draw_start_y + line_height * (0.70 - (door_u - 0.48) * 0.42)
			draw_rect(Rect2(draw_x, lower_crack_y, column_width + 0.5, maxf(1.0, line_height * 0.02)), crack_color)
		if door_u > 0.67 and door_u < 0.83:
			var handle_damage_y: float = draw_start_y + line_height * (0.49 + absf(door_u - 0.75) * 0.35)
			draw_rect(Rect2(draw_x, handle_damage_y, column_width + 0.5, maxf(1.0, line_height * 0.014)), crack_color)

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
				var wall_c: Color = world_map.get_minimap_tile_color(tile)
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

	# Draw enemy placeholder on minimap
	if enemy and enemy.active:
		var enemy_mini_pos: Vector2 = minimap_offset + (enemy.position * tile_sz)
		var enemy_minimap_color: Color = Color(0.24, 0.52, 0.88) if enemy.is_stunned() else enemy_placeholder_color
		draw_circle(enemy_mini_pos, tile_sz * 0.42, enemy_minimap_color)

	if boss and boss.active:
		var boss_mini_pos: Vector2 = minimap_offset + (boss.position * tile_sz)
		var boss_minimap_color: Color = boss_enraged_color if boss.is_enraged() else boss_placeholder_color
		draw_circle(boss_mini_pos, tile_sz * 0.60, boss_minimap_color)
	
	# Player direction arrow
	var dir_vec: Vector2 = Vector2(cos(player.angle), sin(player.angle)) * (tile_sz * 1.2)
	draw_line(player_mini_pos, player_mini_pos + dir_vec, Color(1.0, 0.2, 0.2, 1.0), 2.0)
