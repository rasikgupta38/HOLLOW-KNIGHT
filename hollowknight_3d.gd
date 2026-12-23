extends CharacterBody2D
## 2D platformer controller: A/D to move, Space or W to jump.
## Expects two direct children named "AnimatedSprite2D" and "CollisionShape2D".

@export_group("Movement")
@export var move_speed: float = 200.0
@export var acceleration: float = 1500.0
@export var friction: float = 1800.0
@export var jump_velocity: float = -400.0 # Negative is up in 2D.
@export var max_fall_speed: float = 900.0

@export var debug_movement: bool = false # Prints why movement changes.

@export_group("Sprite")
@export var sprite_faces_left: bool = false # Enable if your art faces left.

@export_group("Dust")
@export var dust_interval: float = 0.09 # Seconds between puffs.
@export var dust_lifetime: float = 0.35
@export var dust_radius: float = 3.0
@export var dust_max_particles: int = 16
@export var dust_color: Color = Color(0.82, 0.74, 0.6, 0.8)
@export var dust_z_index: int = 1

@export_group("Bubbles")
@export var bubble_interval: float = 0.12 # Seconds between bubbles.
@export var bubble_rise_height: float = 80.0 # Pixels travelled before vanishing.
@export var bubble_rise_speed: float = 50.0 # Pixels per second.
@export var bubble_radius: float = 4.0
@export var bubble_color: Color = Color.BLACK
@export var bubble_z_index: int = 1

const RUN_THRESHOLD: float = 5.0
const REQUIRED_ANIMATIONS: Array[StringName] = [&"idle", &"run", &"jump", &"fall"]

@onready var animated_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
@onready var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

var _jump_requested: bool = false
var _last_direction: float = 1.0
var _last_debug_text: String = ""
var _current_animation: StringName = &""
var _dust_cooldown: float = 0.0
var _active_dust: int = 0
var _bubble_cooldown: float = 0.0


func _ready() -> void:
	_validate_setup()
	_set_animation(&"idle")


# Catches the single moment a jump key goes down. _input() runs before the UI,
# so a focused Button cannot swallow the Space bar.
func _input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return

	if key_event.physical_keycode == KEY_A:
		_last_direction = -1.0
	elif key_event.physical_keycode == KEY_D:
		_last_direction = 1.0

	if key_event.physical_keycode == KEY_SPACE or key_event.physical_keycode == KEY_W:
		_jump_requested = true


func _physics_process(delta: float) -> void:
	var direction: float = _get_move_direction()

	_apply_gravity(delta)
	_handle_jump()
	_apply_horizontal_movement(direction, delta)

	move_and_slide() # Uses "velocity" and applies the physics delta itself.

	_update_facing(direction)
	_update_animation()
	_update_dust(delta)
	_update_bubbles(delta)

	if debug_movement:
		_print_movement_changes()


func _print_movement_changes() -> void:
	var text: String = "A=%s D=%s wall=%s floor=%s" % [
		Input.is_physical_key_pressed(KEY_A),
		Input.is_physical_key_pressed(KEY_D),
		is_on_wall(),
		is_on_floor(),
	]
	if text != _last_debug_text:
		_last_debug_text = text
		print(text)


func _get_move_direction() -> float:
	var left: bool = Input.is_physical_key_pressed(KEY_A)
	var right: bool = Input.is_physical_key_pressed(KEY_D)
	if left and right:
		return _last_direction # The most recently pressed key wins.
	return float(right) - float(left)


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)


func _handle_jump() -> void:
	if _jump_requested and is_on_floor():
		velocity.y = jump_velocity
	# Always clear it, so a press made in mid-air is not saved for later.
	_jump_requested = false


func _apply_horizontal_movement(direction: float, delta: float) -> void:
	var rate: float = friction if is_zero_approx(direction) else acceleration
	velocity.x = move_toward(velocity.x, direction * move_speed, rate * delta)


func _update_facing(direction: float) -> void:
	if animated_sprite == null or is_zero_approx(direction):
		return
	animated_sprite.flip_h = (direction < 0.0) != sprite_faces_left


func _update_animation() -> void:
	if not is_on_floor():
		_set_animation(&"jump" if velocity.y < 0.0 else &"fall")
	elif absf(velocity.x) > RUN_THRESHOLD:
		_set_animation(&"run")
	else:
		_set_animation(&"idle")


# play() is only called when the state changes.
func _set_animation(animation_name: StringName) -> void:
	if animation_name == _current_animation:
		return
	if animated_sprite == null or animated_sprite.sprite_frames == null:
		return
	if not animated_sprite.sprite_frames.has_animation(animation_name):
		return

	_current_animation = animation_name
	animated_sprite.play(animation_name)


func _update_dust(delta: float) -> void:
	_dust_cooldown = maxf(_dust_cooldown - delta, 0.0)

	var is_running: bool = is_on_floor() and absf(velocity.x) > RUN_THRESHOLD
	if not is_running or _dust_cooldown > 0.0 or _active_dust >= dust_max_particles:
		return

	_dust_cooldown = dust_interval
	_spawn_dust(signf(velocity.x))


func _spawn_dust(move_sign: float) -> void:
	var puff := Polygon2D.new()

	var points := PackedVector2Array()
	var radius: float = dust_radius * randf_range(0.7, 1.3)
	for i in 8:
		var angle: float = TAU * float(i) / 8.0
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	puff.polygon = points
	puff.color = dust_color
	puff.z_index = dust_z_index
	# top_level keeps the puff where it spawned instead of following the player.
	puff.top_level = true

	add_child(puff)
	_active_dust += 1
	puff.tree_exited.connect(_on_dust_removed)

	var offset := Vector2(-move_sign * 6.0 + randf_range(-3.0, 3.0), -radius)
	puff.global_position = to_global(_get_feet_position()) + offset

	var drift := Vector2(-move_sign * randf_range(4.0, 12.0), -randf_range(8.0, 18.0))

	# A tween created by the puff is bound to the puff's lifetime.
	var tween: Tween = puff.create_tween()
	tween.set_parallel(true)
	tween.tween_property(puff, "global_position", puff.global_position + drift, dust_lifetime)
	tween.tween_property(puff, "modulate:a", 0.0, dust_lifetime)
	tween.tween_property(puff, "scale", Vector2(0.3, 0.3), dust_lifetime)
	tween.chain().tween_callback(puff.queue_free)


func _on_dust_removed() -> void:
	_active_dust -= 1


func _update_bubbles(delta: float) -> void:
	_bubble_cooldown -= delta
	if _bubble_cooldown <= 0.0:
		_bubble_cooldown = maxf(bubble_interval, 0.02)
		_spawn_bubble()


func _spawn_bubble() -> void:
	var bubble := Polygon2D.new()

	var points := PackedVector2Array()
	var radius: float = bubble_radius * randf_range(0.6, 1.4)
	for i in 12:
		var angle: float = TAU * float(i) / 12.0
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	bubble.polygon = points
	bubble.color = bubble_color
	bubble.z_index = bubble_z_index
	bubble.top_level = true # Rises on its own instead of following the player.

	add_child(bubble)

	var center: Vector2 = collision_shape.position if collision_shape != null else Vector2.ZERO
	var offset := Vector2(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0))
	bubble.global_position = to_global(center) + offset

	var target: Vector2 = bubble.global_position + Vector2(randf_range(-12.0, 12.0), -bubble_rise_height)
	var duration: float = bubble_rise_height / maxf(bubble_rise_speed, 1.0)

	var tween: Tween = bubble.create_tween()
	tween.set_parallel(true)
	tween.tween_property(bubble, "global_position", target, duration)
	# Stay solid for most of the climb, then fade out near the top.
	tween.tween_property(bubble, "modulate:a", 0.0, duration * 0.3).set_delay(duration * 0.7)
	tween.chain().tween_callback(bubble.queue_free)


# Bottom centre of the collision shape, in the player's local coordinates.
func _get_feet_position() -> Vector2:
	if collision_shape == null or collision_shape.shape == null:
		return Vector2.ZERO
	var bounds: Rect2 = collision_shape.transform * collision_shape.shape.get_rect()
	return Vector2(bounds.get_center().x, bounds.end.y)


func _validate_setup() -> void:
	if collision_shape == null:
		push_error("Player: no CollisionShape2D child named 'CollisionShape2D'.")
	elif collision_shape.shape == null:
		push_error("Player: CollisionShape2D has no Shape assigned.")

	if animated_sprite == null:
		push_error("Player: no AnimatedSprite2D child named 'AnimatedSprite2D'.")
		return
	if animated_sprite.sprite_frames == null:
		push_error("Player: AnimatedSprite2D has no SpriteFrames resource.")
		return

	for animation_name in REQUIRED_ANIMATIONS:
		if not animated_sprite.sprite_frames.has_animation(animation_name):
			push_error("Player: missing animation '%s' (names are case-sensitive)." % animation_name)
		elif animated_sprite.sprite_frames.get_frame_count(animation_name) == 0:
			push_error("Player: animation '%s' has no frames." % animation_name)
