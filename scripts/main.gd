extends Node3D

const GameSession = preload("res://scripts/session/game_session.gd")
const MenuUI = preload("res://scripts/menu_ui.gd")
const SaveData = preload("res://scripts/save_data.gd")
const MusicPlayer = preload("res://scripts/music_player.gd")
const SoundManager = preload("res://scripts/sound_manager.gd")
const NetworkManager = preload("res://scripts/network_manager.gd")
const WorldSimulation = preload("res://scripts/world_simulation.gd")

var save_data: RefCounted
var menu_ui: CanvasLayer
var music_player: Node
var sound_manager: Node
var network_manager: Node
var game_session: Node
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
var world_simulation: Node

func _ready() -> void:
	save_data = SaveData.new()
	ModuleRegistry.register_service(&"profile", save_data)
	best_distance = save_data.get_best_distance()
	game_session = GameSession.new()
	add_child(game_session)
	game_session.configure(self, save_data, null)
	ModuleRegistry.register_service(&"session", game_session)
	game_session.runner_crashed.connect(_on_player_crashed)
	game_session.run_started.connect(_on_world_run_started)
	game_session.coin_collected.connect(_on_coin_collected)
	game_session.powerup_changed.connect(_on_powerup_changed)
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
	game_session.configure(self, save_data, network_manager)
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
	if game_session == null:
		return
	if game_session.game_over:
		if Input.is_action_just_pressed("restart"):
			_start_run()
		return
	game_session.tick(delta)
	_sync_session_references()
	if is_instance_valid(world_simulation):
		if network_manager.run_in_progress:
			world_simulation.set_elapsed(network_manager.get_world_elapsed())
		else:
			world_simulation.tick(delta)
		if is_instance_valid(player):
			world_simulation.follow_runner(player.global_position)
		if is_instance_valid(track):
			track.set_world_time(world_simulation.elapsed, world_simulation.get_daylight())

func _start_run(announce_to_room: bool = true, shared_seed: int = 0) -> void:
	if not game_session.start_run(announce_to_room, shared_seed):
		if announce_to_room and network_manager.room_active:
			var message := "Waiting for the room host to start the run." if not network_manager.is_host else "Waiting for every player to be ready."
			menu_ui.set_network_status(message)
		return
	_sync_session_references()
	menu_ui.hide_menu()

func _sync_session_references() -> void:
	gameplay_root = game_session.gameplay_root
	player = game_session.player
	track = game_session.track
	hud = game_session.hud
	distance = game_session.distance
	coins = game_session.coins
	game_over = game_session.game_over
	best_distance = game_session.best_distance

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
	world_simulation = WorldSimulation.new()
	world_simulation.name = "WorldSimulation"
	add_child(world_simulation)
	world_simulation.configure(world_environment, sun_light)

func _on_world_run_started(seed_value: int) -> void:
	if is_instance_valid(world_simulation):
		world_simulation.set_seed(seed_value)

func _on_coin_collected(_coin_id: String) -> void:
	coins = game_session.coins
	distance = game_session.distance
	sound_manager.play_effect("coin")
	if is_instance_valid(hud):
		hud.set_values(int(distance), coins, best_distance)

func _on_shared_powerup_claimed(_powerup_id: String, collector_id: int, kind: String) -> void:
	if not network_manager.dedicated_server and collector_id == network_manager.local_peer_id and is_instance_valid(player) and player.alive:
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
	if network_manager.dedicated_server or collector_id != network_manager.local_peer_id:
		return
	coins += 1
	game_session.coins = coins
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
	game_session.finish_run()
	save_data.save_run(final_distance, coins)
	best_distance = save_data.get_best_distance()
	game_session.best_distance = best_distance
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
	if is_instance_valid(world_simulation):
		world_simulation.set_quality(quality)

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
	if not network_manager.is_host and (not is_instance_valid(player) or not is_instance_valid(track) or track.world_seed != world_seed):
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
	game_session.best_distance = best_distance
	hud.set_values(final_distance, coins, best_distance)
	menu_ui.show_results(final_distance, coins, best_distance, save_data.get_coins(), network_manager.player_results)

func _on_ready_requested(value: bool) -> void:
	network_manager.set_local_ready(value)

func _on_lobby_state_changed(summary: String, all_ready: bool, roster_text: String) -> void:
	menu_ui.set_lobby_state(summary, all_ready, roster_text)

func _on_lobby_opened() -> void:
	menu_ui.set_ready_button_state(network_manager.local_ready)
	menu_ui.set_lobby_state("Lobby · %d/4 players" % network_manager.get_player_count(), network_manager.is_lobby_all_ready(), network_manager.get_lobby_roster_text())

