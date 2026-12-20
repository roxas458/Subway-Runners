extends Node3D
## Simple procedural city block. All geometry is original and generated at runtime.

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

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var window_material := StandardMaterial3D.new()
	window_material.albedo_color = Color(0.95, 0.72, 0.30)
	window_material.emission_enabled = true
	window_material.emission = Color(0.35, 0.20, 0.05)
	for floor_index in range(maxi(1, int(height / 2.2))):
		for column in range(maxi(1, int(width / 1.5))):
			if rng.randf() < 0.18:
				continue
			var window := MeshInstance3D.new()
			var pane := BoxMesh.new()
			pane.size = Vector3(0.48, 0.72, 0.06)
			window.mesh = pane
			window.position = Vector3(-width * 0.5 + 0.8 + column * 1.5, 1.1 + floor_index * 2.2, -depth * 0.5 - 0.04)
			window.material_override = window_material
			add_child(window)
