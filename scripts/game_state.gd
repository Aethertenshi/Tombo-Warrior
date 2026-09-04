class_name GameState
extends RefCounted

enum Status {
	PLAYING,
	ESCAPED,
	BOSS_FIGHT,
	WON,
	LOST,
}

const ESCAPE_LEVEL: int = -3
const BOSS_LEVEL: int = 3

var current_level: int = 0
var correct_choice_count: int = 0
var wrong_choice_count: int = 0
var max_health: int = 100
var health: int = 100
var elapsed_time_seconds: float = 0.0
var status: Status = Status.PLAYING


func reset() -> void:
	current_level = 0
	correct_choice_count = 0
	wrong_choice_count = 0
	health = max_health
	elapsed_time_seconds = 0.0
	status = Status.PLAYING


func advance_elapsed_time(delta: float) -> void:
	if delta > 0.0 and (status == Status.PLAYING or status == Status.BOSS_FIGHT):
		elapsed_time_seconds += delta


func apply_damage(amount: int) -> void:
	if amount <= 0 or status == Status.LOST:
		return

	health = maxi(0, health - amount)
	if health == 0:
		status = Status.LOST


func register_door_choice(is_correct: bool) -> void:
	if status != Status.PLAYING:
		return

	if is_correct:
		current_level -= 1
		correct_choice_count += 1
	else:
		current_level += 1
		wrong_choice_count += 1

	current_level = clampi(current_level, ESCAPE_LEVEL, BOSS_LEVEL)
	if current_level >= BOSS_LEVEL:
		status = Status.BOSS_FIGHT


func complete_escape() -> void:
	if status == Status.PLAYING and current_level <= ESCAPE_LEVEL:
		status = Status.ESCAPED


func complete_boss_fight() -> void:
	if status == Status.BOSS_FIGHT:
		status = Status.WON


func get_status_name() -> String:
	match status:
		Status.PLAYING:
			return "PLAYING"
		Status.ESCAPED:
			return "ESCAPE REACHED"
		Status.BOSS_FIGHT:
			return "BOSS FIGHT"
		Status.WON:
			return "WON"
		Status.LOST:
			return "LOST"
		_:
			return "UNKNOWN"
