extends StaticBody3D
## Procedural train car obstacle. Variants use original generated geometry.

var train_variant := 0

func configure(variant: int) -> void:
	train_variant = clampi(variant, 0, 2)

func _ready() -> void:
	add_to_group("hazards")
	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(2.0, 2.7, 7.5)
	collision.shape = box_shape
	collision.position.y = 1.35
	add_child(collision)

	var body_colors := [Color(0.10, 0.34, 0.58), Color(0.48, 0.16, 0.12), Color(0.12, 0.40, 0.29)]
	var accent_colors := [Color(1.0, 0.72, 0.10), Color(0.92, 0.90, 0.82), Color(0.95, 0.55, 0.12)]
	_add_box(Vector3(2.0, 2.7, 7.5), Vector3(0, 1.35, 0), body_colors[train_variant])
	_add_box(Vector3(2.02, 0.22, 7.52), Vector3(0, 0.62, 0), accent_colors[train_variant])
	for side in [-1.0, 1.0]:
		for z in [-2.4, -0.8, 0.8, 2.4]:
			_add_window(Vector3(0.04, 0.68, 0.72), Vector3(side * 1.01, 1.78, z))
	_add_box(Vector3(1.1, 0.16, 0.08), Vector3(0, 2.0, -3.78), accent_colors[train_variant])
	_add_box(Vector3(1.5, 0.24, 0.18), Vector3(0, 2.72, 0), Color(0.12, 0.15, 0.19))
	_add_box(Vector3(0.82, 0.48, 0.08), Vector3(0, 1.95, -3.83), Color(0.10, 0.19, 0.27))
	_add_passenger_interior()
	for side in [-1.0, 1.0]:
		for z in [-2.7, -0.9, 0.9, 2.7]:
			_add_wheel(Vector3(side * 0.88, 0.38, z))
		_add_box(Vector3(0.10, 0.48, 0.12), Vector3(side * 1.04, 1.35, 0), Color(0.08, 0.10, 0.13))
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.24, 0.16, 0.08), Vector3(side * 0.68, 0.68, -3.84), Color(1.0, 0.84, 0.42))
		_add_box(Vector3(0.08, 0.78, 0.12), Vector3(side * 0.92, 1.30, -1.72), accent_colors[train_variant])
	if train_variant == 0:
		_add_box(Vector3(1.35, 0.30, 1.1), Vector3(0, 2.82, 0.4), Color(0.16, 0.19, 0.23))
		_add_box(Vector3(1.0, 0.10, 0.10), Vector3(0, 2.98, 0.4), accent_colors[train_variant])
	elif train_variant == 1:
		_add_box(Vector3(0.16, 0.55, 7.3), Vector3(0, 1.35, 0), accent_colors[train_variant])
		for z in [-2.7, 2.7]:
			_add_box(Vector3(1.8, 0.18, 0.16), Vector3(0, 2.82, z), Color(0.18, 0.20, 0.24))
	else:
		for z in [-2.2, 0.0, 2.2]:
			_add_box(Vector3(1.5, 0.26, 0.75), Vector3(0, 2.82, z), Color(0.16, 0.19, 0.22))
		_add_box(Vector3(0.12, 0.48, 7.3), Vector3(0, 1.32, 0), accent_colors[train_variant])

func _add_window(size: Vector3, at: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var window := MeshInstance3D.new()
	window.mesh = mesh
	window.position = at
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.10, 0.28, 0.38, 0.48)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.32
	glass.roughness = 0.16
	window.material_override = glass
	add_child(window)

func _add_passenger_interior() -> void:
	var seat := Color(0.52, 0.22, 0.16) if train_variant == 1 else Color(0.16, 0.34, 0.38)
	for side in [-1.0, 1.0]:
		for z in [-2.0, 0.0, 2.0]:
			_add_box(Vector3(0.54, 0.12, 0.62), Vector3(side * 0.58, 0.92, z), seat)
			_add_box(Vector3(0.54, 0.42, 0.10), Vector3(side * 0.58, 1.18, z + 0.25), seat)
	for z in [-2.6, 0.0, 2.6]:
		_add_box(Vector3(0.08, 1.35, 0.08), Vector3(0, 1.65, z), Color(0.48, 0.54, 0.58))
	_add_box(Vector3(0.12, 0.10, 6.8), Vector3(0, 2.52, 0), Color(0.68, 0.72, 0.75))

func _add_wheel(at: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.30
	mesh.bottom_radius = 0.30
	mesh.height = 0.18
	mesh.radial_segments = 16
	var wheel := MeshInstance3D.new()
	wheel.mesh = mesh
	wheel.position = at
	wheel.rotation.z = PI * 0.5
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.055, 0.065, 0.08)
	material.metallic = 0.35
	wheel.material_override = material
	add_child(wheel)

func _add_box(size: Vector3, at: Vector3, tint: Color) -> void:
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	mesh_node.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = 0.12
	mesh_node.material_override = material
	add_child(mesh_node)

func pool_deactivate() -> void:
	collision_layer = 0
	collision_mask = 0
	remove_from_group("hazards")
	process_mode = Node.PROCESS_MODE_DISABLED
	visible = false

func pool_activate() -> void:
	collision_layer = 1
	collision_mask = 1
	add_to_group("hazards")
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
