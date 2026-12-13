extends Area2D

var fall_speed: float = 340.0
var spin_speed: float = 2.5
var is_telegraphing: bool = true
var target_x: float = 0.0

@onready var main_scene = get_parent()

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	target_x = position.x
	position.y = 36.0
	monitoring = false
#Warning before it comes
	var warn = Label.new()
	warn.text = "!"
	warn.add_theme_font_size_override("font_size", 32)
	warn.add_theme_color_override("font_color", Color("#FF3B3B"))
	warn.add_theme_color_override("font_outline_color", Color.BLACK)
	warn.add_theme_constant_override("outline_size", 5)
	warn.position = Vector2(-8, -16)
	add_child(warn)
	
	#making the hazard
	var body_poly = Polygon2D.new()
	body_poly.polygon= PackedVector2Array([
		Vector2(-16, -12), Vector2(16, -12),
		Vector2(20, 14), Vector2(-20, 14)
	])
	body_poly.color = Color(0.18, 0.20, 0.24)
	body_poly.visible = false
	add_child(body_poly)
	
	var stripe = Polygon2D.new()
	stripe.polygon = PackedVector2Array([
		Vector2(-17, -2), Vector2(17,-2),
		Vector2(18, 4), Vector2(-18, 4)
	])
	stripe.color = Color("#FF3B3B")
	stripe.visible = false
	add_child(stripe)
	
	var tween = create_tween().set_loops(3)
	
	
	
	
	
