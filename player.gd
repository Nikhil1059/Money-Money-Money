extends CharacterBody2D

const WALK_SPEED = 360.0
const RUN_SPEED = 640.0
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

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
var skin_suffix: String = ""

func set_skin_suffix(new_suffix: String) -> void:
	skin_suffix = new_suffix
	$AnimatedSprite2D.play("Idle" + skin_suffix)

func _physics_process(delta: float) -> void:
	if not has_started:
		return 
	if not is_on_floor():
		if is_intro:
			velocity.y += INTRO_GRAVITY * delta
		else:
			velocity.y += GRAVITY * delta
	if is_intro:
		if is_on_floor():
			anim.play("Duck" + skin_suffix)
			velocity.x = 0
			move_and_slide()
			if not is_landing:
				is_landing = true
				get_parent().shake_screen(11.0, 0.24)
				if get_parent().play_landing_sfx():
					get_parent().play_landing_sfx()
				spawn_land_dust()
				await get_tree().create_timer(0.45).timeout
				is_intro = false
				get_parent().start_game()
		else:
			anim.play("Fall" + skin_suffix)
			move_and_slide()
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
		anim.play("Confused" + skin_suffix) 
		return
	if cooldown_timer > 0.0:
			cooldown_timer -= delta
	if turn_timer > 0.0:
			turn_timer -= delta
	if run_cooldown_timer > 0.0:
		run_cooldown_timer -= delta
	if is_running:
		run_timer -= delta
		if run_timer <= 0.0:
			is_running = false
			
	var direction := Input.get_axis("ui_left", "ui_right")
	if Input.is_action_just_pressed("Sprint") and not is_running and not is_sliding and run_cooldown_timer <= 0.0:
		is_running = true
		run_timer = RUN_DURATION
		run_cooldown_timer = RUN_COOLDOWN
		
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
		
		if slide_timer <= 0.0:
			is_sliding = false
	else:
		var target_speed = WALK_SPEED * speed_multiplayer
		if is_running:
			var run_progress = 1.0 - (run_timer / RUN_DURATION)
			target_speed = lerp(RUN_SPEED, WALK_SPEED, run_progress) * speed_multiplayer
			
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
		
	
	  
			
