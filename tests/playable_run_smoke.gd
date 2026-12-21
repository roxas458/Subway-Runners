extends SceneTree
## Starts the actual main scene and exercises an offline run and restart.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var main := scene.instantiate()
	if not main.has_method("_start_run"):
		_fail("Main scene script failed to load.")
		main.free()
		return
	root.add_child(main)
	await process_frame
	if not is_instance_valid(main.menu_ui):
		_fail("Main menu did not initialize.")
		return
	main._apply_settings(false, false, "balanced")
	main._start_run(false, 781239)
	if not is_instance_valid(main.player) or not is_instance_valid(main.track) or not is_instance_valid(main.hud):
		_fail("Starting a run failed to create the player, world or HUD.")
		return
	await create_timer(2.2).timeout
	if not main.player.alive or main.player.global_position.z > -20.0 or main.distance < 20.0:
		_fail("The runner did not advance through the safe starting section.")
		return
	if main.coins <= 0:
		_fail("The runner did not collect any coins on the starting lane.")
		return
	var rain: CPUParticles3D = main.world_simulation.rain
	if absf(rain.global_position.z - main.player.global_position.z + 9.0) > 1.0:
		_fail("Precipitation did not follow the running camera.")
		return
	var pool: Dictionary = main.track.get_pool_stats()["coin"]
	if int(pool["available"]) <= 0:
		_fail("Collected coins were not returned to the object pool.")
		return
	main._start_run(false, 781239)
	await process_frame
	if get_nodes_in_group("players").size() != 1 or main.track.world_seed != 781239:
		_fail("Restarting leaked an old player or lost the selected world seed.")
		return
	main.queue_free()
	await process_frame
	await process_frame
	print("PLAYABLE_RUN_SMOKE_OK menu=1 movement=1 coins=1 pool=1 precipitation=1 restart=1")
	quit(0)

func _fail(message: String) -> void:
	push_error("PLAYABLE_RUN_SMOKE_FAILED: " + message)
	quit(1)
