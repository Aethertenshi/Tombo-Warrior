class_name Boss
extends RefCounted

var position: Vector2
var max_health: int = 100
var health: int = 100
var move_speed: float = 1.1
var enraged_move_speed: float = 1.55
var collision_radius: float = 0.38
var stop_distance: float = 0.75
var attack_range: float = 1.0
var attack_damage: int = 20
var attack_cooldown: float = 1.25
var enraged_attack_cooldown: float = 0.75
var attack_cooldown_remaining: float = 0.0
var active: bool = false


func _init(start_position: Vector2 = Vector2(9.5, 4.5)) -> void:
	position = start_position


func reset(start_position: Vector2, should_be_active: bool) -> void:
	position = start_position
	health = max_health
	attack_cooldown_remaining = 0.0
	active = should_be_active


func update(delta: float, target_position: Vector2, world_map: WorldMap) -> void:
	if not active:
		return

	attack_cooldown_remaining = maxf(0.0, attack_cooldown_remaining - delta)
	var to_target: Vector2 = target_position - position
	var distance_squared: float = to_target.length_squared()
	if distance_squared <= stop_distance * stop_distance:
		return

	var distance: float = sqrt(distance_squared)
	var travel_distance: float = minf(get_current_move_speed() * delta, distance - stop_distance)
	var delta_move: Vector2 = (to_target / distance) * travel_distance
	_move_and_slide(delta_move, world_map)


func try_attack(target_position: Vector2) -> int:
	if not active or attack_cooldown_remaining > 0.0:
		return 0
	if position.distance_squared_to(target_position) > attack_range * attack_range:
		return 0

	attack_cooldown_remaining = get_current_attack_cooldown()
	return attack_damage


func take_damage(amount: int) -> bool:
	if not active or amount <= 0:
		return false

	health = maxi(0, health - amount)
	if health == 0:
		active = false
		return true
	return false


func is_enraged() -> bool:
	return health < max_health / 2


func get_current_move_speed() -> float:
	return enraged_move_speed if is_enraged() else move_speed


func get_current_attack_cooldown() -> float:
	return enraged_attack_cooldown if is_enraged() else attack_cooldown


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
