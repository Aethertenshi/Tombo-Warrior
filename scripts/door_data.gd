class_name DoorData
extends RefCounted

enum Kind {
	CHOICE,
	ESCAPE,
}

var door_id: int
var cell: Vector2i
var inward_normal: Vector2
var is_correct: bool = false
var kind: Kind = Kind.CHOICE


func _init(
	p_door_id: int,
	p_cell: Vector2i,
	p_inward_normal: Vector2,
	p_kind: Kind = Kind.CHOICE
) -> void:
	door_id = p_door_id
	cell = p_cell
	inward_normal = p_inward_normal.normalized()
	kind = p_kind


func get_interaction_point() -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5) + inward_normal * 0.5


func get_interaction_cell() -> Vector2i:
	return cell + Vector2i(roundi(inward_normal.x), roundi(inward_normal.y))


func can_interact(
	player_position: Vector2,
	player_forward: Vector2,
	max_distance: float,
	minimum_facing_dot: float
) -> bool:
	var to_door: Vector2 = get_interaction_point() - player_position
	var distance_squared: float = to_door.length_squared()
	if distance_squared > max_distance * max_distance or distance_squared <= 0.0001:
		return false

	return player_forward.dot(to_door.normalized()) >= minimum_facing_dot
