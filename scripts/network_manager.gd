extends Node
## ENet room, deterministic world seed, shared coin claims and remote-runner replication.

signal connection_status_changed(message: String)
signal peer_count_changed(count: int)
signal lobby_state_changed(summary: String, all_ready: bool, roster_text: String)
signal run_started(world_seed: int)
signal run_ended(host_distance: int)
signal shared_coin_claimed(coin_id: String, collector_id: int)
signal shared_powerup_claimed(powerup_id: String, collector_id: int, kind: String)
signal run_results_changed(results: Dictionary)
signal authoritative_state_received(distance: int, coins: int)
signal local_runner_crashed
signal connection_failed(message: String)

const RunnerVisual = preload("res://scripts/runner_visual.gd")
const DEFAULT_PORT := 27015
const MAX_REMOTE_PEERS := 3
const STATE_SEND_INTERVAL := 1.0 / 20.0
const INTERPOLATION_SPEED := 14.0
const MAX_RECONNECT_ATTEMPTS := 3
const RECONNECT_DELAY := 2.0

var peer: ENetMultiplayerPeer
var is_host := false
var room_active := false
var local_peer_id := 0
var room_port := DEFAULT_PORT
var remote_runners: Dictionary = {}
var state_timer := 0.0
var local_skin := "runner"
var remote_root: Node3D
var ready_states: Dictionary = {}
var claimed_coins: Dictionary = {}
var claimed_powerups: Dictionary = {}
var player_results: Dictionary = {}
var last_positions: Dictionary = {}
var last_state_ticks: Dictionary = {}
var last_host_address := ""
var reconnecting := false
var reconnect_timer := 0.0
var reconnect_attempts := 0
var directory_request: HTTPRequest
var directory_url := ""
var pending_room_code := ""
var current_world_seed := 0
var run_in_progress := false
var world_clock_seconds := 0.0
var world_clock_received_ms := 0
var world_clock_samples := 0
var world_clock_broadcast_timer := 0.0

func get_world_elapsed() -> float:
	if not run_in_progress:
		return world_clock_seconds
	return world_clock_seconds + float(maxi(0, Time.get_ticks_msec() - world_clock_received_ms)) / 1000.0

func _reset_world_clock(seconds: float) -> void:
	world_clock_seconds = maxf(0.0, seconds)
	world_clock_received_ms = Time.get_ticks_msec()
	world_clock_samples = 0
	world_clock_broadcast_timer = 0.0

@rpc("authority", "call_remote", "unreliable_ordered")
func client_world_clock(seed_value: int, seconds: float) -> void:
	if not run_in_progress or seed_value != current_world_seed or not is_finite(seconds) or seconds < world_clock_seconds:
		return
	world_clock_seconds = seconds
	world_clock_received_ms = Time.get_ticks_msec()
	world_clock_samples += 1

var restore_ready_on_connect := false
var dedicated_server := false
var resume_token := ""
var local_ready := false
var lobby_all_ready := false
var current_lobby_roster := ""
var crashed_peers: Dictionary = {}

func _ready() -> void:
	name = "NetworkManager"
	add_to_group("network_manager")
	remote_root = Node3D.new()
	remote_root.name = "RemoteRunners"
	add_child(remote_root)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	directory_url = str(ProjectSettings.get_setting("application/config/online_directory_url", OS.get_environment("SUBWAY_RUNNERS_DIRECTORY_URL"))).trim_suffix("/")
	directory_request = HTTPRequest.new()
	directory_request.timeout = 8.0
	add_child(directory_request)
	directory_request.request_completed.connect(_on_room_lookup_completed)

func host_room(port: int = DEFAULT_PORT) -> Error:
	disconnect_room()
	dedicated_server = false
	peer = ENetMultiplayerPeer.new()
	room_port = clampi(port, 1024, 65535)
	var error := peer.create_server(room_port, MAX_REMOTE_PEERS)
	if error != OK:
		peer = null
		connection_failed.emit("Could not host room (error %d)." % error)
		return error
	multiplayer.multiplayer_peer = peer
	is_host = true
	room_active = true
	local_peer_id = multiplayer.get_unique_id()
	local_ready = true
	ready_states = {local_peer_id: true}
	_publish_lobby_state()
	connection_status_changed.emit("Room hosted · %d/4 players" % 1)
	peer_count_changed.emit(1)
	return OK

func join_room(address: String, port: int = DEFAULT_PORT) -> Error:
	disconnect_room()
	dedicated_server = false
	last_host_address = address.strip_edges()
	reconnect_attempts = 0
	reconnecting = false
	if last_host_address.is_empty():
		connection_failed.emit("Enter a host address or six-character room code.")
		return ERR_INVALID_PARAMETER
	var code_pattern := RegEx.new()
	code_pattern.compile("^[A-HJ-NP-Z2-9]{6}$")
	if code_pattern.search(last_host_address):
		if directory_url.is_empty():
			connection_failed.emit("Room-code lookup is not configured in this build.")
			return ERR_UNCONFIGURED
		pending_room_code = last_host_address.to_upper()
		var lookup_error := directory_request.request(directory_url + "/v1/rooms/" + pending_room_code)
		if lookup_error != OK:
			pending_room_code = ""
			connection_failed.emit("Could not start room-code lookup (error %d)." % lookup_error)
			return lookup_error
		connection_status_changed.emit("Looking up room %s…" % pending_room_code)
		return OK
	return _connect_to_address(last_host_address, port)

func _connect_to_address(address: String, port: int, use_dedicated_server: bool = false) -> Error:
	dedicated_server = use_dedicated_server
	var clean_address := address.strip_edges()
	if clean_address.is_empty():
		return ERR_INVALID_PARAMETER
	peer = ENetMultiplayerPeer.new()
	room_port = clampi(port, 1024, 65535)
	var error := peer.create_client(clean_address, room_port)
	if error != OK:
		peer = null
		connection_failed.emit("Could not connect (error %d)." % error)
		return error
	multiplayer.multiplayer_peer = peer
	is_host = false
	room_active = false
	local_ready = false
	connection_status_changed.emit("Connecting to %s:%d…" % [clean_address, room_port])
	return OK

func _on_room_lookup_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var requested_code := pending_room_code
	pending_room_code = ""
	if requested_code.is_empty():
		return
	if response_code != 200:
		connection_failed.emit("Room %s was not found or has expired." % requested_code)
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		connection_failed.emit("The room directory returned an invalid response.")
		return
	var host := str(parsed.get("host", "")).strip_edges()
	var port := int(parsed.get("port", DEFAULT_PORT))
	if host.is_empty() or port < 1024 or port > 65535:
		connection_failed.emit("The room directory returned an invalid server address.")
		return
	last_host_address = host
	room_port = port
	_connect_to_address(host, port, true)

func disconnect_room() -> void:
	_set_local_runner_authority(false)
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	peer = null
	is_host = false
	room_active = false
	local_peer_id = 0
	local_ready = false
	dedicated_server = false
	resume_token = ""
	run_in_progress = false
	current_world_seed = 0
	_reset_world_clock(0.0)
	ready_states.clear()
	current_lobby_roster = ""
	lobby_all_ready = false
	claimed_coins.clear()
	claimed_powerups.clear()
	player_results.clear()
	last_positions.clear()
	last_state_ticks.clear()
	reconnecting = false
	reconnect_timer = 0.0
	crashed_peers.clear()
	for child in remote_root.get_children():
		child.queue_free()
	remote_runners.clear()
	peer_count_changed.emit(0)
	lobby_state_changed.emit("Not connected", false, "")
	connection_status_changed.emit("Not connected")

func set_local_skin(skin_id: String) -> void:
	local_skin = skin_id

func get_invite_code() -> String:
	return "%s:%d" % [get_lan_address(), room_port]

func get_lan_address() -> String:
	for address in IP.get_local_addresses():
		if address.contains(".") and not address.begins_with("127.") and not address.begins_with("169.254."):
			return address
	return "127.0.0.1"

func set_local_ready(value: bool) -> void:
	local_ready = value
	if not room_active:
		return
	if is_host:
		ready_states[local_peer_id] = value
		_publish_lobby_state()
	else:
		rpc_id(1, "server_set_ready", value)

func get_player_count() -> int:
	return remote_runners.size() + 1 if room_active else 1

func is_lobby_all_ready() -> bool:
	return lobby_all_ready

func is_coin_claimed(coin_id: String) -> bool:
	return claimed_coins.has(coin_id)

func can_start_run() -> bool:
	if not room_active or not is_host:
		return false
	for peer_id in ready_states.keys():
		if not bool(ready_states[peer_id]):
			return false
	return ready_states.size() == multiplayer.get_peers().size() + 1

func _publish_lobby_state() -> void:
	var ready_ids := PackedInt32Array()
	for peer_id in ready_states.keys():
		if bool(ready_states[peer_id]):
			ready_ids.append(int(peer_id))
	var total := multiplayer.get_peers().size() + 1 if is_host else maxi(1, ready_states.size())
	var summary := "Lobby · %d/4 players · %d ready" % [total, ready_ids.size()]
	current_lobby_roster = _build_lobby_roster_text()
	var roster_text := current_lobby_roster
	lobby_all_ready = can_start_run()
	lobby_state_changed.emit(summary, lobby_all_ready, roster_text)
	if is_host:
		rpc("client_lobby_state", ready_ids, total, roster_text)

func _process(delta: float) -> void:
	if is_host and room_active and run_in_progress:
		world_clock_broadcast_timer += delta
		if world_clock_broadcast_timer >= 0.5:
			world_clock_broadcast_timer = 0.0
			rpc("client_world_clock", current_world_seed, get_world_elapsed())
	if reconnecting:
		reconnect_timer -= delta
		if reconnect_timer <= 0.0:
			_start_reconnect_attempt()
	for peer_id in remote_runners.keys():
		var runner: Node3D = remote_runners[peer_id]
		if not is_instance_valid(runner):
			continue
		if runner.has_meta("target_position"):
			var factor := 1.0 - exp(-INTERPOLATION_SPEED * delta)
			runner.global_position = runner.global_position.lerp(runner.get_meta("target_position"), factor)
			runner.global_rotation.y = lerp_angle(runner.global_rotation.y, float(runner.get_meta("target_yaw", 0.0)), factor)
			var visual := runner.get_child(0) as Node3D
			if is_instance_valid(visual) and visual.has_method("set_mode"):
				visual.call("set_mode", str(runner.get_meta("animation_mode", "run")))
			runner.set_meta("network_velocity", runner.get_meta("target_velocity", Vector3.ZERO))
			runner.set_meta("network_lane", runner.get_meta("target_lane", 1))
			runner.set_meta("network_powerup", runner.get_meta("target_powerup", ""))
	if not room_active:
		return
	state_timer += delta
	if state_timer < STATE_SEND_INTERVAL:
		return
	state_timer = 0.0
	var local_player := get_tree().get_first_node_in_group("players") as Node3D
	if not is_instance_valid(local_player):
		return
	var position := local_player.global_position
	var yaw := local_player.global_rotation.y
	var velocity: Vector3 = Vector3.ZERO
	if local_player is CharacterBody3D:
		velocity = (local_player as CharacterBody3D).velocity
	var lane := int(local_player.get("lane"))
	var animation_mode := "run"
	var visual_node = local_player.get("visual")
	if is_instance_valid(visual_node):
		animation_mode = str(visual_node.get("mode"))
	if dedicated_server:
		var controls: Dictionary = local_player.call("consume_network_input")
		rpc_id(1, "server_submit_input", int(controls.get("lane", 1)), bool(controls.get("jump", false)), bool(controls.get("slide", false)))
		return
	var active_powerup := str(local_player.get("displayed_powerup"))
	var powerup_seconds := float(local_player.call("_powerup_seconds_left"))
	if is_host:
		rpc("client_update_remote", local_peer_id, position, yaw, velocity, lane, animation_mode, active_powerup, powerup_seconds)
	else:
		rpc_id(1, "server_receive_state", position, yaw, velocity, lane, animation_mode, active_powerup, powerup_seconds)

func start_shared_run(world_seed: int) -> void:
	if not is_host or not can_start_run():
		return
	run_in_progress = true
	current_world_seed = world_seed
	_reset_world_clock(0.0)
	claimed_coins.clear()
	claimed_powerups.clear()
	player_results.clear()
	crashed_peers.clear()
	rpc("client_start_run", world_seed, 0.0)

func finish_shared_run(distance: int) -> void:
	if is_host and room_active:
		run_in_progress = false
		rpc("client_end_run", distance)

func request_coin_claim(coin_id: String) -> void:
	if not room_active or coin_id.is_empty():
		return
	if is_host:
		_accept_coin_claim(local_peer_id, coin_id)
	else:
		rpc_id(1, "server_request_coin_claim", coin_id)

func request_powerup_claim(powerup_id: String, kind: String) -> void:
	if not room_active or powerup_id.is_empty():
		return
	if is_host:
		_accept_powerup_claim(local_peer_id, powerup_id, kind)
	else:
		rpc_id(1, "server_request_powerup_claim", powerup_id, kind)

func is_powerup_claimed(powerup_id: String) -> bool:
	return claimed_powerups.has(powerup_id)

func submit_run_result(distance: int, coins: int) -> void:
	if not room_active or dedicated_server:
		return
	var safe_distance := clampi(distance, 0, 10000000)
	var safe_coins := clampi(coins, 0, 1000000)
	if is_host:
		_record_run_result(local_peer_id, safe_distance, safe_coins)
		finish_shared_run(safe_distance)
	else:
		rpc_id(1, "server_submit_result", safe_distance, safe_coins)

func _record_run_result(peer_id: int, distance: int, coins: int) -> void:
	player_results[peer_id] = {"distance": distance, "coins": coins}
	run_results_changed.emit(player_results.duplicate(true))
	if dedicated_server and peer_id == local_peer_id:
		authoritative_state_received.emit(distance, coins)

func report_local_crash() -> void:
	if not room_active or dedicated_server:
		return
	if is_host:
		_broadcast_player_crashed(local_peer_id)
	else:
		rpc_id(1, "server_report_crash")

func _on_peer_connected(id: int) -> void:
	if not is_host:
		return
	ready_states[id] = false
	client_spawn_remote(id, "runner")
	rpc_id(id, "client_spawn_remote", 1, local_skin)
	for existing_id in remote_runners.keys():
		rpc_id(id, "client_spawn_remote", int(existing_id), str(remote_runners[existing_id].get_meta("skin_id", "runner")))
	rpc("client_spawn_remote", id, "runner")
	peer_count_changed.emit(multiplayer.get_peers().size() + 1)
	_publish_lobby_state()
	connection_status_changed.emit("Player connected · %d/4" % (multiplayer.get_peers().size() + 1))

func _on_peer_disconnected(id: int) -> void:
	if is_host:
		_remove_remote_runner(id)
		ready_states.erase(id)
		crashed_peers.erase(id)
		last_positions.erase(id)
		last_state_ticks.erase(id)
		player_results.erase(id)
		rpc("client_remove_remote", id)
		peer_count_changed.emit(multiplayer.get_peers().size() + 1)
		_publish_lobby_state()
		connection_status_changed.emit("Player left · %d/4" % (multiplayer.get_peers().size() + 1))
	else:
		_remove_remote_runner(id)

func _set_local_runner_authority(enabled: bool) -> void:
	var local_player := get_tree().get_first_node_in_group("players")
	if is_instance_valid(local_player) and local_player.has_method("set"):
		local_player.set("network_authoritative", enabled)

func _on_connected_to_server() -> void:
	room_active = true
	reconnecting = false
	reconnect_attempts = 0
	local_peer_id = multiplayer.get_unique_id()
	connection_status_changed.emit("Connected · registering player")
	rpc_id(1, "server_register_player", local_skin, resume_token)

func _on_connection_failed() -> void:
	if reconnect_attempts < MAX_RECONNECT_ATTEMPTS and not last_host_address.is_empty():
		_schedule_reconnect("Connection interrupted")
		return
	disconnect_room()
	connection_failed.emit("Connection failed. Check the server address and UDP port.")

func _on_server_disconnected() -> void:
	if reconnect_attempts < MAX_RECONNECT_ATTEMPTS and not last_host_address.is_empty():
		_schedule_reconnect("Server connection lost")
		return
	disconnect_room()
	connection_failed.emit("The server disconnected.")

func _schedule_reconnect(reason: String) -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	peer = null
	room_active = false
	is_host = false
	local_peer_id = 0
	restore_ready_on_connect = local_ready
	reconnecting = true
	reconnect_timer = RECONNECT_DELAY
	for child in remote_root.get_children():
		child.queue_free()
	remote_runners.clear()
	connection_status_changed.emit("%s · reconnecting (%d/%d)" % [reason, reconnect_attempts + 1, MAX_RECONNECT_ATTEMPTS])

func _start_reconnect_attempt() -> void:
	reconnecting = false
	reconnect_attempts += 1
	peer = ENetMultiplayerPeer.new()
	var error := peer.create_client(last_host_address, room_port)
	if error != OK:
		peer = null
		if reconnect_attempts < MAX_RECONNECT_ATTEMPTS:
			_schedule_reconnect("Reconnect attempt failed")
		else:
			disconnect_room()
			connection_failed.emit("Could not restore the server connection.")
		return
	multiplayer.multiplayer_peer = peer
	connection_status_changed.emit("Reconnecting to %s (%d/%d)…" % [last_host_address, reconnect_attempts, MAX_RECONNECT_ATTEMPTS])

@rpc("any_peer", "call_remote", "reliable")
func server_register_player(skin_id: String, _resume_token: String = "") -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1 or not multiplayer.get_peers().has(sender_id):
		return
	if run_in_progress:
		rpc_id(sender_id, "client_join_rejected", "This match is already in progress.")
		return
	ready_states[sender_id] = false
	rpc_id(sender_id, "client_spawn_remote", 1, local_skin)
	for existing_id in remote_runners.keys():
		rpc_id(sender_id, "client_spawn_remote", int(existing_id), str(remote_runners[existing_id].get_meta("skin_id", "runner")))
	client_spawn_remote(sender_id, skin_id)
	rpc("client_spawn_remote", sender_id, skin_id)
	peer_count_changed.emit(multiplayer.get_peers().size() + 1)
	_publish_lobby_state()
	connection_status_changed.emit("Room active · %d/4 players" % (multiplayer.get_peers().size() + 1))

@rpc("any_peer", "call_remote", "reliable")
func server_submit_input(_lane: int, _jump: bool, _slide: bool) -> void:
	pass

@rpc("any_peer", "call_remote", "reliable")
func server_set_ready(value: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not ready_states.has(sender_id):
		return
	ready_states[sender_id] = value
	_publish_lobby_state()

func get_lobby_roster_text() -> String:
	return current_lobby_roster

func _build_lobby_roster_text() -> String:
	var peer_ids: Array = ready_states.keys()
	peer_ids.sort()
	var lines: PackedStringArray = []
	for peer_id in peer_ids:
		var skin_id := local_skin if int(peer_id) == local_peer_id else "runner"
		var runner: Node3D = remote_runners.get(int(peer_id))
		if is_instance_valid(runner):
			skin_id = str(runner.get_meta("skin_id", "runner"))
		var skin_names := {"runner": "Street Runner", "neon": "Neon", "sunset": "Sunset", "forest": "Forest"}
		var skin_icons := {"runner": "🔵", "neon": "🟣", "sunset": "🟠", "forest": "🟢"}
		var state := "READY" if bool(ready_states[peer_id]) else "NOT READY"
		lines.append("%s  PLAYER %d  ·  %s  ·  %s" % [skin_icons.get(skin_id, "⚪"), int(peer_id), skin_names.get(skin_id, "Runner"), state])
	return "\n".join(lines)

@rpc("authority", "call_remote", "reliable")
func client_lobby_state(ready_ids: PackedInt32Array, total_players: int, roster_text: String) -> void:
	var ready_count := ready_ids.size()
	var summary := "Lobby · %d/4 players · %d ready" % [total_players, ready_count]
	var can_start := ready_count == total_players
	lobby_all_ready = can_start
	current_lobby_roster = roster_text
	lobby_state_changed.emit(summary, can_start, roster_text)
	if restore_ready_on_connect and local_ready:
		restore_ready_on_connect = false
		rpc_id(1, "server_set_ready", true)

@rpc("any_peer", "call_remote", "unreliable")
func server_receive_state(position: Vector3, yaw: float, velocity: Vector3, lane: int, animation_mode: String, active_powerup: String, powerup_seconds: float) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1 or not multiplayer.get_peers().has(sender_id) or not position.is_finite() or not velocity.is_finite() or not is_finite(yaw):
		return
	if not ["run", "jump", "slide"].has(animation_mode) or not ["", "magnet", "shield", "boost"].has(active_powerup):
		return
	var safe_position := position
	safe_position.x = clampf(safe_position.x, -3.2, 3.2)
	safe_position.y = clampf(safe_position.y, 0.0, 5.0)
	var now := Time.get_ticks_msec()
	if last_positions.has(sender_id):
		var elapsed := maxf(0.001, float(now - int(last_state_ticks[sender_id])) / 1000.0)
		var previous: Vector3 = last_positions[sender_id]
		if previous.distance_to(safe_position) > 34.0 * elapsed + 3.0:
			return
	last_positions[sender_id] = safe_position
	last_state_ticks[sender_id] = now
	var safe_velocity := velocity.limit_length(35.0)
	var safe_lane := clampi(lane, 0, 2)
	var safe_powerup_time := clampf(powerup_seconds, 0.0, 12.0)
	client_update_remote(sender_id, safe_position, yaw, safe_velocity, safe_lane, animation_mode, active_powerup, safe_powerup_time)
	rpc("client_update_remote", sender_id, safe_position, yaw, safe_velocity, safe_lane, animation_mode, active_powerup, safe_powerup_time)

@rpc("any_peer", "call_remote", "reliable")
func server_request_powerup_claim(powerup_id: String, kind: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(sender_id):
		return
	_accept_powerup_claim(sender_id, powerup_id, kind)

func _accept_powerup_claim(collector_id: int, powerup_id: String, kind: String) -> void:
	if claimed_powerups.has(powerup_id) or not ["magnet", "shield", "boost"].has(kind):
		return
	var parts := powerup_id.split("-")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return
	claimed_powerups[powerup_id] = {"collector": collector_id, "kind": kind}
	rpc("client_powerup_claimed", powerup_id, collector_id, kind)
	_apply_powerup_claim(powerup_id, collector_id, kind)

func _apply_powerup_claim(powerup_id: String, collector_id: int, kind: String) -> void:
	for pickup in get_tree().get_nodes_in_group("powerups"):
		if is_instance_valid(pickup) and str(pickup.get("network_id")) == powerup_id:
			_release_world_pickup(pickup)
	shared_powerup_claimed.emit(powerup_id, collector_id, kind)

@rpc("authority", "call_remote", "reliable")
func client_powerup_claimed(powerup_id: String, collector_id: int, kind: String) -> void:
	if claimed_powerups.has(powerup_id):
		return
	claimed_powerups[powerup_id] = {"collector": collector_id, "kind": kind}
	_apply_powerup_claim(powerup_id, collector_id, kind)

@rpc("any_peer", "call_remote", "reliable")
func server_submit_result(distance: int, coins: int) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(sender_id):
		return
	_record_run_result(sender_id, clampi(distance, 0, 10000000), clampi(coins, 0, 1000000))
	rpc("client_run_result", sender_id, player_results[sender_id]["distance"], player_results[sender_id]["coins"])

@rpc("authority", "call_remote", "reliable")
func client_run_result(peer_id: int, distance: int, coins: int) -> void:
	_record_run_result(peer_id, distance, coins)

@rpc("authority", "call_remote", "reliable")
func client_resume_token(token: String) -> void:
	resume_token = token

@rpc("authority", "call_remote", "unreliable")
func client_authoritative_state(peer_id: int, position: Vector3, velocity: Vector3, lane: int, _yaw: float, animation: String, powerup: String, seconds_left: float, authoritative_distance: int, authoritative_coins: int, speed: float, sliding: bool) -> void:
	if not dedicated_server or peer_id != local_peer_id:
		return
	var local_player := get_tree().get_first_node_in_group("players")
	if not is_instance_valid(local_player):
		return
	local_player.call("apply_authoritative_state", position, velocity, lane, animation, powerup, seconds_left, speed, sliding)
	authoritative_state_received.emit(authoritative_distance, authoritative_coins)

@rpc("any_peer", "call_remote", "reliable")
func server_request_coin_claim(coin_id: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(sender_id):
		return
	_accept_coin_claim(sender_id, coin_id)

func _accept_coin_claim(collector_id: int, coin_id: String) -> void:
	if claimed_coins.has(coin_id):
		return
	var coin_parts := coin_id.split("-")
	if coin_parts.size() != 2 or not coin_parts[0].is_valid_int() or not coin_parts[1].is_valid_int():
		return
	claimed_coins[coin_id] = collector_id
	rpc("client_coin_claimed", coin_id, collector_id)
	_apply_coin_claim(coin_id, collector_id)

func _release_world_pickup(pickup: Node) -> void:
	var segment := pickup.get_parent()
	var generator := segment.get_parent() if is_instance_valid(segment) else null
	if is_instance_valid(generator) and generator.has_method("release_gameplay_object"):
		generator.call("defer_pickup_release", pickup)
	else:
		pickup.queue_free()

func _apply_coin_claim(coin_id: String, collector_id: int) -> void:
	for coin in get_tree().get_nodes_in_group("coins"):
		if is_instance_valid(coin) and str(coin.get("network_id")) == coin_id:
			_release_world_pickup(coin)
	shared_coin_claimed.emit(coin_id, collector_id)

@rpc("authority", "call_remote", "reliable")
func client_coin_claimed(coin_id: String, collector_id: int) -> void:
	if claimed_coins.has(coin_id):
		return
	claimed_coins[coin_id] = collector_id
	_apply_coin_claim(coin_id, collector_id)

@rpc("any_peer", "call_remote", "reliable")
func server_report_crash() -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if multiplayer.get_peers().has(sender_id):
		_broadcast_player_crashed(sender_id)

func _broadcast_player_crashed(peer_id: int) -> void:
	if crashed_peers.has(peer_id):
		return
	crashed_peers[peer_id] = true
	rpc("client_player_crashed", peer_id)
	_apply_player_crashed(peer_id)

func _apply_player_crashed(peer_id: int) -> void:
	if peer_id == local_peer_id:
		var local_player := get_tree().get_first_node_in_group("players")
		if is_instance_valid(local_player):
			local_player.set("alive", false)
		local_runner_crashed.emit()
		return
	var runner: Node3D = remote_runners.get(peer_id)
	if not is_instance_valid(runner):
		return
	runner.set_meta("alive", false)
	var visual := runner.get_child(0) as Node3D
	if is_instance_valid(visual):
		visual.visible = false
	var tag := runner.get_node_or_null("NameTag") as Label3D
	if is_instance_valid(tag):
		tag.text = "RUNNER %d · OUT" % peer_id

@rpc("authority", "call_remote", "reliable")
func client_player_crashed(peer_id: int) -> void:
	_apply_player_crashed(peer_id)

@rpc("authority", "call_remote", "reliable")
func client_spawn_remote(peer_id: int, skin_id: String) -> void:
	if peer_id == multiplayer.get_unique_id():
		return
	if remote_runners.has(peer_id):
		var current: Node3D = remote_runners[peer_id]
		if str(current.get_meta("skin_id", "runner")) == skin_id:
			return
		current.queue_free()
		remote_runners.erase(peer_id)
	var runner := Node3D.new()
	runner.name = "RemoteRunner_%d" % peer_id
	var visual := RunnerVisual.new()
	runner.add_child(visual)
	var skin_colors := {
		"runner": [Color(0.06, 0.55, 0.82), Color(1.0, 0.72, 0.12)],
		"neon": [Color(0.55, 0.18, 0.92), Color(0.12, 0.95, 1.0)],
		"sunset": [Color(0.92, 0.28, 0.12), Color(1.0, 0.78, 0.18)],
		"forest": [Color(0.10, 0.48, 0.28), Color(0.72, 1.0, 0.36)]
	}
	var colors: Array = skin_colors.get(skin_id, skin_colors["runner"])
	visual.apply_skin(colors[0], colors[1])
	visual.apply_character_style(skin_id)
	visual.set_mode("run")
	var name_tag := Label3D.new()
	name_tag.name = "NameTag"
	name_tag.text = "RUNNER %d" % peer_id
	name_tag.position = Vector3(0, 2.15, 0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.font_size = 32
	name_tag.pixel_size = 0.006
	runner.add_child(name_tag)
	remote_root.add_child(runner)
	remote_runners[peer_id] = runner
	runner.set_meta("skin_id", skin_id)
	runner.set_meta("target_position", Vector3.ZERO)
	runner.set_meta("target_yaw", 0.0)
	runner.set_meta("target_velocity", Vector3.ZERO)
	runner.set_meta("target_lane", 1)
	runner.set_meta("animation_mode", "run")
	runner.set_meta("target_powerup", "")
	runner.set_meta("target_powerup_seconds", 0.0)
	runner.set_meta("alive", true)

@rpc("authority", "call_remote", "unreliable")
func client_update_remote(peer_id: int, position: Vector3, yaw: float, velocity: Vector3, lane: int, animation_mode: String, active_powerup: String, powerup_seconds: float) -> void:
	var runner: Node3D = remote_runners.get(peer_id)
	if not is_instance_valid(runner):
		return
	runner.set_meta("target_position", position)
	runner.set_meta("target_yaw", yaw)
	runner.set_meta("target_velocity", velocity)
	runner.set_meta("target_lane", lane)
	runner.set_meta("animation_mode", animation_mode)
	runner.set_meta("target_powerup", active_powerup)
	runner.set_meta("target_powerup_seconds", powerup_seconds)

@rpc("authority", "call_remote", "reliable")
func client_remove_remote(peer_id: int) -> void:
	_remove_remote_runner(peer_id)

func _remove_remote_runner(peer_id: int) -> void:
	var runner: Node3D = remote_runners.get(peer_id)
	if is_instance_valid(runner):
		runner.queue_free()
	remote_runners.erase(peer_id)

@rpc("authority", "call_remote", "reliable")
func client_start_run(world_seed: int, elapsed_seconds: float) -> void:
	var resuming := run_in_progress and current_world_seed == world_seed
	run_in_progress = true
	current_world_seed = world_seed
	_reset_world_clock(elapsed_seconds)
	_set_local_runner_authority(dedicated_server)
	if not resuming:
		claimed_coins.clear()
		claimed_powerups.clear()
		player_results.clear()
		crashed_peers.clear()
	run_started.emit(world_seed)

@rpc("authority", "call_remote", "reliable")
func client_end_run(host_distance: int) -> void:
	run_in_progress = false
	_set_local_runner_authority(false)
	run_ended.emit(host_distance)

@rpc("authority", "call_remote", "reliable")
func client_join_rejected(message: String) -> void:
	disconnect_room()
	connection_failed.emit(message)

