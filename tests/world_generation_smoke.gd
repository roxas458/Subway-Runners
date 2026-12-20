extends SceneTree

const TrackGenerator = preload("res://scripts/track_generator.gd")
const DifficultyCurve = preload("res://scripts/gameplay/difficulty_curve.gd")
const ObstacleCatalog = preload("res://scripts/gameplay/obstacle_catalog.gd")
const TrainCatalog = preload("res://scripts/gameplay/train_catalog.gd")
const WorldEventCatalog = preload("res://scripts/gameplay/world_event_catalog.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var profile_start := DifficultyCurve.get_profile(0.0)
	var profile_late := DifficultyCurve.get_profile(7200.0)
	if int(profile_start["obstacle_count"]) >= int(profile_late["obstacle_count"]):
		_fail("Difficulty curve did not increase obstacle density.")
		return
	if TrainCatalog.all_variants().size() != 3:
		_fail("Train catalog should expose three variants.")
		return
	if ObstacleCatalog.all_ids().size() < 4:
		_fail("Obstacle catalog is missing variants.")
		return
	for obstacle_id in ObstacleCatalog.all_ids():
		if ObstacleCatalog.get_definition(obstacle_id).is_empty():
			_fail("Obstacle definition is missing: " + obstacle_id)
			return
	for event_id in ["normal", "station", "express", "maintenance"]:
		if WorldEventCatalog.get_definition(event_id).is_empty():
			_fail("World event definition is missing: " + event_id)
			return

	var first := TrackGenerator.new()
	first.world_seed = 781239
	root.add_child(first)
	await process_frame
	var first_signature := _signature(first)
	var second := TrackGenerator.new()
	second.world_seed = 781239
	root.add_child(second)
	await process_frame
	var second_signature := _signature(second)
	if first_signature != second_signature:
		_fail("Identical world seeds generated different segment layouts.")
		return
	if first.segments.size() != 8:
		_fail("Initial segment count is not eight.")
		return
	for segment in first.segments:
		if not segment.has_meta("segment_seed") or not segment.has_meta("world_event"):
			_fail("Generated segment is missing deterministic metadata.")
			return
	print("WORLD_GENERATION_SMOKE_OK deterministic_seed=1 obstacle_catalog=%d events=4 difficulty_curve=1 segments=%d" % [ObstacleCatalog.all_ids().size(), first.segments.size()])
	quit(0)

func _signature(generator: Node) -> Array:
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
