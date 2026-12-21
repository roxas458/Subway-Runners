extends Node3D
## Decorative traffic moving along the avenue beside the running tracks.

var travel_speed := 7.0
var wrap_start := -32.0
var wrap_end := 0.0
var start_z := -20.0

func configure(seed_value: int, side: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	travel_speed = rng.randf_range(5.5, 9.0)
	position = Vector3(side * 11.1, 0.0, rng.randf_range(-30.0, -5.0))
	start_z = position.z
	_build_vehicle(rng.randi_range(0, 3))

func sample_time(seconds: float) -> void:
	position.z = wrap_start + fposmod(start_z - wrap_start + travel_speed * seconds, wrap_end - wrap_start)

func _build_vehicle(variant: int) -> void:
	var colors := [Color(0.82, 0.23, 0.12), Color(0.10, 0.40, 0.72), Color(0.88, 0.66, 0.18), Color(0.16, 0.48, 0.32)]
	var body_material := _material(colors[variant], 0.35, 0.18)
	var glass_material := _material(Color(0.08, 0.18, 0.26), 0.18, 0.32)
	var tire_material := _material(Color(0.035, 0.04, 0.05), 0.92, 0.0)
	_add_box(Vector3(1.35, 0.55, 2.45), Vector3(0, 0.55, 0), body_material)
	_add_box(Vector3(1.05, 0.42, 1.15), Vector3(0, 1.00, -0.10), glass_material)
	_add_box(Vector3(1.40, 0.12, 0.24), Vector3(0, 0.79, -1.12), body_material)
	for side in [-1.0, 1.0]:
		for z in [-0.78, 0.78]:
			var wheel := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.22
			cylinder.bottom_radius = 0.22
			cylinder.height = 0.13
			cylinder.radial_segments = 12
			wheel.mesh = cylinder
			wheel.position = Vector3(side * 0.66, 0.25, z)
			wheel.rotation.z = PI * 0.5
			wheel.material_override = tire_material
			add_child(wheel)
	_add_box(Vector3(0.28, 0.12, 0.08), Vector3(-0.43, 0.58, -1.24), _material(Color(1.0, 0.86, 0.55), 0.25, 0.0))
	_add_box(Vector3(0.28, 0.12, 0.08), Vector3(0.43, 0.58, -1.24), _material(Color(1.0, 0.86, 0.55), 0.25, 0.0))

func _add_box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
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

