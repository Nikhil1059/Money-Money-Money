extends Area2D

var speed = 240.0
var sway_speed: float = 3.0
var sway_amount: float = 35.0
var time_passed: float = 0.0
var start_x: float = 0.0
var bonus: int = 1
var has_landed: bool = false
var flutter_time: float = randf() * TAU
var flutter_speed: float = randf_range(2.2, 3.2)
var base_scale_x: float = 1.0
var is_gold: bool = false
var speed_mult: float = 1.0

@onready var main_scene = get_parent()
@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	start_x = position.x
	base_scale_x = sprite.scale.x
	if not is_gold:
		speed = randf_range(210.0, 270.0) * speed_mult
	time_passed = randf_range(0.0, TAU)

func _process(delta: float) -> void:
	if has_landed:
		return

	time_passed += delta
	var is_pulled = false
	
	if main_scene and "magnet_level" in main_scene and main_scene.magnet_level > 0 and main_scene.game_active:
		var player = main_scene.get_node_or_null("Player")
		if player and player.visible:
			var target_pos = player.get_node("AnimatedSprite2D").global_position
			var pull_radius = 65.0 + (main_scene.magnet_level * 22.0)
			var dist = global_position.distance_to(target_pos)

			if dist < pull_radius and abs(position.x - start_x) < 120.0:
				is_pulled = true
				var suction = (2.8 + main_scene.magnet_level * 1.1) * delta
				global_position = global_position.lerp(target_pos, clamp(suction, 0.0, 1.0))
				position.y += speed * 0.45 * delta
				rotation = lerp(rotation, 0.0, 10.0 * delta)
	if not is_pulled:
		position.y += speed * delta
		position.x = start_x + sin(time_passed * sway_speed) * sway_amount
		rotation = sin(time_passed * sway_speed) * 0.25
		
	if position.y > 700:
		queue_free()
		
	flutter_time += delta * flutter_speed
	if not is_gold:
		var squash = lerpf(0.65, 1.0, (cos(flutter_time) + 1.0) * 0.5)
		sprite.scale.x = base_scale_x * squash
		sprite.rotation = sin(flutter_time * 0.5) * 0.14
	else:
		sprite.rotation = sin(flutter_time * 0.4) * 0.06

func _on_body_entered(body: Node2D) -> void:
	if has_landed:
		return
	
	if body.name == "Player" and main_scene.game_active:
		has_landed = true
		main_scene.update_score(bonus)
		main_scene.spawn_floating_text(global_position, bonus)
		queue_free()
		
	elif body.name == "Ground" and main_scene.game_active:
		has_landed = true
		set_process(false)
		if get_parent().has_method("lose_heart"):
			get_parent().lose_heart()
		var tween = create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.2)
		tween.tween_callback(queue_free)
		#making the gold bar
func make_gold_bar() -> void:
	bonus = 3
	speed = randf_range(285.0, 315.0)
	sway_amount = 8
	is_gold= true
	
	$Sprite2D.visible = false
	
	var border = Polygon2D.new()
	border.polygon = PackedVector2Array([
		Vector2(-23, -12), Vector2(23, -12),
		Vector2(30.5, 12), Vector2(-30.5, 12)
	])
	border.color = Color(0.45, 0.28, 0.02)
	add_child(border)
	
	var body = Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-22, -11), Vector2(22, -11),
		Vector2(29, 11), Vector2(-29, 11)
	])
	body.color = Color(0.95, 0.72, 0.08)
	add_child(body)
	
	var top_face = Polygon2D.new()
	top_face.polygon = PackedVector2Array([
		Vector2(-22, -11), Vector2(22, -11),
		Vector2(17, -4), Vector2(-17, -4)
	])
	top_face.color = Color(1.0, 0.90, 0.28)
	add_child(top_face)
	
	var left_bevel = Polygon2D.new()
	left_bevel.polygon = PackedVector2Array([
		Vector2(-22, -11), Vector2(-17, -4),
		Vector2(-23, 8), Vector2(-29, 11)
	])
	left_bevel.color = Color(1.0, 0.82, 0.18)
	add_child(left_bevel)
	
	var bottom_bevel = Polygon2D.new()
	bottom_bevel.polygon = PackedVector2Array([
		Vector2(-23, 8), Vector2(23, 8),
		Vector2(29, 11), Vector2(-29, 11)
	])
	bottom_bevel.color = Color(0.72, 0.48, 0.03)
	add_child(bottom_bevel)
	
	var glint = Polygon2D.new()
	glint.polygon = PackedVector2Array([
		Vector2(-12, -9), Vector2(-2, -9),
		Vector2(-6, 7), Vector2(-16, 7)
	])
	glint.color = Color(1.0 ,0.88, 0.75)
	add_child(glint)
	
	var shimmer = create_tween().set_loops()
	shimmer.tween_property(glint, "modulate:a", 0.15, 0.35)
	shimmer.tween_property(glint, "modulate:a", 1.0, 0.35)
	
	
	
	
	
	
	
	
	
	
