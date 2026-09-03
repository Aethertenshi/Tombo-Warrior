class_name WorldMap
extends RefCounted

const DoorData = preload("res://scripts/door_data.gd")

enum RoomType {
	CHOICE,
	ESCAPE,
	BOSS,
}

const MAP_WIDTH: int = 20
const MAP_HEIGHT: int = 20

const EMPTY_TILE: int = 0
const WALL_TILE: int = 1
const ACCENT_WALL_TILE: int = 2
const BOSS_WALL_TILE: int = 3
const CORRECT_DOOR_TILE: int = 7
const WRONG_DOOR_TILE: int = 8
const ESCAPE_DOOR_TILE: int = 9

var grid: Array[PackedInt32Array] = []
var doors: Array[DoorData] = []
var room_type: RoomType = RoomType.CHOICE

var wall_colors: Dictionary[int, Color] = {
	WALL_TILE: Color(0.56, 0.48, 0.32),
	ACCENT_WALL_TILE: Color(0.34, 0.30, 0.22),
	BOSS_WALL_TILE: Color(0.38, 0.055, 0.045),
	CORRECT_DOOR_TILE: Color(0.48, 0.22, 0.08),
	WRONG_DOOR_TILE: Color(0.20, 0.075, 0.035),
	ESCAPE_DOOR_TILE: Color(0.46, 0.62, 0.38),
}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_correct_door_id: int = -1


func _init() -> void:
	_rng.randomize()
	rebuild_room()


func rebuild_room() -> void:
	room_type = RoomType.CHOICE
	grid = _create_room_grid()
	doors.clear()
	_add_door(Vector2i(9, 0), Vector2.DOWN)
	_add_door(Vector2i(MAP_WIDTH - 1, 9), Vector2.LEFT)
	_add_door(Vector2i(10, MAP_HEIGHT - 1), Vector2.UP)
	_add_door(Vector2i(0, 10), Vector2.RIGHT)
	reroll_door_identities()


func build_escape_room() -> void:
	room_type = RoomType.ESCAPE
	grid = _create_room_grid()
	doors.clear()
	_add_door(Vector2i(9, 0), Vector2.DOWN, DoorData.Kind.ESCAPE)
	doors[0].is_correct = true
	_set_grid_cell(9, 0, ESCAPE_DOOR_TILE)


func build_boss_room() -> void:
	room_type = RoomType.BOSS
	grid = _create_room_grid(BOSS_WALL_TILE, BOSS_WALL_TILE)
	doors.clear()


func reroll_door_identities() -> void:
	if room_type != RoomType.CHOICE or doors.is_empty():
		return

	var correct_door_id: int = _rng.randi_range(0, doors.size() - 1)
	if doors.size() > 1 and correct_door_id == _last_correct_door_id:
		correct_door_id = (correct_door_id + _rng.randi_range(1, doors.size() - 1)) % doors.size()

	_last_correct_door_id = correct_door_id
	for door: DoorData in doors:
		door.is_correct = door.door_id == correct_door_id
		_set_grid_cell(
			door.cell.x,
			door.cell.y,
			CORRECT_DOOR_TILE if door.is_correct else WRONG_DOOR_TILE
		)


func get_spawn_position() -> Vector2:
	return Vector2(9.5, 15.5) if room_type == RoomType.BOSS else Vector2(9.5, 9.5)


func get_spawn_angle() -> float:
	return -PI * 0.5


func get_enemy_spawn_position() -> Vector2:
	return Vector2(3.5, 3.5)


func get_boss_spawn_position() -> Vector2:
	return Vector2(9.5, 4.5)


func can_reroll_doors() -> bool:
	return room_type == RoomType.CHOICE


func get_cell(x: int, y: int) -> int:
	if x < 0 or x >= MAP_WIDTH or y < 0 or y >= MAP_HEIGHT:
		return WALL_TILE
	return grid[y][x]


func is_wall(x: int, y: int) -> bool:
	return get_cell(x, y) > EMPTY_TILE


func blocks_player(x: int, y: int) -> bool:
	return is_wall(x, y)


func is_door_tile(tile: int) -> bool:
	return tile == CORRECT_DOOR_TILE or tile == WRONG_DOOR_TILE or tile == ESCAPE_DOOR_TILE


func get_wall_color(
	wall_id: int,
	is_side_y: bool,
	distance: float,
	max_dist: float,
	fog_color: Color
) -> Color:
	var base_color: Color = wall_colors.get(wall_id, Color(0.7, 0.7, 0.7))
	if is_side_y:
		base_color = base_color.darkened(0.28)

	var fog_factor: float = clampf(distance / max_dist, 0.0, 1.0)
	fog_factor = pow(fog_factor, 1.3)
	return base_color.lerp(fog_color, fog_factor)


func _create_room_grid(
	boundary_tile: int = WALL_TILE,
	accent_tile: int = ACCENT_WALL_TILE
) -> Array[PackedInt32Array]:
	var room_grid: Array[PackedInt32Array] = []
	for y: int in range(MAP_HEIGHT):
		var row: PackedInt32Array = PackedInt32Array()
		row.resize(MAP_WIDTH)
		for x: int in range(MAP_WIDTH):
			var is_boundary: bool = x == 0 or x == MAP_WIDTH - 1 or y == 0 or y == MAP_HEIGHT - 1
			row[x] = boundary_tile if is_boundary else EMPTY_TILE
		room_grid.append(row)

	# Sparse corner details make the room readable without blocking any door route.
	_set_room_cell(room_grid, 4, 4, accent_tile)
	_set_room_cell(room_grid, 15, 4, accent_tile)
	_set_room_cell(room_grid, 4, 15, accent_tile)
	_set_room_cell(room_grid, 15, 15, accent_tile)
	return room_grid


func _add_door(
	cell: Vector2i,
	inward_normal: Vector2,
	kind: DoorData.Kind = DoorData.Kind.CHOICE
) -> void:
	var door: DoorData = DoorData.new(doors.size(), cell, inward_normal, kind)
	doors.append(door)


func _set_grid_cell(x: int, y: int, value: int) -> void:
	var row: PackedInt32Array = grid[y]
	row[x] = value
	grid[y] = row


func _set_room_cell(
	room_grid: Array[PackedInt32Array],
	x: int,
	y: int,
	value: int
) -> void:
	var row: PackedInt32Array = room_grid[y]
	row[x] = value
	room_grid[y] = row
