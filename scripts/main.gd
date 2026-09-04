class_name MainGame
extends Control

const DoorData = preload("res://scripts/door_data.gd")
const GameState = preload("res://scripts/game_state.gd")
const Boss = preload("res://scripts/boss.gd")

@onready var raycaster: Raycaster = $Raycaster
@onready var fps_label: Label = $UI/TopRight/FPSLabel
@onready var stats_label: Label = $UI/TopRight/StatsLabel
@onready var help_panel: PanelContainer = $UI/HelpPanel
@onready var interaction_label: Label = $UI/InteractionLabel
@onready var health_label: Label = $UI/HealthLabel
@onready var hit_label: Label = $UI/HitLabel
@onready var boss_health_bar: ProgressBar = $UI/BossHealthBar
@onready var results_panel: PanelContainer = $UI/ResultsPanel
@onready var result_title_label: Label = $UI/ResultsPanel/Margin/Content/ResultTitleLabel
@onready var result_stats_label: Label = $UI/ResultsPanel/Margin/Content/ResultStatsLabel

const DOOR_REROLL_SECONDS: float = 28.0
const DOOR_REROLL_WARNING_SECONDS: float = 5.0
const DOOR_INTERACTION_DISTANCE: float = 1.65
const DOOR_MINIMUM_FACING_DOT: float = 0.72
const CHOICE_FEEDBACK_SECONDS: float = 1.4
const HIT_FEEDBACK_SECONDS: float = 0.3
const BATON_ATTACK_RANGE: float = 1.2
const BATON_ATTACK_COOLDOWN: float = 0.8
const BATON_STUN_DURATION: float = 1.0
const BATON_BOSS_DAMAGE: int = 10
const BATON_MINIMUM_FACING_DOT: float = 0.35
const BATON_FEEDBACK_SECONDS: float = 0.55

var game_state: GameState
var world_map: WorldMap
var player: Player
var enemy: Enemy
var boss: Boss

var door_reroll_time_remaining: float = DOOR_REROLL_SECONDS
var choice_feedback_time_remaining: float = 0.0
var choice_feedback_text: String = ""
var hit_feedback_time_remaining: float = 0.0
var baton_attack_cooldown_remaining: float = 0.0
var door_reroll_warning_shown: bool = false

var resolution_presets: Array[int] = [160, 320, 640, 1152]
var current_res_index: int = 1


func _ready() -> void:
	game_state = GameState.new()
	world_map = WorldMap.new()
	player = Player.new(world_map.get_spawn_position(), world_map.get_spawn_angle())
	enemy = Enemy.new(world_map.get_enemy_spawn_position())
	boss = Boss.new(world_map.get_boss_spawn_position())
	raycaster.setup(world_map, player, enemy, boss)
	raycaster.ray_count = resolution_presets[current_res_index]
	_set_mouse_capture(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and player.mouse_captured:
		if game_state.status == GameState.Status.PLAYING or game_state.status == GameState.Status.BOSS_FIGHT:
			player.handle_mouse_motion(event.relative.x)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if not player.mouse_captured:
				_set_mouse_capture(true)
			elif game_state.status == GameState.Status.PLAYING or game_state.status == GameState.Status.BOSS_FIGHT:
				_try_baton_attack()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER and _is_terminal_status():
			_restart_game()
		elif event.is_action_pressed("interact"):
			_try_interact_with_door()
		elif event.keycode == KEY_ESCAPE:
			_set_mouse_capture(false)
		elif event.keycode == KEY_M:
			raycaster.show_minimap = not raycaster.show_minimap
		elif event.keycode == KEY_R:
			_cycle_resolution()
		elif event.keycode == KEY_H or event.keycode == KEY_F1:
			help_panel.visible = not help_panel.visible


func _process(delta: float) -> void:
	game_state.advance_elapsed_time(delta)
	match game_state.status:
		GameState.Status.PLAYING:
			_update_playing(delta)
		GameState.Status.BOSS_FIGHT:
			_update_boss_fight(delta)

	choice_feedback_time_remaining = maxf(0.0, choice_feedback_time_remaining - delta)
	hit_feedback_time_remaining = maxf(0.0, hit_feedback_time_remaining - delta)
	if _is_terminal_status() and player.mouse_captured:
		_set_mouse_capture(false)
	_update_ui()


func _update_playing(delta: float) -> void:
	baton_attack_cooldown_remaining = maxf(0.0, baton_attack_cooldown_remaining - delta)
	player.update(delta, world_map)
	enemy.update(delta, player.position, world_map)
	_apply_player_damage(enemy.try_attack(player.position))
	_update_door_timer(delta)


func _update_boss_fight(delta: float) -> void:
	baton_attack_cooldown_remaining = maxf(0.0, baton_attack_cooldown_remaining - delta)
	player.update(delta, world_map)
	_apply_player_damage(boss.update(delta, player.position, world_map))


func _apply_player_damage(damage: int) -> void:
	if damage <= 0:
		return
	game_state.apply_damage(damage)
	hit_feedback_time_remaining = HIT_FEEDBACK_SECONDS


func _update_door_timer(delta: float) -> void:
	if game_state.status != GameState.Status.PLAYING or not world_map.can_reroll_doors():
		return

	door_reroll_time_remaining -= delta
	if door_reroll_time_remaining <= 0.0:
		world_map.reroll_door_identities()
		door_reroll_time_remaining = DOOR_REROLL_SECONDS
		door_reroll_warning_shown = false
		choice_feedback_text = "DOORS REROLLED — OBSERVE AGAIN"
		choice_feedback_time_remaining = CHOICE_FEEDBACK_SECONDS
	elif door_reroll_time_remaining <= DOOR_REROLL_WARNING_SECONDS and not door_reroll_warning_shown:
		door_reroll_warning_shown = true
		choice_feedback_text = "DOORS SHIFTING SOON"
		choice_feedback_time_remaining = CHOICE_FEEDBACK_SECONDS


func _try_interact_with_door() -> void:
	if game_state.status != GameState.Status.PLAYING:
		return

	var selected_door: DoorData = _get_interactable_door()
	if selected_door == null:
		choice_feedback_text = "Move closer and face a door"
		choice_feedback_time_remaining = CHOICE_FEEDBACK_SECONDS
		return

	if selected_door.kind == DoorData.Kind.ESCAPE:
		game_state.complete_escape()
		enemy.reset(world_map.get_enemy_spawn_position(), false)
		choice_feedback_text = "ESCAPED"
		choice_feedback_time_remaining = CHOICE_FEEDBACK_SECONDS
		return

	var was_correct: bool = selected_door.is_correct
	game_state.register_door_choice(was_correct)
	if was_correct:
		choice_feedback_text = "CORRECT — CLOSER TO ESCAPE"
	else:
		choice_feedback_text = "WRONG — SOMETHING FOLLOWED YOU"
	choice_feedback_time_remaining = CHOICE_FEEDBACK_SECONDS
	_reset_room(not was_correct)


func _reset_room(activate_enemy: bool) -> void:
	if game_state.status == GameState.Status.BOSS_FIGHT:
		world_map.build_boss_room()
		activate_enemy = false
		choice_feedback_text = "BOSS ROOM REACHED"
	elif game_state.current_level <= GameState.ESCAPE_LEVEL:
		world_map.build_escape_room()
		activate_enemy = false
		choice_feedback_text = "ESCAPE DOOR APPEARED"
	else:
		world_map.rebuild_room()

	player.position = world_map.get_spawn_position()
	player.angle = world_map.get_spawn_angle()
	enemy.reset(world_map.get_enemy_spawn_position(), activate_enemy)
	boss.reset(
		world_map.get_boss_spawn_position(),
		game_state.status == GameState.Status.BOSS_FIGHT
	)
	door_reroll_time_remaining = DOOR_REROLL_SECONDS
	door_reroll_warning_shown = false


func _try_baton_attack() -> void:
	if game_state.status != GameState.Status.PLAYING and game_state.status != GameState.Status.BOSS_FIGHT:
		return
	if baton_attack_cooldown_remaining > 0.0:
		return

	baton_attack_cooldown_remaining = BATON_ATTACK_COOLDOWN
	if game_state.status == GameState.Status.BOSS_FIGHT:
		_try_baton_attack_boss()
		return

	var stunned_enemy: bool = false
	if enemy.active and _is_in_baton_arc(enemy.position):
		enemy.apply_stun(BATON_STUN_DURATION)
		stunned_enemy = true

	choice_feedback_text = "STUNNED" if stunned_enemy else "SWING"
	choice_feedback_time_remaining = BATON_FEEDBACK_SECONDS


func _try_baton_attack_boss() -> void:
	if not boss.active or not _is_in_baton_arc(boss.position):
		choice_feedback_text = "SWING"
		choice_feedback_time_remaining = BATON_FEEDBACK_SECONDS
		return

	var defeated: bool = boss.take_damage(BATON_BOSS_DAMAGE)
	if defeated:
		game_state.complete_boss_fight()
		choice_feedback_text = "BOSS DEFEATED"
		choice_feedback_time_remaining = CHOICE_FEEDBACK_SECONDS
	else:
		choice_feedback_text = "BOSS -%d" % BATON_BOSS_DAMAGE
		choice_feedback_time_remaining = BATON_FEEDBACK_SECONDS


func _is_in_baton_arc(target_position: Vector2) -> bool:
	var to_target: Vector2 = target_position - player.position
	var distance_squared: float = to_target.length_squared()
	if distance_squared > BATON_ATTACK_RANGE * BATON_ATTACK_RANGE:
		return false
	if distance_squared <= 0.0001:
		return true

	var player_forward: Vector2 = Vector2(cos(player.angle), sin(player.angle))
	return player_forward.dot(to_target.normalized()) >= BATON_MINIMUM_FACING_DOT


func _get_interactable_door() -> DoorData:
	var player_forward: Vector2 = Vector2(cos(player.angle), sin(player.angle))
	var closest_door: DoorData = null
	var closest_distance_squared: float = INF
	for door: DoorData in world_map.doors:
		if not door.can_interact(
			player.position,
			player_forward,
			DOOR_INTERACTION_DISTANCE,
			DOOR_MINIMUM_FACING_DOT
		):
			continue

		var distance_squared: float = player.position.distance_squared_to(door.get_interaction_point())
		if distance_squared < closest_distance_squared:
			closest_distance_squared = distance_squared
			closest_door = door
	return closest_door


func _restart_game() -> void:
	game_state.reset()
	world_map.rebuild_room()
	player.position = world_map.get_spawn_position()
	player.angle = world_map.get_spawn_angle()
	enemy.reset(world_map.get_enemy_spawn_position(), false)
	boss.reset(world_map.get_boss_spawn_position(), false)
	door_reroll_time_remaining = DOOR_REROLL_SECONDS
	door_reroll_warning_shown = false
	choice_feedback_time_remaining = 0.0
	choice_feedback_text = ""
	hit_feedback_time_remaining = 0.0
	baton_attack_cooldown_remaining = 0.0
	results_panel.visible = false
	_set_mouse_capture(true)


func _is_terminal_status() -> bool:
	return (
		game_state.status == GameState.Status.ESCAPED
		or game_state.status == GameState.Status.WON
		or game_state.status == GameState.Status.LOST
	)


func _get_result_title() -> String:
	match game_state.status:
		GameState.Status.ESCAPED:
			return "ESCAPED"
		GameState.Status.WON:
			return "BOSS DEFEATED"
		GameState.Status.LOST:
			return "YOU DIED"
		_:
			return ""


func _format_elapsed_time() -> String:
	var total_seconds: int = int(floor(game_state.elapsed_time_seconds))
	var minutes: int = total_seconds / 60
	var seconds: int = total_seconds % 60
	return "%02d:%02d" % [minutes, seconds]


func _update_ui() -> void:
	fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	health_label.text = "HP: %d / %d" % [game_state.health, game_state.max_health]
	hit_label.visible = hit_feedback_time_remaining > 0.0
	boss_health_bar.visible = game_state.status == GameState.Status.BOSS_FIGHT and boss.active
	boss_health_bar.max_value = float(boss.max_health)
	boss_health_bar.value = float(boss.health)
	results_panel.visible = _is_terminal_status()
	if results_panel.visible:
		result_title_label.text = _get_result_title()
		result_stats_label.text = "Correct doors: %d\nWrong doors: %d\nTime: %s" % [
			game_state.correct_choice_count,
			game_state.wrong_choice_count,
			_format_elapsed_time(),
		]
	var deg_angle: float = rad_to_deg(player.angle)
	var reroll_text: String = "%.1fs" % door_reroll_time_remaining if world_map.can_reroll_doors() else "--"
	stats_label.text = "Tombo-Warrior Door Slice\nLevel: %+d  Status: %s\nCorrect: %d  Wrong: %d\nDoor reroll: %s\nEnemy: %s\nPos: (%.2f, %.2f)  Angle: %.1f°\nRays: %d (%s)" % [
		game_state.current_level,
		game_state.get_status_name(),
		game_state.correct_choice_count,
		game_state.wrong_choice_count,
		reroll_text,
		"ACTIVE" if enemy.active else "inactive",
		player.position.x,
		player.position.y,
		deg_angle,
		raycaster.ray_count,
		_get_res_name(current_res_index),
	]

	if _is_terminal_status():
		interaction_label.visible = false
	elif choice_feedback_time_remaining > 0.0:
		interaction_label.text = choice_feedback_text
		interaction_label.visible = true
	elif game_state.status != GameState.Status.PLAYING:
		interaction_label.text = game_state.get_status_name()
		interaction_label.visible = true
	else:
		var nearby_door: DoorData = _get_interactable_door()
		interaction_label.text = "[E] Open door" if nearby_door != null else ""
		interaction_label.visible = nearby_door != null


func _set_mouse_capture(captured: bool) -> void:
	player.mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _cycle_resolution() -> void:
	current_res_index = (current_res_index + 1) % resolution_presets.size()
	raycaster.ray_count = resolution_presets[current_res_index]


func _get_res_name(index: int) -> String:
	match index:
		0:
			return "Retro"
		1:
			return "Standard"
		2:
			return "High"
		3:
			return "Ultra"
		_:
			return "Custom"
