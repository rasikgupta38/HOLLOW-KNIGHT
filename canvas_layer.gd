
extends CanvasLayer
## Night sky, moon, campus skyline and fireflies. Attach to a CanvasLayer.
 
@export var sky_top: Color = Color("050a1f")
@export var sky_bottom: Color = Color("17275a")
@export var skyline_color: Color = Color("0d1535")
@export var window_color: Color = Color(1.0, 0.82, 0.45, 0.65)
@export var parallax: float = 0.15
@export var firefly_count: int = 35
 
var _art: Node2D
var _fireflies: CPUParticles2D
 
 
func _ready() -> void:
	layer = -10
 
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([sky_top, sky_bottom])
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(0.0, 1.0)
 
	var sky := TextureRect.new()
	sky.texture = texture
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE # Lets left click reach Attack.
	add_child(sky)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 
	_art = Node2D.new()
	_art.draw.connect(_draw_skyline)
	add_child(_art)
 
	_fireflies = CPUParticles2D.new()
	_fireflies.amount = maxi(firefly_count, 1)
	_fireflies.lifetime = 6.0
	_fireflies.preprocess = 6.0
	_fireflies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_fireflies.spread = 180.0
	_fireflies.gravity = Vector2(0.0, -2.0)
	_fireflies.initial_velocity_min = 3.0
	_fireflies.initial_velocity_max = 12.0
	_fireflies.scale_amount_min = 1.5
	_fireflies.scale_amount_max = 3.0
	_fireflies.color = Color(1.0, 0.9, 0.55, 0.45)
	add_child(_fireflies)
 
	get_viewport().size_changed.connect(_fit_to_screen)
	_fit_to_screen()
 
 
func _fit_to_screen() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	_fireflies.position = screen * 0.5
	_fireflies.emission_rect_extents = screen * 0.5
 
 
func _process(_delta: float) -> void:
	_art.queue_redraw()
 
 
func _draw_skyline() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var camera: Camera2D = get_viewport().get_camera_2d()
	var scroll: float = camera.global_position.x * parallax if camera != null else 0.0
 
	_art.draw_circle(Vector2(screen.x * 0.82, screen.y * 0.16), 30.0, Color("e8ecff"))
 
	const SPACING: float = 150.0
	var first: int = floori(scroll / SPACING) - 1
	var rng := RandomNumberGenerator.new()
 
	for i in range(first, first + int(screen.x / SPACING) + 4):
		rng.seed = hash(i)
		var x: float = i * SPACING - scroll
		var height: float = rng.randf_range(90.0, 210.0)
		var top: float = screen.y - height
		_art.draw_rect(Rect2(x, top, 130.0, height), skyline_color)
 
		if posmod(i, 5) == 0: # Clock tower.
			_art.draw_rect(Rect2(x + 45.0, top - 70.0, 40.0, 70.0), skyline_color)
			_art.draw_circle(Vector2(x + 65.0, top - 48.0), 10.0, window_color)
		elif posmod(i, 3) == 0: # Domed block.
			_art.draw_circle(Vector2(x + 65.0, top), 32.0, skyline_color)
 
		for row in int(height / 28.0) - 1:
			for column in 5:
				if rng.randf() < 0.3:
					_art.draw_rect(Rect2(x + 12.0 + column * 23.0, top + 14.0 + row * 28.0, 9.0, 13.0), window_color)
 
