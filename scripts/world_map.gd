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

const PLAYER_SPAWN_CELL: Vector2i = Vector2i(9, 9)
const DEFAULT_ENEMY_SPAWN_CELL: Vector2i = Vector2i(17, 17)
const MAZE_GENERATION_RETRIES: int = 8
const MAZE_EXTRA_CONNECTIONS: int = 10
const MAZE_LOOP_ATTEMPTS: int = 160
const MIN_ENEMY_PATH_DISTANCE: int = 10
const SAFE_SPAWN_RADIUS: int = 1

const CARDINAL_DIRECTIONS: Array[Vector2i] = [
	Vector2i.RIGHT,
	Vector2i.LEFT,
	Vector2i.DOWN,
	Vector2i.UP,
]
const MAZE_STEP_DIRECTIONS: Array[Vector2i] = [
	Vector2i(2, 0),
	Vector2i(-2, 0),
	Vector2i(0, 2),
	Vector2i(0, -2),
]

const CHOICE_DOOR_COLOR: Color = Color(0.40, 0.19, 0.075)
const MINIMAP_CHOICE_DOOR_COLOR: Color = Color(0.48, 0.36, 0.22)

var grid: Array[PackedInt32Array] = []
var doors: Array[DoorData] = []
var room_type: RoomType = RoomType.CHOICE
var maze_generation_id: int = 0

var wall_colors: Dictionary[int, Color] = {
	WALL_TILE: Color(0.56, 0.48, 0.32),
	ACCENT_WALL_TILE: Color(0.34, 0.30, 0.22),
	BOSS_WALL_TILE: Color(0.38, 0.055, 0.045),
	CORRECT_DOOR_TILE: CHOICE_DOOR_COLOR,
	WRONG_DOOR_TILE: CHOICE_DOOR_COLOR,
	ESCAPE_DOOR_TILE: Color(0.46, 0.62, 0.38),
}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_correct_door_id: int = -1
var _enemy_spawn_cell: Vector2i = DEFAULT_ENEMY_SPAWN_CELL


func _init() -> void:
	_rng.randomize()
	rebuild_room()


func rebuild_room() -> void:
	room_type = RoomType.CHOICE
	var generated_valid_room: bool = false
	for _attempt: int in range(MAZE_GENERATION_RETRIES):
		grid = _generate_choice_maze()
		_configure_choice_doors()
		_enemy_spawn_cell = _select_enemy_spawn_cell()
		if validate_choice_room():
			generated_valid_room = true
			break

	if not generated_valid_room:
		grid = _create_fallback_choice_grid()
		_configure_choice_doors()
		_enemy_spawn_cell = _select_enemy_spawn_cell()
		if not validate_choice_room():
			push_error("WorldMap fallback room failed connectivity validation.")

	maze_generation_id += 1
	reroll_door_identities()


func build_escape_room() -> void:
	room_type = RoomType.ESCAPE
	grid = _create_open_room_grid()
	doors.clear()
	_add_door(Vector2i(9, 0), Vector2.DOWN, DoorData.Kind.ESCAPE)
	doors[0].is_correct = true
	_set_grid_cell(grid, 9, 0, ESCAPE_DOOR_TILE)


func build_boss_room() -> void:
	room_type = RoomType.BOSS
	grid = _create_open_room_grid(BOSS_WALL_TILE, BOSS_WALL_TILE)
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
			grid,
			door.cell.x,
			door.cell.y,
			CORRECT_DOOR_TILE if door.is_correct else WRONG_DOOR_TILE
		)


func get_spawn_position() -> Vector2:
	var spawn_cell: Vector2i = Vector2i(9, 15) if room_type == RoomType.BOSS else PLAYER_SPAWN_CELL
	return _cell_center(spawn_cell)


func get_spawn_angle() -> float:
	return -PI * 0.5


func get_enemy_spawn_position() -> Vector2:
	return _cell_center(_enemy_spawn_cell)


func get_boss_spawn_position() -> Vector2:
	return Vector2(9.5, 4.5)


func can_reroll_doors() -> bool:
	return room_type == RoomType.CHOICE


func get_cell(x: int, y: int) -> int:
	if x < 0 or x >= MAP_WIDTH or y < 0 or y >= MAP_HEIGHT:
		return WALL_TILE
	return grid[y][x]


func is_walkable_cell(cell: Vector2i) -> bool:
	return get_cell(cell.x, cell.y) == EMPTY_TILE


func is_wall(x: int, y: int) -> bool:
	return get_cell(x, y) > EMPTY_TILE


func blocks_player(x: int, y: int) -> bool:
	return is_wall(x, y)


func is_door_tile(tile: int) -> bool:
	return tile == CORRECT_DOOR_TILE or tile == WRONG_DOOR_TILE or tile == ESCAPE_DOOR_TILE


func get_minimap_tile_color(tile: int) -> Color:
	if tile == CORRECT_DOOR_TILE or tile == WRONG_DOOR_TILE:
		return MINIMAP_CHOICE_DOOR_COLOR
	return wall_colors.get(tile, Color(0.7, 0.7, 0.7))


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


func find_path(start_cell: Vector2i, goal_cell: Vector2i) -> Array[Vector2i]:
	var empty_path: Array[Vector2i] = []
	if not is_walkable_cell(start_cell) or not is_walkable_cell(goal_cell):
		return empty_path
	if start_cell == goal_cell:
		return empty_path

	var parents: Dictionary[Vector2i, Vector2i] = {}
	var reachable_cells: Array[Vector2i] = []
	_build_bfs_tree(start_cell, parents, reachable_cells)
	if not parents.has(goal_cell):
		return empty_path
	return _reconstruct_path(start_cell, goal_cell, parents)


func validate_choice_room() -> bool:
	if room_type != RoomType.CHOICE or doors.size() != 4:
		return false
	if not is_walkable_cell(PLAYER_SPAWN_CELL) or not is_walkable_cell(_enemy_spawn_cell):
		return false

	var parents: Dictionary[Vector2i, Vector2i] = {}
	var reachable_cells: Array[Vector2i] = []
	_build_bfs_tree(PLAYER_SPAWN_CELL, parents, reachable_cells)
	if not parents.has(_enemy_spawn_cell):
		return false
	if _get_tree_distance(_enemy_spawn_cell, PLAYER_SPAWN_CELL, parents) < MIN_ENEMY_PATH_DISTANCE:
		return false

	for door: DoorData in doors:
		if not is_door_tile(get_cell(door.cell.x, door.cell.y)):
			return false
		var approach_cell: Vector2i = door.get_interaction_cell()
		if not is_walkable_cell(approach_cell) or not parents.has(approach_cell):
			return false
		if _count_walkable_neighbors(approach_cell) < 1:
			return false
	return true


func _generate_choice_maze() -> Array[PackedInt32Array]:
	var maze_grid: Array[PackedInt32Array] = _create_filled_grid(WALL_TILE)
	var stack: Array[Vector2i] = [PLAYER_SPAWN_CELL]
	_set_grid_cell(maze_grid, PLAYER_SPAWN_CELL.x, PLAYER_SPAWN_CELL.y, EMPTY_TILE)

	while not stack.is_empty():
		var current: Vector2i = stack.back()
		var candidates: Array[Vector2i] = []
		for direction: Vector2i in MAZE_STEP_DIRECTIONS:
			var next_cell: Vector2i = current + direction
			if _is_maze_node(next_cell) and _get_grid_cell(maze_grid, next_cell.x, next_cell.y) == WALL_TILE:
				candidates.append(next_cell)

		if candidates.is_empty():
			stack.pop_back()
			continue

		var next_cell: Vector2i = candidates[_rng.randi_range(0, candidates.size() - 1)]
		var between_cell: Vector2i = current + (next_cell - current) / 2
		_set_grid_cell(maze_grid, between_cell.x, between_cell.y, EMPTY_TILE)
		_set_grid_cell(maze_grid, next_cell.x, next_cell.y, EMPTY_TILE)
		stack.append(next_cell)

	_add_maze_loops(maze_grid)
	_open_safe_spawn_area(maze_grid)
	_open_choice_door_approaches(maze_grid)
	return maze_grid


func _add_maze_loops(maze_grid: Array[PackedInt32Array]) -> void:
	var connections_added: int = 0
	for _attempt: int in range(MAZE_LOOP_ATTEMPTS):
		if connections_added >= MAZE_EXTRA_CONNECTIONS:
			break
		var x: int = _rng.randi_range(2, MAP_WIDTH - 3)
		var y: int = _rng.randi_range(2, MAP_HEIGHT - 3)
		if _get_grid_cell(maze_grid, x, y) != WALL_TILE:
			continue

		var connects_horizontal: bool = (
			_get_grid_cell(maze_grid, x - 1, y) == EMPTY_TILE
			and _get_grid_cell(maze_grid, x + 1, y) == EMPTY_TILE
		)
		var connects_vertical: bool = (
			_get_grid_cell(maze_grid, x, y - 1) == EMPTY_TILE
			and _get_grid_cell(maze_grid, x, y + 1) == EMPTY_TILE
		)
		if connects_horizontal or connects_vertical:
			_set_grid_cell(maze_grid, x, y, EMPTY_TILE)
			connections_added += 1


func _open_safe_spawn_area(maze_grid: Array[PackedInt32Array]) -> void:
	for y: int in range(PLAYER_SPAWN_CELL.y - SAFE_SPAWN_RADIUS, PLAYER_SPAWN_CELL.y + SAFE_SPAWN_RADIUS + 1):
		for x: int in range(PLAYER_SPAWN_CELL.x - SAFE_SPAWN_RADIUS, PLAYER_SPAWN_CELL.x + SAFE_SPAWN_RADIUS + 1):
			_set_grid_cell(maze_grid, x, y, EMPTY_TILE)


func _open_choice_door_approaches(maze_grid: Array[PackedInt32Array]) -> void:
	_open_inward_cells(maze_grid, Vector2i(3, 0), Vector2i.DOWN)
	_open_inward_cells(maze_grid, Vector2i(MAP_WIDTH - 1, 5), Vector2i.LEFT)
	_open_inward_cells(maze_grid, Vector2i(15, MAP_HEIGHT - 1), Vector2i.UP)
	_open_inward_cells(maze_grid, Vector2i(0, 15), Vector2i.RIGHT)


func _open_inward_cells(
	maze_grid: Array[PackedInt32Array],
	door_cell: Vector2i,
	inward_direction: Vector2i
) -> void:
	for distance: int in range(1, 3):
		var cell: Vector2i = door_cell + inward_direction * distance
		_set_grid_cell(maze_grid, cell.x, cell.y, EMPTY_TILE)


func _configure_choice_doors() -> void:
	doors.clear()
	_add_door(Vector2i(3, 0), Vector2.DOWN)
	_add_door(Vector2i(MAP_WIDTH - 1, 5), Vector2.LEFT)
	_add_door(Vector2i(15, MAP_HEIGHT - 1), Vector2.UP)
	_add_door(Vector2i(0, 15), Vector2.RIGHT)
	for door: DoorData in doors:
		_set_grid_cell(grid, door.cell.x, door.cell.y, WRONG_DOOR_TILE)


func _select_enemy_spawn_cell() -> Vector2i:
	var parents: Dictionary[Vector2i, Vector2i] = {}
	var reachable_cells: Array[Vector2i] = []
	_build_bfs_tree(PLAYER_SPAWN_CELL, parents, reachable_cells)
	var farthest_distance: int = -1
	var farthest_cells: Array[Vector2i] = []
	for candidate: Vector2i in reachable_cells:
		if candidate.distance_squared_to(PLAYER_SPAWN_CELL) <= 16 or _is_near_door_approach(candidate):
			continue
		var distance: int = _get_tree_distance(candidate, PLAYER_SPAWN_CELL, parents)
		if distance > farthest_distance:
			farthest_distance = distance
			farthest_cells.clear()
			farthest_cells.append(candidate)
		elif distance == farthest_distance:
			farthest_cells.append(candidate)

	if farthest_cells.is_empty():
		return DEFAULT_ENEMY_SPAWN_CELL
	return farthest_cells[_rng.randi_range(0, farthest_cells.size() - 1)]


func _is_near_door_approach(cell: Vector2i) -> bool:
	for door: DoorData in doors:
		var approach_cell: Vector2i = door.get_interaction_cell()
		var manhattan_distance: int = absi(cell.x - approach_cell.x) + absi(cell.y - approach_cell.y)
		if manhattan_distance <= 2:
			return true
	return false


func _build_bfs_tree(
	start_cell: Vector2i,
	parents: Dictionary[Vector2i, Vector2i],
	reachable_cells: Array[Vector2i]
) -> void:
	parents.clear()
	reachable_cells.clear()
	if not is_walkable_cell(start_cell):
		return

	var queue: Array[Vector2i] = [start_cell]
	var queue_index: int = 0
	parents[start_cell] = start_cell
	reachable_cells.append(start_cell)
	while queue_index < queue.size():
		var current: Vector2i = queue[queue_index]
		queue_index += 1
		for direction: Vector2i in CARDINAL_DIRECTIONS:
			var next_cell: Vector2i = current + direction
			if parents.has(next_cell) or not is_walkable_cell(next_cell):
				continue
			parents[next_cell] = current
			reachable_cells.append(next_cell)
			queue.append(next_cell)


func _reconstruct_path(
	start_cell: Vector2i,
	goal_cell: Vector2i,
	parents: Dictionary[Vector2i, Vector2i]
) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var current: Vector2i = goal_cell
	while current != start_cell:
		path.append(current)
		current = parents[current]
	path.reverse()
	return path


func _get_tree_distance(
	cell: Vector2i,
	start_cell: Vector2i,
	parents: Dictionary[Vector2i, Vector2i]
) -> int:
	var distance: int = 0
	var current: Vector2i = cell
	while current != start_cell and parents.has(current):
		current = parents[current]
		distance += 1
	return distance


func _count_walkable_neighbors(cell: Vector2i) -> int:
	var count: int = 0
	for direction: Vector2i in CARDINAL_DIRECTIONS:
		if is_walkable_cell(cell + direction):
			count += 1
	return count


func _create_fallback_choice_grid() -> Array[PackedInt32Array]:
	var fallback_grid: Array[PackedInt32Array] = _create_open_room_grid()
	for y: int in range(2, MAP_HEIGHT - 2):
		if y != 5 and y != 9 and y != 15:
			_set_grid_cell(fallback_grid, 6, y, WALL_TILE)
		if y != 3 and y != 10 and y != 16:
			_set_grid_cell(fallback_grid, 13, y, WALL_TILE)
	_open_safe_spawn_area(fallback_grid)
	_open_choice_door_approaches(fallback_grid)
	return fallback_grid


func _create_open_room_grid(
	boundary_tile: int = WALL_TILE,
	accent_tile: int = ACCENT_WALL_TILE
) -> Array[PackedInt32Array]:
	var room_grid: Array[PackedInt32Array] = _create_filled_grid(EMPTY_TILE)
	for x: int in range(MAP_WIDTH):
		_set_grid_cell(room_grid, x, 0, boundary_tile)
		_set_grid_cell(room_grid, x, MAP_HEIGHT - 1, boundary_tile)
	for y: int in range(MAP_HEIGHT):
		_set_grid_cell(room_grid, 0, y, boundary_tile)
		_set_grid_cell(room_grid, MAP_WIDTH - 1, y, boundary_tile)

	_set_grid_cell(room_grid, 4, 4, accent_tile)
	_set_grid_cell(room_grid, 15, 4, accent_tile)
	_set_grid_cell(room_grid, 4, 15, accent_tile)
	_set_grid_cell(room_grid, 15, 15, accent_tile)
	return room_grid


func _create_filled_grid(tile: int) -> Array[PackedInt32Array]:
	var map_grid: Array[PackedInt32Array] = []
	for _y: int in range(MAP_HEIGHT):
		var row: PackedInt32Array = PackedInt32Array()
		row.resize(MAP_WIDTH)
		row.fill(tile)
		map_grid.append(row)
	return map_grid


func _is_maze_node(cell: Vector2i) -> bool:
	return (
		cell.x >= 1
		and cell.x <= MAP_WIDTH - 3
		and cell.y >= 1
		and cell.y <= MAP_HEIGHT - 3
		and cell.x % 2 == 1
		and cell.y % 2 == 1
	)


func _add_door(
	cell: Vector2i,
	inward_normal: Vector2,
	kind: DoorData.Kind = DoorData.Kind.CHOICE
) -> void:
	var door: DoorData = DoorData.new(doors.size(), cell, inward_normal, kind)
	doors.append(door)


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)


func _get_grid_cell(map_grid: Array[PackedInt32Array], x: int, y: int) -> int:
	return map_grid[y][x]


func _set_grid_cell(
	map_grid: Array[PackedInt32Array],
	x: int,
	y: int,
	value: int
) -> void:
	var row: PackedInt32Array = map_grid[y]
	row[x] = value
	map_grid[y] = row
