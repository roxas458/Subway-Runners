extends Node3D

const PlayerController = preload("res://scripts/player_controller.gd")
const TrackGenerator = preload("res://scripts/track_generator.gd")
const GameHud = preload("res://scripts/hud.gd")
const MenuUI = preload("res://scripts/menu_ui.gd")
const SaveData = preload("res://scripts/save_data.gd")
const MusicPlayer = preload("res://scripts/music_player.gd")
const SoundManager = preload("res://scripts/sound_manager.gd")
const NetworkManager = preload("res://scripts/network_manager.gd")

var save_data: RefCounted
var menu_ui: CanvasLayer
var music_player: Node
var sound_manager: Node
var network_manager: Node
var gameplay_root: Node3D
var player: CharacterBody3D
var track: Node3D
var hud: CanvasLayer
var game_over := false
var distance := 0.0
var coins := 0
var best_distance := 0
var world_environment: Environment
var sun_light: DirectionalLight3D

func _ready() -> void:
	save_data = SaveData.new()
	ModuleRegistry.register_service(&"profile", save_data)
	best_distance = save_data.get_best_distance()
	_setup_environment()
	music_player = MusicPlayer.new()
	add_child(music_player)
	ModuleRegistry.register_service(&"music", music_player)
	sound_manager = SoundManager.new()
	add_child(sound_manager)
	ModuleRegistry.register_service(&"audio", sound_manager)
	network_manager = NetworkManager.new()
	add_child(network_manager)
	ModuleRegistry.register_service(&"network", network_manager)
	network_manager.set_local_skin(str(save_data.get_selected_skin()))
	network_manager.connection_status_changed.connect(_on_network_status_changed)
	network_manager.peer_count_changed.connect(_on_peer_count_changed)
	network_manager.lobby_state_changed.connect(_on_lobby_state_changed)
	network_manager.shared_coin_claimed.connect(_on_shared_coin_claimed)
	network_manager.shared_powerup_claimed.connect(_on_shared_powerup_claimed)
	network_manager.run_results_changed.connect(_on_run_results_changed)
	network_manager.connection_failed.connect(_on_network_connection_failed)
	network_manager.run_started.connect(_on_shared_run_started)
	network_manager.run_ended.connect(_on_shared_run_ended)
	network_manager.authoritative_state_received.connect(_on_authoritative_state_received)
	network_manager.local_runner_crashed.connect(_on_authoritative_runner_crashed)
	menu_ui = MenuUI.new()
	add_child(menu_ui)
	ModuleRegistry.register_service(&"menu", menu_ui)
	menu_ui.setup(save_data)
	menu_ui.play_requested.connect(_start_run)
	menu_ui.host_room_requested.connect(_host_room)
	menu_ui.join_room_requested.connect(_join_room)
	menu_ui.disconnect_room_requested.connect(_disconnect_room)
	menu_ui.ready_requested.connect(_on_ready_requested)
	menu_ui.lobby_opened.connect(_on_lobby_opened)
	menu_ui.settings_changed.connect(_apply_settings)
	_apply_settings(
		bool(save_data.get_setting("music", true)),
		bool(save_data.get_setting("sound", true)),
		str(save_data.get_setting("quality", "balanced"))
	)
	menu_ui.show_menu()
	GameEvents.publish_module_changed("menu")

func _process(delta: float) -> void:
	if game_over:
		if Input.is_action_just_pressed("restart"):
			_start_run()
		return
	if not is_instance_valid(player):
		return
	if not network_manager.dedicated_server:
		distance += player.forward_speed * delta
		var speed_level := 13.0 + minf(distance / 180.0, 7.0)
		player.set_base_speed(speed_level)
	hud.set_values(int(distance), coins, best_distance)
	track.update_ahead(player.global_position.z)

func _start_run(announce_to_room: bool = true, shared_seed: int = 0) -> void:
	if announce_to_room and network_manager.room_active and not network_manager.is_host:
		menu_ui.set_network_status("Waiting for the room host to start the run.")
		return
	if announce_to_room and network_manager.room_active and network_manager.is_host and not network_manager.can_start_run():
		menu_ui.set_network_status("Waiting for every player to be ready.")
		return
	if is_instance_valid(gameplay_root):
		gameplay_root.queue_free()
	gameplay_root = Node3D.new()
	gameplay_root.name = "Gameplay"
	add_child(gameplay_root)
	ModuleRegistry.register_service(&"gameplay_root", gameplay_root)
	GameEvents.publish_module_changed("gameplay")
	game_over = false
	distance = 0.0
	coins = 0
	track = TrackGenerator.new()
	var world_seed := shared_seed
	if announce_to_room and network_manager.room_active and network_manager.is_host:
		world_seed = randi_range(1, 2147483647)
	track.world_seed = world_seed
	gameplay_root.add_child(track)
	ModuleRegistry.register_service(&"world", track)
	player = PlayerController.new()
	player.set("network_authoritative", network_manager.dedicated_server)
	player.position = Vector3(0, 0.05, -2)
	gameplay_root.add_child(player)
	ModuleRegistry.register_service(&"player", player)
	var skin_id: String = str(save_data.get_selected_skin())
	network_manager.set_local_skin(skin_id)
	var skin: Dictionary = SaveData.SKINS.get(skin_id, SaveData.SKINS["runner"])
	player.apply_skin(skin["jacket"], skin["accent"])
	player.apply_character_style(skin_id)
	player.coin_collected.connect(_on_coin_collected)
	player.crashed.connect(_on_player_crashed)
	player.powerup_changed.connect(_on_powerup_changed)
	hud = GameHud.new()
	gameplay_root.add_child(hud)
	ModuleRegistry.register_service(&"hud", hud)
	hud.set_values(0, 0, best_distance)
	hud.set_powerup("")
	menu_ui.hide_menu()
	GameEvents.run_started.emit(world_seed)
	if announce_to_room and network_manager.is_host and network_manager.room_active:
		network_manager.start_shared_run(world_seed)

func _setup_environment() -> void:
	var world := WorldEnvironment.new()
	world_environment = Environment.new()
	var environment := world_environment
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.12, 0.30, 0.52)
	sky_material.sky_horizon_color = Color(0.65, 0.78, 0.88)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.08
	environment.glow_enabled = true
	environment.glow_intensity = 0.32
	environment.glow_strength = 0.72
	environment.glow_bloom = 0.08
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.58, 0.70, 0.82)
	environment.fog_density = 0.006
	world.environment = environment
	add_child(world)
	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-48, -28, 0)
	sun_light.light_energy = 1.25
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 75.0
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun_light)

func _on_coin_collected(_coin_id: String) -> void:
	coins += 1
	sound_manager.play_effect("coin")
	hud.set_values(int(distance), coins, best_distance)

func _on_shared_powerup_claimed(_powerup_id: String, collector_id: int, kind: String) -> void:
	if collector_id == network_manager.local_peer_id and is_instance_valid(player) and player.alive:
		player.apply_powerup(kind)

func _on_run_results_changed(results: Dictionary) -> void:
	var rows := PackedStringArray()
	for peer_id in results.keys():
		var result: Dictionary = results[peer_id]
		rows.append("PLAYER %s · %d m · %d coins" % [str(peer_id), int(result.get("distance", 0)), int(result.get("coins", 0))])
	print("CO-OP RESULTS\n" + "\n".join(rows))
	if is_instance_valid(menu_ui):
		menu_ui.set_coop_results(results)

func _on_shared_coin_claimed(_coin_id: String, collector_id: int) -> void:
	if collector_id != network_manager.local_peer_id:
		return
	coins += 1
	sound_manager.play_effect("coin")
	if is_instance_valid(hud):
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

func _on_authoritative_state_received(server_distance: int, server_coins: int) -> void:
	distance = float(server_distance)
	coins = server_coins
	if is_instance_valid(hud):
		hud.set_values(server_distance, coins, best_distance)

func _on_authoritative_runner_crashed() -> void:
	if is_instance_valid(player):
		player.alive = false
		_on_player_crashed()

func _on_player_crashed() -> void:
	if game_over:
		return
	game_over = true
	sound_manager.play_effect("crash")
	var final_distance := int(distance)
	network_manager.report_local_crash()
	if network_manager.room_active:
		network_manager.submit_run_result(final_distance, coins)
	save_data.save_run(final_distance, coins)
	GameEvents.run_finished.emit(final_distance, coins)
	best_distance = save_data.get_best_distance()
	hud.set_values(final_distance, coins, best_distance)
	hud.show_game_over(final_distance, best_distance)
	menu_ui.show_results(final_distance, coins, best_distance, save_data.get_coins(), network_manager.player_results)

func _apply_settings(music_enabled: bool, sound_enabled: bool, quality: String) -> void:
	if is_instance_valid(music_player):
		music_player.set_enabled(music_enabled)
	if is_instance_valid(sound_manager):
		sound_manager.set_enabled(sound_enabled)
	match quality:
		"performance":
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			if is_instance_valid(world_environment):
				world_environment.glow_enabled = false
			if is_instance_valid(sun_light):
				sun_light.shadow_enabled = false
		"quality":
			get_viewport().msaa_3d = Viewport.MSAA_4X
			if is_instance_valid(world_environment):
				world_environment.glow_enabled = true
			if is_instance_valid(sun_light):
				sun_light.shadow_enabled = true
		_:
			get_viewport().msaa_3d = Viewport.MSAA_2X
			if is_instance_valid(world_environment):
				world_environment.glow_enabled = true
			if is_instance_valid(sun_light):
				sun_light.shadow_enabled = true

func _host_room(port: int) -> void:
	network_manager.set_local_skin(str(save_data.get_selected_skin()))
	var error: Error = network_manager.host_room(port)
	if error == OK:
		menu_ui.set_network_status("Room hosted · waiting for friends", network_manager.get_invite_code())
	else:
		menu_ui.set_network_status("Could not host room (error %d)." % error)

func _join_room(address: String, port: int) -> void:
	network_manager.set_local_skin(str(save_data.get_selected_skin()))
	var error: Error = network_manager.join_room(address, port)
	if error != OK:
		menu_ui.set_network_status("Could not join room (error %d)." % error)

func _disconnect_room() -> void:
	network_manager.disconnect_room()
	menu_ui.set_network_status("Not connected")

func _on_network_status_changed(message: String) -> void:
	var invite: String = network_manager.get_invite_code() if network_manager.is_host else ""
	menu_ui.set_network_status(message, invite)

func _on_peer_count_changed(count: int) -> void:
	if network_manager.is_host:
		menu_ui.set_network_status("Room hosted · %d/4 players" % count, network_manager.get_invite_code())

func _on_network_connection_failed(message: String) -> void:
	menu_ui.set_network_status(message)

func _on_shared_run_started(world_seed: int) -> void:
	if not network_manager.is_host and not is_instance_valid(player):
		_start_run(false, world_seed)

func _on_shared_run_ended(host_distance: int) -> void:
	if network_manager.is_host or game_over or not is_instance_valid(player):
		return
	game_over = true
	player.alive = false
	var final_distance := int(distance) if network_manager.dedicated_server else maxi(0, host_distance)
	network_manager.submit_run_result(final_distance, coins)
	save_data.save_run(final_distance, coins)
	best_distance = save_data.get_best_distance()
	hud.set_values(final_distance, coins, best_distance)
	menu_ui.show_results(final_distance, coins, best_distance, save_data.get_coins(), network_manager.player_results)

func _on_ready_requested(value: bool) -> void:
	network_manager.set_local_ready(value)

func _on_lobby_state_changed(summary: String, all_ready: bool, roster_text: String) -> void:
	menu_ui.set_lobby_state(summary, all_ready, roster_text)

func _on_lobby_opened() -> void:
	menu_ui.set_ready_button_state(network_manager.local_ready)
	menu_ui.set_lobby_state("Lobby · %d/4 players" % network_manager.get_player_count(), network_manager.is_lobby_all_ready(), network_manager.get_lobby_roster_text())
