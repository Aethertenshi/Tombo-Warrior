class_name Player
extends RefCounted

var position: Vector2 = Vector2(2.5, 2.5)
var angle: float = 0.0 # Radians, 0 points East (+X)

var move_speed: float = 4.0
var sprint_speed: float = 6.5
var turn_speed: float = 3.0
var mouse_sensitivity: float = 0.003
var collision_radius: float = 0.25

var mouse_captured: bool = true

func _init(start_pos: Vector2 = Vector2(2.5, 2.5), start_angle: float = 0.0):
	position = start_pos
	angle = start_angle

func handle_mouse_motion(relative_x: float) -> void:
	if mouse_captured:
		angle += relative_x * mouse_sensitivity
		angle = wrapf(angle, 0.0, TAU)

func update(delta: float, world_map: WorldMap) -> void:
	# 1. Turn inputs (Mouse, Arrow keys, Q/E)
	var turn_dir: float = 0.0
	if _is_key_down(KEY_LEFT) or _is_key_down(KEY_Q) or Input.is_action_pressed("turn_left"):
		turn_dir -= 1.0
	if _is_key_down(KEY_RIGHT) or _is_key_down(KEY_E) or Input.is_action_pressed("turn_right"):
		turn_dir += 1.0
	
	angle += turn_dir * turn_speed * delta
	angle = wrapf(angle, 0.0, TAU)

	# 2. Movement inputs (WASD + Arrow Up/Down fallback)
	var move_forward: float = 0.0
	var move_strafe: float = 0.0
	
	if _is_key_down(KEY_W) or _is_key_down(KEY_UP) or Input.is_action_pressed("move_forward"):
		move_forward += 1.0
	if _is_key_down(KEY_S) or _is_key_down(KEY_DOWN) or Input.is_action_pressed("move_backward"):
		move_forward -= 1.0
	if _is_key_down(KEY_A) or Input.is_action_pressed("strafe_left"):
		move_strafe -= 1.0
	if _is_key_down(KEY_D) or Input.is_action_pressed("strafe_right"):
		move_strafe += 1.0

	var is_sprinting: bool = _is_key_down(KEY_SHIFT) or Input.is_action_pressed("sprint")
	var current_speed: float = sprint_speed if is_sprinting else move_speed

	var forward_vec: Vector2 = Vector2(cos(angle), sin(angle))
	var right_vec: Vector2 = Vector2(-sin(angle), cos(angle)) # Strafe right direction

	var move_vec: Vector2 = (forward_vec * move_forward) + (right_vec * move_strafe)
	if move_vec.length_squared() > 0.0001:
		var velocity: Vector2 = move_vec.normalized() * (current_speed * delta)
		_move_and_slide(velocity, world_map)

func _is_key_down(keycode: Key) -> bool:
	return Input.is_physical_key_pressed(keycode) or Input.is_key_pressed(keycode)

func _move_and_slide(delta_move: Vector2, world_map: WorldMap) -> void:
	# Try moving along X axis
	if absf(delta_move.x) > 0.00001:
		var target_x: float = position.x + delta_move.x
		var check_x: float = target_x + (collision_radius if delta_move.x > 0 else -collision_radius)
		
		var blocked_x: bool = false
		for offset_y in [-collision_radius, 0.0, collision_radius]:
			var check_grid_x: int = int(floor(check_x))
			var check_grid_y: int = int(floor(position.y + offset_y))
			if world_map.is_wall(check_grid_x, check_grid_y):
				blocked_x = true
				break
		
		if not blocked_x:
			position.x = target_x

	# Try moving along Y axis
	if absf(delta_move.y) > 0.00001:
		var target_y: float = position.y + delta_move.y
		var check_y: float = target_y + (collision_radius if delta_move.y > 0 else -collision_radius)
		
		var blocked_y: bool = false
		for offset_x in [-collision_radius, 0.0, collision_radius]:
			var check_grid_x: int = int(floor(position.x + offset_x))
			var check_grid_y: int = int(floor(check_y))
			if world_map.is_wall(check_grid_x, check_grid_y):
				blocked_y = true
				break
		
		if not blocked_y:
			position.y = target_y
