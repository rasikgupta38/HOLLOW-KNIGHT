extends Node
## Sprint: hold Shift with A or D. Attach to a Node child of the player.
## Works by raising "move_speed" in player.gd.

@export var sprint_multiplier: float = 1.7 # 1.7 = 70% faster.
@export var animation_multiplier: float = 1.4 # Legs move faster too.

var _player: CharacterBody2D
var _sprite: AnimatedSprite2D
var _normal_speed: float = 0.0
var _normal_animation_speed: float = 1.0


func _ready() -> void:
	_player = get_parent() as CharacterBody2D
	if _player == null or _player.get("move_speed") == null:
		push_error("Sprint: parent must be the CharacterBody2D that has player.gd.")
		set_physics_process(false)
		return

	_normal_speed = _player.get("move_speed")
	_sprite = _player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if _sprite != null:
		_normal_animation_speed = _sprite.speed_scale

	process_physics_priority = -1 # Run before the player moves each frame.


func _physics_process(_delta: float) -> void:
	# Shift only counts while a move key is held.
	var moving: bool = Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_D)
	var sprinting: bool = moving and Input.is_physical_key_pressed(KEY_SHIFT)

	_player.set("move_speed", _normal_speed * (sprint_multiplier if sprinting else 1.0))

	if _sprite != null:
		var faster_legs: bool = sprinting and _player.is_on_floor()
		_sprite.speed_scale = _normal_animation_speed * (animation_multiplier if faster_legs else 1.0)
