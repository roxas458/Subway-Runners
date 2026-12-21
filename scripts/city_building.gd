extends Node3D
## Procedural city architecture with layered facades, rooflines and batched windows.

var window_glow: StandardMaterial3D

func set_daylight(daylight: float) -> void:
	if is_instance_valid(window_glow):
		window_glow.emission_energy_multiplier = lerpf(1.4, 0.07, daylight)

func configure(width: float, height: float, depth: float, tint: Color, seed_value: int) -> void:
	var wall := StandardMaterial3D.new()
	wall.albedo_color = tint
	wall.roughness = 0.88
	var trim := StandardMaterial3D.new()
	trim.albedo_color = tint.darkened(0.28)
	trim.roughness = 0.72
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.12, 0.24, 0.34)
	glass.metallic = 0.18
	glass.roughness = 0.25
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, height, depth)
	body.mesh = box
	body.position.y = height * 0.5
	body.material_override = wall
	add_child(body)

	_add_box(Vector3(width + 0.32, 0.38, depth + 0.32), Vector3(0, 0.19, 0), trim)
	_add_box(Vector3(width + 0.38, 0.30, depth + 0.38), Vector3(0, height - 0.15, 0), trim)
	_add_box(Vector3(width + 0.18, 0.16, depth + 0.18), Vector3(0, height * 0.72, 0), trim)

	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.14, height, 0.16), Vector3(side * (width * 0.5 - 0.10), height * 0.5, -depth * 0.5 - 0.08), trim)

	_add_batched_windows(width, height, depth, seed_value)
	_add_facade_rhythm(width, height, depth, seed_value)
	_add_rooftop_detail(width, height, depth, seed_value)

func _add_facade_rhythm(width: float, height: float, depth: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 271
	var trim := _trim_material()
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color(0.82, 0.72, 0.54) if seed_value % 2 == 0 else Color(0.30, 0.66, 0.76)
	accent.roughness = 0.72
	for side in [-1.0, 1.0]:
		for column in range(2):
			var x: float = float(side) * (width * 0.5 - 0.28)
			var z := -depth * 0.5 + (float(column) + 0.5) * depth / 2.0
			_add_box(Vector3(0.12, height * 0.92, 0.16), Vector3(x, height * 0.5, z), trim)
		for floor_index in range(maxi(1, int(height / 4.0))):
			var y := 2.1 + float(floor_index) * 3.8
			if y < height - 0.5:
				_add_box(Vector3(width + 0.08, 0.09, depth + 0.08), Vector3(0, y, 0), trim)
	if rng.randf() > 0.35:
		var sign := MeshInstance3D.new()
		var sign_mesh := BoxMesh.new()
		sign_mesh.size = Vector3(width * 0.52, 0.72, 0.12)
		sign.mesh = sign_mesh
		sign.position = Vector3(0, minf(height - 1.0, 3.1), depth * 0.5 + 0.12)
		sign.material_override = accent
		add_child(sign)

func _add_batched_windows(width: float, height: float, depth: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var dark_windows: Array[Transform3D] = []
	var lit_windows: Array[Transform3D] = []
	var rows := maxi(1, int(height / 2.8))
	var columns := maxi(1, int(width / 1.55))
	var side_columns := maxi(1, int(depth / 2.2))
	for row in range(rows):
		var y := 1.05 + row * 2.2
		for side in [-1.0, 1.0]:
			for column in range(columns):
				var x := -width * 0.5 + 0.82 + column * 1.42
				var at := Vector3(x, y, side * (depth * 0.5 + 0.045))
				var target := lit_windows if rng.randf() < 0.28 else dark_windows
				target.append(Transform3D(Basis(), at))
			# Long facades facing the railway are now populated as well.
			for column in range(side_columns):
				var z := -depth * 0.5 + (float(column) + 0.5) * depth / float(side_columns)
				var at := Vector3(side * (width * 0.5 + 0.045), y, z)
				var target := lit_windows if rng.randf() < 0.28 else dark_windows
				target.append(Transform3D(Basis(Vector3.UP, PI * 0.5), at))
	var window_mesh := BoxMesh.new()
	window_mesh.size = Vector3(0.86, 0.98, 0.06)
	var dark_material := StandardMaterial3D.new()
	dark_material.albedo_color = Color(0.12, 0.25, 0.34)
	dark_material.roughness = 0.28
	dark_material.metallic = 0.15
	window_glow = StandardMaterial3D.new()
	window_glow.albedo_color = Color(0.50, 0.42, 0.29)
	window_glow.emission_enabled = true
	window_glow.emission = Color(1.0, 0.68, 0.32)
	_make_window_batch(window_mesh, dark_material, dark_windows)
	_make_window_batch(window_mesh, window_glow, lit_windows)

func _make_window_batch(mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var windows := MultiMeshInstance3D.new()
	windows.multimesh = multimesh
	windows.material_override = material
	add_child(windows)

func _add_rooftop_detail(width: float, height: float, depth: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 991
	var unit := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.42
	cylinder.bottom_radius = 0.48
	cylinder.height = 1.1
	unit.mesh = cylinder
	unit.position = Vector3(rng.randf_range(-width * 0.22, width * 0.22), height + 0.55, rng.randf_range(-depth * 0.2, depth * 0.2))
	unit.material_override = _trim_material()
	add_child(unit)
	for x in [-0.38, 0.38]:
		_add_box(Vector3(0.12, 0.65, 0.12), Vector3(unit.position.x + x, height + 0.85, unit.position.z), _trim_material())

func _add_box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	add_child(part)

func _trim_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.17, 0.22, 0.29)
	material.metallic = 0.12
	material.roughness = 0.72
	return material

