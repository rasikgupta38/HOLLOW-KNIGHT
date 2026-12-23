extends Node2D
## Melee attack. Attach to a Node2D child of the player.
## Left click attacks. Hold W/A/S/D (or two of them) to aim.

@export var damage: int = 1
@export var cooldown: float = 0.3 # Seconds between attacks.
@export var active_time: float = 0.1 # How long the slash can hit.
@export var reach: float = 26.0 # Outer radius of the slash in pixels.
@export var thickness: float = 3.0
@export var slash_color: Color = Color(1.0, 1.0, 1.0, 0.95)
@export_flags_2d_physics var hit_mask: int = 1

var _player: CharacterBody2D
var _attack_requested: bool = false
var _cooldown_left: float = 0.0
var _active_left: float = 0.0
var _aim: Vector2 = Vector2.RIGHT
var _hit_targets: Array[Object] = []


func _ready() -> void:
	_player = get_parent() as CharacterBody2D
	if _player == null:
		push_error("Attack: this node must be a direct child of a CharacterBody2D.")
		set_physics_process(false)
		return

	# Centre the attack on the body, not on the player's origin.
	var body_shape := _player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body_shape != null:
		position = body_shape.position


# _unhandled_input means clicking a UI button does not also attack.
func _unhandled_input(event: InputEvent) -> void:
	var mouse_event := event as InputEventMouseButton
	if mouse_event != null and mouse_event.pressed:
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_attack_requested = true


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)

	if _attack_requested and _cooldown_left <= 0.0:
		_start_attack()
	_attack_requested = false

	if _active_left > 0.0:
		_active_left -= delta
		_check_hits()


func _start_attack() -> void:
	_cooldown_left = cooldown
	_active_left = active_time
	_hit_targets.clear()
	_aim = _get_aim_direction()
	_show_slash()


func _get_aim_direction() -> Vector2:
	var aim := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A):
		aim.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		aim.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		aim.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		aim.y += 1.0

	if aim != Vector2.ZERO:
		return aim.normalized()

	# No direction held: attack the way the sprite is facing.
	var sprite := _player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null:
		return Vector2.RIGHT
	var setting: Variant = _player.get("sprite_faces_left")
	var faces_left: bool = setting is bool and setting
	return Vector2.LEFT if sprite.flip_h != faces_left else Vector2.RIGHT


func _check_hits() -> void:
	var circle := CircleShape2D.new()
	circle.radius = reach * 0.6

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, global_position + _aim * reach * 0.6)
	query.collision_mask = hit_mask
	query.collide_with_areas = true
	query.exclude = [_player.get_rid()]

	for result in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var target: Object = result["collider"]
		if target in _hit_targets:
			continue
		_hit_targets.append(target)
		if target.has_method("take_damage"):
			target.call("take_damage", damage)


func _show_slash() -> void:
	const SEGMENTS: int = 16
	const HALF_ARC: float = PI * 0.4

	var points := PackedVector2Array()
	# Outer edge of the crescent.
	for i in SEGMENTS + 1:
		var t: float = float(i) / SEGMENTS
		points.append(Vector2.from_angle(lerpf(-HALF_ARC, HALF_ARC, t)) * reach)
	# Inner edge, walking back. The tips are skipped to avoid duplicate points.
	for i in range(SEGMENTS - 1, 0, -1):
		var t: float = float(i) / SEGMENTS
		var radius: float = reach - thickness * sin(PI * t)
		points.append(Vector2.from_angle(lerpf(-HALF_ARC, HALF_ARC, t)) * radius)

	var slash := Polygon2D.new()
	slash.polygon = points
	slash.color = slash_color
	slash.z_index = 2

	# Sweep downwards on both the left and right sides.
	var sweep: float = -0.6 if _aim.x < 0.0 else 0.6
	slash.rotation = _aim.angle() - sweep
	slash.scale = Vector2(0.7, 0.7)
	add_child(slash)

	var tween: Tween = slash.create_tween()
	tween.set_parallel(true)
	tween.tween_property(slash, "rotation", _aim.angle() + sweep, 0.12)
	tween.tween_property(slash, "scale", Vector2(1.15, 1.15), 0.12)
	tween.tween_property(slash, "modulate:a", 0.0, 0.08).set_delay(0.08)
	tween.chain().tween_callback(slash.queue_free)
