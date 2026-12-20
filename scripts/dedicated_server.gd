extends Node
## Headless ENet match server. Node path intentionally matches /root/Main/NetworkManager on clients.

const DEFAULT_PORT := 27015
const MAX_CLIENTS := 4
const ALLOWED_SKINS := ["runner", "neon", "sunset", "forest"]
const MAX_HORIZONTAL_SPEED := 34.0

var peer: ENetMultiplayerPeer
var room_code := ""
var player_skins: Dictionary = {}
var ready_states: Dictionary = {}
var player_states: Dictionary = {}
var claimed_coins: Dictionary = {}
var claimed_powerups: Dictionary = {}
var crashed_players: Dictionary = {}
var player_results: Dictionary = {}
var last_positions: Dictionary = {}
var last_state_ticks: Dictionary = {}
var run_active := false
var world_seed := 0
var directory_request: HTTPRequest
var directory_url := ""
var directory_token := ""
var public_host := ""
var server_key := ""
var heartbeat_timer := 0.0

func _ready() -> void:
	var port := _read_port()
	peer = ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MAX_CLIENTS)
	if error != OK:
		push_error("Dedicated server failed to bind UDP port %d (error %d)." % [port, error])
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	room_code = ""
	print("SUBWAY_RUNNERS_SERVER_READY port=%d max_clients=%d" % [port, MAX_CLIENTS])
	directory_url = OS.get_environment("ONLINE_DIRECTORY_URL").trim_suffix("/")
	public_host = OS.get_environment("PUBLIC_HOST").strip_edges()
	server_key = OS.get_environment("SERVER_KEY")
	if not directory_url.is_empty() and not public_host.is_empty() and not server_key.is_empty():
		directory_request = HTTPRequest.new()
		directory_request.timeout = 8.0
		add_child(directory_request)
		directory_request.request_completed.connect(_on_directory_request_completed)
		_register_with_directory(port)
	set_process(true)

func _process(delta: float) -> void:
	if directory_token.is_empty() or not is_instance_valid(directory_request):
		return
	heartbeat_timer -= delta
	if heartbeat_timer <= 0.0 and not directory_request.is_busy():
		_send_directory_heartbeat()

func _register_with_directory(port: int) -> void:
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + server_key])
	var body := JSON.stringify({"host": public_host, "port": port, "maxPlayers": MAX_CLIENTS})
	var error := directory_request.request(directory_url + "/v1/rooms", headers, HTTPClient.METHOD_POST, body)
	if error != OK:
		push_warning("Could not register room directory entry (error %d)." % error)

func _send_directory_heartbeat() -> void:
	heartbeat_timer = 15.0
	var headers := PackedStringArray(["Content-Type: application/json"])
	var body := JSON.stringify({"token": directory_token})
	var error := directory_request.request(directory_url + "/v1/rooms/" + room_code + "/heartbeat", headers, HTTPClient.METHOD_POST, body)
	if error != OK:
		push_warning("Room directory heartbeat failed to start (error %d)." % error)

func _on_directory_request_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if response_code == 201 and parsed is Dictionary:
		room_code = str(parsed.get("code", room_code))
		directory_token = str(parsed.get("token", ""))
		heartbeat_timer = 15.0
		print("ONLINE_ROOM_CODE=" + room_code)
	elif response_code != 200:
		push_warning("Room directory returned HTTP %d." % response_code)

func _read_port() -> int:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--port="):
			return clampi(int(argument.trim_prefix("--port=")), 1024, 65535)
	return DEFAULT_PORT

func _make_room_code() -> String:
	var alphabet := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var code := ""
	for index in 6:
		code += alphabet[randi_range(0, alphabet.length() - 1)]
	return code

func _on_peer_connected(peer_id: int) -> void:
	ready_states[peer_id] = false
	_publish_lobby()

func _on_peer_disconnected(peer_id: int) -> void:
	player_skins.erase(peer_id)
	ready_states.erase(peer_id)
	player_states.erase(peer_id)
	last_positions.erase(peer_id)
	last_state_ticks.erase(peer_id)
	crashed_players.erase(peer_id)
	player_results.erase(peer_id)
	rpc("client_remove_remote", peer_id)
	_publish_lobby()
	if run_active and crashed_players.size() >= player_skins.size() and player_results.size() >= player_skins.size():
		_finish_run()

@rpc("any_peer", "call_remote", "reliable")
func server_register_player(skin_id: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(sender) or player_skins.has(sender):
		return
	if run_active:
		rpc_id(sender, "client_join_rejected", "This match is already in progress.")
		return
	var safe_skin := skin_id if ALLOWED_SKINS.has(skin_id) else "runner"
	player_skins[sender] = safe_skin
	ready_states[sender] = false
	for existing_id in player_skins.keys():
		if int(existing_id) == sender:
			continue
		rpc_id(sender, "client_spawn_remote", int(existing_id), str(player_skins[existing_id]))
	rpc("client_spawn_remote", sender, safe_skin)
	_publish_lobby()

@rpc("any_peer", "call_remote", "reliable")
func server_set_ready(value: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not ready_states.has(sender) or run_active:
		return
	ready_states[sender] = value
	_publish_lobby()
	if not ready_states.is_empty() and _all_ready():
		_start_run()

func _all_ready() -> bool:
	if ready_states.is_empty():
		return false
	for value in ready_states.values():
		if not bool(value):
			return false
	return true

func _publish_lobby() -> void:
	var ids: Array = ready_states.keys()
	ids.sort()
	var ready_ids := PackedInt32Array()
	var lines := PackedStringArray()
	for peer_id in ids:
		if bool(ready_states[peer_id]):
			ready_ids.append(int(peer_id))
		var skin := str(player_skins.get(peer_id, "runner"))
		var state := "READY" if bool(ready_states[peer_id]) else "NOT READY"
		lines.append("PLAYER %d · %s · %s" % [int(peer_id), skin.to_upper(), state])
	var summary := "Lobby · %d/4 players · %d ready" % [ids.size(), ready_ids.size()]
	rpc("client_lobby_state", ready_ids, ids.size(), "\n".join(lines))

func _start_run() -> void:
	run_active = true
	world_seed = randi_range(1, 2147483647)
	claimed_coins.clear()
	claimed_powerups.clear()
	crashed_players.clear()
	player_results.clear()
	rpc("client_start_run", world_seed)
	print("RUN_STARTED seed=%d players=%d" % [world_seed, player_skins.size()])

func _finish_run() -> void:
	if not run_active:
		return
	run_active = false
	var max_distance := 0
	for result in player_results.values():
		max_distance = maxi(max_distance, int(result.get("distance", 0)))
	rpc("client_end_run", max_distance)
	print("RUN_FINISHED players=%d max_distance=%d" % [player_results.size(), max_distance])

@rpc("any_peer", "call_remote", "unreliable")
func server_receive_state(position: Vector3, yaw: float, velocity: Vector3, lane: int, animation_mode: String, active_powerup: String, powerup_seconds: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not run_active or not player_skins.has(sender) or not position.is_finite() or not velocity.is_finite() or not is_finite(yaw):
		return
	if not ["run", "jump", "slide"].has(animation_mode) or not ["", "magnet", "shield", "boost"].has(active_powerup):
		return
	var safe_position := position
	safe_position.x = clampf(safe_position.x, -3.2, 3.2)
	safe_position.y = clampf(safe_position.y, 0.0, 5.0)
	var now := Time.get_ticks_msec()
	if last_positions.has(sender):
		var elapsed := maxf(0.001, float(now - int(last_state_ticks[sender])) / 1000.0)
		var previous: Vector3 = last_positions[sender]
		if previous.distance_to(safe_position) > MAX_HORIZONTAL_SPEED * elapsed + 3.0:
			return
	last_positions[sender] = safe_position
	last_state_ticks[sender] = now
	var safe_velocity := velocity.limit_length(35.0)
	var safe_lane := clampi(lane, 0, 2)
	var safe_powerup_time := clampf(powerup_seconds, 0.0, 12.0)
	player_states[sender] = {
		"position": safe_position,
		"yaw": yaw,
		"velocity": safe_velocity,
		"lane": safe_lane,
		"animation": animation_mode,
		"powerup": active_powerup,
		"powerup_seconds": safe_powerup_time
	}
	rpc("client_update_remote", sender, safe_position, yaw, safe_velocity, safe_lane, animation_mode, active_powerup, safe_powerup_time)

@rpc("any_peer", "call_remote", "reliable")
func server_request_coin_claim(coin_id: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not run_active or not player_skins.has(sender) or not _valid_world_item_id(coin_id) or claimed_coins.has(coin_id):
		return
	claimed_coins[coin_id] = sender
	rpc("client_coin_claimed", coin_id, sender)

@rpc("any_peer", "call_remote", "reliable")
func server_request_powerup_claim(powerup_id: String, kind: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not run_active or not player_skins.has(sender) or not _valid_world_item_id(powerup_id) or claimed_powerups.has(powerup_id):
		return
	if not ["magnet", "shield", "boost"].has(kind):
		return
	claimed_powerups[powerup_id] = {"collector": sender, "kind": kind}
	rpc("client_powerup_claimed", powerup_id, sender, kind)

func _valid_world_item_id(item_id: String) -> bool:
	var parts := item_id.split("-")
	return parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int()

@rpc("any_peer", "call_remote", "reliable")
func server_report_crash() -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not run_active or not player_skins.has(sender) or crashed_players.has(sender):
		return
	crashed_players[sender] = true
	rpc("client_player_crashed", sender)

@rpc("any_peer", "call_remote", "reliable")
func server_submit_result(distance: int, coins: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not run_active or not player_skins.has(sender):
		return
	player_results[sender] = {
		"distance": clampi(distance, 0, 10000000),
		"coins": clampi(coins, 0, 1000000)
	}
	rpc("client_run_result", sender, player_results[sender]["distance"], player_results[sender]["coins"])
	if crashed_players.size() >= player_skins.size() and player_results.size() >= player_skins.size():
		_finish_run()

@rpc("authority", "call_remote", "reliable")
func client_lobby_state(_ready_ids: PackedInt32Array, _total_players: int, _roster_text: String) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_spawn_remote(_peer_id: int, _skin_id: String) -> void:
	pass

@rpc("authority", "call_remote", "unreliable")
func client_update_remote(_peer_id: int, _position: Vector3, _yaw: float, _velocity: Vector3, _lane: int, _animation_mode: String, _active_powerup: String, _powerup_seconds: float) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_remove_remote(_peer_id: int) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_start_run(_world_seed: int) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_end_run(_host_distance: int) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_coin_claimed(_coin_id: String, _collector_id: int) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_powerup_claimed(_powerup_id: String, _collector_id: int, _kind: String) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_player_crashed(_peer_id: int) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_run_result(_peer_id: int, _distance: int, _coins: int) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_join_rejected(_message: String) -> void:
	pass
