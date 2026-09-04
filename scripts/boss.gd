class_name Boss
extends RefCounted

enum CombatState {
	CHASE,
	WINDUP,
	STRIKE,
	RECOVERY,
}

var position: Vector2
var max_health: int = 100
var health: int = 100
var move_speed: float = 1.1
var enraged_move_speed: float = 1.55
var collision_radius: float = 0.38
var stop_distance: float = 0.75
var strike_range: float = 1.25
var attack_damage: int = 20
var windup_duration: float = 0.55
var recovery_duration: float = 0.75
var enraged_windup_duration: float = 0.35
var enraged_recovery_duration: float = 0.5
var enraged_lunge_distance: float = 0.65
var active: bool = false

var combat_state: CombatState = CombatState.CHASE
var state_time_remaining: float = 0.0
var _state_duration: float = 0.0
var _strike_direction: Vector2 = Vector2.ZERO


func _init(start_position: Vector2 = Vector2(9.5, 4.5)) -> void:
	position = start_position


func reset(start_position: Vector2, should_be_active: bool) -> void:
	position = start_position
	health = max_health
	active = should_be_active
	combat_state = CombatState.CHASE
	state_time_remaining = 0.0
	_state_duration = 0.0
	_strike_direction = Vector2.ZERO


func update(delta: float, target_position: Vector2, world_map: WorldMap) -> int:
	if not active:
		return 0

	match combat_state:
		CombatState.CHASE:
			_update_chase(delta, target_position, world_map)
		CombatState.WINDUP:
			_update_windup(delta)
		CombatState.STRIKE:
			return _resolve_strike(target_position, world_map)
		CombatState.RECOVERY:
			_update_recovery(delta)
	return 0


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


func is_winding_up() -> bool:
	return active and combat_state == CombatState.WINDUP


func get_windup_pulse() -> float:
	if not is_winding_up() or _state_duration <= 0.0:
		return 0.0
	var progress: float = 1.0 - clampf(state_time_remaining / _state_duration, 0.0, 1.0)
	return 0.5 + sin(progress * TAU * 3.0) * 0.5


func get_current_move_speed() -> float:
	return enraged_move_speed if is_enraged() else move_speed


func get_current_windup_duration() -> float:
	return enraged_windup_duration if is_enraged() else windup_duration


func get_current_recovery_duration() -> float:
	return enraged_recovery_duration if is_enraged() else recovery_duration


func get_combat_state_name() -> String:
	match combat_state:
		CombatState.CHASE:
			return "CHASE"
		CombatState.WINDUP:
			return "WINDUP"
		CombatState.STRIKE:
			return "STRIKE"
		CombatState.RECOVERY:
			return "RECOVERY"
		_:
			return "UNKNOWN"


func _update_chase(delta: float, target_position: Vector2, world_map: WorldMap) -> void:
	var to_target: Vector2 = target_position - position
	var distance_squared: float = to_target.length_squared()
	if distance_squared <= strike_range * strike_range:
		_begin_windup(to_target)
		return

	var distance: float = sqrt(distance_squared)
	var travel_distance: float = minf(get_current_move_speed() * delta, distance - stop_distance)
	var delta_move: Vector2 = (to_target / distance) * travel_distance
	_move_and_slide(delta_move, world_map)

	to_target = target_position - position
	if to_target.length_squared() <= strike_range * strike_range:
		_begin_windup(to_target)


func _begin_windup(to_target: Vector2) -> void:
	combat_state = CombatState.WINDUP
	_state_duration = get_current_windup_duration()
	state_time_remaining = _state_duration
	_strike_direction = to_target.normalized() if to_target.length_squared() > 0.0001 else Vector2.ZERO


func _update_windup(delta: float) -> void:
	state_time_remaining = maxf(0.0, state_time_remaining - delta)
	if state_time_remaining <= 0.0:
		combat_state = CombatState.STRIKE


func _resolve_strike(target_position: Vector2, world_map: WorldMap) -> int:
	if is_enraged() and _strike_direction != Vector2.ZERO:
		_move_and_slide(_strike_direction * enraged_lunge_distance, world_map)

	var damage: int = 0
	if position.distance_squared_to(target_position) <= strike_range * strike_range:
		damage = attack_damage

	combat_state = CombatState.RECOVERY
	_state_duration = get_current_recovery_duration()
	state_time_remaining = _state_duration
	return damage


func _update_recovery(delta: float) -> void:
	state_time_remaining = maxf(0.0, state_time_remaining - delta)
	if state_time_remaining <= 0.0:
		combat_state = CombatState.CHASE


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
