extends Node
## Owns one complete run lifecycle: world, player, HUD, score and run state.
## The bootstrap injects services and receives gameplay events through typed signals.

signal coin_collected(coin_id: String)
signal runner_crashed
signal powerup_changed(kind: String, seconds_left: float)
signal run_started(seed: int)
signal run_finished(distance: int, coins: int)

const PlayerController = preload("res://scripts/player_controller.gd")
const TrackGenerator = preload("res://scripts/track_generator.gd")
const GameHud = preload("res://scripts/hud.gd")
const SaveData = preload("res://scripts/save_data.gd")

var gameplay_root: Node3D
var player: CharacterBody3D
var track: Node3D
var hud: CanvasLayer
var distance := 0.0
var coins := 0
var best_distance := 0
var game_over := false

var host: Node3D
var save_data: RefCounted
var network_manager: Node

func configure(bootstrap: Node3D, profile: RefCounted, network: Node) -> void:
	host = bootstrap
	save_data = profile
	network_manager = network
	best_distance = save_data.get_best_distance()

func tick(delta: float) -> void:
	if game_over or not is_instance_valid(player):
		return
	if not network_manager.dedicated_server:
		distance += player.forward_speed * delta
		var speed_level := 13.0 + minf(distance / 180.0, 7.0)
		player.set_base_speed(speed_level)
	if is_instance_valid(hud):
		hud.set_values(int(distance), coins, best_distance)
	if is_instance_valid(track):
		track.update_ahead(player.global_position.z)

func start_run(announce_to_room: bool = true, shared_seed: int = 0) -> bool:
	if announce_to_room and network_manager.room_active and not network_manager.is_host:
		return false
	if announce_to_room and network_manager.room_active and network_manager.is_host and not network_manager.can_start_run():
		return false

	_destroy_run_nodes()
	game_over = false
	distance = 0.0
	coins = 0
	gameplay_root = Node3D.new()
	gameplay_root.name = "Gameplay"
	host.add_child(gameplay_root)
	ModuleRegistry.register_service(&"gameplay_root", gameplay_root)

	var world_seed := shared_seed
	if announce_to_room and network_manager.room_active and network_manager.is_host:
		world_seed = randi_range(1, 2147483647)
	track = TrackGenerator.new()
	track.world_seed = world_seed
	gameplay_root.add_child(track)
	ModuleRegistry.register_service(&"world", track)

	player = PlayerController.new()
	player.set("network_authoritative", network_manager.dedicated_server)
	player.position = Vector3(0, 0.05, -2)
	gameplay_root.add_child(player)
	ModuleRegistry.register_service(&"player", player)

	var skin_id := str(save_data.get_selected_skin())
	network_manager.set_local_skin(skin_id)
	var skin: Dictionary = SaveData.SKINS.get(skin_id, SaveData.SKINS["runner"])
	player.apply_skin(skin["jacket"], skin["accent"])
	player.apply_character_style(skin_id)
	player.coin_collected.connect(_on_coin_collected)
	player.crashed.connect(_on_runner_crashed)
	player.powerup_changed.connect(_on_powerup_changed)

	hud = GameHud.new()
	gameplay_root.add_child(hud)
	ModuleRegistry.register_service(&"hud", hud)
	hud.set_values(0, 0, best_distance)
	hud.set_powerup("")
	run_started.emit(world_seed)
	GameEvents.run_started.emit(world_seed)
	if announce_to_room and network_manager.is_host and network_manager.room_active:
		network_manager.start_shared_run(world_seed)
	return true

func finish_run() -> void:
	if game_over:
		return
	game_over = true
	run_finished.emit(int(distance), coins)
	GameEvents.run_finished.emit(int(distance), coins)

func _on_coin_collected(coin_id: String) -> void:
	coins += 1
	coin_collected.emit(coin_id)
	if is_instance_valid(hud):
		hud.set_values(int(distance), coins, best_distance)

func _on_runner_crashed() -> void:
	if game_over:
		return
	game_over = true
	runner_crashed.emit()

func _on_powerup_changed(kind: String, seconds_left: float) -> void:
	powerup_changed.emit(kind, seconds_left)

func _destroy_run_nodes() -> void:
	ModuleRegistry.unregister_service(&"gameplay_root")
	ModuleRegistry.unregister_service(&"world")
	ModuleRegistry.unregister_service(&"player")
	ModuleRegistry.unregister_service(&"hud")
	if is_instance_valid(gameplay_root):
		gameplay_root.queue_free()
	gameplay_root = null
	player = null
	track = null
	hud = null
