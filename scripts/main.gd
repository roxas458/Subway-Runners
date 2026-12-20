extends Node3D

const PlayerController = preload("res://scripts/player_controller.gd")
const TrackGenerator = preload("res://scripts/track_generator.gd")
const GameHud = preload("res://scripts/hud.gd")
const MenuUI = preload("res://scripts/menu_ui.gd")
const SaveData = preload("res://scripts/save_data.gd")
const MusicPlayer = preload("res://scripts/music_player.gd")
const SoundManager = preload("res://scripts/sound_manager.gd")

var save_data: RefCounted
var menu_ui: CanvasLayer
var music_player: Node
var sound_manager: Node
var gameplay_root: Node3D
var player: CharacterBody3D
var track: Node3D
var hud: CanvasLayer
var game_over := false
var distance := 0.0
var coins := 0
var best_distance := 0

func _ready() -> void:
	save_data = SaveData.new()
	best_distance = save_data.get_best_distance()
	_setup_environment()
	music_player = MusicPlayer.new()
	add_child(music_player)
	sound_manager = SoundManager.new()
	add_child(sound_manager)
	menu_ui = MenuUI.new()
	add_child(menu_ui)
	menu_ui.setup(save_data)
	menu_ui.play_requested.connect(_start_run)
	menu_ui.settings_changed.connect(_apply_settings)
	_apply_settings(
		bool(save_data.get_setting("music", true)),
		bool(save_data.get_setting("sound", true)),
		str(save_data.get_setting("quality", "balanced"))
	)
	menu_ui.show_menu()

func _process(delta: float) -> void:
	if game_over:
		if Input.is_action_just_pressed("restart"):
			_start_run()
		return
	if not is_instance_valid(player):
		return
	distance += player.forward_speed * delta
	var speed_level := 13.0 + minf(distance / 180.0, 7.0)
	player.set_base_speed(speed_level)
	hud.set_values(int(distance), coins, best_distance)
	track.update_ahead(player.global_position.z)

func _start_run() -> void:
	if is_instance_valid(gameplay_root):
		gameplay_root.queue_free()
	gameplay_root = Node3D.new()
	gameplay_root.name = "Gameplay"
	add_child(gameplay_root)
	game_over = false
	distance = 0.0
	coins = 0
	track = TrackGenerator.new()
	gameplay_root.add_child(track)
	player = PlayerController.new()
	player.position = Vector3(0, 0.05, -2)
	gameplay_root.add_child(player)
	var skin_id: String = str(save_data.get_selected_skin())
	var skin: Dictionary = SaveData.SKINS.get(skin_id, SaveData.SKINS["runner"])
	player.apply_skin(skin["jacket"], skin["accent"])
	player.coin_collected.connect(_on_coin_collected)
	player.crashed.connect(_on_player_crashed)
	player.powerup_changed.connect(_on_powerup_changed)
	hud = GameHud.new()
	gameplay_root.add_child(hud)
	hud.set_values(0, 0, best_distance)
	hud.set_powerup("")
	menu_ui.hide_menu()

func _setup_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.12, 0.30, 0.52)
	sky_material.sky_horizon_color = Color(0.65, 0.78, 0.88)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_energy = 1.15
	add_child(sun)

func _on_coin_collected() -> void:
	coins += 1
	sound_manager.play_effect("coin")
	hud.set_values(int(distance), coins, best_distance)

func _on_powerup_changed(kind: String, seconds_left: float) -> void:
	var labels := {
		"magnet": "MAGNET",
		"shield": "SHIELD",
		"boost": "SPEED BOOST",
		"shield_used": "SHIELD USED",
		"": ""
	}
	hud.set_powerup(labels.get(kind, ""))
	if kind in ["magnet", "shield", "boost"]:
		sound_manager.play_effect("powerup")

func _on_player_crashed() -> void:
	if game_over:
		return
	game_over = true
	sound_manager.play_effect("crash")
	var final_distance := int(distance)
	save_data.save_run(final_distance, coins)
	best_distance = save_data.get_best_distance()
	hud.set_values(final_distance, coins, best_distance)
	hud.show_game_over(final_distance, best_distance)
	menu_ui.show_results(final_distance, coins, best_distance, save_data.get_coins())

func _apply_settings(music_enabled: bool, sound_enabled: bool, quality: String) -> void:
	if is_instance_valid(music_player):
		music_player.set_enabled(music_enabled)
	if is_instance_valid(sound_manager):
		sound_manager.set_enabled(sound_enabled)
	match quality:
		"performance":
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		"quality":
			get_viewport().msaa_3d = Viewport.MSAA_4X
		_:
			get_viewport().msaa_3d = Viewport.MSAA_2X
