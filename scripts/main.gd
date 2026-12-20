extends Node3D

const PlayerController = preload("res://scripts/player_controller.gd")
const TrackGenerator = preload("res://scripts/track_generator.gd")
const GameHud = preload("res://scripts/hud.gd")

var player: CharacterBody3D
var track: Node3D
var hud: CanvasLayer
var game_over := false
var distance := 0.0
var coins := 0

func _ready() -> void:
	_setup_environment()
	track = TrackGenerator.new()
	add_child(track)
	player = PlayerController.new()
	player.position = Vector3(0, 0.05, -2)
	add_child(player)
	player.coin_collected.connect(_on_coin_collected)
	player.crashed.connect(_on_player_crashed)
	hud = GameHud.new()
	add_child(hud)
	hud.set_values(0, 0)

func _process(delta: float) -> void:
	if game_over:
		if Input.is_action_just_pressed("restart"):
			get_tree().reload_current_scene()
		return
	distance += player.forward_speed * delta
	hud.set_values(int(distance), coins)
	track.update_ahead(player.global_position.z)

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
	hud.set_values(int(distance), coins)

func _on_player_crashed() -> void:
	game_over = true
	hud.show_game_over()
