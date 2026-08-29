class_name MainGame
extends Control

@onready var raycaster: Raycaster = $Raycaster
@onready var ui_container: Control = $UI
@onready var fps_label: Label = $UI/TopRight/FPSLabel
@onready var stats_label: Label = $UI/TopRight/StatsLabel
@onready var help_panel: PanelContainer = $UI/HelpPanel

var world_map: WorldMap
var player: Player

var resolution_presets: Array[int] = [160, 320, 640, 1152]
var current_res_index: int = 1 # 320 rays

func _ready() -> void:
	# Initialize WorldMap and Player at a good starting location
	world_map = WorldMap.new()
	player = Player.new(Vector2(2.5, 2.5), 0.0)
	
	raycaster.setup(world_map, player)
	raycaster.ray_count = resolution_presets[current_res_index]

	# Capture mouse at start
	_set_mouse_capture(true)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and player.mouse_captured:
		player.handle_mouse_motion(event.relative.x)
	
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if not player.mouse_captured:
				_set_mouse_capture(true)

	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			_set_mouse_capture(false)
		elif event.keycode == KEY_M:
			raycaster.show_minimap = not raycaster.show_minimap
		elif event.keycode == KEY_R:
			_cycle_resolution()
		elif event.keycode == KEY_H or event.keycode == KEY_F1:
			help_panel.visible = not help_panel.visible

func _set_mouse_capture(captured: bool) -> void:
	player.mouse_captured = captured
	if captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _cycle_resolution() -> void:
	current_res_index = (current_res_index + 1) % resolution_presets.size()
	raycaster.ray_count = resolution_presets[current_res_index]

func _process(delta: float) -> void:
	# Update player movement and collision
	player.update(delta, world_map)

	# Update UI stats
	if fps_label:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	
	if stats_label:
		var deg_angle: float = rad_to_deg(player.angle)
		stats_label.text = "Pos: (%.2f, %.2f)\nAngle: %.1f°\nRays: %d (%s)" % [
			player.position.x,
			player.position.y,
			deg_angle,
			raycaster.ray_count,
			_get_res_name(current_res_index)
		]

func _get_res_name(idx: int) -> String:
	match idx:
		0: return "Retro"
		1: return "Standard"
		2: return "High"
		3: return "Ultra"
		_: return "Custom"
