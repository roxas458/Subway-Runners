extends SceneTree

const TrackGenerator = preload("res://scripts/track_generator.gd")
const DifficultyCurve = preload("res://scripts/gameplay/difficulty_curve.gd")
const ObstacleCatalog = preload("res://scripts/gameplay/obstacle_catalog.gd")
const TrainCatalog = preload("res://scripts/gameplay/train_catalog.gd")
const WorldEventCatalog = preload("res://scripts/gameplay/world_event_catalog.gd")
const TrackLayoutCatalog = preload("res://scripts/gameplay/track_layout_catalog.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var profile_start := DifficultyCurve.get_profile(0.0)
	var profile_late := DifficultyCurve.get_profile(7200.0)
	if int(profile_start["obstacle_count"]) >= int(profile_late["obstacle_count"]):
		_fail("Difficulty curve did not increase obstacle density.")
		return
	if TrainCatalog.all_variants().size() != 3 or TrainCatalog.all_passing_variants().size() != 3:
		_fail("Obstacle and passing train catalogs should each expose three variants.")
		return
	for variant in range(TrainCatalog.all_passing_variants().size()):
		var train_profile := TrainCatalog.get_passing_variant(variant)
		if float(train_profile["speed_min"]) <= 0.0 or float(train_profile["speed_max"]) < float(train_profile["speed_min"]):
			_fail("Moving train speed profile is invalid.")
			return
	if ObstacleCatalog.all_ids().size() < 4:
		_fail("Obstacle catalog is missing variants.")
		return
	for obstacle_id in ObstacleCatalog.all_ids():
		if ObstacleCatalog.get_definition(obstacle_id).is_empty():
			_fail("Obstacle definition is missing: " + obstacle_id)
			return
	if TrackLayoutCatalog.all_ids().size() != 4:
		_fail("Track layout catalog should expose four layouts.")
		return
	for layout_id in TrackLayoutCatalog.all_ids():
		if TrackLayoutCatalog.get_definition(layout_id).is_empty():
			_fail("Track layout definition is missing: " + layout_id)
			return
	for event_id in ["normal", "station", "express", "maintenance"]:
		if WorldEventCatalog.get_definition(event_id).is_empty():
			_fail("World event definition is missing: " + event_id)
			return

	var clients: Array = []
	for client_id in range(4):
		var generator := TrackGenerator.new()
		generator.world_seed = 781239
		generator.name = "WorldClient_%d" % client_id
		root.add_child(generator)
		clients.append(generator)
	await process_frame
	var baseline := _signature(clients[0])
	for client_id in range(1, clients.size()):
		if _signature(clients[client_id]) != baseline:
			_fail("Four clients generated different initial world layouts.")
			return
	for step in range(1, 4):
		for generator in clients:
			generator.update_ahead(-900.0 - float(step) * 180.0)
		await process_frame
		var streamed_signature := _signature(clients[0])
		for client_id in range(1, clients.size()):
			if _signature(clients[client_id]) != streamed_signature:
				_fail("Four clients diverged after streaming new segments.")
				return
	if clients[0].segments.size() > 10:
		_fail("Segment recycling exceeded the bounded world window.")
		return
	var pool_stats: Dictionary = clients[0].get_pool_stats()
	if not pool_stats.has("coin"):
		_fail("Coin pool did not record any reusable objects.")
		return
	var coin_stats: Dictionary = pool_stats["coin"]
	if int(coin_stats["created"]) > 60 or int(coin_stats["available"]) <= 0:
		_fail("Coin pool did not reuse objects within the expected bound.")
		return
	var previous_safe_lane := -1
	for segment in clients[0].segments:
		if not segment.has_meta("segment_seed") or not segment.has_meta("world_event") or not segment.has_meta("safe_lane") or not segment.has_meta("layout_id"):
			_fail("Generated segment is missing deterministic metadata.")
			return
		var safe_lane := int(segment.get_meta("safe_lane"))
		if safe_lane < 0 or safe_lane > 2:
			_fail("Generated segment has an invalid safe lane.")
			return
		if previous_safe_lane >= 0 and absi(safe_lane - previous_safe_lane) > 1:
			_fail("Safe route changed lanes too abruptly between segments.")
			return
		previous_safe_lane = safe_lane
	print("WORLD_GENERATION_SMOKE_OK deterministic_seed=1 clients=4 streamed_segments=%d coin_pool_created=%d coin_pool_available=%d" % [clients[0].segment_index, int(coin_stats["created"]), int(coin_stats["available"])])
	quit(0)

func _signature(generator) -> Array:
	var result: Array = []
	for segment in generator.segments:
		result.append([
			int(segment.get_meta("segment_index")),
			int(segment.get_meta("segment_seed")),
			str(segment.get_meta("world_event")),
			int(segment.get_meta("difficulty_level")),
			segment.get_child_count()
		])
	return result

func _fail(message: String) -> void:
	push_error("WORLD_GENERATION_SMOKE_FAILED: " + message)
	quit(1)
