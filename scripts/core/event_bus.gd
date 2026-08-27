extends Node

## Global, decoupled gameplay events shared between systems.
@warning_ignore("unused_signal")
signal player_spawned(player: Node3D)
@warning_ignore("unused_signal")
signal player_health_changed(current: float, max: float)
