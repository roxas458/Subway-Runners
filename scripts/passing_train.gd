extends Node3D
## Decorative train passing beside the playable railway. No collision or gameplay authority.

const TrainCatalog = preload("res://scripts/gameplay/train_catalog.gd")
const WorldSchedule = preload("res://scripts/gameplay/world_schedule.gd")
const TRACK_X := 8.65

var speed := 8.0
var cruise_speed := 8.0
var train_variant := 0
var phase_offset := 0.0
var travel_direction := 1.0
var station_dwell := 0.0

func configure(seed_value: int, side: float, variant: int = 0) -> void:
	train_variant = clampi(variant, 0, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_build_train(rng, side, train_variant)
	reset_for_reuse(seed_value, side)

func sample_time(seconds: float) -> void:
	var pose := WorldSchedule.train_pose(seconds, phase_offset, cruise_speed, travel_direction, station_dwell)
	position.z = float(pose["z"])
	speed = float(pose["speed"])
	visible = bool(pose["visible"])
	position.y = sin((seconds + phase_offset) * 2.2) * 0.018 if speed > 0.01 else 0.0

func _build_train(rng: RandomNumberGenerator, side: float, variant: int) -> void:
	var profile: Dictionary = TrainCatalog.get_passing_variant(variant)
	var body_color: Color = profile["body_color"]
	var body := _material(body_color, 0.36, 0.28)
	var dark := _material(Color(0.045, 0.065, 0.085), 0.42, 0.38)
	var glass := _material(Color(0.08, 0.22, 0.30), 0.16, 0.48)
	var interior := _material(Color(0.78, 0.55, 0.30), 0.82, 0.0)
	var light := _material(Color(0.96, 0.86, 0.63), 0.2, 0.0)
	light.emission_enabled = true
	light.emission = Color(0.95, 0.68, 0.35)
	_add_box(Vector3(2.3, 2.65, 17.0), Vector3(0, 1.43, 0), body)
	_add_box(Vector3(2.34, 0.18, 17.1), Vector3(0, 0.48, 0), dark)
	_add_box(Vector3(2.35, 0.16, 17.1), Vector3(0, 2.05, 0), dark)
	_add_box(Vector3(2.36, 0.13, 17.1), Vector3(0, 2.72, 0), dark)
	_add_box(Vector3(2.38, 0.18, 17.1), Vector3(0, 0.12, 0), dark)
	for z in range(-7, 8, 2):
		_add_box(Vector3(0.045, 0.92, 1.18), Vector3(side * -1.165, 1.55, float(z)), dark)
		_add_box(Vector3(0.035, 0.82, 1.04), Vector3(side * -1.19, 1.57, float(z)), glass)
		_add_box(Vector3(0.04, 0.84, 0.10), Vector3(side * -1.215, 1.57, float(z)), interior)
		_add_box(Vector3(0.045, 0.09, 1.18), Vector3(side * -1.20, 1.08, float(z)), body)
		_add_box(Vector3(0.045, 0.09, 1.18), Vector3(side * -1.20, 2.02, float(z)), body)
	_add_box(Vector3(0.055, 0.16, 16.8), Vector3(side * -1.205, 0.72, 0), light)
	for x in [-0.75, 0.75]:
		for z in [-6.0, -2.0, 2.0, 6.0]:
			_add_cylinder(0.30, 0.18, Vector3(x, 0.32, z), dark)
	# Interior furniture is visible through the glazed side windows.
	for z in [-5.0, -1.0, 3.0, 7.0]:
		_add_box(Vector3(0.72, 0.16, 0.72), Vector3(side * -0.58, 0.94, z), interior)
		_add_box(Vector3(0.72, 0.52, 0.12), Vector3(side * -0.58, 1.24, z + 0.30), interior)
	for z in [-6.0, 0.0, 6.0]:
		_add_cylinder(0.045, 1.75, Vector3(side * -0.42, 1.65, z), dark)
	_add_box(Vector3(1.0, 0.16, 0.08), Vector3(0, 2.82, -8.48), light)

func _add_box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	add_child(part)

func _add_cylinder(radius: float, height: float, at: Vector3, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	add_child(part)

func _material(color: Color, roughness_value: float, metallic_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	material.metallic = metallic_value
	return material

func pool_deactivate() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	visible = false

func pool_activate() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true

func reset_for_reuse(seed_value: int, side: float, dwell: float = 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var profile: Dictionary = TrainCatalog.get_passing_variant(train_variant)
	cruise_speed = rng.randf_range(float(profile["speed_min"]), float(profile["speed_max"]))
	phase_offset = rng.randf_range(0.0, 30.0)
	travel_direction = -1.0 if side < 0.0 else 1.0
	station_dwell = dwell
	position = Vector3(side * TRACK_X, 0.0, -35.0)
	sample_time(0.0)
