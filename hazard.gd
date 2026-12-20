extends Area2D

var fall_speed: float = 340.0
var spin_speed: float = 2.6
var is_telegraphing: bool = true
var track_speed: float = 240.0
var track_player: bool = true
var warn_loops: int = 6
var warn_pulse_time: float = 0.13
var bomb_visual: Node2D
var fuse_emitter: CPUParticles2D
var trail_emitter: CPUParticles2D
var fall_gravity: float = 980.0



@onready var main_scene = get_parent()

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	position.y = 82.0
	monitoring = false
	
	var warn_group= Node2D.new()
	add_child(warn_group)
	
	var badge_outline = Polygon2D.new()
	badge_outline.polygon = PackedVector2Array([
		Vector2(-22, -22), Vector2(22, -22),
		Vector2(22, 22), Vector2(-22, 22)
	])
	badge_outline.color = Color(0.08, 0.08, 0.10)
	warn_group.add_child(badge_outline)
	
	var badge_fill = Polygon2D.new()
	badge_fill.polygon = PackedVector2Array([
		Vector2(-18, -18), Vector2(18, -18),
		Vector2(18, 18), Vector2(-18, 18)
	])
	badge_fill.color = Color("#FFD43B")
	warn_group.add_child(badge_fill)
	
	var arrow = Polygon2D.new()
	arrow.polygon = PackedVector2Array([
		Vector2(-10, 30), Vector2(10, 30), Vector2(0, 40)
	])
	arrow.color = Color("#FF3B3B")
	warn_group.add_child(arrow)
	
	var warn = Label.new()
	warn.text = "!"
	var custom_font = main_scene.get_node("LossLabel").get_theme_font("font")
	if custom_font:
		warn.add_theme_font_override("font", custom_font)
	warn.add_theme_font_size_override("font_size", 28)
	warn.add_theme_color_override("font_color", Color("#E01E1E"))
	warn.add_theme_color_override("font_outline_color", Color.BLACK)
	warn.add_theme_constant_override("outline_size", 4)
	warn.size = Vector2(40, 40)
	warn.position = Vector2(-20, -20)
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.vertical_alignment= VERTICAL_ALIGNMENT_CENTER
	warn_group.add_child(warn)
	
	#continaer for the bomb
	bomb_visual = Node2D.new()
	bomb_visual.visible= false
	add_child(bomb_visual)
	
	# making the bomb
	var outline = Polygon2D.new()
	outline.polygon = make_circle(18.5, 16)
	outline.color = Color(0.06, 0.07, 0.09)
	bomb_visual.add_child(outline)
	
	var sphere = Polygon2D.new()
	sphere.polygon = make_circle(16.0, 16)
	sphere.color = Color(0.18, 0.20, 0.25)
	bomb_visual.add_child(sphere)
	
	var shine = Polygon2D.new()
	shine.polygon = PackedVector2Array([
		Vector2(-10, -7), Vector2(-5,-12),
		Vector2(-2, -9), Vector2(-7, -4)
	])
	shine.color = Color(0.55, 0.60, 0.70, 0.85)
	bomb_visual.add_child(shine)
	
	var cap = Polygon2D.new()
	cap.polygon = PackedVector2Array([
		Vector2(-5, -19), Vector2(5, -19),
		Vector2(6, -14), Vector2(-6, -14)
	])
	cap.color = Color(0.32, 0.35, 0.42)
	bomb_visual.add_child(cap)
	
	var fuse = Polygon2D.new()
	fuse.polygon = PackedVector2Array([
		Vector2(-1.5, -19), Vector2(1.5, -19),
		Vector2(6,-26), Vector2(3, -27)
	])
	fuse.color = Color(0.82, 0.68, 0.42)
	bomb_visual.add_child(fuse)
	
	var spark = Polygon2D.new()
	spark.polygon = PackedVector2Array([
		Vector2(5, -32), Vector2(7, -28),
		Vector2(11, -27), Vector2(7, -25),
		Vector2(6, -21), Vector2(4, -25),
		Vector2(0, -26), Vector2(4, -28)
	])
	spark.color = Color(1.0, 0.78, 0.15)
	bomb_visual.add_child(spark)
	
	var puff_img = Image.create(5, 5, false,Image.FORMAT_RGBA8)
	puff_img.fill(Color.WHITE)
	var puff_tex = ImageTexture.create_from_image(puff_img)
	
	#1 buring wick
	fuse_emitter = CPUParticles2D.new()
	fuse_emitter.texture = puff_tex
	fuse_emitter.position = Vector2(6, -30)
	fuse_emitter.z_index = 2
	fuse_emitter.emitting = false
	fuse_emitter.amount = 10
	fuse_emitter.lifetime = 0.28
	fuse_emitter.explosiveness = 0.25
	fuse_emitter.direction = Vector2(0.35, -1.0).normalized()
	fuse_emitter.spread = 55.0
	fuse_emitter.initial_velocity_min = 35.0
	fuse_emitter.initial_velocity_max = 85.0
	fuse_emitter.gravity = Vector2(0, 140)
	fuse_emitter.scale_amount_min = 0.45
	fuse_emitter.scale_amount_max = 0.95
	var fuse_grad = Gradient.new()
	fuse_grad.set_color(0, Color(1.0, 0.95, 0.45, 1.0))
	fuse_grad.set_color(1, Color(1.0, 0.28, 0.05, 0.0))
	fuse_emitter.color_ramp = fuse_grad
	bomb_visual.add_child(fuse_emitter)
	
	#2 fallinf smoke
	trail_emitter = CPUParticles2D.new()
	trail_emitter.texture = puff_tex
	trail_emitter.local_coords = false
	trail_emitter.z_index = -1
	trail_emitter.emitting = false
	trail_emitter.amount = 18
	trail_emitter.lifetime = 0.36
	trail_emitter.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	trail_emitter.gravity = Vector2(0, -40)
	trail_emitter.initial_velocity_min = 5.0
	trail_emitter.initial_velocity_max = 22.0
	trail_emitter.scale_amount_min = 0.55
	trail_emitter.scale_amount_max = 1.25
	var trail_grad = Gradient.new()
	trail_grad.set_color(0, Color(1.0, 0.55, 0.15, 0.75))
	trail_grad.set_color(1, Color(0.22, 0.22, 0.26, 0.0))
	trail_emitter.color_ramp = trail_grad
	add_child(trail_emitter)
	
	var spark_tween = create_tween().set_loops()
	spark_tween.tween_property(spark, "modulate", Color(1.0, 0.35, 0.1, 1.0), 0.1)
	spark_tween.tween_property(spark, "modulate", Color(1.0, 0.95, 0.4, 1.0), 0.1)
	
	var tween = create_tween().set_loops(warn_loops)
	tween.tween_property(warn_group, "scale", Vector2(1.25, 1.25), warn_pulse_time)
	tween.tween_property(warn_group, "scale", Vector2(0.92, 0.92), warn_pulse_time)
	await tween.finished
	
	warn_group.modulate = Color(1.0, 0.4, 0.4)
	await get_tree().create_timer(0.18).timeout
	
	warn_group.queue_free()
	fuse_emitter.emitting = true
	trail_emitter.emitting = true
	bomb_visual.visible = true
	is_telegraphing = false
	set_deferred("monitoring", true)
	
func _process(delta: float) -> void:
	if is_telegraphing:
		if track_player:
			var player_node = main_scene.get_node_or_null("Player")
			if is_instance_valid(player_node):
				var target_x = clamp(player_node.get_node("AnimatedSprite2D").global_position.x, 100.0, 1052.0)
				global_position.x = move_toward(global_position.x, target_x, track_speed * delta)
		return
		
	fall_speed += fall_gravity * delta
	position.y += fall_speed * delta
	rotation += spin_speed * delta
	if position.y > 700:
		queue_free()
		
func _on_body_entered(body: Node2D) -> void:
	if is_telegraphing:
		return
	if body.name == "Player" and main_scene.game_active:
		if fuse_emitter:
			fuse_emitter.emitting = false
		if trail_emitter:
			trail_emitter.emitting = false
			
		set_deferred("monitoring", false)
		spawn_boom_puff(Color(1.0, 0.42, 0.12, 0.95))
		if main_scene.has_method("play_bomb_sfx"):
			main_scene.play_bomb_sfx()
		main_scene.lose_heart()
		queue_free()
	elif body.name == "Ground":
		if fuse_emitter:
			fuse_emitter.emitting = false
		if trail_emitter:
			trail_emitter.emitting = false
		set_deferred("monitoring", false)
		spawn_boom_puff(Color(0.35, 0.35, 0.38, 0.85))
		if main_scene.has_method("play_bomb_sfx"):
			main_scene.play_bomb_sfx()
		#dust when it slams on the floor whoaaahh
		if main_scene.has_method("shake_screen"):
			main_scene.shake_screen(6.5, 0.18)
		queue_free()
		
func make_circle(radius: float, points:int) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(points):
		var angle = (TAU / points) * i
		pts.append(Vector2(cos(angle), sin(angle)) * radius)
	return pts
	
func spawn_boom_puff(puff_color: Color) -> void:
	var img = Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var tex = ImageTexture.create_from_image(img)
	
	var boom = CPUParticles2D.new()
	boom.texture = tex
	boom.global_position = global_position
	boom.z_index = 25
	boom.emitting = true
	boom.one_shot = true
	boom.explosiveness = 1.0
	boom.amount = 18
	boom.lifetime = 0.35
	boom.spread = 180.0
	boom.initial_velocity_min = 70.0
	boom.initial_velocity_max = 180.0
	boom.damping_min = 120.0
	boom.damping_max = 200.0
	boom.gravity = Vector2(0, 120)	
	boom.scale_amount_min = 0.9
	boom.scale_amount_max = 1.6
	boom.color = puff_color
	get_parent().add_child(boom)
	get_tree().create_timer(0.5).timeout.connect(boom.queue_free)
	
		
	
