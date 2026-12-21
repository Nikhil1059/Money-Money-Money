extends Node

var score = 0
var taiyaki_scene = preload("res://taiyaki.tscn")
var thief_scene= preload("res://thief.tscn")
var thief_timer: float = 0.0
var last_spawn_x: float = 576.0
var rush_timer: float = 10.0
var intro_bill_timer: float = 0.0
var cursor_arrow: ImageTexture
var cursor_click: ImageTexture
var welcome_pulse_tween: Tween

var tex_heart_sheet = preload("res://UI/WH0Mou.png")
var tex_heart_full:= AtlasTexture.new()
var tex_heart_empty:= AtlasTexture.new()
var hearts: int = 3
var max_hearts: int = 3

var game_active: bool = false

var welcome_active: bool = false
var welcome_overlay: Control
var welcome_dismissing: bool = false


const SAVE_PATH := "user://savegame.save"
@export var debug_start_money: int = 0
@export var debug_force_tutorial: bool = false
var tutorial_done: bool = false
var music_volume: float = 1.0
var music_muted: bool = false
var sfx_volume: float = 1.0
var sfx_muted: bool = false
var screen_shake_enabled: bool = true
var last_bomb_sfx_time: int = 0
var music_tween: Tween

var player_name: String = ""
var player_id: String = ""
var best_score: int = 0
const CHEAT_CODE := "agabuga"
const CHEAT_AMOUNT: int = 500
var cheat_buffer: String = ""

func get_music_target_db(paused_duck: bool = false) -> float:
	if music_muted or music_volume <= 0.001:
		return -80.0
	var base_db: float = -14.0 if paused_duck else -4.0
	return base_db + linear_to_db(clamp(music_volume, 0.001, 1.0))
	
func apply_music_volume() -> void:
	var target_db = get_music_target_db(get_tree().paused)
	if menu_bg_player and menu_bg_player.playing:
		menu_bg_player.volume_db = target_db
	if game_bg_player and game_bg_player.playing:
		game_bg_player.volume_db = target_db
		
var bank_money: int = 0
var speed_level: int = 1
var magnet_level: int = 0
var heart_level: int = 0

const SKINS := [
	{"name": "Default", "suffix": "", "cost": 0},
	{"name": "Female", "suffix": "_Female", "cost": 0},
	{"name": "Robot", "suffix": "_Robot", "cost": 30},
	{"name": "Zombie", "suffix": "_Zombie", "cost": 50}
]
var unlocked_skins: Array = [0, 1]
var equipped_skin: int = 0
var viewed_skin: int = 0

var hazard_scene = preload("res://hazard.tscn")
var hazard_timer: float = 8.0
var bomb_wave_active: bool = false
var bomb_wave_cooldown: float = 15
var bomb_rain_count: int = 0
var run_time: float = 0.0
var gold_active_timer: float = 0.0
var last_gold_x: float = 576.0
var next_heart_milestone: int = 67
var next_heart_from_left: bool = true
var max_stamina: float = 100.0
var stamina: float = 100.0
var stamina_exhausted: bool = false
var stamina_bar: ProgressBar
var stamina_fill_sb: StyleBoxFlat

var menu_bg_player: AudioStreamPlayer
var game_bg_player: AudioStreamPlayer
var menu_bgm_stream = preload("res://Audio/Menu_bgm.wav")
var game_bgm_stream = preload("res://Audio/Game_bgm.wav")
var sfx_bomb = preload("res://Audio/bomb.wav")
var sfx_buy = preload("res://Audio/buy.wav")
var sfx_gameover = preload("res://Audio/ending.wav")
var sfx_gold = preload("res://Audio/gold.wav")
var sfx_pickup = preload("res://Audio/pickup.wav")
var sfx_thief = preload("res://Audio/thief.wav")
var sfx_door = preload("res://Audio/door.wav")
var sfx_switch_1 = preload("res://Audio/1.ogg")
var sfx_switch_2 = preload("res://Audio/2.ogg")
var sfx_lose_heart = preload("res://Audio/lose_heart.wav")

@onready var start_btn: Button = $StartScreen/VBoxContainer/StartButton

func play_sfx(stream: AudioStream, pitch_min: float = 1.0, pitch_max: float = 1.0, vol_db: float = 0.0) -> void:
	if not stream or sfx_muted or sfx_volume <= 0.001:
		return
	var player = AudioStreamPlayer.new()
	player.stream =stream
	player.volume_db = vol_db + linear_to_db(clamp(sfx_volume, 0.001, 1.0))
	player.pitch_scale = randf_range(pitch_min, pitch_max)
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)
	
func play_bomb_sfx() -> void:
	var now: int = Time.get_ticks_msec()
	if now - last_bomb_sfx_time < 160:
		return
	last_bomb_sfx_time = now
	play_sfx(sfx_bomb, 0.95, 1.05, 1.0)
	
func play_landing_sfx() -> void:
	play_sfx(sfx_door, 0.72, 0.78, 1.5)
	
func _ready() -> void:
	$MoneyHUD/WalletMargin/WalletIcon.pivot_offset = $MoneyHUD/WalletMargin/WalletIcon.size / 2.0
	$HeartsContainer.visible = false
	start_btn.pressed.connect(_on_start_button_pressed)
	start_btn.button_down.connect(_on_start_button_down)
	start_btn.button_up.connect(_on_start_button_up)
	setup_arcade_button_style(start_btn)
	$GameOverPanel/VBoxContainer/MenuButton.pressed.connect(_on_menu_button_pressed)
	var pause_panel = $ShopLayer/PausePanel
	pause_panel.visible = false
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	var resume_btn = pause_panel.get_node("VBoxContainer/ResumeButton")
	var home_btn= pause_panel.get_node("VBoxContainer/HomeButton")
	resume_btn.pressed.connect(_on_resume_button_pressed)
	home_btn.pressed.connect(_on_pause_home_button_pressed)
	polish_pause_menu()
	
	$Player.visible = false
	$MoneyHUD/WalletMargin/WalletIcon.visible = false
	$MoneyHUD/ScoreColumn/Score.visible = false
	$LossLabel.visible = false
	$GameOverPanel.visible = false
	$ShopLayer/SettingsPanel.visible = false
	$ShopLayer/ShopPanel.visible = false
	$ShopLayer/UpgradeInfoPopup.visible = false
	var list = $ShopLayer/ShopPanel/CenterContainer/ShopList
	var info_items = [
		[list.get_node("SpeedRow/SpeedInfoButton"), "Increases your movement speed by +10% per level."],
		[list.get_node("MagnetRow/MagnetInfoButton"), "Pulls nearby falling cash and gold bars toward you."],
		[list.get_node("HeartRow/HeartInfoButton"), "Adds +1 extra starting heart per level (up to 6 total)."]
	]
	for item in info_items:
		var btn: Button = item[0]
		var desc: String = item[1]
		btn.mouse_entered.connect(_show_upgrade_info.bind(btn, desc))
		btn.mouse_exited.connect(_hide_upgrade_info)
		btn.pressed.connect(_toggle_upgrade_info.bind(btn, desc))
		
	var skin_row = list.get_node("SkinRow")
	skin_row.get_node("PrevSkinBtn").pressed.connect(_on_prev_skin_pressed)
	skin_row.get_node("NextSkinBtn").pressed.connect(_on_next_skin_pressed)
	skin_row.get_node("SkinActionBtn").pressed.connect(_on_skin_action_pressed)
	
	cursor_arrow = make_cursor_tex("res://UI/light/pointer.png", 32)
	cursor_click = make_cursor_tex("res://UI/light/click.png", 32)
	Input.set_custom_mouse_cursor(cursor_arrow, Input.CURSOR_ARROW, Vector2(4, 4))
	Input.set_custom_mouse_cursor(cursor_arrow, Input.CURSOR_POINTING_HAND, Vector2(4, 4))
	
	$ShopLayer/BankPill/MenuBankHud.visible = true
	await get_tree().process_frame
	var title_label = $StartScreen/VBoxContainer/TitleLabel
	title_label.pivot_offset = title_label.size / 2.0
	var start_y = title_label.position.y
	var title_tween = create_tween().set_loops()
	title_tween.tween_property(title_label, "position:y", start_y - 3.0, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	title_tween.tween_property(title_label, "position:y", start_y, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var w = tex_heart_sheet.get_width() / 3.0
	var h = tex_heart_sheet.get_height()
	var pad_y = h * 0.30
	var crop_h = h * 0.40
	tex_heart_full.atlas = tex_heart_sheet
	tex_heart_full.region = Rect2(0, pad_y, w, crop_h)
	tex_heart_empty.atlas = tex_heart_sheet
	tex_heart_empty.region = Rect2(w, pad_y, w, crop_h)
	tex_heart_full.filter_clip = true
	tex_heart_empty.filter_clip = true
	load_game()
	
	menu_bg_player = AudioStreamPlayer.new()
	menu_bg_player.stream = menu_bgm_stream
	menu_bg_player.volume_db = -4.0
	add_child(menu_bg_player)
	
	game_bg_player = AudioStreamPlayer.new()
	game_bg_player.stream = game_bgm_stream
	game_bg_player.volume_db = -80.0
	add_child(game_bg_player)
	
	menu_bg_player.play()
	apply_music_volume()
	polish_settings_menu()
	setup_leaderboard_ui()
	setup_stamina_bar()
	
	show_welcome_screen()
	
func start_game() -> void:
	if debug_force_tutorial or not tutorial_done:
		start_live_controls_tutorial()
		return
	begin_normal_run()
	
func begin_normal_run() -> void:
	stamina = max_stamina
	stamina_exhausted = false
	stamina_bar.value = max_stamina
	stamina_bar.visible = true
	bomb_wave_active = false
	bomb_wave_cooldown = 15.0
	bomb_rain_count = 0
	if game_bg_player:
		game_bg_player.pitch_scale = 1.0
	run_time = 0.0
	gold_active_timer = 0.0
	last_gold_x = 576.0
	next_heart_milestone = 67
	rush_timer = randf_range(5.5, 7.5)
	hazard_timer = randf_range(9.0, 11.5)
	thief_timer = randf_range(18.0, 22.0)
	game_active = true
	score = 0
	max_hearts = min(3 + heart_level, $HeartsContainer.get_child_count())
	hearts = max_hearts
	for i in range($HeartsContainer.get_child_count()):
		var h = $HeartsContainer.get_child(i)
		h.visible = i < max_hearts
		h.texture = tex_heart_full
	$MoneyHUD/ScoreColumn/Score.text = "0$"
	$MoneyHUD/WalletMargin/WalletIcon.visible = true
	$MoneyHUD/ScoreColumn/Score.visible = true
	$HeartsContainer.visible = true
	_on_timer_timeout()
	$Timer.start()
	$Player.speed_multiplayer = 1.0 + ((speed_level - 1) * 0.10)
	

func _process(delta: float) -> void:
	
	if $StartScreen.visible:
		if welcome_active or (tut_overlay and is_instance_valid(tut_overlay)):
			return
		intro_bill_timer -= delta
		if intro_bill_timer <= 0.0:
			intro_bill_timer = 0.28
			var demo_bill = taiyaki_scene.instantiate()
			demo_bill.position= Vector2(randf_range(60.0, 1092.0), -50)
			demo_bill.add_to_group("demo_bills")
			add_child(demo_bill)
		return
	
	if live_tut_active:
		if live_tut_transitioning:
			return
		var dir = Input.get_axis("ui_left", "ui_right")
		match live_tut_stage:
			0:
				if dir != 0.0:
					if dir < 0.0:
						live_moved_left = true
					else:
						live_moved_right = true
					live_walk_time += delta
					var rem = max(0.0, 2.0 - live_walk_time)
					if not (live_moved_left and live_moved_right):
						live_tut_sub.text = "Try both left and right! (" + str(snapped(rem, 0.1))+ "s left)"
					elif rem > 0.0:
						live_tut_sub.text = "Keep walking around...(" + str(snapped(rem, 0.1)) + "s left)"
				if live_moved_left and live_moved_right and live_walk_time >= 2.0:
					advance_live_tut()
			1:
				if $Player.is_on_floor():
					live_was_jumping = false
				elif $Player.velocity.y < -500.0 and not live_was_jumping:
					live_was_jumping = true
					live_action_count += 1
					live_tut_sub.text = "Nice Jump! (" + str(live_action_count) + " / 2)"
					if live_action_count >= 2:
						advance_live_tut()
			2:
				if not $Player.is_sliding:
					live_was_sliding = false
				elif not live_was_sliding:
					live_was_sliding = true
					live_action_count += 1
					live_tut_sub.text = "yeaa nice slide! (" + str(live_action_count) + " / 2)"
					if live_action_count >= 2:
						advance_live_tut()
			3:
				if not $Player.is_running:
					live_was_running = false
				elif not live_was_running:
					live_was_running = true
					live_action_count += 1
					live_tut_sub.text = "Speed boost! (" + str(live_action_count) + " / 2)"
					if live_action_count >= 2:
						advance_live_tut()
		return
				
				
		
		
	if not game_active:
		return

		
	run_time += delta
	rush_timer -= delta
	
	var running_now: bool = $Player.is_running and not stamina_exhausted
	
	if running_now:
		stamina = max(0.0, stamina - 160.0 * delta)
		if stamina <= 0.0:
			stamina_exhausted = true
			$Player.is_running = false
	else:
		var refill_rate: float = 28.0
		stamina = min(max_stamina, stamina + refill_rate * delta)
		if stamina_exhausted and stamina >= 60.0:
			stamina_exhausted = false
			
	stamina_bar.value = stamina
	if stamina_exhausted:
		stamina_fill_sb.bg_color = Color("#FF5C5C") #red
	elif stamina < 60.0:
		stamina_fill_sb.bg_color = Color("#FFD43B")#yellow
	else:
		stamina_fill_sb.bg_color = Color("#5CFF7A")#green
		
	if bomb_wave_active:
		return
				
	bomb_wave_cooldown -= delta
	if bomb_wave_cooldown <= 0.0 and run_time >= 15.0:
		start_bomb_rain()
		return
	
	if gold_active_timer > 0.0:
		gold_active_timer -= delta
		
	if run_time >= 8.0:
		hazard_timer -= delta
		if hazard_timer <= 0.0:
			var upg = get_upgrade_points()
			var time_ramp = run_time * 0.03
			var score_ramp = score * 0.02
			var upg_ramp = upg * 0.14
			hazard_timer = max(3.0,randf_range(7.2, 9.2) - time_ramp - score_ramp - upg_ramp)
			spawn_hazard(gold_active_timer > 0.0)
			
				
	if run_time >= 18.0:
		thief_timer -= delta
		if thief_timer <= 0.0:
			var upg = get_upgrade_points()
			thief_timer = max(9.0, randf_range(18.0, 24.0) - (score * 0.04) - (upg * 0.35))
			spawn_thief()
		
		
	
func _on_timer_timeout() -> void:
	var upg = get_upgrade_points()
	var taiyaki = taiyaki_scene.instantiate()
	var spawn_x: float
	var speed_scale = clamp(1.15 + (run_time * 0.0042) + (score * 0.0016) + (upg * 0.025), 1.15, 1.95 + (upg * 0.02))
	
	
	if rush_timer <= 0.0:
		rush_timer = randf_range(8.0, 10.0)
		gold_active_timer = 3.8
		var gold_dir = 1.0 if last_spawn_x < 576.0 else -1.0
		spawn_x = clamp(last_spawn_x + (randf_range(240.0, 380.0) * gold_dir), 110.0, 1042.0)
		taiyaki.make_gold_bar()
		taiyaki.speed *= min(speed_scale, 1.42)
		last_gold_x = spawn_x
		$Timer.start($Timer.wait_time + 0.55)
	else:
		var direction_sign = 1.0 if randf() > 0.5 else -1.0
		var min_dist = min(310.0, 150.0 + (score * 1.1))
		var max_dist = min(490.0, 280.0 + (score * 1.4))
		var offset = randf_range(min_dist, max_dist) * direction_sign
		
		if last_spawn_x + offset > 1052.0 or last_spawn_x + offset < 100.0:
			offset = -offset
		spawn_x = clamp(last_spawn_x + offset, 100.0, 1052.0)
		taiyaki.speed_mult = speed_scale
		
		
	last_spawn_x = spawn_x
	taiyaki.position = Vector2(spawn_x, -50)
	taiyaki.add_to_group("active_bills")
	add_child(taiyaki)

func update_score(points: int = 1) -> void:
	if not game_active:
		return
	score += points
	$MoneyHUD/ScoreColumn/Score.text = str(score) + "$"
	$MoneyHUD/WalletMargin/WalletIcon.scale = Vector2(1.05, 1.05)
	var tween= create_tween()
	tween.tween_property($MoneyHUD/WalletMargin/WalletIcon, "scale", Vector2(1, 1), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	$Timer.wait_time = clamp(1.45 - (score * 0.004), 0.78 , 1.45)
	if score >= next_heart_milestone:
		next_heart_milestone += 50
		if hearts < max_hearts:
			spawn_flying_heart()
	
func spawn_floating_text(world_pos: Vector2, amount: int, on_top:bool = false) -> void:
	var lbl = Label.new()
	lbl.text = "+$" + str(amount)
	lbl.z_index = 100 if on_top else 20
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if amount > 1:
		play_sfx(sfx_gold, 0.98, 1.04, 1.5)
		shake_screen(4.5, 0.15)
		flash_screen(Color(1.0, 0.85, 0.2, 0.22), 0.26)
	else:
		play_sfx(sfx_pickup, 0.95, 1.08, -1.0)
	
	var custom_font = $LossLabel.get_theme_font("font")
	if custom_font:
		lbl.add_theme_font_override("font", custom_font)
	lbl.add_theme_font_size_override("font_size", 32 if on_top else 26 if amount > 1 else 20)
	lbl.add_theme_color_override("font_color", Color("#FFD15C") if amount > 1 else Color("#5CFF7A"))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	
	lbl.position = world_pos + Vector2(randf_range(-18.0, 18), -28.0)
	if on_top:
		$ShopLayer.add_child(lbl)
	else:
		add_child(lbl)
	
	await get_tree().process_frame
	lbl.pivot_offset = lbl.size / 2.0
	lbl.scale = Vector2(0.6, 0.6)
	
	var tween = create_tween().set_parallel(true)
	tween.tween_property(lbl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(lbl, "position:y", lbl.position.y- 42.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.35).set_delay(0.30)
	tween.chain().tween_callback(lbl.queue_free)
		
func setup_arcade_button_style(btn: Button) -> void:
	for state_name in ["normal", "hover", "pressed", "focus"]:
		var sb = btn.get_theme_stylebox(state_name)
		if sb is StyleBoxFlat:
			var copy: StyleBoxFlat = sb.duplicate()
			copy.border_width_bottom = 2 if state_name == "pressed" else 7
			copy.border_color = copy.bg_color.darkened(0.35)
			btn.add_theme_stylebox_override(state_name, copy)
			
var is_starting_transition: bool = false

func _on_start_button_down() -> void:
	play_sfx(sfx_switch_1, 0.98, 1.04, 0.0)
	var btn = start_btn
	var sb = btn.get_theme_stylebox("pressed")
	if sb is StyleBoxFlat:
		sb.border_width_bottom = 1
	var tween = create_tween()
	tween.tween_property(btn, "position:y", btn.position.y + 5.0, 0.05)
	
func _on_start_button_up() -> void:
	if is_starting_transition:
		return
	var btn = start_btn
	var tween = create_tween()
	tween.tween_property(btn, "position:y", btn.position.y - 5.0, 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	
func _on_start_button_pressed() -> void:
	if is_starting_transition:
		return
	is_starting_transition = true
	
	var btn = start_btn
	var orig_y = btn.position.y
	
	var pressed_sb = btn.get_theme_stylebox("pressed")
	if pressed_sb is StyleBoxFlat:
		pressed_sb.border_width_bottom = 1
	btn.add_theme_stylebox_override("normal", pressed_sb)
	btn.add_theme_stylebox_override("hover", pressed_sb)
	
	var press_tween = create_tween()
	press_tween.tween_property(btn, "position:y", orig_y + 6.0, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await press_tween.finished
	await get_tree().create_timer(0.12).timeout
	
	switch_music(true)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	
	var vp_size = get_viewport().get_visible_rect().size
	var top_bar = ColorRect.new()
	top_bar.color = Color(0.07, 0.08, 0.11, 1.0)
	top_bar.size = Vector2(vp_size.x, vp_size.y * 0.52)
	top_bar.position = Vector2(0, -top_bar.size.y)
	top_bar.z_index = 50
	$ShopLayer.add_child(top_bar)
	
	var bot_bar = ColorRect.new()
	bot_bar.color = Color(0.07, 0.08, 0.11, 1.0)
	bot_bar.size = Vector2(vp_size.x, vp_size.y * 0.52)
	bot_bar.position = Vector2(0, vp_size.y)
	bot_bar.z_index = 50
	$ShopLayer.add_child(bot_bar)
	
	var trim_top = ColorRect.new()
	trim_top.color = Color("#FFD43B")
	trim_top.size = Vector2(vp_size.x, 5)
	trim_top.position = Vector2(0, top_bar.size.y - 5)
	top_bar.add_child(trim_top)
	
	var trim_bot = ColorRect.new()
	trim_bot.color = Color("#FFD43B")
	trim_bot.size = Vector2(vp_size.x, 5)
	trim_bot.position = Vector2(0, 0)
	bot_bar.add_child(trim_bot)
	
	var close_tween = create_tween().set_parallel(true)
	close_tween.tween_property(top_bar, "position:y", 0.0, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	close_tween.tween_property(bot_bar, "position:y", vp_size.y * 0.48, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await close_tween.finished
	
	shake_screen(12.0, 0.24)
	play_sfx(sfx_door, 1.0, 1.0, 2.0)
	var seam_spark = ColorRect.new()
	seam_spark.color = Color(1.0, 0.92, 0.55, 0.95)
	seam_spark.size = Vector2(vp_size.x, 10)
	seam_spark.position = Vector2(0, (vp_size.y * 0.5) - 5.0)
	seam_spark.z_index = 51
	$ShopLayer.add_child(seam_spark)
	var spark_tween = create_tween()
	spark_tween.tween_property(seam_spark, "modulate:a", 0.0, 0.18)
	spark_tween.tween_callback(seam_spark.queue_free)
	
	get_tree().set_group("demo_bills", "monitoring", false)
	get_tree().call_group("demo_bills", "queue_free")
	$StartScreen.visible = false
	$ShopLayer/BankPill/MenuBankHud.visible = false
	$ShopLayer/BankPill.visible =false
	
	btn.position.y = orig_y
	setup_arcade_button_style(btn)
	
	await get_tree().create_timer(0.18).timeout
	
	var open_tween = create_tween().set_parallel(true)
	open_tween.tween_property(top_bar, "position:y", -top_bar.size.y, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	open_tween.tween_property(bot_bar, "position:y", vp_size.y, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await open_tween.finished
	
	top_bar.queue_free()
	bot_bar.queue_free()
	
	$Player.position = Vector2(576, -60)
	$Player.velocity = Vector2.ZERO
	$Player.visible = true
	$Player/CollisionShape2D.set_deferred("disabled", false)
	$Player.has_started = true
	is_starting_transition = false
	
		

	
func lose_heart() -> void:
		if not game_active or hearts <= 0:
			return
		hearts -= 1
		shake_screen(9.0, 0.25)
		flash_screen(Color(0.95, 0.12, 0.12, 0.28), 0.32)
		var heart_node = $HeartsContainer.get_child(hearts)
		heart_node.pivot_offset = heart_node.size / 2.0
		
		var tween = create_tween()
		for i in range(3):
			tween.tween_property(heart_node, "texture", tex_heart_empty, 0.08)
			tween.parallel().tween_property(heart_node, "scale", Vector2(1.25, 1.25), 0.08)
			tween.tween_property(heart_node, "texture", tex_heart_full, 0.08)
			tween.parallel().tween_property(heart_node, "scale", Vector2(1.0, 1.0), 0.08)
		tween.tween_property(heart_node, "texture", tex_heart_empty, 0.05)
			
		if hearts <= 0:
			bomb_wave_active = false
			if game_bg_player:
				game_bg_player.pitch_scale = 1.0
			get_tree().call_group("flying_hearts", "queue_free")
			game_active = false
			$Timer.stop()
			get_tree().set_group("thieves", "monitoring", false)
			get_tree().call_group("thieves", "queue_free")
			$Player.game_over = true
			bank_money += score
			stamina_bar.visible = false
			save_game()
			if score > best_score:
				best_score = score
				save_game()
				submit_high_score(best_score)
			update_shop_ui()
			%CollectedValueLabel.text = "$" + str(score)
			%BankValueLabel.text = "$" + format_money(bank_money)
			$GameOverPanel.visible = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_tree().call_group("hazards", "queue_free")
			switch_music(false)
			play_sfx(sfx_gameover, 1.0, 1.0, 1.0)
		else:
			play_sfx(sfx_lose_heart, 0.98, 1.02, 1.0)
		
			
func _on_menu_button_pressed() -> void:
	play_sfx(sfx_switch_1, 0.98, 1.04, 0.0)
	$GameOverPanel.visible = false
	$Player.visible = false
	$Player/CollisionShape2D.set_deferred("disabled", true)
	$HeartsContainer.visible = false
	$MoneyHUD/WalletMargin/WalletIcon.visible = false
	$MoneyHUD/ScoreColumn/Score.visible = false
	stamina_bar.visible = false
	hearts = max_hearts
	get_tree().call_group("thieves", "queue_free")
	get_tree().set_group("active_bills", "monitoring", false)
	get_tree().call_group("active_bills", "queue_free")
	bomb_wave_active = false
	if game_bg_player:
		game_bg_player.pitch_scale = 1.0
	for i in range(max_hearts):
		$HeartsContainer.get_child(i).texture = tex_heart_full
	$Player.game_over = false
	$Player.has_started = false
	$Player.is_intro = true
	$Player.is_landing = false
	$Player.position = Vector2(576, -60)
	$Player.velocity = Vector2.ZERO
	$Player.is_sliding = false
	$Player.slide_timer = 0.0
	$Player.cooldown_timer = 0.0
	$Player.turn_timer = 0.0
	$Player.is_running = false
	if $Player.fall_lines:
		$Player.fall_lines.emitting = false
	$Player.anim.play("Idle" + $Player.skin_suffix)
	
	$StartScreen.visible = true
	$ShopLayer/BankPill/MenuBankHud.visible = true
	$ShopLayer/BankPill.visible = true
	get_tree().call_group("hazards", "queue_free")
	if not menu_bg_player.playing:
		switch_music(false)
	bomb_rain_count = 0
	
func spawn_thief() -> void:
	var thief = thief_scene.instantiate()
	var from_left = randf() > 0.5	
	thief.direction = 1.0 if from_left else -1.0
	thief.z_index = 10
	thief.position = Vector2(-45.0 if from_left else 1197.0, 560.0)
	thief.add_to_group("thieves")
	add_child(thief)
	
func on_thief_steal() -> void:
	if not game_active or score <= 0:
		return
	var stolen = min(score, max(3, int(score * 0.5)))
	score -= stolen
	play_sfx(sfx_thief, 1.0, 1.0, 0.5)
	shake_screen(6.5, 0.18)
	flash_screen(Color(1.0, 0.45, 0.1, 0.18), 0.22)
	$MoneyHUD/ScoreColumn/Score.text = str(score)+ "$"
	
	$LossLabel.text = "-$" + str(stolen)
	$LossLabel.modulate.a = 1.0
	$LossLabel.visible = true
	var start_y = $LossLabel.position.y
	
	var tween = create_tween()
	tween.tween_property($LossLabel, "position:y", start_y - 25.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property($LossLabel, "modulate:a", 0.0, 0.75)
	tween.tween_callback(func():
		$LossLabel.visible = false
		$LossLabel.position.y = start_y
	)
	
func spawn_hazard(near_gold: bool = false) -> void:
	var hazard = hazard_scene.instantiate()
	var target_x: float = $Player/AnimatedSprite2D.global_position.x
	if near_gold:
		#over time, bomb spawn closer
		var spread = max(45.0, 180.0 - (run_time * 1.6))
		target_x = last_gold_x + randf_range(-spread, spread)
	hazard.position = Vector2(clamp(target_x, 100.0, 1052.0), 82.0)
	var upg = get_upgrade_points()
	var fall_scale = clamp(1.0 + (score * 0.002) + (run_time * 0.0015) + (upg* 0.02), 1.0, 1.55+ (upg * 0.015))
	hazard.fall_speed = randf_range(440.0, 500.0) * fall_scale
	hazard.add_to_group("hazards")
	add_child(hazard)
	
func save_game() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value("player", "bank_money", bank_money)
	cfg.set_value("upgrades", "speed_level", speed_level)
	cfg.set_value("upgrades", "magnet_level", magnet_level)
	cfg.set_value("upgrades", "heart_level", heart_level)
	cfg.set_value("skins", "unlocked_skins", unlocked_skins)
	cfg.set_value("skins", "equipped_skin", equipped_skin)
	cfg.set_value("tutorial", "done", tutorial_done)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "music_muted", music_muted)
	cfg.set_value("settings", "sfx_volume", sfx_volume)
	cfg.set_value("settings", "sfx_muted", sfx_muted)
	cfg.set_value("settings", "screen_shake", screen_shake_enabled)
	cfg.set_value("leaderboard", "player_name", player_name)
	cfg.set_value("leaderboard","player_id", player_id)
	cfg.set_value("leaderboard", "best_score", best_score)
	cfg.save(SAVE_PATH)
	
func load_game() -> void:
	var cfg = ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		bank_money = cfg.get_value("player", "bank_money", 0)
		speed_level = cfg.get_value("upgrades", "speed_level", 1)
		magnet_level = cfg.get_value("upgrades", "magnet_level", 0)
		heart_level = cfg.get_value("upgrades", "heart_level", 0)
		unlocked_skins = cfg.get_value("skins","unlocked_skins", [0, 1])
		if not (1 in unlocked_skins): unlocked_skins.append(1)
		equipped_skin = cfg.get_value("skins", "equipped_skin", 0)
		tutorial_done = cfg.get_value("tutorial", "done", false)
		music_volume = cfg.get_value("settings", "music_volume", 1.0)
		music_muted = cfg.get_value("settings", "music_muted", false)
		sfx_volume = cfg.get_value("settings", "sfx_volume", 1.0)
		sfx_muted = cfg.get_value("settings", "sfx_muted", false)
		screen_shake_enabled = cfg.get_value("settings", "screen_shake", true)
		player_name = cfg.get_value("leaderboard", "player_name", "")
		player_id = cfg.get_value("leaderboard", "player_id", "")
		best_score = cfg.get_value("leaderboard", "best_score", 0)
		
	if player_id == "":
		player_id = str(randi()) + "-" + str(int(Time.get_unix_time_from_system()))
		save_game()
	
	if debug_start_money > 0:
		bank_money = debug_start_money
	viewed_skin = equipped_skin
	$Player.set_skin_suffix(SKINS[equipped_skin]["suffix"])
	update_shop_ui()
func format_money(amount: int) -> String:
	if amount >= 1000:
		var k_val = snapped(amount / 1000.0, 0.1)
		if is_equal_approx(k_val, int(k_val)):
			return str(int(k_val)) + "k"
		return str(k_val) + "k"
	return str(amount)

func update_shop_ui() -> void:
	%MenuBankLabel.text = "$" + format_money(bank_money)
	
	var list = $ShopLayer/ShopPanel/CenterContainer/ShopList
	var speed_cost = speed_level * 8
	var magnet_cost = (magnet_level + 1) * 10
	var heart_cost = (heart_level + 1) * 20

	list.get_node("SpeedRow/SpeedLabel").text = "Move Speed (Lv. " + str(speed_level) + ")"
	list.get_node("SpeedRow/BuySpeedButton").text = "MAX" if speed_level >= 5 else "$" + str(speed_cost)
	list.get_node("SpeedRow/BuySpeedButton").disabled = speed_level >= 5 or bank_money < speed_cost
	list.get_node("MagnetRow/MagnetLabel").text = "Coin Magnet (Lv. " + str(magnet_level) + ")"
	list.get_node("MagnetRow/BuyMagnetButton").text ="MAX" if magnet_level >= 5 else "$" + str(magnet_cost)
	list.get_node("MagnetRow/BuyMagnetButton").disabled = magnet_level >= 5 or bank_money < magnet_cost
	
	list.get_node("HeartRow/HeartLabel").text = "Extra Heart (Lv. " + str(heart_level) + ")"
	list.get_node("HeartRow/BuyHeartButton").text = "MAX" if heart_level >= 3 else "$" + str(heart_cost)
	list.get_node("HeartRow/BuyHeartButton").disabled = heart_level >= 3 or bank_money < heart_cost
	
	var skin_row = list.get_node("SkinRow")
	var skin_data = SKINS[viewed_skin]
	skin_row.get_node("SkinNameLabel").text = skin_data["name"]
	
	var frames: SpriteFrames = $Player/AnimatedSprite2D.sprite_frames
	var anim_name = "Idle" + skin_data["suffix"]
	if frames and frames.has_animation(anim_name):
		skin_row.get_node("PreviewSlot/SkinPreview").texture = frames.get_frame_texture(anim_name, 0)
		
	var action_btn = skin_row.get_node("SkinActionBtn")
	if viewed_skin == equipped_skin:
		action_btn.text = "EQUIPPED"
		action_btn.disabled = true
	elif viewed_skin in unlocked_skins:
			action_btn.text = "EQUIP"
			action_btn.disabled = false
	else:
			action_btn.text = "$" + str(skin_data["cost"])
			action_btn.disabled = bank_money < skin_data["cost"]
				

func open_panel_from_button(panel:Control, btn: Control) -> void:
	panel.visible = true
	await get_tree().process_frame
	panel.pivot_offset = panel.size / 2.0
	var target_pos = panel.position
	var btn_center = btn.get_global_rect().get_center()
	panel.position = btn_center - panel.pivot_offset
	panel.scale = Vector2(0.05, 0.05)
	panel.modulate.a = 0.0
	var tween = create_tween().set_parallel(true)
	tween.tween_property(panel, "position", target_pos, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "modulate:a", 1.0, 0.22)
	
func close_panel_to_button(panel: Control, btn: Control) -> void:
	panel.pivot_offset = panel.size / 2.0
	var original_pos = panel.position
	var btn_center = btn.get_global_rect().get_center()
	var tween = create_tween().set_parallel(true)
	tween.tween_property(panel, "position", btn_center - panel.pivot_offset, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(panel, "scale", Vector2(0.05, 0.05), 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(panel, "modulate:a", 0.0, 0.22)
	await tween.finished
	panel.visible = false
	panel.position = original_pos
	panel.scale = Vector2.ONE
	panel.modulate.a = 1.0

func _on_settings_button_pressed() -> void:
	play_sfx(sfx_switch_1, 0.98, 1.04, 0.0)
	$StartScreen/VBoxContainer.visible = false
	$StartScreen/CornerButtons.visible = false
	$ShopLayer/BankPill/MenuBankHud.visible = false
	$ShopLayer/BankPill.visible = false
	open_panel_from_button($ShopLayer/SettingsPanel, $StartScreen/CornerButtons/SettingsButton)
	if settings_backdrop:
		settings_backdrop.visible = true
		
func _on_close_settings_button_pressed() -> void:
	play_sfx(sfx_switch_1, 0.98, 1.04, 0.0)
	if settings_backdrop:
		settings_backdrop.visible = false
	await close_panel_to_button($ShopLayer/SettingsPanel, $StartScreen/CornerButtons/SettingsButton)
	$StartScreen/VBoxContainer.visible = true
	$StartScreen/CornerButtons.visible = true
	$ShopLayer/BankPill/MenuBankHud.visible = true
	$ShopLayer/BankPill.visible = true
	
func _on_shop_button_pressed() -> void:
	play_sfx(sfx_switch_1, 0.98, 1.04, 0.0)
	$StartScreen/VBoxContainer.visible = false
	$StartScreen/CornerButtons.visible = false
	$ShopLayer/BankPill/MenuBankHud.visible = true
	viewed_skin = equipped_skin
	update_shop_ui()
	open_panel_from_button($ShopLayer/ShopPanel, $StartScreen/CornerButtons/ShopButton)
	
func _on_close_shop_button_pressed() -> void:
	play_sfx(sfx_switch_1, 0.98, 1.04, 0.0)
	_hide_upgrade_info()
	await close_panel_to_button($ShopLayer/ShopPanel, $StartScreen/CornerButtons/ShopButton)
	$StartScreen/VBoxContainer.visible = true
	$StartScreen/CornerButtons.visible = true
	$ShopLayer/BankPill/MenuBankHud.visible = true
	
var active_info_btn: Control = null

func _show_upgrade_info(btn:Control, text: String) -> void:
	active_info_btn = btn
	var popup = $ShopLayer/UpgradeInfoPopup
	popup.get_node("InfoLabel").text = text
	popup.visible = true
	await get_tree().process_frame
	var btn_rect = btn.get_global_rect()
	popup.global_position = Vector2(
		btn_rect.get_center().x - (popup.size.x / 2.0),
		btn_rect.position.y - popup.size.y - 8.0
	)
	
func _hide_upgrade_info() -> void:
	active_info_btn = null
	$ShopLayer/UpgradeInfoPopup.visible = false
		
func _toggle_upgrade_info(btn: Control, text: String) -> void:
	play_sfx(sfx_switch_2, 0.96, 1.05, -1.5)
	if $ShopLayer/UpgradeInfoPopup.visible and active_info_btn == btn:
		_hide_upgrade_info()
	else:
		_show_upgrade_info(btn, text)

	
func _on_buy_speed_button_pressed() -> void:
	var cost = speed_level * 8
	if speed_level < 5 and bank_money >= cost:
		bank_money -= cost
		speed_level += 1
		save_game()
		play_sfx(sfx_buy, 0.98, 1.04, 0.5)
		update_shop_ui()
func _on_buy_magnet_button_pressed() -> void:
	var cost = (magnet_level + 1) * 10
	if magnet_level < 5 and bank_money >= cost:
		bank_money -= cost
		magnet_level += 1
		save_game()
		play_sfx(sfx_buy, 0.98, 1.04, 0.5)
		update_shop_ui()
		
func _on_buy_heart_button_pressed() -> void:
	var cost =(heart_level + 1) * 20
	if heart_level < 3 and bank_money >= cost:
		bank_money -= cost
		heart_level += 1
		save_game()	
		play_sfx(sfx_buy, 0.98, 1.04, 0.5)
		update_shop_ui()
		
func _on_prev_skin_pressed() -> void:
	play_sfx(sfx_switch_2, 0.96, 1.05, -1.5)
	viewed_skin = wrapi(viewed_skin - 1, 0, SKINS.size())
	update_shop_ui()
	
func _on_next_skin_pressed() -> void:
	play_sfx(sfx_switch_2, 0.96,1.05, -1.5)
	viewed_skin = wrapi(viewed_skin + 1, 0, SKINS.size())
	update_shop_ui()
	
	
func _on_skin_action_pressed() -> void:
	var skin_data = SKINS[viewed_skin]
	if viewed_skin in unlocked_skins:
		play_sfx(sfx_switch_1, 1.05, 1.10, 0.0)
		equipped_skin = viewed_skin
		$Player.set_skin_suffix(skin_data["suffix"])
		save_game()
		update_shop_ui()
	elif bank_money >= skin_data["cost"]:
		play_sfx(sfx_buy, 0.98, 1.04, 0.5)
		bank_money -= skin_data["cost"]
		unlocked_skins.append(viewed_skin)
		equipped_skin = viewed_skin
		$Player.set_skin_suffix(skin_data["suffix"])
		save_game()
		update_shop_ui()
		
func _on_mute_toggle_button_toggled(toggled_on: bool) -> void:
	play_sfx(sfx_switch_2, 0.96, 1.05, -1.5)
	%MuteToggleButton.text = "ON" if toggled_on else "OFF"
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), toggled_on)
	
func shake_screen(intensity: float = 8.0, duration: float = 0.22) -> void:
	if not screen_shake_enabled:
		return
	var cam: Camera2D = $Camera2D
	var steps = int(duration / 0.03)
	var tween = create_tween()
	for i in range(steps):
		var decay = 1.0 - (float(i) / steps)
		var offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * intensity * decay
		tween.tween_property(cam, "offset", offset, 0.03)
	tween.tween_property(cam, "offset", Vector2.ZERO, 0.03)
	
func flash_screen(flash_color: Color, duration: float = 0.28, hold_time: float = 0.0) -> void:
	var flash: ColorRect = $ShopLayer/ScreenFlash
	flash.color = flash_color
	var tween = create_tween()
	if hold_time > 0.0:
		tween.tween_interval(hold_time)
	tween.tween_property(flash, "color:a", 0.0,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
func make_cursor_tex(path: String, target_size: int = 32) -> ImageTexture:
	var img: Image = load(path).get_image()
	img.resize(target_size, target_size, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)
	
func _input(event: InputEvent) -> void:
	if welcome_active:
		if not welcome_dismissing:
			var valid_key: bool = (event is InputEventKey and event.pressed and not event.echo)
			var valid_click: bool = (event is InputEventMouseButton and event.pressed)
			if valid_key or valid_click:
				dismiss_welcome_screen()
				get_viewport().set_input_as_handled()
		return
		
	if event.is_action_pressed("ui_cancel"):
		if game_active and not is_starting_transition:
			toggle_pause()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if not (lb_name_input and is_instance_valid(lb_name_input) and lb_name_input.has_focus()):
			if event.unicode >= 32 and event.unicode <= 126:
				cheat_buffer = (cheat_buffer + char(event.unicode).to_lower()).right(CHEAT_CODE.length())
				if cheat_buffer == CHEAT_CODE:
					cheat_buffer = ""
					activate_money_cheat()
			
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Input.set_custom_mouse_cursor(cursor_click, Input.CURSOR_ARROW, Vector2(4, 4))
		Input.set_custom_mouse_cursor(cursor_click, Input.CURSOR_POINTING_HAND, Vector2(4, 4))
		await get_tree().create_timer(0.14).timeout
		Input.set_custom_mouse_cursor(cursor_arrow, Input.CURSOR_ARROW, Vector2(4, 4))
		Input.set_custom_mouse_cursor(cursor_arrow, Input.CURSOR_POINTING_HAND, Vector2(4, 4))
		
func switch_music(to_gameplay: bool) -> void:
	if music_tween and music_tween.is_valid():
		music_tween.kill()
	var fade_in = game_bg_player if to_gameplay else menu_bg_player
	var fade_out = menu_bg_player if to_gameplay else game_bg_player
	if not fade_in.playing:
		fade_in.volume_db = -40.0
		fade_in.play()
	music_tween = create_tween().set_parallel(true)
	music_tween.tween_property(fade_in, "volume_db", get_music_target_db(false), 0.45)
	music_tween.tween_property(fade_out, "volume_db", -45.0, 0.45)
	music_tween.chain().tween_callback(fade_out.stop)
	
var pause_backdrop: ColorRect

func polish_pause_menu() -> void:
	var panel: PanelContainer = $ShopLayer/PausePanel
	var vbox: VBoxContainer = panel.get_node("VBoxContainer")
	var title: Label = vbox.find_children("*", "Label", false, false)[0]
	var resume_btn: Button = vbox.get_node("ResumeButton")
	var home_btn: Button = vbox.get_node("HomeButton")
	var custom_font = $LossLabel.get_theme_font("font")
	
	#dark backdrop
	pause_backdrop = ColorRect.new()
	pause_backdrop.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_backdrop.visible = false
	pause_backdrop.color = Color(0.04, 0.05, 0.08, 0.65)
	pause_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	$ShopLayer.add_child(pause_backdrop)
	$ShopLayer.move_child(pause_backdrop, panel.get_index())
	
	#centered card
	panel.custom_minimum_size = Vector2(340, 270)
	panel.size = Vector2(340, 270)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -170
	panel.offset_top = -135
	panel.offset_right = 170
	panel.offset_bottom = 135
	
	var card_sb = StyleBoxFlat.new()
	card_sb.bg_color = Color("#161b26")
	card_sb.border_color = Color("FFD43B")
	card_sb.set_border_width_all(3)
	card_sb.border_width_bottom = 8
	card_sb.set_border_width_all(3)
	card_sb.border_width_bottom = 8
	card_sb.set_corner_radius_all(18)
	card_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	card_sb.shadow_size = 16
	card_sb.shadow_offset = Vector2(0, 8)
	card_sb.content_margin_left = 28
	card_sb.content_margin_right = 28
	card_sb.content_margin_top = 22
	card_sb.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", card_sb)
	
	#title and spacing
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		title.add_theme_font_override("font", custom_font)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("#FFD43B"))
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	title.add_theme_constant_override("outline_size", 5)
	
	#buttons
	var btn_configs = [
		[resume_btn, "   RESUME", Color("#2ECC71")],
		[home_btn, "   HOME", Color("#E85D4A")]
	]
	for cfg in btn_configs:
		var btn: Button = cfg[0]
		var label_text: String = cfg[1]
		var col: Color = cfg[2]
		btn.text = label_text
		btn.custom_minimum_size = Vector2(230, 54)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if custom_font:
			btn.add_theme_font_override("font", custom_font)
		btn.add_theme_font_size_override("font_size", 22)
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_hover_color", Color("#FFF8DC"))
		btn.add_theme_color_override("font_outline_color", Color(.05, 0.05, 0.08, 1.0))
		btn.add_theme_constant_override("outline_size", 4)
		
		for state_name in ["normal", "hover", "pressed", "focus"]:
			var sb = StyleBoxFlat.new()
			sb.bg_color = col.lightened(0.08) if state_name == "hover" else (col.darkened(0.08) if state_name == "pressed" else col)
			sb.border_color = col.darkened(0.42)
			sb.set_border_width_all(2)
			sb.border_width_bottom = 2 if state_name == "pressed" else 6
			sb.set_corner_radius_all(12)
			sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
			sb.shadow_size = 4
			sb.shadow_offset = Vector2(0, 3)
			btn.add_theme_stylebox_override(state_name, sb)
			
	#Play icon
	var play_icon = Polygon2D.new()
	play_icon.polygon = PackedVector2Array([Vector2(-7, -9), Vector2(9, 0), Vector2(-7, 9)])
	play_icon.color = Color.WHITE
	play_icon.position = Vector2(52, 25)
	resume_btn.add_child(play_icon)
			
	#House icon
	var house_icon = Polygon2D.new()
	house_icon.polygon = PackedVector2Array([
		Vector2(0, -10), Vector2(11, 0), Vector2(7, 0),
		Vector2(7, 9), Vector2(2, 9), Vector2(2, 3),
		Vector2(-2, 3), Vector2(-2, 9), Vector2(-7, 9),
		Vector2(-7, 0), Vector2(-11, 0)
	])
	house_icon.color = Color.WHITE
	house_icon.position = Vector2(62, 25)
	home_btn.add_child(house_icon)
	
var settings_backdrop : ColorRect

func polish_settings_menu() -> void:
	var panel: PanelContainer = $ShopLayer/SettingsPanel
	var custom_font = $LossLabel.get_theme_font("font")
	
	#Dimmed backdrop
	settings_backdrop = ColorRect.new()
	settings_backdrop.visible = false
	settings_backdrop.color = Color(0.04, 0.05, 0.08, 0.65)
	settings_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	$ShopLayer.add_child(settings_backdrop)
	$ShopLayer.move_child(settings_backdrop, panel.get_index())
	
	#Card styling matching Pause & Tutorial panels
	panel.custom_minimum_size = Vector2(460, 360)
	panel.size = Vector2(460, 360)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -230
	panel.offset_top = -180
	panel.offset_right = 230
	panel.offset_bottom = 180
	
	var card_sb = StyleBoxFlat.new()
	card_sb.bg_color = Color("#161b26")
	card_sb.border_color = Color("#FFD43B")
	card_sb.set_border_width_all(3)
	card_sb.border_width_bottom = 8
	card_sb.set_corner_radius_all(18)
	card_sb.shadow_color = Color(0, 0, 0, 0.6)
	card_sb.shadow_size = 18
	card_sb.shadow_offset = Vector2(0, 8)
	card_sb.content_margin_left = 26
	card_sb.content_margin_right = 26
	card_sb.content_margin_top = 20
	card_sb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", card_sb)
	
	#reuse vboxcontainer for the close button signal
	var vbox: VBoxContainer = panel.find_children("*", "VBoxContainer", true, false)[0]
	var close_btn: Button = null
	for child in vbox.get_children():
		if child is Button and "close" in child.name.to_lower():
			close_btn = child
			vbox.remove_child(child)
			continue
		child.queue_free()
		
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	
	#Title
	var title = Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		title.add_theme_font_override("font", custom_font)
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#FFD43B"))
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	title.add_theme_constant_override("outline_size", 5)
	vbox.add_child(title)
	
	# button styling
	var style_btn = func(btn: Button, col: Color, min_size: Vector2):
		btn.custom_minimum_size = min_size
		if custom_font:
			btn.add_theme_font_override("font", custom_font)
		btn.add_theme_font_size_override("font_size", 16)
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
		btn.add_theme_constant_override("outline_size", 3)
		for state_name in ["normal", "hover", "pressed", "focus"]:
			var sb = StyleBoxFlat.new()
			sb.bg_color = col.lightened(0.08) if state_name == "hover" else (col.darkened(0.08) if state_name == "pressed" else col)
			sb.border_color = col.darkened(0.42)
			sb.set_border_width_all(2)
			sb.border_width_bottom = 2 if state_name == "pressed" else 5
			sb.set_corner_radius_all(10)
			btn.add_theme_stylebox_override(state_name, sb)
			
	# volume slider and mute btn
	var add_volume_row = func(label_text: String, initial_val: float, initial_muted: bool, on_val_change: Callable, on_mute_toggle: Callable):
		var group = VBoxContainer.new()
		group.add_theme_constant_override("separation", 6)
		vbox.add_child(group)
		
		var top = HBoxContainer.new()
		group.add_child(top)
		
		var lbl = Label.new()
		lbl.text = label_text + " (" + str(int(round(initial_val * 100))) + "%)"
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if custom_font:
			lbl.add_theme_font_override("font", custom_font)
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", Color("EEF2F7"))
		top.add_child(lbl)
		
		var mute_btn = Button.new()
		mute_btn.text = "MUTED" if initial_muted else "ON"
		style_btn.call(mute_btn, Color("#E85D4A") if initial_muted else Color("#2ECC71"), Vector2(88, 34))
		top.add_child(mute_btn)
		
		var slider = HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = initial_val
		slider.editable = not initial_muted
		slider.custom_minimum_size = Vector2(0, 24)
		
		var track_sb = StyleBoxFlat.new()
		track_sb.bg_color = Color("#252D40")
		track_sb.set_corner_radius_all(5)
		track_sb.content_margin_top = 5
		track_sb.content_margin_bottom = 5
		slider.add_theme_stylebox_override("slider", track_sb)
		
		var fill_sb = StyleBoxFlat.new()
		fill_sb.bg_color = Color("#FFD43B")
		fill_sb.set_corner_radius_all(5)
		slider.add_theme_stylebox_override("grabber_area", fill_sb)
		slider.add_theme_stylebox_override("grabber_area_highlight", fill_sb)
		group.add_child(slider)
		
		slider.value_changed.connect(func(v: float):
			on_val_change.call(v)
			lbl.text = label_text + " (" + str(int(round(v * 100))) + "%)"
			save_game()
		)
		slider.drag_ended.connect(func(changed:bool):
			if changed and label_text == "SFX":
				play_sfx(sfx_pickup, 0.98, 1.04, -1.0)
		)
		mute_btn.pressed.connect(func():
			var is_now_muted: bool = on_mute_toggle.call()
			mute_btn.text = "MUTED" if is_now_muted else "ON"
			style_btn.call(mute_btn, Color("#E85D4A") if is_now_muted else Color("#2ECC71"), Vector2(88, 34))
			slider.editable = not is_now_muted
			save_game()
			play_sfx(sfx_switch_2, 0.96, 1.05, -1.0)
		)
		
	#1. musiv volume and mute
	add_volume_row.call("Music", music_volume, music_muted,
		func(v: float):
			music_volume = v
			apply_music_volume(),
		func() -> bool:
			music_muted = not music_muted
			apply_music_volume()
			return music_muted
	
	)
	
	#2. sfx volume and mute
	add_volume_row.call("SFX", sfx_volume, sfx_muted,
		func(v: float):
			sfx_volume = v,
		func() -> bool:
			sfx_muted = not sfx_muted
			return sfx_muted
	)
	
	#3 shake toggle
	var shake_row = HBoxContainer.new()
	vbox.add_child(shake_row)
	
	var shake_lbl = Label.new()
	shake_lbl.text = "Camera Shake"
	shake_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if custom_font:
		shake_lbl.add_theme_font_override("font", custom_font)
	shake_lbl.add_theme_font_size_override("font_size", 18)
	shake_lbl.add_theme_color_override("font_color", Color("#EEF2F7"))
	shake_row.add_child(shake_lbl)
	
	var shake_btn = Button.new()
	shake_btn.text = "ON" if screen_shake_enabled else "OFF"
	style_btn.call(shake_btn, Color("#2ECC71") if screen_shake_enabled else Color("#E85D4A"), Vector2(88, 36))
	shake_btn.pressed.connect(func():
		screen_shake_enabled = not screen_shake_enabled
		shake_btn.text = "ON" if screen_shake_enabled else "OFF"
		style_btn.call(shake_btn, Color("#2ECC71") if screen_shake_enabled else Color("#E85D4A"), Vector2(88, 36))
		save_game()
		play_sfx(sfx_switch_2, 0.96, 1.05, -1.0)
		if screen_shake_enabled:
			shake_screen(6.0, 0.16)
	)
	
	shake_row.add_child(shake_btn)
	
	if close_btn:
		close_btn.text = "CLOSE"
		close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		style_btn.call(close_btn, Color("#2ECC71"), Vector2(180, 44))
		vbox.add_child(close_btn)
		
func toggle_pause() -> void:
	if get_tree().paused:
		_on_resume_button_pressed()
	else:
		get_tree().paused = true
		var panel = $ShopLayer/PausePanel
		panel.process_mode = Node.PROCESS_MODE_ALWAYS
		if pause_backdrop:
			pause_backdrop.visible =true
			pause_backdrop.modulate.a = 0.0
		panel.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if game_bg_player and game_bg_player.playing:
			game_bg_player.volume_db = get_music_target_db(true)
		panel.pivot_offset = panel.size / 2.0
		panel.scale = Vector2(0.85, 0.85)
		panel.modulate.a = 0.0
		var tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		if pause_backdrop:
			tween.tween_property(pause_backdrop, "modulate:a", 1.0, 0.14)
		tween.tween_property(panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(panel, "modulate:a", 1.0, 0.14)
			
func _on_resume_button_pressed() -> void:
	play_sfx(sfx_switch_1, 0.98, 1.04, 0.0)
	$ShopLayer/PausePanel.visible = false
	if pause_backdrop:
		pause_backdrop.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if game_bg_player and game_bg_player.playing:
		game_bg_player.volume_db = get_music_target_db(false)
			
func _on_pause_home_button_pressed() -> void:
	$ShopLayer/PausePanel.visible = false
	if pause_backdrop:
		pause_backdrop.visible = false
	get_tree().paused = false
	game_active = false
	$Timer.stop()
	live_tut_active = false
	live_tut_transitioning = false
	if live_tut_banner and is_instance_valid(live_tut_banner):
		live_tut_banner.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_on_menu_button_pressed()
	
var tut_overlay: Control
var tut_step: int = 0

func make_tut_icon_box(custom_font: Font, label_text: String, sub_text: String, accent:Color, icon_builder: Callable, show_heart_loss: bool = false) -> PanelContainer:
	var box = PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(126, 138)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color("#1e2536")
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	box.add_theme_stylebox_override("panel", sb)
	
	var vb = VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 6)
	box.add_child(vb)
	
	var stage = Control.new()
	stage.custom_minimum_size= Vector2(96, 56)
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(stage)
	icon_builder.call(stage)
	
	var title = Label.new()
	title.text = label_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		title.add_theme_font_override("font", custom_font)
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", accent)
	vb.add_child(title)
	
	if show_heart_loss:
		var sub_row = HBoxContainer.new()
		sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
		sub_row.add_theme_constant_override("separation", 4)
		vb.add_child(sub_row)
		
		var sub = Label.new()
		sub.text = sub_text
		if custom_font:
			sub.add_theme_font_override("font", custom_font)
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color("#C9D2E3"))
		sub_row.add_child(sub)
		
		var heart_icon = TextureRect.new()
		heart_icon.texture = tex_heart_full
		heart_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart_icon.custom_minimum_size= Vector2(16, 16)
		sub_row.add_child(heart_icon)
	else:
		var sub = Label.new()
		sub.text = sub_text
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.custom_minimum_size = Vector2(106, 0)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if custom_font:
			sub.add_theme_font_override("font", custom_font)
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color("#C9D2E3"))
		vb.add_child(sub)
	return box
	
	
func start_tutorial() -> void:
	if tut_overlay and is_instance_valid(tut_overlay):
		tut_overlay.queue_free()
	tut_step = 0	
	
	for child in $StartScreen/VBoxContainer.get_children():
		if child is Label and child.name != "TitleLabel":
			child.visible = false
			
	var vp = get_viewport().get_visible_rect().size
	var custom_font = $LossLabel.get_theme_font("font")
	
	tut_overlay = Control.new()
	tut_overlay.name = "TutorialOverlay"
	tut_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	tut_overlay.size = vp
	tut_overlay.z_index = 60
	tut_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	$ShopLayer.add_child(tut_overlay)
	
	var shade_top = ColorRect.new()
	var shade_bot = ColorRect.new()
	var shade_left = ColorRect.new()
	var shade_right = ColorRect.new()
	for s in [shade_top, shade_bot, shade_left, shade_right]:
		s.color = Color(0.03, 0.04, 0.07, 0.78)
		s.mouse_filter = Control.MOUSE_FILTER_STOP
		tut_overlay.add_child(s)
		
	var ring = Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_sb = StyleBoxFlat.new()
	ring_sb.bg_color = Color(0, 0, 0, 0)
	ring_sb.border_color = Color("FFD43B")
	ring_sb.set_border_width_all(4)
	ring_sb.set_corner_radius_all(14)
	ring.add_theme_stylebox_override("panel", ring_sb)
	tut_overlay.add_child(ring)
	
	var ring_tween = create_tween().set_loops()
	ring_tween.tween_property(ring, "modulate:a", 0.45, 0.55).set_trans(Tween.TRANS_SINE)
	ring_tween.tween_property(ring, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(660, 0)
	var card_sb = StyleBoxFlat.new()
	card_sb.bg_color = Color("#161b26")
	card_sb.border_color = Color("#FFD43B")
	card_sb.set_border_width_all(3)
	card_sb.border_width_bottom = 8
	card_sb.set_corner_radius_all(18)
	card_sb.shadow_color = Color(0, 0, 0, 0.65)
	card_sb.shadow_size = 18
	card_sb.shadow_offset = Vector2(0, 8)
	card_sb.content_margin_left = 24
	card_sb.content_margin_right = 24
	card_sb.content_margin_top = 18
	card_sb.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", card_sb)
	tut_overlay.add_child(card)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)
	
	var top_row = HBoxContainer.new()
	vbox.add_child(top_row)
	
	var step_lbl = Label.new()
	step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if custom_font:
		step_lbl.add_theme_font_override("font", custom_font)
	step_lbl.add_theme_font_size_override("font_size", 15)
	step_lbl.add_theme_color_override("font_color", Color("#9AA5B8"))
	top_row.add_child(step_lbl)
	
	var skip_btn = Button.new()
	skip_btn.text = "SKIP"
	skip_btn.flat = true
	if custom_font:
		skip_btn.add_theme_font_override("font", custom_font)
	skip_btn.add_theme_font_size_override("font_size", 15)
	skip_btn.add_theme_color_override("font_color", Color("#9AA5B8"))
	skip_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	top_row.add_child(skip_btn)
	
	var title_lbl = Label.new()
	if custom_font:
		title_lbl.add_theme_font_override("font", custom_font)
	title_lbl.add_theme_font_size_override("font_size", 25)
	title_lbl.add_theme_color_override("font_color", Color("#FFD43B"))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	title_lbl.add_theme_constant_override("outline_size", 4)
	vbox.add_child(title_lbl)
	
	var visual_row = HBoxContainer.new()
	visual_row.add_theme_constant_override("separation", 10)
	vbox.add_child(visual_row)
	
	#1 dollar bill
	visual_row.add_child(make_tut_icon_box(custom_font, "+$1 BILL", "Miss = -", Color("#5CFF7A"), func(stage: Control):
		var temp_bill = taiyaki_scene.instantiate()
		var bill_tex: Texture2D = temp_bill.get_node("Sprite2D").texture
		temp_bill.free()
		var tr = TextureRect.new()
		tr.texture = bill_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(54, 44)
		tr.position = Vector2(21, 6)
		stage.add_child(tr)
	, true))
 # gold bar polygon
	visual_row.add_child(make_tut_icon_box(custom_font, "+$3 GOLD", "Bonus Moneyyy!", Color("#FFD15C"), func(stage: Control):
		var holder = Node2D.new()
		holder.position = Vector2(48, 30)
		stage.add_child(holder)
		var border = Polygon2D.new()
		border.polygon = PackedVector2Array([Vector2(-23, -12), Vector2(23, -12), Vector2(30.5, 12), Vector2(-30.5, 12)])
		border.color = Color(0.45, 0.28, 0.02)
		holder.add_child(border)
		var body = Polygon2D.new()
		body.polygon = PackedVector2Array([Vector2(-22, -11), Vector2(22, -11), Vector2(29, 11), Vector2(-29, 11)])
		body.color = Color(0.95, 0.72, 0.08)
		holder.add_child(body)
		var top_face = Polygon2D.new()
		top_face.polygon = PackedVector2Array([Vector2(-22, -11), Vector2(22, -11), Vector2(17, -4), Vector2(-17, -4)])
		top_face.color = Color(1.0, 0.90, 0.28)
		holder.add_child(top_face)
	))
	
	#square warning
	visual_row.add_child(make_tut_icon_box(custom_font, "BOMB", "locks on to you!", Color("#FF5C5C"), func(stage: Control):
		var sq_out = Polygon2D.new()
		sq_out.polygon = PackedVector2Array([Vector2(-15, -15), Vector2(15, -15), Vector2(15, 15), Vector2(-15, 15)])
		sq_out.color = Color(0.08, 0.08, 0.10)
		sq_out.position = Vector2(26, 28)
		stage.add_child(sq_out)
		var sq_fill = Polygon2D.new()
		sq_fill.polygon = PackedVector2Array([Vector2(-12, -12), Vector2(12, -12), Vector2(12, 12), Vector2(-12 ,12)])
		sq_fill.color = Color("#FFD43B")
		sq_fill.position = Vector2(26, 28)
		stage.add_child(sq_fill)
		var bang = Label.new()
		bang.text = "!"
		if custom_font:
			bang.add_theme_font_override("font", custom_font)
		bang.add_theme_font_size_override("font_size", 20)
		bang.add_theme_color_override("font_color", Color("E01E1E"))
		bang.size = Vector2(30, 30)
		bang.position = Vector2(11, 13)
		bang.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bang.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		stage.add_child(bang)
		
		var bomb = Node2D.new()
		bomb.position = Vector2(68, 32)
		stage.add_child(bomb)
		var pts = PackedVector2Array()
		for i in range(16):
			var a = (TAU / 16.0) * i
			pts.append(Vector2(cos(a), sin(a)) * 13.0)
		var sphere = Polygon2D.new()
		sphere.polygon= pts
		sphere.color = Color(0.18, 0.20, 0.25)
		bomb.add_child(sphere)
		var fuse = Polygon2D.new()
		fuse.polygon = PackedVector2Array([Vector2(-1.5,-13), Vector2(1.5, -13), Vector2(2, -21)])
		fuse.color = Color(0.82, 0.68, 0.42)
		bomb.add_child(fuse)
		var spk = Polygon2D.new()
		spk.polygon = PackedVector2Array([Vector2(3, -24), Vector2(8, -21), Vector2(3, -18), Vector2(0, -21)])
		spk.color = Color(1.0, 0.78, 0.15)
		bomb.add_child(spk)
	))
	
	#thief actual sprit
	visual_row.add_child(make_tut_icon_box(custom_font, "THIEF", "Jump! or he steals 50% of your money", Color("#FF9F43"), func(stage: Control):
		var temp_thief = thief_scene.instantiate()
		var sf: SpriteFrames = temp_thief.get_node("AnimatedSprite2D").sprite_frames
		var tex: Texture2D = sf.get_frame_texture("Run", 0) if sf and sf.has_animation("Run") else null
		temp_thief.free()
		if tex:
			var tr = TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.size = Vector2(54, 52)
			tr.position = Vector2(21, 2)
			stage.add_child(tr)
	))
	#flying heart
	visual_row.add_child(make_tut_icon_box(custom_font, "HEART", "Gives you another heart!", Color("#FF5C7C"), func(stage: Control):
		var tr = TextureRect.new()
		tr.texture = tex_heart_full
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(44, 44)
		tr.position = Vector2(26, 6)
		stage.add_child(tr)
	))
	
	var body_lbl = RichTextLabel.new()
	body_lbl.bbcode_enabled = true
	body_lbl.fit_content = false
	body_lbl.scroll_active = false
	body_lbl.custom_minimum_size = Vector2(610, 68)
	if custom_font:
		body_lbl.add_theme_font_override("normal_font", custom_font)
	body_lbl.add_theme_font_size_override("normal_font_size", 18)
	body_lbl.add_theme_color_override("default_color", Color("#EEF2F7"))
	vbox.add_child(body_lbl)
	
	var next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(210, 48)
	next_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	if custom_font:
		next_btn.add_theme_font_override("font", custom_font)
	next_btn.add_theme_font_size_override("font_size", 20)
	next_btn.add_theme_color_override("font_color", Color.WHITE)
	next_btn.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	next_btn.add_theme_constant_override("outline_size", 4)
	
	var btn_col = Color("#2ECC71")
	for state_name in ["normal", "hover", "pressed", "focus"]:
		var sb = StyleBoxFlat.new()
		sb.bg_color = btn_col.lightened(0.08) if state_name == "hover" else (btn_col.darkened(0.08) if state_name == "pressed" else btn_col)
		sb.border_color = btn_col.darkened(0.42)
		sb.set_border_width_all(2)
		sb.border_width_bottom = 2 if state_name == "pressed" else 6
		sb.set_corner_radius_all(12)
		next_btn.add_theme_stylebox_override(state_name, sb)
	vbox.add_child(next_btn)
	
	var steps = [
		{
			"title": "CATCH CASH, DODGE DANGER",
			"show_visuals": true,
			"body": "Catch the falling money to fill your wallet. Let a bill go wasted to the ground or let a bomb land on you, you lose a heart! Maybe you can get one later hmmm",
			"target": null,
			"pad_left": 0.0,
			"card_pos": Vector2((vp.x - 660) * 0.5, (vp.y - 330) * 0.5)
		},
		{
			"title": "YOUR BANK",
			"show_visuals": false,
			"body": "Every dollar you gain per run is automatically deposited into your [color=#FFD43B]Bank[/color].",
			"target": $ShopLayer/BankPill,
			"pad_left": 45.0,
			"pad_right": -55.0,
			"pad_top": 12.0,
			"pad_bottom": -12.0,
			"card_pos": Vector2((vp.x - 660) * 0.5, 110)
		},
		{
			"title": "UPGRADES & SKINS SHOP",
			"show_visuals": false,
			"body": "Spend your earned money in the [color=#FFD43B]Shop[/color] for character upgrades and new skins!",
			"target": $StartScreen/CornerButtons/ShopButton,
			"pad_left": 0.0,
			"card_pos": Vector2(40, 125)
		},
		{
			"title": "TRY THE CONTROLS!",
			"show_visuals": false,
			"body": "Press [color=#5CFF7A]START[/color] to drop into the arena and start moving, jumping, sliding and sprinting!",
			"target": start_btn,
			"pad_left": 0.0,
			"card_pos": Vector2((vp.x - 660) * 0.5, 110)
		}
	]
	
	var render_step= func(idx: int):
		var data = steps[idx]
		step_lbl.text = "GUIDE (" + str(idx + 1) + " / " + str(steps.size()) + ")"
		title_lbl.text = data["title"]
		visual_row.visible = data["show_visuals"]
		body_lbl.text = data["body"]
		next_btn.text = "GOT IT!" if idx == steps.size() - 1 else "NEXT >"
		
		var target: Control = data["target"]
		if target and is_instance_valid(target):
			var r = target.get_global_rect().grow(8.0)
			var extra_left: float= data.get("pad_left", 0.0)
			var extra_top: float = data.get("pad_top", 0.0)
			var extra_right: float = data.get("pad_right", 0.0)
			var extra_bottom: float = data.get("pad_bottom", 0.0)
			r.position.x -= extra_left
			r.position.y -= extra_top
			r.size.x += extra_left + extra_right
			r.size.y += extra_top + extra_bottom
			ring.visible= true
			ring.position = r.position	
			ring.size = r.size
			
			shade_top.position = Vector2.ZERO
			shade_top.size = Vector2(vp.x, max(0.0, r.position.y))
			
			shade_bot.position = Vector2(0.0, r.end.y)
			shade_bot.size = Vector2(vp.x, max(0.0, vp.y - r.end.y))
			
			shade_left.position = Vector2(0.0, r.position.y)
			shade_left.size = Vector2(max(0.0, r.position.x), r.size.y)
			
			shade_right.position = Vector2(r.end.x, r.position.y)
			shade_right.size = Vector2(max(0.0, vp.x - r.end.x), r.size.y)
		else:
			ring.visible = false
			shade_top.position = Vector2.ZERO
			shade_top.size = vp
			shade_bot.size = Vector2.ZERO
			shade_left.size = Vector2.ZERO
			shade_right.size = Vector2.ZERO
			
		card.position = data["card_pos"]
		card.pivot_offset = Vector2(330, 130)
		card.scale = Vector2(0.92, 0.92)
		var pop = create_tween()
		pop.tween_property(card, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		
	var finish_tutorial = func():
		play_sfx(sfx_switch_1, 1.02, 1.08, 0.0)
		if ring_tween and ring_tween.is_valid():
			ring_tween.kill()
		if tut_overlay and is_instance_valid(tut_overlay):
			tut_overlay.queue_free()
			
	skip_btn.pressed.connect(func():
		tutorial_done = true
		save_game()
		finish_tutorial.call()
	)
	next_btn.pressed.connect(func():
		play_sfx(sfx_switch_2, 0.98, 1.04, -1.0)
		tut_step += 1
		if tut_step >= steps.size():
			finish_tutorial.call()
		else:
			render_step.call(tut_step)
	)
	
	render_step.call(0)
	
	# live Interactive arena 
	
var live_tut_active: bool = false
var live_tut_transitioning: bool = false
var live_tut_stage: int = 0
var live_tut_banner: PanelContainer
var live_tut_title: Label
var live_tut_sub: Label
var live_moved_left: bool = false
var live_moved_right: bool = false
var live_walk_time: float = 0.0
var live_action_count: int = 0
var live_was_jumping: bool = false
var live_was_sliding: bool = false
var live_was_running: bool = false

func start_live_controls_tutorial() -> void:
	live_tut_active = true
	live_tut_transitioning = false
	live_tut_stage = 0
	live_moved_left = false
	live_moved_right = false
	live_walk_time = 0.0
	live_action_count = 0
	$Player.speed_multiplayer = 1.0 + ((speed_level - 1) * 0.10)
	
	var vp = get_viewport().get_visible_rect().size
	var custom_font = $LossLabel.get_theme_font("font")
	
	live_tut_banner = PanelContainer.new()
	live_tut_banner.custom_minimum_size = Vector2(540, 0)
	live_tut_banner.position = Vector2((vp.x - 540) * 0.5, 24)
	live_tut_banner.z_index = 45
	var sb = StyleBoxFlat.new()
	sb.bg_color =Color(0.08, 0.10, 0.15, 0.90)
	sb.border_color =Color("FFD43B")
	sb.set_border_width_all(3)
	sb.border_width_bottom = 6
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 22
	sb.content_margin_bottom = 14
	live_tut_banner.add_theme_stylebox_override("panel", sb)
	$ShopLayer.add_child(live_tut_banner)
	
	var vb= VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	live_tut_banner.add_child(vb)
	
	live_tut_title = Label.new()
	live_tut_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		live_tut_title.add_theme_font_override("font", custom_font)
	live_tut_title.add_theme_font_size_override("font_size", 22)
	live_tut_title.add_theme_color_override("font_color", Color("#FFD43B"))
	live_tut_title.add_theme_color_override("font_outline_color", Color.BLACK)
	live_tut_title.add_theme_constant_override("outline_size", 4)
	vb.add_child(live_tut_title)
	
	live_tut_sub = Label.new()
	live_tut_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		live_tut_sub.add_theme_font_override("font", custom_font)
	live_tut_sub.add_theme_font_size_override("font_size", 15)
	live_tut_sub.add_theme_color_override("font_color", Color("#EEF2F7"))
	vb.add_child(live_tut_sub)
	
	update_live_tut_prompt()
	
func update_live_tut_prompt() -> void:
	if not is_instance_valid(live_tut_banner):
		return
	live_action_count = 0
	live_was_jumping = false
	live_was_sliding = false
	live_was_running = false
	match live_tut_stage:
		0:
			live_tut_title.text = "PRESS [A / D] OR [← / →] TO WALK"
			live_tut_sub.text = "Move around a bit to continue (1 / 5)"
		1:
			live_tut_title.text = "PRESS [W] / [↑] / [SPACE] TO JUMP"
			live_tut_sub.text = "Jump around! you'll need it to catch the money (2 / 5)"
		2:
			live_tut_title.text = "PRESS [S] / [↓] / [CTRL] TO SLIDE"
			live_tut_sub.text = "Slide around so you can dodge dangers and catch money easily (3 / 5)"
		3:
			live_tut_title.text = "HOLD [SHIFT] WHILE MOVING TO SPRINT"
			live_tut_sub.text = "Run around the arena for a brief moment to catch those unexpected drops. The bar needs to refill Though! (4 / 5)"
		4:
			live_tut_title.text = "CATCH THE PRACTICE BILL!"
			live_tut_sub.text = "Grab it before it hits the floor! (5 / 5)"
			spawn_practice_bill()
			
func advance_live_tut() -> void:
	if live_tut_transitioning:
		return
	live_tut_transitioning = true
	play_sfx(sfx_pickup, 1.05, 1.12, 0.0)
	live_tut_banner.pivot_offset = live_tut_banner.size / 2.0
	live_tut_banner.scale = Vector2(1.06, 1.06)
	var t = create_tween()
	t.tween_property(live_tut_banner, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	
	await get_tree().create_timer(0.45).timeout
	if not live_tut_active:
		return
	live_tut_stage += 1
	live_tut_transitioning = false
	if live_tut_stage <= 4:
		update_live_tut_prompt()
	else:
		live_tut_active = false
		tutorial_done = true
		save_game()
		live_tut_title.text = "YOU'RE READY TO PLAY NOW!"
		live_tut_sub.text = "Starting run..."
		await get_tree().create_timer(1.1).timeout
		if is_instance_valid(live_tut_banner):
			live_tut_banner.queue_free()
		begin_normal_run()
		
func spawn_practice_bill() -> void:
	var bill= taiyaki_scene.instantiate()
	var offset = 130.0 if live_action_count == 0 else -140.0
	var px = clamp($Player/AnimatedSprite2D.global_position.x + offset, 180.0, 960.0)
	bill.position = Vector2(px, -40.0)
	bill.speed = 175.0
	bill.sway_amount = 14.0
	bill.body_entered.connect(func(body: Node2D):
		if not live_tut_active or live_tut_stage !=4:
			return
		if body.name == "Player":
			bill.queue_free()
			live_action_count += 1
			if live_action_count < 2:
				play_sfx(sfx_pickup, 1.0, 1.05, 0.0)
				live_tut_sub.text = "Niceee! Now catch one more big dawg! (1 /2)"
				spawn_practice_bill()
			else:
				live_tut_sub.text = "yeaaaah! (2 / 2)"
				advance_live_tut()
		elif body.name == "Ground":
			bill.queue_free()
			live_tut_sub.text = "Missed! Dropping another one - Lock in!"
			spawn_practice_bill()
	)
	add_child(bill)

var lb_backdrop: ColorRect
var lb_panel: PanelContainer
var lb_list: VBoxContainer
var lb_name_input: LineEdit
var lb_status_lbl: Label
const LB_INTERNAL_NAME := "high_scores"

func setup_leaderboard_ui() -> void:
	var custom_font = $LossLabel.get_theme_font("font")
	var start_vbox: VBoxContainer = $StartScreen/VBoxContainer
	
	var style_btn = func(btn: Button, col: Color, min_size: Vector2, font_sz: int = 18):
		btn.custom_minimum_size = min_size
		if custom_font:
			btn.add_theme_font_override("font", custom_font)
		btn.add_theme_font_size_override("font_size", font_sz)
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
		btn.add_theme_constant_override("outline_size", 4)
		for state_name in ["normal", "hover", "pressed", "focus"]:
			var sb = StyleBoxFlat.new()
			sb.bg_color = col.lightened(0.08) if state_name == "hover" else (col.darkened(0.08) if state_name == "pressed" else col)
			sb.border_color = col.darkened(0.42)
			sb.set_border_width_all(2)
			sb.border_width_bottom = 2 if state_name == "pressed" else 6
			sb.set_corner_radius_all(12)
			btn.add_theme_stylebox_override(state_name, sb)
			
#button under start
	var btn_group = VBoxContainer.new()
	btn_group.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_group.add_theme_constant_override("separation", 12)
	
	var start_idx = start_btn.get_index()
	start_vbox.remove_child(start_btn)
	start_vbox.add_child(btn_group)
	start_vbox.move_child(btn_group, start_idx)
	btn_group.add_child(start_btn)
	
	var lb_btn = Button.new()
	lb_btn.text = "LEADERBOARD"
	lb_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	style_btn.call(lb_btn, Color("#3B82F6"), Vector2(165, 42), 16)
	lb_btn.add_theme_constant_override("outline_size", 0)
	btn_group.add_child(lb_btn)
	lb_btn.pressed.connect(_on_leaderboard_button_pressed)
	
	#backdrop
	lb_backdrop = ColorRect.new()
	lb_backdrop.visible = false
	lb_backdrop.color = Color(0.04, 0.05, 0.08, 0.65)
	lb_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	lb_backdrop.z_index = 40
	$ShopLayer.add_child(lb_backdrop)
	
	#card panel
	lb_panel = PanelContainer.new()
	lb_panel.visible = false
	lb_panel.custom_minimum_size = Vector2(480, 460)
	lb_panel.set_anchors_preset(Control.PRESET_CENTER)
	lb_panel.offset_left = -240
	lb_panel.offset_top = -230
	lb_panel.offset_right = 240
	lb_panel.offset_bottom = 230
	lb_panel.z_index = 41
	var card_sb = StyleBoxFlat.new()
	card_sb.bg_color = Color("#161B26")
	card_sb.border_color = Color("#FFD43B")
	card_sb.set_border_width_all(3)
	card_sb.border_width_bottom = 8
	card_sb.set_corner_radius_all(18)
	card_sb.content_margin_left = 22
	card_sb.content_margin_right = 22
	card_sb.content_margin_bottom = 18
	card_sb.content_margin_top = 18
	lb_panel.add_theme_stylebox_override("panel", card_sb)
	$ShopLayer.add_child(lb_panel)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	lb_panel.add_child(vbox)
	
	var title = Label.new()
	title.text = "LEADERBOARD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		title.add_theme_font_override("font", custom_font)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#FFD43B"))
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	title.add_theme_constant_override("outline_size", 5)
	vbox.add_child(title)
	
	#Player name
	var name_row = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	vbox.add_child(name_row)
	
	lb_name_input = LineEdit.new()
	lb_name_input.placeholder_text = "Enter your name..."
	lb_name_input.max_length = 16
	lb_name_input.text = player_name
	lb_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if custom_font:
		lb_name_input.add_theme_font_override("font", custom_font)
	name_row.add_child(lb_name_input)
	
	var save_name_btn = Button.new()
	save_name_btn.text = "SAVE"
	style_btn.call(save_name_btn, Color("#2ECC71"), Vector2(84, 36), 15)
	save_name_btn.pressed.connect(func():
		var cleaned = lb_name_input.text.strip_edges()
		if cleaned != "":
			player_name = cleaned
			save_game()
			play_sfx(sfx_switch_2, 0.98, 1.04, -1.0)
			if best_score > 0:
				await submit_high_score(best_score)
			refresh_leaderboard()
			
	)
	name_row.add_child(save_name_btn)
	
	lb_status_lbl = Label.new()
	lb_status_lbl.text = "Your Best: $" + str(best_score) + "  •  Bank: $" + format_money(bank_money)
	lb_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		lb_status_lbl.add_theme_font_override("font",custom_font)
	lb_status_lbl.add_theme_font_size_override("font_size", 14)
	lb_status_lbl.add_theme_color_override("font_color", Color("#9AA5B8"))
	vbox.add_child(lb_status_lbl)
	
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	
	lb_list = VBoxContainer.new()
	lb_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb_list.add_theme_constant_override("separation", 6)
	scroll.add_child(lb_list)
	
	var close_btn = Button.new()
	close_btn.text = "CLOSE"
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	style_btn.call(close_btn, Color("E85D4A"), Vector2(160, 42), 18)
	close_btn.pressed.connect(func():
		play_sfx(sfx_switch_1, 0.98, 1.04, 0.0)
		lb_backdrop.visible = false
		lb_panel.visible = false
		$StartScreen/VBoxContainer.visible = true
		$StartScreen/CornerButtons.visible = true
		$ShopLayer/BankPill.visible = true
		
	)
	vbox.add_child(close_btn)
	
func setup_stamina_bar() -> void:
	stamina_bar = ProgressBar.new()
	stamina_bar.min_value = 0.0
	stamina_bar.max_value = max_stamina
	stamina_bar.value = max_stamina
	stamina_bar.show_percentage = false
	stamina_bar.custom_minimum_size = Vector2(180, 16)
	stamina_bar.size = Vector2(180, 16)
	
	stamina_bar.position = Vector2(20, 92)
	stamina_bar.z_index = 15
	stamina_bar.visible = false
	
	var bg_sb = StyleBoxFlat.new()
	bg_sb.bg_color = Color("#161B26")
	bg_sb.border_color = Color("#2C364D")
	bg_sb.set_border_width_all(2)
	bg_sb.set_corner_radius_all(8)
	stamina_bar.add_theme_stylebox_override("background", bg_sb)
	
	stamina_fill_sb = StyleBoxFlat.new()
	stamina_fill_sb.bg_color = Color("#5CFF7A")
	stamina_fill_sb.set_corner_radius_all(6)
	stamina_bar.add_theme_stylebox_override("fill", stamina_fill_sb)
	
	$ShopLayer.add_child(stamina_bar)
	
func _on_leaderboard_button_pressed() -> void:
	play_sfx(sfx_switch_1, 0.98, 1.04, 0.0)
	$StartScreen/VBoxContainer.visible = false
	$StartScreen/CornerButtons.visible = false
	$ShopLayer/BankPill.visible = false
	lb_name_input.text = player_name
	lb_status_lbl.text = "Your Best: $" + str(best_score) + "  •  Bank: $" + format_money(bank_money) +  "  •  Loading..."
	lb_backdrop.visible = true
	lb_panel.visible = true
	refresh_leaderboard()
	
func submit_high_score(new_best: int) -> void:
	if player_name.strip_edges() == "":
		return
	await Talo.players.identify("username", player_id)
	var res := await Talo.leaderboards.add_entry(
		LB_INTERNAL_NAME,
		new_best,
		{ display_name = player_name, bank_balance = bank_money }
	)
	if res and res.entry != null and res.updated and is_instance_valid(lb_status_lbl):
		lb_status_lbl.text = "Your Best: $" + str(best_score) + "  •  Bank: $" + format_money(bank_money) + "  •  New Highscore!"
		
func refresh_leaderboard() -> void:
	for child in lb_list.get_children():
		child.queue_free()
	var custom_font = $LossLabel.get_theme_font("font")
	
	var options := Talo.leaderboards.GetEntriesOptions.new()
	options.page = 0
	var res := await Talo.leaderboards.get_entries(LB_INTERNAL_NAME, options)
	
	if not is_instance_valid(res):
		lb_status_lbl.text = "Failed loading leaderboard. Check connection or key."
		return
		
	var entries := res.entries
	if entries.is_empty():
		var empty_lbl = Label.new()
		empty_lbl.text = "No scores yet - be the first!"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if custom_font:
			empty_lbl.add_theme_font_override("font", custom_font)
		empty_lbl.add_theme_font_size_override("font_size", 16)
		empty_lbl.add_theme_color_override("font_color", Color("#9AA5B8"))
		lb_list.add_child(empty_lbl)
		lb_status_lbl.text = "Your Best: $" + str(best_score) +  "  •  Bank: $" + format_money(bank_money)
		return
		
	for i in range(entries.size()):
		if i >=10:
			break
		var entry: TaloLeaderboardEntry = entries[i]
		var rank := i + 1
		var display_name: String = entry.get_prop("display_name", "Player")
		var is_me: bool = (entry.player_alias != null and entry.player_alias.identifier == player_id)
		
		var row_panel = PanelContainer.new()
		var row_sb = StyleBoxFlat.new()
		row_sb.bg_color = Color("#243047") if is_me else Color("#1e2536")
		row_sb.border_color = Color("#FFD43B") if is_me else Color("#2c364d")
		row_sb.set_border_width_all(2 if is_me else 1)
		row_sb.set_corner_radius_all(8)
		row_sb.content_margin_left = 12
		row_sb.content_margin_right = 12
		row_sb.content_margin_top = 8
		row_sb.content_margin_bottom = 8
		row_panel.add_theme_stylebox_override("panel", row_sb)
		
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row_panel.add_child(row)
		
		var rank_lbl = Label.new()
		rank_lbl.text = "#" + str(rank)
		rank_lbl.custom_minimum_size = Vector2(40, 0)
		if custom_font:
			rank_lbl.add_theme_font_override("font", custom_font)
		rank_lbl.add_theme_font_size_override("font_size", 16)
		rank_lbl.add_theme_color_override("font_color", Color("#FFD43B") if rank <= 3 else Color("#9AA5B8"))
		row.add_child(rank_lbl)
		
		var name_lbl = Label.new()
		name_lbl.text = display_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if custom_font:
			name_lbl.add_theme_font_override("font", custom_font)
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color("#FFD43B") if is_me else Color("#EEF2F7"))
		row.add_child(name_lbl)
		
		var bank_val: int = int(entry.get_prop("bank_balance", "0"))
		var bank_lbl = Label.new()
		bank_lbl.text = "Bank: $" + format_money(bank_val)
		if custom_font:
			bank_lbl.add_theme_font_override("font", custom_font)
		bank_lbl.add_theme_font_size_override("font_size", 14)
		bank_lbl.add_theme_color_override("font_color", Color("#9AA5B8"))
		row.add_child(bank_lbl)
		
		var score_lbl = Label.new()
		score_lbl.text = "$" + str(int(entry.score))
		if custom_font:
			score_lbl.add_theme_font_override("font", custom_font)
		score_lbl.add_theme_font_size_override("font_size", 16)
		score_lbl.add_theme_color_override("font_color", Color("#5CFF7A"))
		row.add_child(score_lbl)
		
		lb_list.add_child(row_panel)
	
	lb_status_lbl.text = "Your Best: $" + str(best_score) +  "  •  Bank: $" + format_money(bank_money) + "   •  Top " + str(min(10, entries.size()))
	
func spawn_flying_heart() -> void:
	var holder = Node2D.new()
	holder.add_to_group("flying_hearts")
	holder.z_index = 12
	
	var from_left = next_heart_from_left
	next_heart_from_left = not next_heart_from_left
	var start_x = -35.0 if from_left else 1187.0
	var end_x = 1200.0 if from_left else -45.0
	var base_y = randf_range(360.0, 440.0)
	holder.position = Vector2(start_x, base_y)
	add_child(holder)
	
	var area = Area2D.new()
	holder.add_child(area)
	
	#the trail forthe heart
	var trail = CPUParticles2D.new()
	trail.local_coords = false
	trail.amount = 32
	trail.lifetime = 0.55
	trail.emission_shape= CPUParticles2D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 6.0
	trail.gravity = Vector2.ZERO
	trail.spread = 180.0
	trail.initial_velocity_min = 4.0
	trail.initial_velocity_max = 16.0
	trail.scale_amount_min = 4.0
	trail.scale_amount_max = 7.0
	var grad = Gradient.new()
	grad.set_color(0, Color(1.0, 0.4, 0.55, 0.9))
	grad.set_color(1, Color(1.0, 0.75, 0.85, 0.0))
	trail.color_ramp = grad
	area.add_child(trail)
	
	var sprite = Sprite2D.new()
	sprite.texture = tex_heart_full
	sprite.scale = Vector2(0.2, 0.2)
	area.add_child(sprite)
	
	var col = CollisionShape2D.new()
	var shape = CircleShape2D.new()
	shape.radius = 16.0
	col.shape = shape
	area.add_child(col)
	
	var duration = 4.8
	var move_tween = create_tween()
	move_tween.tween_property(holder, "position:x", end_x, duration)
	move_tween.tween_callback(holder.queue_free)
	
	var bob_tween = create_tween().set_loops()
	bob_tween.tween_property(area, "position:y", -65.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob_tween.tween_property(area, "position:y", 65.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	
	area.body_entered.connect(func(body: Node2D):
		if not game_active or body.name != "Player":
			return
		area.set_deferred("monitoring", false)
		bob_tween.kill()
		move_tween.kill()
		if hearts < max_hearts:
			var heart_node = $HeartsContainer.get_child(hearts)
			heart_node.texture = tex_heart_full
			hearts += 1
			play_sfx(sfx_gold, 1.05, 1.15, 1.5)
			flash_screen(Color(1.0, 0.35, 0.45, 0.22), 0.24)
		else:
			update_score(5)
			spawn_floating_text(area.global_position, 5)
		holder.queue_free()
	)

func spawn_hazard_at(x_pos: float, speed_mult: float = 1.0, custom_warn_loops: int = 6, custom_pulse_time: float = 0.13) -> void:
	var hazard = hazard_scene.instantiate()
	hazard.track_player = false
	hazard.warn_loops = custom_warn_loops
	hazard.warn_pulse_time = custom_pulse_time
	hazard.position = Vector2(clamp(x_pos, 100.0, 1052.0), 82.0)
	hazard.fall_speed = 500.0 * speed_mult
	hazard.add_to_group("hazards")
	add_child(hazard)
	
const BOMB_RAIN_MESSAGES := [
	"BOMBS INCOMING WATCHOUT!!",
	"HERE YOU GO AGAIN!",
	"THIRD TIME'S THE CHARM!",
	"WOAH, YOU MADE IT THIS FAR?!"
	
]
	
func show_bomb_rain_banner(wave_index: int = 0) -> void:
	var vp = get_viewport().get_visible_rect().size
	var custom_font = $LossLabel.get_theme_font("font")
	var msg_index = clampi(wave_index, 0, BOMB_RAIN_MESSAGES.size() - 1)
	
	var banner = PanelContainer.new()
	banner.custom_minimum_size = Vector2(480, 0)
	banner.position = Vector2((vp.x - 480.0) * 0.5, vp.y * 0.28)
	banner.z_index = 48
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color("#161b26")
	sb.border_color = Color("#FF5C5C")
	sb.set_border_width_all(3)
	sb.border_width_bottom = 7
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	banner.add_theme_stylebox_override("panel", sb)
	$ShopLayer.add_child(banner)
	
	var vb = VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	banner.add_child(vb)
	
	var title = Label.new()
	title.text = BOMB_RAIN_MESSAGES[msg_index]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		title.add_theme_font_override("font", custom_font)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#FF5C5C"))
	title.add_theme_constant_override("outline_size", 4)
	vb.add_child(title)
	
	var sub = Label.new()
	sub.text = "Avoid the bombs or atleast tryyy!!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		sub.add_theme_font_override("font", custom_font)
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color("#FFD43B"))
	vb.add_child(sub)
	
	await get_tree().process_frame
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(0.7, 0.7)
	banner.modulate.a = 0.0
	
	var in_tween = create_tween()
	in_tween.set_parallel(true)
	in_tween.tween_property(banner, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	in_tween.tween_property(banner, "modulate:a", 1.0, 0.16)
	await in_tween.finished
	
	if not is_instance_valid(banner):
		return
	await get_tree().create_timer(1).timeout
	if not is_instance_valid(banner):
		return
		
	var out_tween = create_tween()
	out_tween.set_parallel(true)
	out_tween.tween_property(banner, "modulate:a", 0.0, 0.35)
	out_tween.tween_property(banner, "position:y", banner.position.y - 24.0, 0.35)
	await out_tween.finished
	if is_instance_valid(banner):
		banner.queue_free()
		
func start_bomb_rain() -> void:
	bomb_wave_active = true
	$Timer.stop()
	
	var wait_time: float = 0.0
	while get_tree().get_nodes_in_group("active_bills").size() > 0 and wait_time < 4.5:
		if not game_active or not bomb_wave_active:
			return
		await get_tree().create_timer(0.15).timeout
		wait_time += 0.15
		
	if not game_active or not bomb_wave_active:
		return
		
	if game_bg_player and game_bg_player.playing:
		var t = create_tween()
		t.tween_property(game_bg_player, "pitch_scale", 1.16, 0.35)
		
	flash_screen(Color(1.0, 0.25,0.2, 0.30), 0.75, 0.45)
	shake_screen(6.0, 0.22)
	
	var current_wave_idx := bomb_rain_count
	bomb_rain_count += 1
	await show_bomb_rain_banner(current_wave_idx)
	
	
	if not game_active or not bomb_wave_active:
		return
		
	var slots: Array[float] = []
	for i in range(10):
		slots.append(100.0 + i * 105.0)
		
	var safe_left    := [3,4,5,6,7,8,9]
	var safe_right   := [0,1,2,3,4,5,6]
	var safe_middle  := [0,1,2,3,6,7,8,9]
	var safe_corners := [2,3,4,5,6,7]
	var alternate    := [0,2,4,6,8]
	
	var patterns: Array = []
	if run_time < 30.0:
		patterns = [safe_left, safe_right]
	elif run_time < 45.0:
		patterns = [safe_left, safe_right, safe_middle, safe_corners]
	else:
		patterns = [safe_left, safe_right, safe_middle, safe_corners, alternate]
		
	var rain_warn_loops: int = 4
	var rain_pulse_time: float = 0.14
	
	for wave in range(patterns.size()):
		if not game_active or not bomb_wave_active:
			return
		var cols: Array = patterns[wave]
		for idx in cols:
			spawn_hazard_at(slots[idx], 1.0 + (wave * 0.06), rain_warn_loops, rain_pulse_time)
		await get_tree().create_timer(2.7).timeout
		
	if not game_active or not bomb_wave_active:
		return
		
	await get_tree().create_timer(1.2).timeout
	
	if game_bg_player and game_bg_player.playing:
		var t_back = create_tween()
		t_back.tween_property(game_bg_player, "pitch_scale", 1.0, 0.4)
		
	bomb_wave_active = false
	bomb_wave_cooldown = 15.0
	_on_timer_timeout()
	$Timer.start()
	
func activate_money_cheat() -> void:
	bank_money += CHEAT_AMOUNT
	save_game()
	update_shop_ui()
	play_sfx(sfx_gold, 1.0, 1.08, 1.5)
	flash_screen(Color(1.0, 0.85, 0.2, 0.25), 0.35)
	spawn_floating_text(get_viewport().get_visible_rect().size * 0.5, CHEAT_AMOUNT, true)
	
func get_upgrade_points() -> int:
	return (speed_level - 1) + magnet_level + heart_level
	
func show_welcome_screen() -> void:
	welcome_active = true
	welcome_dismissing = false
	$ShopLayer/BankPill.visible = false
	$StartScreen/VBoxContainer.visible = false
	$StartScreen/CornerButtons.visible = false
	
	var vp = get_viewport().get_visible_rect().size
	var custom_font = $LossLabel.get_theme_font("font")
	
	welcome_overlay = Control.new()
	welcome_overlay.name = "WelcomeOverlay"
	welcome_overlay.z_index= 80
	welcome_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	$ShopLayer.add_child(welcome_overlay)
	welcome_overlay.position = Vector2.ZERO
	welcome_overlay.size = vp
	
	
	#dark backdrop
	var bg = ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.09, 0.88)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	welcome_overlay.add_child(bg)
	bg.position = Vector2.ZERO
	bg.size = vp
	
	#Center content
	var center = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	welcome_overlay.add_child(center)
	center.position = Vector2.ZERO
	center.size = vp
	
	var vbox = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)
	
	var small_lbl = Label.new()
	small_lbl.text = "WELCOME TO"
	small_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		small_lbl.add_theme_font_override("font", custom_font)
	small_lbl.add_theme_font_size_override("font_size", 22)
	small_lbl.add_theme_color_override("font_color", Color("#C9D2E3"))
	small_lbl.modulate.a = 0.0
	vbox.add_child(small_lbl)
	
	var title_lbl = Label.new()
	title_lbl.name = "WelcomeTitle"
	title_lbl.text = "MONEY MONEY MONEY"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		title_lbl.add_theme_font_override("font", custom_font)
	title_lbl.add_theme_font_size_override("font_size", 56)
	title_lbl.add_theme_color_override("font_color", Color("#FFD43B"))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07, 1.0))
	title_lbl.add_theme_constant_override("outline_size", 8)
	title_lbl.modulate.a = 0.0
	vbox.add_child(title_lbl)
	
	#Accent gold bar
	var bar_holder = CenterContainer.new()
	vbox.add_child(bar_holder)
	var accent_bar = ColorRect.new()
	accent_bar.color = Color("#FFD43B")
	accent_bar.custom_minimum_size = Vector2(0, 4)
	bar_holder.add_child(accent_bar)
	
	#Spacer
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 56)
	vbox.add_child(spacer)
	
	var prompt_lbl = Label.new()
	prompt_lbl.text = "PRESS ANY KEY OR CLICK TO START"
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if custom_font:
		prompt_lbl.add_theme_font_override("font", custom_font)
	prompt_lbl.add_theme_font_size_override("font_size", 20)
	prompt_lbl.add_theme_color_override("font_color", Color("#EEF2F7"))
	prompt_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07, 1.0))
	prompt_lbl.add_theme_constant_override("outline_size", 4)
	prompt_lbl.modulate.a = 0.0
	vbox.add_child(prompt_lbl)
	
	#intro
	await get_tree().process_frame
	title_lbl.pivot_offset = title_lbl.size*0.5
	title_lbl.scale = Vector2(0.92, 0.92)
	
	var enter = create_tween().set_parallel(true)
	enter.tween_property(small_lbl, "modulate:a", 1.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.15)
	enter.tween_property(title_lbl, "modulate:a", 1.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.35)
	enter.tween_property(title_lbl, "scale", Vector2.ONE, 1.0).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT).set_delay(0.35)
	enter.tween_property(accent_bar, "custom_minimum_size:x", 320.0, 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.65)
	enter.tween_property(prompt_lbl, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(1.2)
	await enter.finished
	
	if not welcome_active or welcome_dismissing or not is_instance_valid(prompt_lbl):
		return
		
	welcome_pulse_tween = create_tween().set_loops()
	welcome_pulse_tween.tween_property(prompt_lbl, "modulate:a", 0.3, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	welcome_pulse_tween.tween_property(prompt_lbl, "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
func dismiss_welcome_screen() -> void:
	if welcome_dismissing:
		return
	welcome_dismissing = true
	play_sfx(sfx_switch_1, 0.72, 0.76, -3.0)
	if menu_bg_player and not menu_bg_player.playing:
		menu_bg_player.play()
		apply_music_volume()
		
	$StartScreen/VBoxContainer.visible = true
	$StartScreen/CornerButtons.visible = true
	$ShopLayer/BankPill.visible = true
	
	if welcome_overlay and is_instance_valid(welcome_overlay):
		welcome_overlay.pivot_offset = welcome_overlay.size * 0.5
		var out = create_tween().set_parallel(true)
		out.tween_property(welcome_overlay, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		out.tween_property(welcome_overlay, "scale", Vector2(1.06, 1.06), 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await out.finished
		if welcome_pulse_tween and welcome_pulse_tween.is_valid():
			welcome_pulse_tween.kill()
		if is_instance_valid(welcome_overlay):
			welcome_overlay.queue_free()
	
	welcome_active = false
	welcome_dismissing = false
	
	if debug_force_tutorial or not tutorial_done:
		await get_tree().create_timer(0.25).timeout
		start_tutorial()
	
	
	
	
		
		
	
	
	
