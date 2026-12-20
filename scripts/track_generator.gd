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

const TRACK_PALETTES := [Color(0.19, 0.22, 0.27), Color(0.24, 0.20, 0.18), Color(0.16, 0.24, 0.25), Color(0.22, 0.22, 0.29)]

var segments: Array[Node3D] = []
var next_z := 0.0
var seed_rng := RandomNumberGenerator.new()
var segment_index := 0
var world_seed := 0

func _ready() -> void:
	if world_seed == 0:
		seed_rng.randomize()
		world_seed = seed_rng.randi_range(1, 2147483647)
	for index in SEGMENT_COUNT:
		_create_segment(-float(index) * SEGMENT_LENGTH)

func update_ahead(player_z: float) -> void:
	while next_z > player_z - SEGMENT_LENGTH * 5.0:
		_create_segment(next_z)
		if segments.size() > SEGMENT_COUNT + 2:
			segments.pop_front().queue_free()

func _create_segment(z_position: float) -> void:
	segment_index += 1
	var segment_seed := int(absf(float(world_seed) + float(segment_index) * 104729.0))
	var segment_rng := RandomNumberGenerator.new()
	segment_rng.seed = segment_seed
	var difficulty := DifficultyCurve.get_segment_profile(segment_index, SEGMENT_LENGTH)
	var event_id := WorldEventCatalog.choose_event(segment_rng, difficulty, segment_index)
	var segment := WorldSegment.new()
	segment.configure(segment_index, segment_seed, event_id, int(difficulty["level"]))
	segment.position.z = z_position
	next_z = z_position - SEGMENT_LENGTH
	add_child(segment)
	segments.append(segment)
	_create_railway(segment)
	_create_city_block(segment, z_position, segment_rng, event_id)
	_create_track_objects(segment, z_position, segment_rng, difficulty, event_id)

func _create_railway(segment: Node3D) -> void:
	var ground_body := StaticBody3D.new()
	ground_body.position = Vector3(0, -0.15, -SEGMENT_LENGTH / 2.0)
	segment.add_child(ground_body)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(9.0, 0.3, SEGMENT_LENGTH)
	ground_shape.shape = ground_box
	ground_body.add_child(ground_shape)

	var ground := MeshInstance3D.new()
	var ground_mesh := BoxMesh.new()
	ground_mesh.size = ground_box.size
	ground.mesh = ground_mesh
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = TRACK_PALETTES[segment_index % TRACK_PALETTES.size()]
	ground.material_override = ground_material
	ground_body.add_child(ground)

	for lane_index in range(3):
		var rail := MeshInstance3D.new()
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(0.08, 0.05, SEGMENT_LENGTH)
		rail.mesh = rail_mesh
		rail.position = Vector3((lane_index - 1) * LANE_WIDTH, 0.03, -SEGMENT_LENGTH / 2.0)
		var rail_material := StandardMaterial3D.new()
		rail_material.albedo_color = Color(0.72, 0.76, 0.82)
		rail.material_override = rail_material
		segment.add_child(rail)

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

func _create_city_block(segment: Node3D, segment_z: float, segment_rng: RandomNumberGenerator, event_id: String) -> void:
	var event_definition: Dictionary = WorldEventCatalog.get_definition(event_id)
	var is_station := bool(event_definition.get("station", false))
	if is_station:
		var station := StationEnvironment.new()
		station.configure(int(absf(segment_z) * 31.0) + segment_index * 101, int(segment_index / 4) % 3)
		segment.add_child(station)
	if bool(event_definition.get("passing_train", false)) or (is_station and segment_rng.randf() < 0.78):
		var passing_train := PassingTrain.new()
		passing_train.configure(int(absf(segment_z) * 37.0) + segment_index * 43, -1.0 if segment_rng.randf() < 0.5 else 1.0)
		segment.add_child(passing_train)
	var palette := [
		Color(0.28, 0.38, 0.48),
		Color(0.48, 0.39, 0.32),
		Color(0.34, 0.46, 0.42),
		Color(0.50, 0.49, 0.43)
	]
	for side in [-1.0, 1.0]:
		var building := CityBuilding.new()
		var width := segment_rng.randf_range(4.0, 6.5)
		var height := segment_rng.randf_range(9.0, 19.0)
		building.position = Vector3(side * segment_rng.randf_range(12.0, 13.5), 0.0, -SEGMENT_LENGTH * 0.5)
		segment.add_child(building)
		building.configure(width, height, SEGMENT_LENGTH, palette[segment_rng.randi_range(0, palette.size() - 1)], int(absf(segment_z) * 13.0) + int(side * 100.0))
		_create_streetlight(segment, side)
		if not is_station and segment_rng.randf() < 0.72:
			var traffic := CityTraffic.new()
			traffic.configure(int(absf(segment_z) * 29.0) + segment_index * 17, side)
			segment.add_child(traffic)

func _create_streetlight(segment: Node3D, side: float) -> void:
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.055
	pole_mesh.bottom_radius = 0.08
	pole_mesh.height = 5.2
	pole.mesh = pole_mesh
	pole.position = Vector3(side * 5.5, 2.6, -SEGMENT_LENGTH * 0.65)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.16, 0.19, 0.23)
	pole.material_override = metal
	segment.add_child(pole)

	var arm := MeshInstance3D.new()
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.9, 0.08, 0.08)
	arm.mesh = arm_mesh
	arm.position = pole.position + Vector3(-side * 0.38, 2.35, 0)
	arm.material_override = metal
	segment.add_child(arm)

	var lamp := MeshInstance3D.new()
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.38, 0.16, 0.28)
	lamp.mesh = lamp_mesh
	lamp.position = pole.position + Vector3(-side * 0.78, 2.28, 0)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.83, 0.48)
	glow.emission_enabled = true
	glow.emission = Color(0.8, 0.48, 0.16)
	lamp.material_override = glow
	segment.add_child(lamp)

func _create_track_objects(segment: Node3D, segment_z: float, segment_rng: RandomNumberGenerator, difficulty: Dictionary, event_id: String) -> void:
	# The opening two segments remain obstacle-free while introducing a readable coin path.
	if absf(segment_z) < SEGMENT_LENGTH * 2.0:
		_create_coin_line(segment)
		return

	var safe_lane := segment_rng.randi_range(0, 2)
	var obstacle_count := int(difficulty.get("obstacle_count", 1))
	if event_id == "maintenance":
		obstacle_count = mini(3, obstacle_count + 1)
	var blocked_lanes: Array[int] = [0, 1, 2]
	blocked_lanes.erase(safe_lane)
	for obstacle_index in range(obstacle_count):
		var obstacle_lane := blocked_lanes[segment_rng.randi_range(0, blocked_lanes.size() - 1)]
		var obstacle_z := -8.0 - float(obstacle_index) * 8.0
		var obstacle_id := ObstacleCatalog.choose_id(segment_rng, int(difficulty.get("level", 1)), segment_rng.randf() < float(difficulty.get("train_chance", 0.08)))
		if obstacle_id == "train":
			var train := TrainObstacle.new()
			train.configure(TrainCatalog.choose_variant(segment_rng))
			train.position = Vector3((obstacle_lane - 1) * LANE_WIDTH, 0.0, obstacle_z)
			segment.add_child(train)
		else:
			var obstacle := Obstacle.new()
			obstacle.configure(obstacle_id)
			obstacle.position = Vector3((obstacle_lane - 1) * LANE_WIDTH, 0.0, obstacle_z)
			segment.add_child(obstacle)

	var coin_count := int(difficulty.get("coin_count", 5))
	for coin_index in range(coin_count):
		var coin := Coin.new()
		coin.network_id = "%d-%d" % [segment_index, coin_index]
		coin.position = Vector3((safe_lane - 1) * LANE_WIDTH, 1.15, -7.0 - coin_index * 2.1)
		segment.add_child(coin)
		var managers := get_tree().get_nodes_in_group("network_manager")
		if not managers.is_empty() and managers[0].is_coin_claimed(coin.network_id):
			coin.queue_free()

	if segment_rng.randf() < float(difficulty.get("powerup_chance", 0.34)):
		var pickup := Powerup.new()
		var types := ["magnet", "shield", "boost"]
		pickup.configure(types[segment_rng.randi_range(0, types.size() - 1)])
		pickup.network_id = "%d-%d" % [segment_index, 0]
		pickup.position = Vector3((safe_lane - 1) * LANE_WIDTH, 1.35, -27.0)
		segment.add_child(pickup)
		var managers := get_tree().get_nodes_in_group("network_manager")
		if not managers.is_empty() and managers[0].is_powerup_claimed(pickup.network_id):
			pickup.queue_free()

func _create_coin_line(segment: Node3D) -> void:
	var coin_lane := 1
	for coin_index in range(6):
		var coin := Coin.new()
		coin.network_id = "%d-%d" % [segment_index, coin_index]
		coin.position = Vector3(0.0, 1.15, -12.0 - coin_index * 2.1)
		segment.add_child(coin)
