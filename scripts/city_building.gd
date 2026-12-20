extends Node3D
## Procedural city building. Repeated window geometry is batched in a MultiMesh.

func configure(width: float, height: float, depth: float, tint: Color, seed_value: int) -> void:
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, height, depth)
	body.mesh = box
	body.position.y = height * 0.5
	var wall := StandardMaterial3D.new()
	wall.albedo_color = tint
	wall.roughness = 0.9
	body.material_override = wall
	add_child(body)
	_add_batched_windows(width, height, depth, seed_value)

func _add_batched_windows(width: float, height: float, depth: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var transforms: Array[Transform3D] = []
	var rows := maxi(1, int(height / 2.8))
	var columns := maxi(1, int(width / 1.65))
	for row in range(rows):
		for column in range(columns):
			if rng.randf() < 0.18:
				continue
			var at := Vector3(
				-width * 0.5 + 0.8 + column * 1.5,
				1.1 + row * 2.2,
				depth * 0.5 + 0.04
			)
			transforms.append(Transform3D(Basis(), at))

	if transforms.is_empty():
		return
	var window_mesh := BoxMesh.new()
	window_mesh.size = Vector3(0.48, 0.72, 0.06)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = window_mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var windows := MultiMeshInstance3D.new()
	windows.multimesh = multimesh
	var window_material := StandardMaterial3D.new()
	window_material.albedo_color = Color(0.95, 0.72, 0.30)
	window_material.emission_enabled = true
	window_material.emission = Color(0.35, 0.20, 0.05)
	windows.material_override = window_material
	add_child(windows)
