extends CharacterBody3D

signal health_changed(current_hp: float, max_hp: float)
signal died

const MIN_AIM_LENGTH_SQUARED: float = 0.0001

@export_group("Movement")
@export var move_speed: float = 7.0
@export var acceleration: float = 25.0
@export var friction: float = 30.0
@export var rotation_speed: float = 15.0

@export_group("Stats")
@export var max_health: float = 100.0

@export_group("Camera Settings")
@export var camera_distance: float = 9.5
@export var camera_pitch_deg: float = -30.0
@export var camera_yaw_deg: float = 45.0
@export var camera_fov: float = 40.0
@export var is_camera_relative_movement: bool = true
@export var camera_follow_speed: float = 10.0
@export var camera_target_height: float = 0.75

@onready var sprite_3d: Sprite3D = $Visuals/Sprite3D
@onready var camera_mount: Node3D = $CameraMount
@onready var main_camera: Camera3D = $CameraMount/MainCamera3D

var current_health: float = 0.0

var _aim_direction: Vector3 = Vector3.FORWARD
var _gravity: float = 9.8
var _has_movement_actions: bool = false
var _is_dead: bool = false


func _ready() -> void:
	current_health = maxf(max_health, 1.0)
	max_health = current_health
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_cache_input_map_state()
	_configure_camera_rig()
	_emit_health_changed()
	EventBus.player_spawned.emit(self)


func _physics_process(delta: float) -> void:
	_update_aim_direction()
	_update_rotation(delta)
	_update_movement(delta)


func _process(delta: float) -> void:
	_update_camera_follow(delta)


func take_damage(amount: float) -> void:
	if amount <= 0.0 or _is_dead:
		return

	current_health = maxf(current_health - amount, 0.0)
	_emit_health_changed()

	if is_zero_approx(current_health):
		_is_dead = true
		died.emit()


func heal(amount: float) -> void:
	if amount <= 0.0 or _is_dead:
		return

	var previous_health: float = current_health
	current_health = minf(current_health + amount, max_health)
	if not is_equal_approx(previous_health, current_health):
		_emit_health_changed()


func get_aim_direction() -> Vector3:
	return _aim_direction


func _cache_input_map_state() -> void:
	_has_movement_actions = (
		InputMap.has_action("move_left")
		and InputMap.has_action("move_right")
		and InputMap.has_action("move_forward")
		and InputMap.has_action("move_backward")
	)


func _configure_camera_rig() -> void:
	var safe_distance: float = maxf(camera_distance, 0.1)
	var pitch_radians: float = deg_to_rad(clampf(camera_pitch_deg, -89.0, -1.0))
	var yaw_radians: float = deg_to_rad(camera_yaw_deg)

	camera_mount.top_level = true
	camera_mount.global_position = global_position + Vector3.UP * camera_target_height
	camera_mount.global_rotation = Vector3(0.0, yaw_radians, 0.0)
	main_camera.position = Vector3(
		0.0,
		-sin(pitch_radians) * safe_distance,
		cos(pitch_radians) * safe_distance
	)
	main_camera.rotation = Vector3(pitch_radians, 0.0, 0.0)
	main_camera.fov = clampf(camera_fov, 1.0, 179.0)
	main_camera.current = true


func _update_movement(delta: float) -> void:
	var input_direction: Vector3 = _read_movement_input()
	var target_velocity: Vector3 = input_direction * move_speed
	var horizontal_rate: float = acceleration if not input_direction.is_zero_approx() else friction

	velocity.x = move_toward(velocity.x, target_velocity.x, horizontal_rate * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, horizontal_rate * delta)

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta

	if _is_dead:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, friction * delta)

	move_and_slide()


func _read_movement_input() -> Vector3:
	var input_vector: Vector2 = Vector2.ZERO
	if _has_movement_actions:
		input_vector = Input.get_vector(
			"move_left",
			"move_right",
			"move_forward",
			"move_backward"
		)
	else:
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			input_vector.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			input_vector.x += 1.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			input_vector.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			input_vector.y += 1.0
		input_vector = input_vector.normalized()

	if not is_camera_relative_movement or not is_instance_valid(main_camera):
		return Vector3(input_vector.x, 0.0, input_vector.y)

	var camera_basis: Basis = main_camera.global_transform.basis
	var camera_back: Vector3 = Vector3(camera_basis.z.x, 0.0, camera_basis.z.z)
	var camera_right: Vector3 = Vector3(camera_basis.x.x, 0.0, camera_basis.x.z)
	if camera_back.length_squared() <= MIN_AIM_LENGTH_SQUARED:
		camera_back = Vector3.BACK
	else:
		camera_back = camera_back.normalized()
	if camera_right.length_squared() <= MIN_AIM_LENGTH_SQUARED:
		camera_right = Vector3.RIGHT
	else:
		camera_right = camera_right.normalized()

	# Input Y is negative for W/Up, so it moves opposite camera-back: camera-forward.
	var world_direction: Vector3 = camera_right * input_vector.x + camera_back * input_vector.y
	return world_direction.normalized()


func _update_aim_direction() -> void:
	if not is_instance_valid(main_camera):
		return

	var mouse_position: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = main_camera.project_ray_origin(mouse_position)
	var ray_direction: Vector3 = main_camera.project_ray_normal(mouse_position)
	var player_plane: Plane = Plane(Vector3.UP, global_position.y)
	var intersection: Variant = player_plane.intersects_ray(ray_origin, ray_direction)
	if not intersection is Vector3:
		return

	var aim_point: Vector3 = intersection
	var flat_direction: Vector3 = aim_point - global_position
	flat_direction.y = 0.0
	if flat_direction.length_squared() <= MIN_AIM_LENGTH_SQUARED:
		return

	_aim_direction = flat_direction.normalized()


func _update_rotation(delta: float) -> void:
	if _aim_direction.length_squared() <= MIN_AIM_LENGTH_SQUARED:
		return

	var target_yaw: float = atan2(-_aim_direction.x, -_aim_direction.z)
	var rotation_weight: float = clampf(rotation_speed * delta, 0.0, 1.0)
	rotation.y = lerp_angle(rotation.y, target_yaw, rotation_weight)
	_update_sprite_facing()


func _update_sprite_facing() -> void:
	var horizontal_facing: float = _aim_direction.x
	if is_instance_valid(main_camera):
		var camera_right: Vector3 = main_camera.global_transform.basis.x
		camera_right.y = 0.0
		if camera_right.length_squared() > MIN_AIM_LENGTH_SQUARED:
			camera_right = camera_right.normalized()
			horizontal_facing = _aim_direction.dot(camera_right)

	if absf(horizontal_facing) <= 0.05:
		var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
		if horizontal_velocity.length_squared() > MIN_AIM_LENGTH_SQUARED:
			if is_instance_valid(main_camera):
				var movement_right: Vector3 = main_camera.global_transform.basis.x
				movement_right.y = 0.0
				if movement_right.length_squared() > MIN_AIM_LENGTH_SQUARED:
					horizontal_facing = horizontal_velocity.dot(movement_right.normalized())
			else:
				horizontal_facing = horizontal_velocity.x

	if horizontal_facing < -0.05:
		sprite_3d.flip_h = true
	elif horizontal_facing > 0.05:
		sprite_3d.flip_h = false


func _update_camera_follow(delta: float) -> void:
	if not is_instance_valid(camera_mount):
		return

	var target_position: Vector3 = global_position + Vector3.UP * camera_target_height
	var follow_weight: float = 1.0 - exp(-camera_follow_speed * delta)
	camera_mount.global_position = camera_mount.global_position.lerp(target_position, follow_weight)


func _emit_health_changed() -> void:
	health_changed.emit(current_health, max_health)
	EventBus.player_health_changed.emit(current_health, max_health)
