extends SceneTree

const TrackGenerator = preload("res://scripts/track_generator.gd")
const DifficultyCurve = preload("res://scripts/gameplay/difficulty_curve.gd")
const ObstacleCatalog = preload("res://scripts/gameplay/obstacle_catalog.gd")
const TrainCatalog = preload("res://scripts/gameplay/train_catalog.gd")
const WorldEventCatalog = preload("res://scripts/gameplay/world_event_catalog.gd")
const TrackLayoutCatalog = preload("res://scripts/gameplay/track_layout_catalog.gd")
const WorldSimulation = preload("res://scripts/world_simulation.gd")
const StationEnvironment = preload("res://scripts/station_environment.gd")
const StationCatalog = preload("res://scripts/gameplay/station_catalog.gd")
const DistrictCatalog = preload("res://scripts/gameplay/district_catalog.gd")
const WorldSchedule = preload("res://scripts/gameplay/world_schedule.gd")
const PassingTrain = preload("res://scripts/passing_train.gd")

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
	for event_id in ["normal", "station", "express", "maintenance", "junction", "signal_failure"]:
		if WorldEventCatalog.get_definition(event_id).is_empty():
			_fail("World event definition is missing: " + event_id)
			return

	var station_variants: Array = []
	for variant in range(StationCatalog.STATIONS.size()):
		var station := StationEnvironment.new()
		station.configure(12345 + variant, variant)
		station_variants.append(station.station_variant)
		station.free()
	if station_variants != [0, 1, 2, 3, 4, 5]:
		_fail("Station environment does not expose six distinct variants.")
		return

	var simulation_a := WorldSimulation.new()
	var simulation_b := WorldSimulation.new()
	var environment_a := Environment.new()
	var environment_b := Environment.new()
	var sun_a := DirectionalLight3D.new()
	var sun_b := DirectionalLight3D.new()
	root.add_child(simulation_a)
	root.add_child(simulation_b)
	root.add_child(sun_a)
	root.add_child(sun_b)
	simulation_a.configure(environment_a, sun_a)
	simulation_b.configure(environment_b, sun_b)
	simulation_a.set_seed(991827)
	simulation_b.set_seed(991827)
	if simulation_a.get_weather_id() != simulation_b.get_weather_id() or simulation_a.get_time_of_day() != simulation_b.get_time_of_day():
		_fail("Identical world seeds produced different initial weather or time of day.")
		return
	if simulation_a.get_weather_id() not in ["clear", "rain", "fog", "snow"]:
		_fail("World simulation selected an unsupported weather state.")
		return
	simulation_a.set_quality("performance")
	simulation_b.set_quality("performance")
	if simulation_a.rain.amount != 24 or simulation_a.snow.amount != 16:
		_fail("Performance weather preset exceeds its mobile particle budget.")
		return
	simulation_a.set_quality("quality")
	if simulation_a.rain.amount != 100 or simulation_a.snow.amount != 55:
		_fail("Quality weather preset did not restore its particle budget.")
		return
	simulation_a.tick(75.0)
	simulation_b.tick(75.0)
	if simulation_a.get_weather_id() != simulation_b.get_weather_id() or simulation_a.get_time_of_day() != simulation_b.get_time_of_day():
		_fail("Weather and time-of-day schedules diverged for identical seeds.")
		return
	# Simulation must be seekable after a delayed or reconnected client joins.
	simulation_a.set_elapsed(195.5)
	simulation_b.tick(120.5)
	if simulation_a.get_weather_id() != simulation_b.get_weather_id() or simulation_a.get_time_of_day() != simulation_b.get_time_of_day() or not is_equal_approx(environment_a.fog_density, environment_b.fog_density):
		_fail("Seeking the shared world clock produced a different environment.")
		return
	simulation_a.free()
	simulation_b.free()
	sun_a.free()
	sun_b.free()
	var train := PassingTrain.new()
	train.configure(123, 1.0, 1)
	train.reset_for_reuse(123, 1.0, 2.8)
	train.sample_time(225.75)
	var train_pose := train.position
	var train_speed := train.speed
	train.sample_time(4.0)
	train.sample_time(225.75)
	if train.position != train_pose or not is_equal_approx(train.speed, train_speed):
		_fail("Passing train position depended on local streaming history.")
		return
	train.free()
	var districts: Dictionary = {}
	for index in range(1, 600, 6):
		var district := DistrictCatalog.get_district(781239, index)
		districts[district["id"]] = true
		if district != DistrictCatalog.get_district(781239, index + 5):
			_fail("District changed inside its six-segment block.")
			return
	if districts.size() != 4:
		_fail("District catalog selection did not reach all four districts.")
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
	var server := TrackGenerator.new()
	server.world_seed = 781239
	server.scenery_enabled = false
	root.add_child(server)
	if _signature(server) != baseline:
		_fail("Server gameplay generation changed when scenery was disabled.")
		return
	for client_id in range(1, clients.size()):
		if _signature(clients[client_id]) != baseline:
			_fail("Four clients generated different initial world layouts.")
			return
	for step in range(1, 4):
		var target := -900.0 - float(step) * 180.0
		for client_index in range(clients.size()):
			var generator = clients[client_index]
			if client_index % 2 == 1:
				generator.update_ahead(target + 360.0)
			generator.update_ahead(target)
			generator.set_world_time(150.25, 0.4)
		server.update_ahead(target)
		await process_frame
		var streamed_signature := _signature(clients[0])
		if _signature(server) != streamed_signature:
			_fail("Server layout differed from client layout after streaming.")
			return
		for client_id in range(1, clients.size()):
			if _signature(clients[client_id]) != streamed_signature or _actor_signature(clients[client_id]) != _actor_signature(clients[0]):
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
	if int(coin_stats["created"]) > 75 or int(coin_stats["active"]) + int(coin_stats["available"]) != int(coin_stats["created"]):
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
	# Four widely separated players must retain their own ground, even after
	# jumping across distances or reconnecting behind the leader.
	var positions := [-20.0, -1800.0, -3600.0, -5400.0]
	server.update_for_players(positions)
	if server.segments.size() > 40:
		_fail("Four-player server exceeded the union-of-windows segment budget.")
		return
	for position in positions:
		var expected := floori(-position / TrackGenerator.SEGMENT_LENGTH) + 1
		var found := false
		for segment in server.segments:
			if int(segment.segment_index) == expected:
				found = true
		if not found:
			_fail("A distant player lost their current segment.")
			return
	server.update_ahead(-20.0)
	clients[0].update_ahead(-20.0)
	if _signature(server) != _signature(clients[0]):
		_fail("Returning to an old segment changed its gameplay plan.")
		return
	print("WORLD_GENERATION_SMOKE_OK deterministic_seed=1 clients=4 streamed_segments=%d coin_pool_created=%d coin_pool_available=%d" % [clients[0].segment_index, int(coin_stats["created"]), int(coin_stats["available"])])
	quit(0)

func _signature(generator) -> Array:
	var result: Array = []
	for segment in generator.segments:
		result.append([
			int(segment.get_meta("segment_index")),
			int(segment.get_meta("segment_seed")),
			str(segment.get_meta("world_event")),
			str(segment.get_meta("layout_id")),
			int(segment.get_meta("difficulty_level")),
			int(segment.get_meta("safe_lane")),
			str(segment.get_meta("district")),
			int(segment.get_meta("station_variant")),
			segment.get_meta("gameplay_plan").duplicate(true)
		])
	return result

func _actor_signature(generator) -> Array:
	var result: Array = []
	for segment in generator.segments:
		for actor in segment.ambient_actors:
			result.append([segment.segment_index, actor.position, actor.visible])
	return result

func _fail(message: String) -> void:
	push_error("WORLD_GENERATION_SMOKE_FAILED: " + message)
	quit(1)

