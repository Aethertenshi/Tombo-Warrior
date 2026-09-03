class_name Enemy
extends RefCounted

var position: Vector2
var move_speed: float = 1.65
var collision_radius: float = 0.28
var stop_distance: float = 0.65
var attack_range: float = 0.9
var attack_damage: int = 15
var attack_cooldown: float = 1.0
var attack_cooldown_remaining: float = 0.0
var stun_time_remaining: float = 0.0
var active: bool = false


func _init(start_position: Vector2 = Vector2(7.5, 2.5)) -> void:
	position = start_position


func reset(start_position: Vector2, should_be_active: bool) -> void:
	position = start_position
	active = should_be_active
	attack_cooldown_remaining = 0.0
	stun_time_remaining = 0.0


func update(delta: float, target_position: Vector2, world_map: WorldMap) -> void:
	if not active:
		return

	attack_cooldown_remaining = maxf(0.0, attack_cooldown_remaining - delta)
	if stun_time_remaining > 0.0:
		stun_time_remaining = maxf(0.0, stun_time_remaining - delta)
		return

	var to_target: Vector2 = target_position - position
	var distance_squared: float = to_target.length_squared()
	if distance_squared <= stop_distance * stop_distance:
		return

	var distance: float = sqrt(distance_squared)
	var travel_distance: float = minf(move_speed * delta, distance - stop_distance)
	var delta_move: Vector2 = (to_target / distance) * travel_distance
	_move_and_slide(delta_move, world_map)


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
