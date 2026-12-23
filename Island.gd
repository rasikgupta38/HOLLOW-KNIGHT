
extends StaticBody2D
## One floating island. The node's position is the CENTRE OF ITS TOP SURFACE.
## Assign textures on Island.tscn to replace the built-in drawings.
 
@export_group("Your Art (optional)")
@export var grass_texture: Texture2D
@export var concrete_texture: Texture2D
@export var lamp_texture: Texture2D
@export var building_texture: Texture2D
 
var width: float = 160.0
var thickness: float = 28.0
var is_grass: bool = true
var decorate: bool = true
var _seed: int = 0
 
 
## Call before adding the island to the scene.
func setup(new_width: float, new_thickness: float, grass: bool, decorations: bool) -> void:
	width = new_width
	thickness = new_thickness
	is_grass = grass
	decorate = decorations
	_seed = randi()
 
 
func _ready() -> void:
	z_index = -1 # Keeps islands and decorations behind the player.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
 
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, thickness)
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = Vector2(0.0, thickness * 0.5)
	collider.one_way_collision = true # Jump up through, land on top.
	add_child(collider)
 
	queue_redraw()
 
 
func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
 
	if decorate:
		_draw_decorations(rng)
	_draw_ground(rng)
 
 
func _draw_ground(rng: RandomNumberGenerator) -> void:
	var half: float = width * 0.5
	var texture: Texture2D = grass_texture if is_grass else concrete_texture
	if texture != null:
		draw_texture_rect(texture, Rect2(-half, 0.0, width, thickness), true)
		return
 
	# Rocky underside.
	var rock := PackedVector2Array([
		Vector2(-half, thickness), Vector2(half, thickness),
		Vector2(half * 0.55, thickness + rng.randf_range(12.0, 26.0)),
		Vector2(rng.randf_range(-10.0, 10.0), thickness + rng.randf_range(24.0, 44.0)),
		Vector2(-half * 0.6, thickness + rng.randf_range(10.0, 24.0)),
	])
	draw_colored_polygon(rock, Color("1b1f33"))
 
	if is_grass:
		draw_rect(Rect2(-half, 0.0, width, thickness), Color("2b2438"))
		draw_rect(Rect2(-half, 0.0, width, 8.0), Color("2f7a55"))
		var x: float = -half + 4.0
		while x < half - 4.0:
			draw_line(Vector2(x, 1.0), Vector2(x + rng.randf_range(-2.0, 2.0), -rng.randf_range(3.0, 7.0)), Color("43a06d"), 1.5)
			x += rng.randf_range(6.0, 11.0)
	else:
		draw_rect(Rect2(-half, 0.0, width, thickness), Color("4a5066"))
		draw_rect(Rect2(-half, 0.0, width, 5.0), Color("8890a8"))
		var x: float = -half + 32.0
		while x < half - 8.0:
			draw_line(Vector2(x, 5.0), Vector2(x, thickness), Color("2e3347"), 2.0)
			x += 32.0
 
 
func _draw_decorations(rng: RandomNumberGenerator) -> void:
	var half: float = width * 0.5
	if width >= 200.0:
		_draw_building(Vector2(rng.randf_range(-half * 0.3, half * 0.1), 0.0), rng)
	if width >= 110.0:
		_draw_lamp(Vector2(half - 18.0, 0.0))
 
 
func _draw_building(base: Vector2, rng: RandomNumberGenerator) -> void:
	var size := Vector2(84.0, rng.randf_range(70.0, 110.0))
	var rect := Rect2(base - Vector2(size.x * 0.5, size.y), size)
	if building_texture != null:
		draw_texture_rect(building_texture, rect, false)
		return
 
	draw_rect(rect, Color("232a4d"))
	draw_rect(Rect2(rect.position - Vector2(5.0, 6.0), Vector2(size.x + 10.0, 6.0)), Color("39426e"))
	var y: float = rect.position.y + 10.0
	while y < base.y - 34.0:
		for column in 4:
			var lit: bool = rng.randf() < 0.55
			draw_rect(Rect2(rect.position.x + 8.0 + column * 19.0, y, 11.0, 13.0), Color("ffd27a") if lit else Color("151a33"))
		y += 22.0
	# Arched entrance.
	draw_circle(base + Vector2(0.0, -20.0), 11.0, Color("c99a4f"))
	draw_rect(Rect2(base.x - 11.0, base.y - 20.0, 22.0, 20.0), Color("c99a4f"))
 
 
func _draw_lamp(base: Vector2) -> void:
	if lamp_texture != null:
		draw_texture(lamp_texture, base - Vector2(lamp_texture.get_width() * 0.5, lamp_texture.get_height()))
		return
 
	var head := base + Vector2(0.0, -58.0)
	draw_colored_polygon(PackedVector2Array([head, base + Vector2(22.0, 0.0), base + Vector2(-22.0, 0.0)]), Color(1.0, 0.85, 0.5, 0.09))
	draw_line(base, head, Color("6b7294"), 3.0)
	draw_circle(head, 15.0, Color(1.0, 0.85, 0.5, 0.12))
	draw_circle(head, 9.0, Color(1.0, 0.85, 0.5, 0.25))
	draw_circle(head, 4.5, Color("ffe6a8"))
 
