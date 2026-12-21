extends Node3D

const SEGMENT_LENGTH := 36.0
const SEGMENT_COUNT := 8
const LANE_WIDTH := 2.4
const Obstacle = preload("res://scripts/world_obstacle.gd")
const TrainObstacle = preload("res://scripts/train_obstacle.gd")
const CityBuilding = preload("res://scripts/city_building.gd")
const Coin = preload("res://scripts/world_coin.gd")
const Powerup = preload("res://scripts/powerup_pickup.gd")
const CityTraffic = preload("res://scripts/city_traffic.gd")
const StationEnvironment = preload("res://scripts/station_environment.gd")
const PassingTrain = preload("res://scripts/passing_train.gd")
const WorldSegment = preload("res://scripts/world_segment.gd")
const DifficultyCurve = preload("res://scripts/gameplay/difficulty_curve.gd")
const ObstacleCatalog = preload("res://scripts/gameplay/obstacle_catalog.gd")
const TrainCatalog = preload("res://scripts/gameplay/train_catalog.gd")
const WorldEventCatalog = preload("res://scripts/gameplay/world_event_catalog.gd")
const WorldObjectPool = preload("res://scripts/gameplay/world_object_pool.gd")
const TrackLayoutCatalog = preload("res://scripts/gameplay/track_layout_catalog.gd")

const DistrictCatalog = preload("res://scripts/gameplay/district_catalog.gd")
const StationCatalog = preload("res://scripts/gameplay/station_catalog.gd")

const TRACK_PALETTES := [Color(0.19, 0.22, 0.27), Color(0.24, 0.20, 0.18), Color(0.16, 0.24, 0.25), Color(0.22, 0.22, 0.29)]

var segments: Array[Node3D] = []
var next_z := 0.0
var seed_rng := RandomNumberGenerator.new()
var segment_index := 0
var world_seed := 0
var object_pool
var claimed_coin_ids: Dictionary = {}
var claimed_powerup_ids: Dictionary = {}
var scenery_enabled := true
var world_elapsed := 0.0
var street_glow: StandardMaterial3D
var _last_requested_indices: Dictionary = {}

func set_world_time(seconds: float, daylight: float) -> void:
	world_elapsed = seconds
	if not scenery_enabled:
		return
	if is_instance_valid(street_glow):
		street_glow.emission_energy_multiplier = lerpf(1.7, 0.15, daylight)
	for segment in segments:
		for building in segment.city_buildings:
			building.set_daylight(daylight)
		for actor in segment.ambient_actors:
			if is_instance_valid(actor):
				actor.sample_time(seconds)


func _ready() -> void:
	if world_seed == 0:
		seed_rng.randomize()
		world_seed = seed_rng.randi_range(1, 2147483647)
	object_pool = WorldObjectPool.new()
	object_pool.name = "WorldObjectPool"
	add_child(object_pool)
	for index in range(1, SEGMENT_COUNT + 1):
		_create_segment(index)

func update_ahead(player_z: float) -> void:
	update_for_players([player_z])

## Union of small windows, not the entire span between distant players.
## At most ten segments per runner; old chunks can be rebuilt in any order.
func update_for_players(player_positions: Array) -> void:
	var desired: Dictionary = {}
	for player_z in player_positions:
		var current := maxi(1, floori(-float(player_z) / SEGMENT_LENGTH) + 1)
		for index in range(maxi(1, current - 4), maxi(SEGMENT_COUNT, current + 5) + 1):
			desired[index] = true
	if desired.is_empty() or desired == _last_requested_indices:
		return
	_last_requested_indices = desired
	var existing: Dictionary = {}
	for segment in segments.duplicate():
		var index: int = segment.segment_index
		if desired.has(index):
			existing[index] = true
		else:
			segments.erase(segment)
			object_pool.release_segment(segment)
			remove_child(segment)
			segment.queue_free()
	var indices := desired.keys()
	indices.sort()
	var high_water := segment_index
	for index in indices:
		if not existing.has(index):
			_create_segment(int(index))
	segment_index = maxi(high_water, int(indices.back()))
	next_z = -float(segment_index) * SEGMENT_LENGTH
	segments.sort_custom(func(a: Node3D, b: Node3D) -> bool: return int(a.segment_index) < int(b.segment_index))

func _create_segment(index: int) -> void:
	segment_index = index
	var z_position := -float(index - 1) * SEGMENT_LENGTH
	var segment_seed := world_seed + segment_index * 104729
	var segment_rng := RandomNumberGenerator.new()
	segment_rng.seed = segment_seed
	var difficulty := DifficultyCurve.get_segment_profile(segment_index, SEGMENT_LENGTH)
	var event_id := WorldEventCatalog.choose_event(segment_rng, difficulty, segment_index)
	var layout_id := TrackLayoutCatalog.choose_layout(segment_rng, difficulty, event_id)
	var segment := WorldSegment.new()
	segment.configure(segment_index, segment_seed, event_id, int(difficulty["level"]))
	segment.set_meta("layout_id", layout_id)
	segment.position.z = z_position
	next_z = z_position - SEGMENT_LENGTH
	add_child(segment)
	segments.append(segment)
	_create_railway(segment, event_id)
	var scenery_rng := RandomNumberGenerator.new()
	scenery_rng.seed = segment_seed + 57493
	var district := DistrictCatalog.get_district(world_seed, segment_index)
	var station_variant := StationCatalog.choose_variant(scenery_rng, district) if bool(WorldEventCatalog.get_definition(event_id).get("station", false)) else -1
	segment.set_meta("district", district["id"])
	segment.set_meta("station_variant", station_variant)
	if scenery_enabled:
		_create_city_block(segment, scenery_rng, event_id, district, station_variant)
	_create_track_objects(segment, z_position, segment_rng, difficulty, event_id, layout_id)

func _create_railway(segment: Node3D, event_id: String) -> void:
	var ground_body := StaticBody3D.new()
	ground_body.position = Vector3(0, -0.15, -SEGMENT_LENGTH / 2.0)
	segment.add_child(ground_body)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(9.0, 0.3, SEGMENT_LENGTH)
	ground_shape.shape = ground_box
	ground_body.add_child(ground_shape)
	if not scenery_enabled:
		return

	var ground := MeshInstance3D.new()
	var ground_mesh := BoxMesh.new()
	ground_mesh.size = ground_box.size
	ground.mesh = ground_mesh
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = TRACK_PALETTES[segment_index % TRACK_PALETTES.size()]
	ground.material_override = ground_material
	ground_body.add_child(ground)

	# Two steel rails and sleepers per running lane, plus service tracks.
	# Every transform is batched; no extra collision bodies are introduced.
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.08, 0.08, SEGMENT_LENGTH)
	var rail_material := StandardMaterial3D.new()
	rail_material.albedo_color = Color(0.55, 0.60, 0.66)
	rail_material.metallic = 0.65
	var rail_positions: Array = []
	var sleeper_positions: Array = []
	var track_centers := [-LANE_WIDTH, 0.0, LANE_WIDTH, -8.65, 8.65]
	for center in track_centers:
		for offset in [-0.71, 0.71]:
			rail_positions.append(Vector3(center + offset, 0.06, -SEGMENT_LENGTH / 2.0))
		for row in range(40):
			sleeper_positions.append(Vector3(center, 0.015, -0.45 - float(row) * 0.9))
	var sleeper_mesh := BoxMesh.new()
	sleeper_mesh.size = Vector3(1.95, 0.035, 0.20)
	var sleeper_material := StandardMaterial3D.new()
	sleeper_material.albedo_color = Color(0.24, 0.20, 0.16)
	segment.add_child(_make_multimesh(rail_mesh, rail_material, rail_positions))
	segment.add_child(_make_multimesh(sleeper_mesh, sleeper_material, sleeper_positions))
	var side_base := BoxMesh.new()
	side_base.size = Vector3(12.5, 0.22, SEGMENT_LENGTH)
	var side_material := StandardMaterial3D.new()
	side_material.albedo_color = Color(0.22, 0.24, 0.25)
	segment.add_child(_make_multimesh(side_base, side_material, [Vector3(-10.75, -0.12, -18), Vector3(10.75, -0.12, -18)]))

	if event_id == "junction":
		_create_track_junction(segment)
	if event_id == "signal_failure":
		_create_signal_disruption(segment)

	for side in [-1.0, 1.0]:
		var curb := MeshInstance3D.new()
		var curb_mesh := BoxMesh.new()
		curb_mesh.size = Vector3(0.22, 0.32, SEGMENT_LENGTH)
		curb.mesh = curb_mesh
		curb.position = Vector3(side * 4.45, 0.0, -SEGMENT_LENGTH / 2.0)
		var curb_material := StandardMaterial3D.new()
		curb_material.albedo_color = Color(0.85, 0.83, 0.76)
		curb.material_override = curb_material
		segment.add_child(curb)

func _create_track_junction(segment: Node3D) -> void:
	var rail_material := StandardMaterial3D.new()
	rail_material.albedo_color = Color(0.58, 0.64, 0.70)
	for side in [-1.0, 1.0]:
		var branch := MeshInstance3D.new()
		var branch_mesh := BoxMesh.new()
		branch_mesh.size = Vector3(0.075, 0.055, 17.0)
		branch.mesh = branch_mesh
		branch.position = Vector3(side * 3.15, 0.07, -18.0)
		branch.rotation.y = -side * 0.16
		branch.material_override = rail_material
		segment.add_child(branch)
		var switch_plate := MeshInstance3D.new()
		var plate_mesh := BoxMesh.new()
		plate_mesh.size = Vector3(0.42, 0.06, 3.2)
		switch_plate.mesh = plate_mesh
		switch_plate.position = Vector3(side * 3.05, 0.035, -18.0)
		switch_plate.material_override = rail_material
		segment.add_child(switch_plate)

func _create_signal_disruption(segment: Node3D) -> void:
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.055
		post_mesh.bottom_radius = 0.07
		post_mesh.height = 2.8
		post.mesh = post_mesh
		post.position = Vector3(side * 4.0, 1.4, -18.0)
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color(0.12, 0.15, 0.18)
		post.material_override = metal
		segment.add_child(post)
		var lamp := MeshInstance3D.new()
		var lamp_mesh := SphereMesh.new()
		lamp_mesh.radius = 0.18
		lamp_mesh.height = 0.36
		lamp.mesh = lamp_mesh
		lamp.position = Vector3(side * 4.0, 2.85, -18.0)
		var warning := StandardMaterial3D.new()
		warning.albedo_color = Color(1.0, 0.16, 0.06)
		warning.emission_enabled = true
		warning.emission = Color(0.9, 0.06, 0.02)
		lamp.material_override = warning
		segment.add_child(lamp)

func _create_city_block(segment: Node3D, rng: RandomNumberGenerator, event_id: String, district: Dictionary, station_variant: int) -> void:
	var event_definition := WorldEventCatalog.get_definition(event_id)
	var is_station := station_variant >= 0
	if is_station:
		var station := StationEnvironment.new()
		station.configure(segment.segment_seed + 101, station_variant)
		segment.add_child(station)
	if bool(event_definition.get("passing_train", false)) or (is_station and rng.randf() < 0.78):
		# Alternating sides give same-side trains disjoint swept envelopes.
		var train_side := -1.0 if segment_index % 2 == 0 else 1.0
		var train_variant := TrainCatalog.choose_passing_variant(rng)
		var train_key := "passing_train:%d:%d" % [train_variant, int(train_side)]
		var train_seed: int = segment.segment_seed + 43
		var passing_train: Node = object_pool.acquire(train_key, Callable(self, "_make_passing_train").bind(train_seed, train_side, train_variant), segment, Vector3.ZERO)
		passing_train.set_meta("pool_key", train_key)
		passing_train.call("reset_for_reuse", train_seed, train_side, 2.8 if is_station else 0.0)
		segment.ambient_actors.append(passing_train)
		passing_train.call("sample_time", world_elapsed)
	for side in [-1.0, 1.0]:
		var building := CityBuilding.new()
		var width := rng.randf_range(4.0, 6.5)
		var heights: Vector2 = district["height"]
		var height := rng.randf_range(heights.x, heights.y)
		building.position = Vector3(side * rng.randf_range(15.1, 16.4), 0.0, -SEGMENT_LENGTH * 0.5)
		segment.add_child(building)
		var tint: Color = district["tint"]
		building.configure(width, height, SEGMENT_LENGTH - 0.7, tint.lightened(rng.randf_range(0.0, 0.12)), segment.segment_seed + int(side * 100.0))
		segment.city_buildings.append(building)
		if not is_station and rng.randf() < float(district["traffic"]):
			var traffic := CityTraffic.new()
			traffic.configure(segment.segment_seed + int(side * 17), side)
			segment.add_child(traffic)
			segment.ambient_actors.append(traffic)
			traffic.sample_time(world_elapsed)
	_create_streetlights(segment)

func _create_streetlights(segment: Node3D) -> void:
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.055
	pole_mesh.bottom_radius = 0.08
	pole_mesh.height = 5.2
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.16, 0.19, 0.23)
	segment.add_child(_make_multimesh(pole_mesh, metal, [
		Vector3(-5.5, 2.6, -SEGMENT_LENGTH * 0.65),
		Vector3(5.5, 2.6, -SEGMENT_LENGTH * 0.65)
	]))
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.9, 0.08, 0.08)
	segment.add_child(_make_multimesh(arm_mesh, metal, [
		Vector3(-5.12, 4.95, -SEGMENT_LENGTH * 0.65),
		Vector3(5.12, 4.95, -SEGMENT_LENGTH * 0.65)
	]))
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.38, 0.16, 0.28)
	if street_glow == null:
		street_glow = StandardMaterial3D.new()
		street_glow.albedo_color = Color(1.0, 0.83, 0.48)
		street_glow.emission_enabled = true
		street_glow.emission = Color(0.8, 0.48, 0.16)
	segment.add_child(_make_multimesh(lamp_mesh, street_glow, [
		Vector3(-4.72, 4.88, -SEGMENT_LENGTH * 0.65),
		Vector3(4.72, 4.88, -SEGMENT_LENGTH * 0.65)
	]))

func _make_multimesh(mesh: Mesh, material: Material, positions: Array) -> MultiMeshInstance3D:
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.mesh = mesh
	data.instance_count = positions.size()
	for index in range(positions.size()):
		data.set_instance_transform(index, Transform3D(Basis(), positions[index]))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = data
	instance.material_override = material
	return instance

func _raw_safe_lane(index: int) -> int:
	if index <= 2:
		return 1
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + index * 149109 + 733
	return rng.randi_range(0, 2)

func _safe_lane_for(index: int) -> int:
	var current := _raw_safe_lane(index)
	# If neighboring raw choices differ by two, select the middle lane.
	# Each adjusted choice is either its raw lane or lane 1: adjacent
	# adjusted choices can therefore never differ by two.
	return 1 if absi(current - _raw_safe_lane(index - 1)) > 1 else current

func _is_coin_claimed(item_id: String) -> bool:
	if claimed_coin_ids.has(item_id):
		return true
	var manager := get_tree().get_first_node_in_group("network_manager")
	return is_instance_valid(manager) and manager.is_coin_claimed(item_id)

func _is_powerup_claimed(item_id: String) -> bool:
	if claimed_powerup_ids.has(item_id):
		return true
	var manager := get_tree().get_first_node_in_group("network_manager")
	return is_instance_valid(manager) and manager.is_powerup_claimed(item_id)

func _create_track_objects(segment: Node3D, segment_z: float, segment_rng: RandomNumberGenerator, difficulty: Dictionary, event_id: String, layout_id: String) -> void:
	var plan: Array = []
	segment.set_meta("gameplay_plan", plan)
	if absf(segment_z) < SEGMENT_LENGTH * 2.0:
		segment.set_meta("safe_lane", 1)
		plan.append(["coins", 1, 6])
		_create_coin_line(segment)
		return

	var layout: Dictionary = TrackLayoutCatalog.get_definition(layout_id)
	var safe_lane := _safe_lane_for(segment_index)
	segment.set_meta("safe_lane", safe_lane)
	var obstacle_count := int(difficulty.get("obstacle_count", 1))
	if event_id == "maintenance":
		obstacle_count = mini(3, obstacle_count + 1)
	var blocked_lanes: Array[int] = [0, 1, 2]
	blocked_lanes.erase(safe_lane)
	for obstacle_index in range(obstacle_count):
		var obstacle_lane := blocked_lanes[segment_rng.randi_range(0, blocked_lanes.size() - 1)]
		var obstacle_z := float(layout["obstacle_start_z"]) - float(obstacle_index) * float(layout["obstacle_spacing"])
		var obstacle_id := ObstacleCatalog.choose_id(segment_rng, int(difficulty.get("level", 1)), segment_rng.randf() < float(difficulty.get("train_chance", 0.08)))
		if bool(layout.get("prefer_train", false)) and obstacle_index == 0 and int(difficulty.get("level", 1)) >= 2:
			obstacle_id = "train"
		var obstacle_position := Vector3((obstacle_lane - 1) * LANE_WIDTH, 0.0, obstacle_z)
		if obstacle_id == "train":
			var variant := TrainCatalog.choose_variant(segment_rng)
			plan.append([obstacle_id, variant, obstacle_lane, obstacle_z])
			var pool_key := "train:%d" % variant
			var train: Node = object_pool.acquire(pool_key, Callable(self, "_make_train_obstacle").bind(variant), segment, obstacle_position)
			train.set_meta("pool_key", pool_key)
		else:
			plan.append([obstacle_id, obstacle_lane, obstacle_z])
			var pool_key := "obstacle:%s" % obstacle_id
			var obstacle: Node = object_pool.acquire(pool_key, Callable(self, "_make_obstacle").bind(obstacle_id), segment, obstacle_position)
			obstacle.set_meta("pool_key", pool_key)

	var coin_count := int(difficulty.get("coin_count", 5))
	plan.append(["coins", safe_lane, coin_count])
	for coin_index in range(coin_count):
		var coin_position := Vector3((safe_lane - 1) * LANE_WIDTH, 1.15, -7.0 - coin_index * 2.1)
		var coin: Node = object_pool.acquire("coin", Callable(self, "_make_coin"), segment, coin_position)
		coin.set_meta("pool_key", "coin")
		coin.set("network_id", "%d-%d" % [segment_index, coin_index])
		if _is_coin_claimed(str(coin.get("network_id"))):
			object_pool.release("coin", coin)

	if segment_rng.randf() < float(difficulty.get("powerup_chance", 0.34)):
		var types := ["magnet", "shield", "boost"]
		var powerup_type: String = types[segment_rng.randi_range(0, types.size() - 1)]
		var pool_key := "powerup:%s" % powerup_type
		plan.append(["powerup", powerup_type, safe_lane, float(layout["powerup_z"])])
		var pickup_position := Vector3((safe_lane - 1) * LANE_WIDTH, 1.35, float(layout["powerup_z"]))
		var pickup: Node = object_pool.acquire(pool_key, Callable(self, "_make_powerup").bind(powerup_type), segment, pickup_position)
		pickup.set_meta("pool_key", pool_key)
		pickup.set("network_id", "%d-%d" % [segment_index, 0])
		if _is_powerup_claimed(str(pickup.get("network_id"))):
			object_pool.release(pool_key, pickup)

func _make_obstacle(kind: String) -> Node:
	var obstacle := Obstacle.new()
	obstacle.configure(kind)
	return obstacle

func _make_train_obstacle(variant: int) -> Node:
	var train := TrainObstacle.new()
	train.configure(variant)
	return train

func _make_coin() -> Node:
	return Coin.new()

func _make_powerup(kind: String) -> Node:
	var pickup := Powerup.new()
	pickup.configure(kind)
	return pickup

func _make_passing_train(seed_value: int, side: float, variant: int) -> Node:
	var train := PassingTrain.new()
	train.configure(seed_value, side, variant)
	return train

func defer_pickup_release(instance: Node) -> void:
	if not is_instance_valid(instance):
		return
	instance.set("collected", true)
	call_deferred("_release_pickup_if_current", instance, str(instance.get("network_id")))

func _release_pickup_if_current(instance: Node, item_id: String) -> void:
	if is_instance_valid(instance) and str(instance.get("network_id")) == item_id:
		release_gameplay_object(instance)

func release_gameplay_object(instance: Node) -> void:
	if not is_instance_valid(instance) or not is_instance_valid(object_pool):
		if is_instance_valid(instance):
			instance.queue_free()
		return
	var pool_key := str(instance.get_meta("pool_key", ""))
	if pool_key.is_empty():
		instance.queue_free()
		return
	object_pool.release(pool_key, instance)

func get_pool_stats() -> Dictionary:
	return object_pool.get_stats() if is_instance_valid(object_pool) else {}

func _create_coin_line(segment: Node3D) -> void:
	for coin_index in range(6):
		var coin: Node = object_pool.acquire("coin", Callable(self, "_make_coin"), segment, Vector3(0.0, 1.15, -12.0 - coin_index * 2.1))
		coin.set_meta("pool_key", "coin")
		coin.set("network_id", "%d-%d" % [segment_index, coin_index])
		if _is_coin_claimed(str(coin.get("network_id"))):
			object_pool.release("coin", coin)
