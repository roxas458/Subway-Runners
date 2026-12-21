extends Node3D
## Authoritative headless ENet server. Simulates runner movement and collisions on the server.

const TrackGenerator = preload("res://scripts/track_generator.gd")
const DEFAULT_PORT := 27015
const MAX_CLIENTS := 4
const RECONNECT_GRACE_MS := 30000
const SNAPSHOT_INTERVAL := 0.05
const LANE_WIDTH := 2.4
const GRAVITY := 24.0
const JUMP_VELOCITY := 9.0
const LANE_SMOOTHING := 13.0
const JUMP_BUFFER_DURATION := 0.12
const SLIDE_BUFFER_DURATION := 0.12
const SLIDE_DURATION := 0.85
const COLLISION_GRACE_DURATION := 0.18

var peer: ENetMultiplayerPeer
var track: Node3D
var directory_request: HTTPRequest
var directory_url := ""
var directory_token := ""
var public_host := ""
var server_key := ""
var room_code := ""
var heartbeat_timer := 0.0
var directory_register_timer := 0.0
var directory_port := DEFAULT_PORT
var snapshot_timer := 0.0
var world_seed := 0
var world_elapsed := 0.0
var world_clock_timer := 0.0
var run_active := false

var player_skins: Dictionary = {}
var ready_states: Dictionary = {}
var player_tokens: Dictionary = {}
var token_to_peer: Dictionary = {}
var disconnected_at: Dictionary = {}
var simulated_runners: Dictionary = {}
var simulation_data: Dictionary = {}
var simulation_inputs: Dictionary = {}
var claimed_coins: Dictionary = {}
var claimed_powerups: Dictionary = {}
var crashed_players: Dictionary = {}
var player_results: Dictionary = {}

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
	directory_url = OS.get_environment("ONLINE_DIRECTORY_URL").trim_suffix("/")
	public_host = OS.get_environment("PUBLIC_HOST").strip_edges()
	server_key = OS.get_environment("SERVER_KEY")
	if not directory_url.is_empty() and not public_host.is_empty() and not server_key.is_empty():
		directory_port = port
		directory_request = HTTPRequest.new()
		directory_request.timeout = 8.0
		add_child(directory_request)
		directory_request.request_completed.connect(_on_directory_request_completed)
		_register_with_directory(port)
	print("SUBWAY_RUNNERS_AUTHORITATIVE_SERVER_READY port=%d max_clients=%d" % [port, MAX_CLIENTS])

func _read_port() -> int:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--port="):
			return clampi(int(argument.trim_prefix("--port=")), 1024, 65535)
	return DEFAULT_PORT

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
		room_code = str(parsed.get("code", ""))
		directory_token = str(parsed.get("token", ""))
		heartbeat_timer = 15.0
		print("ONLINE_ROOM_CODE=" + room_code)
	elif response_code != 200:
		directory_register_timer = 10.0
		push_warning("Room directory returned HTTP %d; registration will retry." % response_code)

func _on_peer_connected(_peer_id: int) -> void:
	pass

func _on_peer_disconnected(peer_id: int) -> void:
	if player_skins.has(peer_id):
		disconnected_at[peer_id] = Time.get_ticks_msec()
		print("PLAYER_DISCONNECTED peer=%d reconnect_grace_seconds=30" % peer_id)
		_publish_lobby()

func _physics_process(delta: float) -> void:
	if is_instance_valid(directory_request):
		if directory_token.is_empty():
			directory_register_timer -= delta
			if directory_register_timer <= 0.0 and not directory_request.is_busy():
				_register_with_directory(directory_port)
		else:
			heartbeat_timer -= delta
			if heartbeat_timer <= 0.0 and not directory_request.is_busy():
				_send_directory_heartbeat()
	_expire_disconnected_players()
	if not run_active:
		return
	world_elapsed += delta
	_simulate_runners(delta)
	world_clock_timer += delta
	if world_clock_timer >= 0.5 and run_active:
		world_clock_timer = 0.0
		rpc("client_world_clock", world_seed, world_elapsed)
	snapshot_timer += delta
	if snapshot_timer >= SNAPSHOT_INTERVAL:
		snapshot_timer = 0.0
		_broadcast_authoritative_states()

func _expire_disconnected_players() -> void:
	var now := Time.get_ticks_msec()
	for peer_id in disconnected_at.keys():
		if now - int(disconnected_at[peer_id]) < RECONNECT_GRACE_MS:
			continue
		if run_active and not crashed_players.has(peer_id):
			_mark_runner_crashed(peer_id)
		_remove_player_state(peer_id)
		_publish_lobby()

func _remove_player_state(peer_id: int) -> void:
	var token := str(player_tokens.get(peer_id, ""))
	if not token.is_empty():
		token_to_peer.erase(token)
	player_tokens.erase(peer_id)
	player_skins.erase(peer_id)
	ready_states.erase(peer_id)
	disconnected_at.erase(peer_id)
	simulation_inputs.erase(peer_id)
	simulation_data.erase(peer_id)
	var runner: CharacterBody3D = simulated_runners.get(peer_id)
	if is_instance_valid(runner):
		runner.queue_free()
	simulated_runners.erase(peer_id)

@rpc("any_peer", "call_remote", "reliable")
func server_register_player(skin_id: String, resume_token: String = "") -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(sender):
		return
	if not resume_token.is_empty() and token_to_peer.has(resume_token):
		var old_peer := int(token_to_peer[resume_token])
		if disconnected_at.has(old_peer) and Time.get_ticks_msec() - int(disconnected_at[old_peer]) <= RECONNECT_GRACE_MS:
			_rebind_reconnected_player(old_peer, sender, resume_token)
			return
	if run_active:
		rpc_id(sender, "client_join_rejected", "This match is already in progress. Reconnect using the original game session.")
		return
	if player_skins.has(sender) or player_skins.size() >= MAX_CLIENTS:
		rpc_id(sender, "client_join_rejected", "This room is full.")
		return
	var allowed_skins := ["runner", "neon", "sunset", "forest"]
	var safe_skin := skin_id if allowed_skins.has(skin_id) else "runner"
	var token := Crypto.new().generate_random_bytes(32).hex_encode()
	player_skins[sender] = safe_skin
	ready_states[sender] = false
	player_tokens[sender] = token
	token_to_peer[token] = sender
	rpc_id(sender, "client_resume_token", token)
	for existing_id in player_skins.keys():
		if int(existing_id) != sender and not disconnected_at.has(existing_id):
			rpc_id(sender, "client_spawn_remote", int(existing_id), str(player_skins[existing_id]))
	rpc("client_spawn_remote", sender, safe_skin)
	_publish_lobby()

func _rebind_reconnected_player(old_peer: int, new_peer: int, token: String) -> void:
	var skin := str(player_skins.get(old_peer, "runner"))
	player_skins[new_peer] = skin
	ready_states[new_peer] = bool(ready_states.get(old_peer, false))
	player_tokens[new_peer] = token
	token_to_peer[token] = new_peer
	if simulation_data.has(old_peer):
		simulation_data[new_peer] = simulation_data[old_peer]
		simulation_data.erase(old_peer)
	if simulation_inputs.has(old_peer):
		simulation_inputs[new_peer] = simulation_inputs[old_peer]
		simulation_inputs.erase(old_peer)
	if simulated_runners.has(old_peer):
		simulated_runners[new_peer] = simulated_runners[old_peer]
		simulated_runners.erase(old_peer)
		var runner: CharacterBody3D = simulated_runners[new_peer]
		if is_instance_valid(runner):
			runner.name = "ServerRunner_%d" % new_peer
	if crashed_players.has(old_peer):
		crashed_players[new_peer] = true
		crashed_players.erase(old_peer)
	if player_results.has(old_peer):
		player_results[new_peer] = player_results[old_peer]
		player_results.erase(old_peer)
	player_skins.erase(old_peer)
	ready_states.erase(old_peer)
	player_tokens.erase(old_peer)
	disconnected_at.erase(old_peer)
	rpc("client_remove_remote", old_peer)
	for existing_id in player_skins.keys():
		if int(existing_id) != new_peer and not disconnected_at.has(existing_id):
			rpc_id(new_peer, "client_spawn_remote", int(existing_id), str(player_skins[existing_id]))
	rpc("client_spawn_remote", new_peer, skin)
	rpc_id(new_peer, "client_resume_token", token)
	if run_active:
		rpc_id(new_peer, "client_start_run", world_seed, world_elapsed)
		for coin_id in claimed_coins:
			rpc_id(new_peer, "client_coin_claimed", str(coin_id), int(claimed_coins[coin_id]))
		for powerup_id in claimed_powerups:
			var claim: Dictionary = claimed_powerups[powerup_id]
			rpc_id(new_peer, "client_powerup_claimed", str(powerup_id), int(claim["collector"]), str(claim["kind"]))
		if crashed_players.has(new_peer):
			rpc_id(new_peer, "client_player_crashed", new_peer)
		else:
			_send_authoritative_state(new_peer)
	elif not player_results.is_empty():
		rpc_id(new_peer, "client_end_run", int(simulation_data.get(new_peer, {}).get("distance", 0.0)))
	_publish_lobby()
	print("PLAYER_RECONNECTED old_peer=%d new_peer=%d" % [old_peer, new_peer])

@rpc("any_peer", "call_remote", "reliable")
func server_set_ready(value: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not ready_states.has(sender) or run_active:
		return
	ready_states[sender] = value
	_publish_lobby()
	if _all_ready():
		_start_run()

func _all_ready() -> bool:
	if ready_states.is_empty():
		return false
	for peer_id in ready_states.keys():
		if disconnected_at.has(peer_id) or not bool(ready_states[peer_id]):
			return false
	return true

func _publish_lobby() -> void:
	var ids: Array = player_skins.keys()
	ids.sort()
	var ready_ids := PackedInt32Array()
	var lines := PackedStringArray()
	for peer_id in ids:
		var offline := disconnected_at.has(peer_id)
		if bool(ready_states.get(peer_id, false)) and not offline:
			ready_ids.append(int(peer_id))
		var state := "RECONNECTING" if offline else ("READY" if bool(ready_states.get(peer_id, false)) else "NOT READY")
		lines.append("PLAYER %d · %s · %s" % [int(peer_id), str(player_skins[peer_id]).to_upper(), state])
	var summary := "Lobby · %d/4 players · %d ready" % [ids.size(), ready_ids.size()]
	rpc("client_lobby_state", ready_ids, ids.size(), "\n".join(lines))

func _start_run() -> void:
	if run_active or player_skins.is_empty():
		return
	run_active = true
	world_seed = randi_range(1, 2147483647)
	world_elapsed = 0.0
	world_clock_timer = 0.0
	snapshot_timer = 0.0
	if is_instance_valid(track):
		remove_child(track)
		track.queue_free()
	for runner in simulated_runners.values():
		if is_instance_valid(runner):
			remove_child(runner)
			runner.queue_free()
	simulated_runners.clear()
	simulation_data.clear()
	simulation_inputs.clear()
	claimed_coins.clear()
	claimed_powerups.clear()
	crashed_players.clear()
	player_results.clear()
	track = TrackGenerator.new()
	track.world_seed = world_seed
	track.scenery_enabled = false
	track.claimed_coin_ids = claimed_coins
	track.claimed_powerup_ids = claimed_powerups
	add_child(track)
	for peer_id in player_skins.keys():
		_spawn_simulated_runner(int(peer_id))
	rpc("client_start_run", world_seed, world_elapsed)
	print("AUTHORITATIVE_RUN_STARTED seed=%d players=%d" % [world_seed, player_skins.size()])

func _spawn_simulated_runner(peer_id: int) -> void:
	var runner := CharacterBody3D.new()
	runner.name = "ServerRunner_%d" % peer_id
	runner.collision_layer = 0
	runner.collision_mask = 1
	runner.floor_snap_length = 0.25
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.65
	collision.shape = capsule
	collision.position.y = 0.83
	runner.add_child(collision)
	runner.position = Vector3(0, 0.05, -2)
	add_child(runner)
	simulated_runners[peer_id] = runner
	simulation_data[peer_id] = {
		"lane": 1, "distance": 0.0, "coins": 0, "speed": 13.0,
		"sliding": false, "slide_time": 0.0, "shield_time": 0.0,
		"shield_charges": 0, "magnet_time": 0.0, "boost_time": 0.0,
		"grace_time": 0.0, "jump_buffer_time": 0.0, "slide_buffer_time": 0.0, "animation": "run"
	}
	simulation_inputs[peer_id] = {"lane": 1, "jump": false, "slide": false}

func _simulate_runners(delta: float) -> void:
	var player_positions: Array = []
	for peer_id in simulated_runners.keys():
		var runner: CharacterBody3D = simulated_runners[peer_id]
		if is_instance_valid(runner) and not crashed_players.has(peer_id):
			player_positions.append(runner.global_position.z)
	if is_instance_valid(track):
		track.update_for_players(player_positions)
	for peer_id in simulated_runners.keys():
		if disconnected_at.has(peer_id) or crashed_players.has(peer_id):
			continue
		var runner: CharacterBody3D = simulated_runners[peer_id]
		if is_instance_valid(runner):
			_simulate_one_runner(int(peer_id), runner, delta)

func _simulate_one_runner(peer_id: int, runner: CharacterBody3D, delta: float) -> void:
	var state: Dictionary = simulation_data[peer_id]
	var controls: Dictionary = simulation_inputs.get(peer_id, {})
	var lane := clampi(int(controls.get("lane", state["lane"])), 0, 2)
	state["lane"] = lane
	var sliding := bool(state["sliding"])
	var slide_time := float(state["slide_time"])
	state["jump_buffer_time"] = JUMP_BUFFER_DURATION if bool(controls.get("jump", false)) else maxf(0.0, float(state["jump_buffer_time"]) - delta)
	state["slide_buffer_time"] = SLIDE_BUFFER_DURATION if bool(controls.get("slide", false)) else maxf(0.0, float(state["slide_buffer_time"]) - delta)
	if float(state["jump_buffer_time"]) > 0.0 and runner.is_on_floor() and not sliding:
		runner.velocity.y = JUMP_VELOCITY
		state["jump_buffer_time"] = 0.0
		state["animation"] = "jump"
	if float(state["slide_buffer_time"]) > 0.0 and runner.is_on_floor() and not sliding:
		sliding = true
		slide_time = SLIDE_DURATION
		state["slide_buffer_time"] = 0.0
		state["animation"] = "slide"
		var shape := runner.get_node("CollisionShape3D") as CollisionShape3D
		(shape.shape as CapsuleShape3D).height = 0.9
		shape.position.y = 0.45
	controls["jump"] = false
	controls["slide"] = false
	simulation_inputs[peer_id] = controls
	if sliding:
		slide_time -= delta
		if slide_time <= 0.0:
			sliding = false
			state["animation"] = "run"
			var shape := runner.get_node("CollisionShape3D") as CollisionShape3D
			(shape.shape as CapsuleShape3D).height = 1.65
			shape.position.y = 0.83
	state["sliding"] = sliding
	state["slide_time"] = maxf(0.0, slide_time)
	state["magnet_time"] = maxf(0.0, float(state["magnet_time"]) - delta)
	state["shield_time"] = maxf(0.0, float(state["shield_time"]) - delta)
	state["boost_time"] = maxf(0.0, float(state["boost_time"]) - delta)
	state["grace_time"] = maxf(0.0, float(state["grace_time"]) - delta)
	if state["shield_time"] == 0.0:
		state["shield_charges"] = 0
	var distance := float(state["distance"])
	var base_speed := 13.0 + minf(distance / 180.0, 7.0)
	var speed := base_speed * (1.45 if float(state["boost_time"]) > 0.0 else 1.0)
	state["speed"] = speed
	if not runner.is_on_floor():
		runner.velocity.y -= GRAVITY * delta
	elif runner.velocity.y < 0.0:
		runner.velocity.y = 0.0
	runner.velocity.z = -speed
	runner.global_position.x = move_toward(runner.global_position.x, float(lane - 1) * LANE_WIDTH, LANE_SMOOTHING * delta)
	runner.move_and_slide()
	state["distance"] = distance + speed * delta
	if runner.is_on_floor() and not sliding and float(state["grace_time"]) <= 0.0:
		state["animation"] = "run"
	for index in runner.get_slide_collision_count():
		var collider := runner.get_slide_collision(index).get_collider()
		if collider is Node and collider.is_in_group("hazards") and float(state["grace_time"]) <= 0.0:
			if int(state["shield_charges"]) > 0 or float(state["shield_time"]) > 0.0:
				state["shield_charges"] = 0
				state["shield_time"] = 0.0
				state["grace_time"] = COLLISION_GRACE_DURATION
			else:
				_mark_runner_crashed(peer_id)
			break
	simulation_data[peer_id] = state

func _powerup_name(state: Dictionary) -> String:
	if float(state["magnet_time"]) > 0.0:
		return "magnet"
	if float(state["shield_time"]) > 0.0:
		return "shield"
	if float(state["boost_time"]) > 0.0:
		return "boost"
	return ""

func _powerup_seconds(state: Dictionary) -> float:
	return maxf(float(state["magnet_time"]), maxf(float(state["shield_time"]), float(state["boost_time"])))

func _send_authoritative_state(peer_id: int) -> void:
	if not simulated_runners.has(peer_id) or not simulation_data.has(peer_id):
		return
	var runner: CharacterBody3D = simulated_runners[peer_id]
	if not is_instance_valid(runner):
		return
	var state: Dictionary = simulation_data[peer_id]
	rpc_id(peer_id, "client_authoritative_state", peer_id, runner.global_position, runner.velocity, int(state["lane"]), runner.global_rotation.y, str(state["animation"]), _powerup_name(state), _powerup_seconds(state), int(state["distance"]), int(state["coins"]), float(state["speed"]), bool(state["sliding"]))

func _broadcast_authoritative_states() -> void:
	for peer_id in simulated_runners.keys():
		if disconnected_at.has(peer_id) or crashed_players.has(peer_id):
			continue
		var runner: CharacterBody3D = simulated_runners[peer_id]
		if not is_instance_valid(runner):
			continue
		var state: Dictionary = simulation_data[peer_id]
		var position := runner.global_position
		var velocity := runner.velocity.limit_length(35.0)
		var lane := int(state["lane"])
		var yaw := runner.global_rotation.y
		var animation := str(state["animation"])
		var powerup := _powerup_name(state)
		var seconds := _powerup_seconds(state)
		rpc("client_update_remote", peer_id, position, yaw, velocity, lane, animation, powerup, seconds)
		rpc("client_authoritative_state", peer_id, position, velocity, lane, yaw, animation, powerup, seconds, int(state["distance"]), int(state["coins"]), float(state["speed"]), bool(state["sliding"]))

@rpc("any_peer", "call_remote", "reliable")
func server_submit_input(lane: int, jump: bool, slide: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not run_active or not player_skins.has(sender) or crashed_players.has(sender) or disconnected_at.has(sender):
		return
	var controls: Dictionary = simulation_inputs.get(sender, {})
	controls["lane"] = clampi(lane, 0, 2)
	controls["jump"] = bool(controls.get("jump", false)) or jump
	controls["slide"] = bool(controls.get("slide", false)) or slide
	simulation_inputs[sender] = controls

@rpc("any_peer", "call_remote", "reliable")
func server_request_coin_claim(coin_id: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not run_active or not simulated_runners.has(sender) or claimed_coins.has(coin_id) or not _valid_world_item_id(coin_id):
		return
	var item := _find_world_item("coins", coin_id)
	var runner: CharacterBody3D = simulated_runners[sender]
	var state: Dictionary = simulation_data[sender]
	var max_distance := 9.0 if float(state["magnet_time"]) > 0.0 else 2.5
	if not is_instance_valid(item) or runner.global_position.distance_to(item.global_position) > max_distance:
		return
	claimed_coins[coin_id] = sender
	state["coins"] = int(state["coins"]) + 1
	track.release_gameplay_object(item)
	rpc("client_coin_claimed", coin_id, sender)

@rpc("any_peer", "call_remote", "reliable")
func server_request_powerup_claim(powerup_id: String, kind: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not run_active or not simulated_runners.has(sender) or claimed_powerups.has(powerup_id) or not _valid_world_item_id(powerup_id):
		return
	if not ["magnet", "shield", "boost"].has(kind):
		return
	var item := _find_world_item("powerups", powerup_id)
	var runner: CharacterBody3D = simulated_runners[sender]
	if not is_instance_valid(item) or runner.global_position.distance_to(item.global_position) > 2.5:
		return
	claimed_powerups[powerup_id] = {"collector": sender, "kind": kind}
	var state: Dictionary = simulation_data[sender]
	match kind:
		"magnet":
			state["magnet_time"] = 9.0
		"shield":
			state["shield_time"] = 12.0
			state["shield_charges"] = 1
		"boost":
			state["boost_time"] = 5.0
	track.release_gameplay_object(item)
	rpc("client_powerup_claimed", powerup_id, sender, kind)

func _find_world_item(group_name: String, item_id: String) -> Node3D:
	for item in get_tree().get_nodes_in_group(group_name):
		if is_instance_valid(item) and str(item.get("network_id")) == item_id:
			return item as Node3D
	return null

func _valid_world_item_id(item_id: String) -> bool:
	var parts := item_id.split("-")
	return parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int()

func _mark_runner_crashed(peer_id: int) -> void:
	if crashed_players.has(peer_id):
		return
	crashed_players[peer_id] = true
	var state: Dictionary = simulation_data.get(peer_id, {})
	var result := {"distance": int(state.get("distance", 0.0)), "coins": int(state.get("coins", 0))}
	player_results[peer_id] = result
	rpc("client_player_crashed", peer_id)
	rpc("client_run_result", peer_id, result["distance"], result["coins"])
	_check_run_finished()

func _check_run_finished() -> void:
	if not run_active:
		return
	for peer_id in player_skins.keys():
		if not crashed_players.has(peer_id):
			return
	_finish_run()

func _finish_run() -> void:
	if not run_active:
		return
	run_active = false
	var max_distance := 0
	for result in player_results.values():
		max_distance = maxi(max_distance, int(result.get("distance", 0)))
	rpc("client_end_run", max_distance)
	print("AUTHORITATIVE_RUN_FINISHED players=%d max_distance=%d" % [player_results.size(), max_distance])


@rpc("any_peer", "call_remote", "unreliable")
func server_receive_state(_position: Vector3, _yaw: float, _velocity: Vector3, _lane: int, _animation_mode: String, _active_powerup: String, _powerup_seconds: float) -> void:
	pass

@rpc("any_peer", "call_remote", "reliable")
func server_report_crash() -> void:
	pass

@rpc("any_peer", "call_remote", "reliable")
func server_submit_result(_distance: int, _coins: int) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_lobby_state(_ready_ids: PackedInt32Array, _total_players: int, _roster_text: String) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_spawn_remote(_peer_id: int, _skin_id: String) -> void:
	pass

@rpc("authority", "call_remote", "unreliable")
func client_update_remote(_peer_id: int, _position: Vector3, _yaw: float, _velocity: Vector3, _lane: int, _animation_mode: String, _active_powerup: String, _powerup_seconds: float) -> void:
	pass

@rpc("authority", "call_remote", "unreliable")
func client_authoritative_state(_peer_id: int, _position: Vector3, _velocity: Vector3, _lane: int, _yaw: float, _animation: String, _powerup: String, _seconds: float, _distance: int, _coins: int, _speed: float, _sliding: bool) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_resume_token(_token: String) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_start_run(_world_seed: int, _elapsed_seconds: float) -> void:
	pass

@rpc("authority", "call_remote", "unreliable_ordered")
func client_world_clock(_seed_value: int, _seconds: float) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_end_run(_distance: int) -> void:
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
func client_remove_remote(_peer_id: int) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func client_join_rejected(_message: String) -> void:
	pass

