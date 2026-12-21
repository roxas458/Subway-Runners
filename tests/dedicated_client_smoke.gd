extends SceneTree

const NetworkManager = preload("res://scripts/network_manager.gd")
const PlayerController = preload("res://scripts/player_controller.gd")

var manager: Node
var got_authoritative_state := false
var client_id := "?"
var slow_network := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var port := 27123
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--port="):
			port = clampi(int(argument.trim_prefix("--port=")), 1024, 65535)
		if argument.begins_with("--client-id="):
			client_id = argument.trim_prefix("--client-id=")
		if argument == "--slow-network":
			slow_network = true
	var main := Node3D.new()
	main.name = "Main"
	root.add_child(main)
	manager = NetworkManager.new()
	main.add_child(manager)
	var runner := PlayerController.new()
	runner.network_authoritative = true
	main.add_child(runner)
	manager.set_local_skin("runner")
	manager.set("last_host_address", "127.0.0.1")
	manager.authoritative_state_received.connect(_on_authoritative_state)
	manager.connection_failed.connect(_on_connection_failed)
	var error: Error = manager.call("_connect_to_address", "127.0.0.1", port, true)
	if error != OK:
		_fail("Could not start ENet client: %d" % error)
		return
	await create_timer(2.0 if slow_network else 0.7).timeout
	if not manager.room_active:
		_fail("Client did not connect to the dedicated server.")
		return
	manager.set_local_ready(true)
	await create_timer(4.0 if slow_network else 2.5).timeout
	if not got_authoritative_state:
		_fail("No authoritative state snapshot received.")
		return
	if int(manager.world_clock_samples) < 1 or manager.get_world_elapsed() <= 0.0:
		_fail("No authoritative world-clock sample received.")
		return
	print("CLIENT_WORLD_CLOCK_OK id=%s seed=%d samples=%d" % [client_id, manager.current_world_seed, manager.world_clock_samples])
	print("CLIENT_AUTH_STATE_OK id=%s peer=%d" % [client_id, manager.local_peer_id])
	if client_id == "1":
		var clock_before: float = manager.get_world_elapsed()
		var token_before := str(manager.get("resume_token"))
		if token_before.is_empty():
			_fail("Server did not issue a resume token.")
			return
		manager.call("_schedule_reconnect", "CI reconnect test")
		await create_timer(6.0 if slow_network else 4.0).timeout
		if not manager.room_active or str(manager.get("resume_token")) != token_before:
			_fail("Dedicated match session did not resume with its original token.")
			return
		if manager.get_world_elapsed() < clock_before:
			_fail("Resumed world clock restarted instead of continuing.")
			return
		print("CLIENT_RESUME_OK id=%s peer=%d" % [client_id, manager.local_peer_id])
	manager.disconnect_room()
	quit(0)

func _on_authoritative_state(_distance: int, _coins: int) -> void:
	got_authoritative_state = true

func _on_connection_failed(message: String) -> void:
	push_warning("Client %s connection message: %s" % [client_id, message])

func _fail(message: String) -> void:
	push_error("CLIENT_SMOKE_FAILED id=%s: %s" % [client_id, message])
	if is_instance_valid(manager):
		manager.disconnect_room()
	quit(1)

