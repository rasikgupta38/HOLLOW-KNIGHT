
extends Camera2D
## Smooth follow with look-ahead. Keep this camera OUTSIDE the player node.
 
@export var target_path: NodePath = ^"../Player"
@export var horizontal_smoothing: float = 6.0 # Higher = tighter.
@export var vertical_smoothing: float = 4.0
@export var look_ahead: float = 90.0
@export var look_ahead_smoothing: float = 2.5
@export var vertical_offset: float = -40.0 # Negative shows more sky.
 
var _target: CharacterBody2D
var _look: float = 0.0
var _direction: float = 1.0
 
 
func _ready() -> void:
	_target = get_node_or_null(target_path) as CharacterBody2D
	if _target == null:
		push_error("Camera: set Target Path to your player.")
		set_physics_process(false)
		return
 
	position_smoothing_enabled = false # This script does the smoothing.
	process_physics_priority = 10 # Move after the player.
	global_position = _target.global_position + Vector2(0.0, vertical_offset)
	make_current()
 
 
func _physics_process(delta: float) -> void:
	if not is_instance_valid(_target):
		set_physics_process(false)
		return
 
	if absf(_target.velocity.x) > 20.0:
		_direction = signf(_target.velocity.x)
	_look = lerpf(_look, _direction * look_ahead, _weight(look_ahead_smoothing, delta))
 
	var goal: Vector2 = _target.global_position + Vector2(_look, vertical_offset)
	global_position.x = lerpf(global_position.x, goal.x, _weight(horizontal_smoothing, delta))
	global_position.y = lerpf(global_position.y, goal.y, _weight(vertical_smoothing, delta))
 
 
# Frame-rate independent smoothing.
func _weight(speed: float, delta: float) -> float:
	return 1.0 - exp(-speed * delta)
 
