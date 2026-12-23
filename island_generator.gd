
 
extends Node2D
## Builds islands ahead of the player, removes old ones and respawns after a fall.
 
@export var player_path: NodePath = ^"../Player"
@export var island_scene: PackedScene # Uses res://Island.tscn if left empty.
 
@export_group("Island Size")
@export var min_width: float = 80.0
@export var max_width: float = 260.0
@export var thickness: float = 28.0
 
@export_group("Spacing")
@export var min_gap: float = 40.0
@export var max_gap: float = 130.0
@export var height_variation: float = 45.0 # Biggest step up or down.
@export var max_height_offset: float = 120.0 # Limit above/below the start.
@export_range(0.4, 0.85) var jump_safety: float = 0.7 # Lower = easier.
 
@export_group("Streaming")
@export var generation_distance: float = 1400.0
@export var cleanup_distance: float = 1200.0
@export var fall_depth: float = 350.0
 
@export_group("Difficulty")
@export var difficulty_distance: float = 8000.0 # Pixels until hardest.
 
var _player: CharacterBody2D
var _islands: Array[StaticBody2D] = [] # Ordered left to right.
var _queue: Array[Dictionary] = [] # Rest of the current arrangement.
var _safe_island: StaticBody2D
 
var _run_speed: float = 200.0
var _jump_speed: float = 400.0
var _gravity: float = 980.0
var _feet_offset := Vector2.ZERO
var _start_x: float = 0.0
var _base_y: float = 0.0
var _last_right: float = 0.0
var _last_y: float = 0.0
 
 
func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody2D
	if _player == null:
		push_error("IslandGenerator: set Player Path to your CharacterBody2D.")
		set_physics_process(false)
		return
 
	if island_scene == null and ResourceLoader.exists("res://Island.tscn"):
		island_scene = load("res://Island.tscn") as PackedScene
	if island_scene == null:
		push_error("IslandGenerator: assign Island.tscn to Island Scene.")
		set_physics_process(false)
		return
 
	_read_player_values()
 
	var feet: Vector2 = _player.global_position + _feet_offset
	_start_x = feet.x
	_base_y = feet.y + 8.0 # Start just below the feet.
 
	# A wide, safe starting island under the player.
	_safe_island = _spawn_island(feet.x - 150.0, _base_y, 500.0, false, false)
	if _safe_island == null:
		set_physics_process(false)
		return
	_generate_ahead()
 
 
# Reads the real movement values so jumps match your settings.
func _read_player_values() -> void:
	var speed: Variant = _player.get("move_speed")
	if speed != null:
		_run_speed = speed
	var jump: Variant = _player.get("jump_velocity")
	if jump != null:
		_jump_speed = absf(jump)
	_gravity = ProjectSettings.get_setting("physics/2d/default_gravity")
 
	# Uses the global transform, so a scaled player is measured correctly.
	for child in _player.get_children():
		var collider := child as CollisionShape2D
		if collider == null or collider.shape == null or collider.disabled:
			continue
		var bounds: Rect2 = collider.global_transform * collider.shape.get_rect()
		_feet_offset = Vector2(bounds.get_center().x, bounds.end.y) - _player.global_position
		return
	push_error("IslandGenerator: the player has no CollisionShape2D with a shape, so it cannot stand on anything.")
 
 
func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_player):
		set_physics_process(false)
		return
 
	_generate_ahead()
	_remove_behind()
	_remember_safe_island()
 
	if _player.global_position.y > _base_y + max_height_offset + fall_depth:
		_respawn()
 
 
func _generate_ahead() -> void:
	var ahead: float = maxf(generation_distance, get_viewport_rect().size.x)
	while _last_right < _player.global_position.x + ahead:
		if not _spawn_next():
			set_physics_process(false)
			return
 
 
func _spawn_next() -> bool:
	var progress: float = clampf((_last_right - _start_x) / maxf(difficulty_distance, 1.0), 0.0, 1.0)
	if _queue.is_empty():
		_build_arrangement(progress)
	var plan: Dictionary = _queue.pop_front()
 
	# Height first: never rise more than 65% of the jump apex.
	var apex: float = _jump_speed * _jump_speed / (2.0 * _gravity)
	var step: float = minf(height_variation, apex * 0.65)
	var wanted_rise: float = clampf(plan["rise"] * step, -step, step)
	var y: float = clampf(_last_y - wanted_rise, _base_y - max_height_offset, _base_y + max_height_offset)
 
	# Then the gap, capped by how far the player can jump to that height.
	var reach: float = _max_reach(_last_y - y)
	var hardest: float = lerpf(lerpf(min_gap, max_gap, 0.5), max_gap, progress)
	var upper: float = minf(hardest, reach)
	var lower: float = minf(min_gap * (1.0 + 0.5 * progress), upper)
	var gap: float = randf_range(lower, upper)
 
	var island := _spawn_island(_last_right + gap, y, plan["width"], plan["grass"], true)
	return island != null
 
 
# Horizontal distance covered by a full-speed jump ending "rise" pixels higher.
func _max_reach(rise: float) -> float:
	var root: float = _jump_speed * _jump_speed - 2.0 * _gravity * rise
	if root < 0.0:
		return 0.0
	var air_time: float = (_jump_speed + sqrt(root)) / _gravity
	return _run_speed * air_time * jump_safety
 
 
func _build_arrangement(progress: float) -> void:
	var widest: float = lerpf(max_width, lerpf(min_width, max_width, 0.5), progress)
	var grass: bool = randf() < 0.55
 
	match randi_range(0, 4):
		0: # Stepping stones.
			for i in 3:
				_queue.append({"width": min_width, "rise": randf_range(-0.3, 0.3), "grass": false})
		1: # Staircase up.
			for i in 3:
				_queue.append({"width": randf_range(min_width, min_width * 1.5), "rise": 0.7, "grass": grass})
		2: # Staircase down.
			for i in 3:
				_queue.append({"width": randf_range(min_width, min_width * 1.5), "rise": -0.7, "grass": grass})
		3: # Campus plaza with a building.
			_queue.append({"width": max_width, "rise": 0.0, "grass": false})
		_: # Single random island.
			_queue.append({"width": randf_range(min_width, widest), "rise": randf_range(-1.0, 1.0), "grass": grass})
 
 
func _spawn_island(left: float, top: float, width: float, grass: bool, decorations: bool) -> StaticBody2D:
	var island := island_scene.instantiate() as StaticBody2D
	if island == null or not island.has_method("setup"):
		push_error("IslandGenerator: Island Scene needs a StaticBody2D root with Island.gd.")
		return null
 
	island.call("setup", width, thickness, grass, decorations)
	add_child(island)
	island.global_position = Vector2(left + width * 0.5, top)
	_islands.append(island)
 
	_last_right = left + width
	_last_y = top
	return island
 
 
func _remove_behind() -> void:
	var behind: float = maxf(cleanup_distance, get_viewport_rect().size.x)
	while _islands.size() > 1:
		var first: StaticBody2D = _islands[0]
		var right_edge: float = first.global_position.x + float(first.get("width")) * 0.5
		if right_edge >= _player.global_position.x - behind or first == _safe_island:
			break
		_islands.pop_front()
		first.queue_free()
 
 
func _remember_safe_island() -> void:
	if not _player.is_on_floor():
		return
	var x: float = _player.global_position.x + _feet_offset.x
	for island in _islands:
		if absf(x - island.global_position.x) <= float(island.get("width")) * 0.5:
			_safe_island = island
			return
 
 
func _respawn() -> void:
	if not is_instance_valid(_safe_island):
		return
	_player.velocity = Vector2.ZERO
	_player.global_position = _safe_island.global_position - _feet_offset - Vector2(0.0, 4.0)
 
