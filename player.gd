extends CharacterBody2D

const WALK_SPEED = 360.0
const RUN_SPEED = 560.0
const SLIDE_SPEED = 900.0
const SLIDE_DURATION = 0.28
const SLIDE_COOLDOWN = 0.65
const GRAVITY  = 2600.0
const INTRO_GRAVITY = 650.0
const JUMP_VELOCITY = -820
const RUN_DURATION = 0.35
const RUN_COOLDOWN = 0.8

var is_sliding: bool = false
var slide_timer: float = 0.0
var cooldown_timer: float = 0.0
var turn_timer: float = 0.0
var slide_direction: float = 1.0
var last_facing: float = 1.0
var is_running: bool = false
var run_timer: float = 0.0
var run_cooldown_timer: float = 0.0
var is_intro: bool = true
var has_started: bool = false
var game_over: bool = false
var is_landing: bool = false
var speed_multiplayer: float = 1.0
var fall_lines: CPUParticles2D
var slide_dust: CPUParticles2D

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
var skin_suffix: String = ""

func set_skin_suffix(new_suffix: String) -> void:
	skin_suffix = new_suffix
	$AnimatedSprite2D.play("Idle" + skin_suffix)

func _ready() -> void:
	var streak_img  = Image.create(2, 18, false, Image.FORMAT_RGBA8)
	for y in range(18):
		var t = float(y) / 17.0
		var alpha = sin(t * PI)
		streak_img.set_pixel(0, y, Color(1.0, 1.0, 1.0, alpha))
		streak_img.set_pixel(1, y, Color(1.0, 1.0, 1.0, alpha))
	var streak_tex = ImageTexture.create_from_image(streak_img)
	
	fall_lines = CPUParticles2D.new()
	fall_lines.texture = streak_tex
	fall_lines.local_coords = false
	fall_lines.z_index = 0
	fall_lines.position = Vector2(0, 22)
	fall_lines.emitting = false
	fall_lines.amount = 14
	fall_lines.lifetime = 0.22
	fall_lines.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fall_lines.emission_rect_extents = Vector2(22, 6)
	fall_lines.direction = Vector2(0, -1)
	fall_lines.spread = 4.0
	fall_lines.gravity = Vector2.ZERO
	fall_lines.initial_velocity_min = 90.0
	fall_lines.initial_velocity_max = 170.0
	fall_lines.scale_amount_min = 0.7
	fall_lines.scale_amount_max = 1.4
	
	var grad = Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.72))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	fall_lines.color_ramp = grad
	anim.z_index = 1
	add_child(fall_lines)
	move_child(fall_lines, 0)
	
	var dirt_img = Image.create(3, 3, false, Image.FORMAT_RGBA8)
	dirt_img.fill(Color.WHITE)
	var dirt_tex = ImageTexture.create_from_image(dirt_img)
	
	var col: CollisionShape2D = $CollisionShape2D
	var feet_y: float = col.position.y
	if col.shape is RectangleShape2D:
		feet_y += (col.shape.size.y * 0.5) * col.scale.y
	elif col.shape is CapsuleShape2D:
		feet_y += (col.shape.height * 0.5) * col.scale.y
	
	slide_dust = CPUParticles2D.new()
	slide_dust.texture = dirt_tex
	slide_dust.local_coords = false
	slide_dust.z_index = 15
	slide_dust.position = Vector2(0, feet_y - 2.0)
	slide_dust.emitting = false
	slide_dust.amount = 14
	slide_dust.lifetime = 0.32
	slide_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	slide_dust.direction = Vector2(-1, -0.45).normalized()
	slide_dust.spread = 28.0
	slide_dust.initial_velocity_min = 45.0
	slide_dust.initial_velocity_max = 120.0
	slide_dust.gravity = Vector2(0, 480)
	slide_dust.scale_amount_min = 0.7
	slide_dust.scale_amount_max = 1.3
	slide_dust.color = Color(0.56, 0.43, 0.30, 0.92)
	add_child(slide_dust)
	
func _physics_process(delta: float) -> void:
	if not has_started:
		return 
	if not is_on_floor():
		if is_intro:
			velocity.y += INTRO_GRAVITY * delta
		else:
			velocity.y += GRAVITY * delta
	if is_intro:
		move_and_slide()
		if is_on_floor():
			if fall_lines:
				fall_lines.emitting = false
			anim.play("Duck" + skin_suffix)
			velocity.x = 0
			if not is_landing:
				is_landing = true
				get_parent().shake_screen(11.0, 0.24)
				get_parent().play_landing_sfx()
				spawn_land_dust()
				await get_tree().create_timer(0.45).timeout
				if not has_started or not is_intro:
					return
				is_intro = false
				get_parent().start_game()
		else:
			if fall_lines:
				fall_lines.emitting = (not is_on_floor() and velocity.y > 380.0 and not game_over)
			anim.play("Fall" + skin_suffix)
		return
	if game_over:
		if not is_on_floor():
			velocity.x = move_toward(velocity.x, 0, WALK_SPEED * delta * 3.0)
			if velocity.y < 0:
				anim.play("Jump" + skin_suffix)
			else:
				anim.play("JumpFall" + skin_suffix)
			move_and_slide()
			return
		velocity.x = 0
		if fall_lines:
			fall_lines.emitting = false
		if slide_dust:
			slide_dust.emitting = false
		anim.play("Confused" + skin_suffix) 
		return
	
	if cooldown_timer > 0.0:
		cooldown_timer -= delta
	if turn_timer > 0.0:
		turn_timer -= delta
		
	var direction := Input.get_axis("ui_left", "ui_right")
	var main = get_parent()
	is_running = Input.is_action_pressed("Sprint") and direction != 0.0 and not is_sliding and not main.stamina_exhausted
		
	if Input.is_action_just_pressed("Jump") and is_on_floor() and not is_sliding:
			velocity.y = JUMP_VELOCITY
	
	#Slide
	if Input.is_action_just_pressed("Slide") and is_on_floor() and not is_sliding and cooldown_timer <= 0.0:
		is_sliding = true
		slide_timer = SLIDE_DURATION
		cooldown_timer = SLIDE_COOLDOWN
		slide_direction = direction if direction != 0 else last_facing
		last_facing = slide_direction
		anim.flip_h = slide_direction < 0
		
	if is_sliding:
		slide_timer -= delta
		var progress = 1.0 - (slide_timer / SLIDE_DURATION)
		velocity.x = lerp(SLIDE_SPEED, WALK_SPEED * 0.5, progress) * slide_direction
		anim.play("Slide" + skin_suffix)
		
		if slide_dust:
			slide_dust.position.x =-slide_direction * 10.0
			slide_dust.direction = Vector2(-slide_direction, -0.45).normalized()
			slide_dust.emitting = is_on_floor()
		
		if slide_timer <= 0.0:
			is_sliding = false
			if slide_dust:
				slide_dust.emitting = false
	else:
		if slide_dust:
			slide_dust.emitting = false
		var target_speed = (RUN_SPEED if is_running else WALK_SPEED) * speed_multiplayer
		if direction != 0:
			if sign(direction) != sign(last_facing):
					turn_timer = 0.08
					last_facing = direction

			velocity.x = direction * target_speed
			anim.flip_h = direction < 0
		else:
			velocity.x = move_toward(velocity.x, 0, target_speed)
			
		if not is_on_floor():
			if velocity.y < 0:
				anim.play("Jump" + skin_suffix)
			else:
				anim.play("JumpFall" + skin_suffix)
		elif direction != 0:
				if turn_timer > 0.0 and anim.sprite_frames.has_animation("Turn" + skin_suffix):
					anim.play("Turn" + skin_suffix)
				elif is_running:
					anim.play("Run" + skin_suffix)
				else:
					anim.play("Walk" + skin_suffix)
		else:
			velocity.x = move_toward(velocity.x, 0, target_speed)
			anim.play("Idle" + skin_suffix)
	move_and_slide()
	if fall_lines:
		fall_lines.emitting = (not is_on_floor() and velocity.y > 260.0 and not game_over)
func spawn_land_dust() -> void:
	var img = Image.create(3, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var tex = ImageTexture.create_from_image(img)
	
	var col: CollisionShape2D = $CollisionShape2D
	var feet_pos = col.global_position
	if col.shape is RectangleShape2D:
		feet_pos.y += (col.shape.size.y * 0.5) * col.global_scale.y
	elif col.shape is CapsuleShape2D:
		feet_pos.y += (col.shape.height * 0.5) * col.global_scale.y
	for dir_x in [-1.0, 1.0]:
		var dust = CPUParticles2D.new()
		dust.texture = tex
		dust.global_position = feet_pos + Vector2(dir_x * 10.0, -2.0)
		dust.z_index = 15
		dust.emitting = true
		dust.one_shot = true
		dust.explosiveness = 0.95
		dust.amount= 10
		dust.lifetime = 0.35
		dust.direction = Vector2(dir_x, -0.35).normalized()
		dust.spread = 22.0
		dust.initial_velocity_min = 45.0
		dust.initial_velocity_max = 125.0
		dust.damping_min = 90.0
		dust.damping_max = 140.0
		dust.gravity = Vector2(0, 520)
		dust.scale_amount_min = 0.8
		dust.scale_amount_max = 1.4
		dust.color = Color(0.56, 0.43, 0.30, 0.92)
		get_parent().add_child(dust)
		get_tree().create_timer(0.6).timeout.connect(dust.queue_free)
		
	
	  
			
