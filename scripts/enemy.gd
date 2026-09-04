class_name Enemy
extends RefCounted

const INVALID_CELL: Vector2i = Vector2i(-1000, -1000)

var position: Vector2
var move_speed: float = 1.65
var collision_radius: float = 0.28
var stop_distance: float = 0.65
var attack_range: float = 0.9
var attack_damage: int = 15
var attack_cooldown: float = 1.0
var attack_cooldown_remaining: float = 0.0
var stun_time_remaining: float = 0.0
var repath_interval: float = 0.45
var waypoint_tolerance: float = 0.08
var active: bool = false

var path: Array[Vector2i] = []
var path_index: int = 0
var path_rebuild_count: int = 0
var _repath_time_remaining: float = 0.0
var _last_target_cell: Vector2i = INVALID_CELL


func _init(start_position: Vector2 = Vector2(7.5, 2.5)) -> void:
	position = start_position


func reset(start_position: Vector2, should_be_active: bool) -> void:
	position = start_position
	active = should_be_active
	attack_cooldown_remaining = 0.0
	stun_time_remaining = 0.0
	path.clear()
	path_index = 0
	path_rebuild_count = 0
	_repath_time_remaining = 0.0
	_last_target_cell = INVALID_CELL


func update(delta: float, target_position: Vector2, world_map: WorldMap) -> void:
	if not active:
		return

	attack_cooldown_remaining = maxf(0.0, attack_cooldown_remaining - delta)
	if stun_time_remaining > 0.0:
		stun_time_remaining = maxf(0.0, stun_time_remaining - delta)
		return

	_repath_time_remaining = maxf(0.0, _repath_time_remaining - delta)
	var current_cell: Vector2i = _world_to_cell(position)
	var target_cell: Vector2i = _world_to_cell(target_position)
	var path_invalid: bool = (
		path_index < path.size()
		and not world_map.is_walkable_cell(path[path_index])
	)
	var path_finished_away_from_target: bool = path_index >= path.size() and current_cell != target_cell
	if (
		target_cell != _last_target_cell
		or path_invalid
		or path_finished_away_from_target
		or _repath_time_remaining <= 0.0
	):
		_rebuild_path(current_cell, target_cell, world_map)

	if current_cell == target_cell:
		_move_toward_point(target_position, delta, stop_distance, world_map)
		return

	_advance_reached_waypoints()
	if path_index >= path.size():
		return

	var waypoint: Vector2 = _cell_center(path[path_index])
	_move_toward_point(waypoint, delta, 0.0, world_map)
	_advance_reached_waypoints()


func try_attack(target_position: Vector2) -> int:
	if not active or is_stunned() or attack_cooldown_remaining > 0.0:
		return 0
	if position.distance_squared_to(target_position) > attack_range * attack_range:
		return 0

	attack_cooldown_remaining = attack_cooldown
	return attack_damage


func apply_stun(duration: float) -> void:
	if active and duration > 0.0:
		stun_time_remaining = maxf(stun_time_remaining, duration)


func is_stunned() -> bool:
	return stun_time_remaining > 0.0


func _rebuild_path(
	current_cell: Vector2i,
	target_cell: Vector2i,
	world_map: WorldMap
) -> void:
	path = world_map.find_path(current_cell, target_cell)
	path_index = 0
	path_rebuild_count += 1
	_repath_time_remaining = repath_interval
	_last_target_cell = target_cell


func _advance_reached_waypoints() -> void:
	var tolerance_squared: float = waypoint_tolerance * waypoint_tolerance
	while path_index < path.size():
		var waypoint: Vector2 = _cell_center(path[path_index])
		if position.distance_squared_to(waypoint) > tolerance_squared:
			break
		path_index += 1


func _move_toward_point(
	target_position: Vector2,
	delta: float,
	stop_at_distance: float,
	world_map: WorldMap
) -> void:
	var to_target: Vector2 = target_position - position
	var distance_squared: float = to_target.length_squared()
	if distance_squared <= stop_at_distance * stop_at_distance or distance_squared <= 0.000001:
		return

	var distance: float = sqrt(distance_squared)
	var travel_distance: float = minf(move_speed * delta, distance - stop_at_distance)
	var delta_move: Vector2 = (to_target / distance) * travel_distance
	_move_and_slide(delta_move, world_map)


func _move_and_slide(delta_move: Vector2, world_map: WorldMap) -> void:
	if absf(delta_move.x) > 0.00001:
		var target_x: float = position.x + delta_move.x
		var check_x: float = target_x + (collision_radius if delta_move.x > 0.0 else -collision_radius)
		var blocked_x: bool = false

		for offset_y: float in [-collision_radius, 0.0, collision_radius]:
			if world_map.is_wall(int(floor(check_x)), int(floor(position.y + offset_y))):
				blocked_x = true
				break

		if not blocked_x:
			position.x = target_x

	if absf(delta_move.y) > 0.00001:
		var target_y: float = position.y + delta_move.y
		var check_y: float = target_y + (collision_radius if delta_move.y > 0.0 else -collision_radius)
		var blocked_y: bool = false

		for offset_x: float in [-collision_radius, 0.0, collision_radius]:
			if world_map.is_wall(int(floor(position.x + offset_x)), int(floor(check_y))):
				blocked_y = true
				break

		if not blocked_y:
			position.y = target_y


func _world_to_cell(world_position: Vector2) -> Vector2i:
	return Vector2i(int(floor(world_position.x)), int(floor(world_position.y)))


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)
