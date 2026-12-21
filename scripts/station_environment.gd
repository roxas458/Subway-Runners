extends Node3D
## Modular procedural metro platform set used on selected endless-runner segments.

var platform_material: StandardMaterial3D
var trim_material: StandardMaterial3D
var metal_material: StandardMaterial3D
var glass_material: StandardMaterial3D
var sign_material: StandardMaterial3D
var light_material: StandardMaterial3D
const StationCatalog = preload("res://scripts/gameplay/station_catalog.gd")
var station_variant := 0
var _box_batches: Dictionary = {}

func configure(seed_value: int, variant: int = 0) -> void:
	station_variant = posmod(variant, StationCatalog.STATIONS.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var definition := StationCatalog.get_definition(station_variant)
	set_meta("station_id", definition["id"])
	var palette: Array = definition["colors"]
	platform_material = _material(palette[rng.randi_range(0, palette.size() - 1)], 0.86, 0.0)
	trim_material = _material(Color(0.82, 0.78, 0.66), 0.72, 0.08)
	metal_material = _material(Color(0.12, 0.16, 0.20), 0.34, 0.72)
	glass_material = _material(Color(0.12, 0.30, 0.40, 0.72), 0.18, 0.28)
	sign_material = _material(Color(0.035, 0.18, 0.24), 0.45, 0.12)
	light_material = _material(Color(0.98, 0.82, 0.55), 0.24, 0.0)
	light_material.emission_enabled = true
	light_material.emission = Color(0.95, 0.63, 0.28)
	_build_platform(-1.0, rng)
	_build_platform(1.0, rng)
	_build_station_sign(rng)
	match station_variant:
		0:
			_build_overhead_bridge()
		1:
			_build_tunnel_arches()
		2:
			_build_terminal_roof()
		3:
			_build_open_air_platform()
		4:
			_build_interchange_concourse()
		5:
			_build_freight_depot()
	_flush_box_batches()

func _build_platform(side: float, rng: RandomNumberGenerator) -> void:
	var x := side * 5.55
	_add_box(Vector3(2.15, 0.34, 34.0), Vector3(x, 0.08, -18.0), platform_material)
	_add_box(Vector3(2.18, 0.12, 34.0), Vector3(x, 0.30, -18.0), trim_material)
	_add_box(Vector3(0.22, 0.055, 33.5), Vector3(side * 4.62, 0.39, -18.0), _material(Color(0.95, 0.72, 0.18), 0.7, 0.0))
	if station_variant not in [1, 3, 5]:
		_add_box(Vector3(3.0, 0.24, 31.0), Vector3(side * 5.65, 4.45, -18.0), metal_material)
		_add_box(Vector3(2.82, 0.06, 30.7), Vector3(side * 5.65, 4.32, -18.0), glass_material)
	for z in [-3.5, -11.0, -19.0, -27.0, -33.0]:
		_add_box(Vector3(0.16, 4.1, 0.18), Vector3(side * 6.95, 2.25, z), metal_material)
		_add_box(Vector3(0.22, 0.10, 0.22), Vector3(side * 6.95, 4.38, z), trim_material)
	for z in [-8.0, -23.0]:
		_add_bench(Vector3(side * 5.55, 0.52, z))
	_add_box(Vector3(0.55, 0.92, 0.48), Vector3(side * 5.65, 0.76, -15.0), metal_material)
	_add_box(Vector3(0.58, 0.10, 0.52), Vector3(side * 5.65, 1.24, -15.0), trim_material)
	_add_box(Vector3(0.14, 0.55, 0.14), Vector3(side * 5.65, 1.55, -15.0), metal_material)
	_add_box(Vector3(1.55, 0.16, 0.12), Vector3(side * 5.65, 1.88, -15.0), sign_material)
	var direction := Label3D.new()
	direction.text = "PLATFORM  %d" % (1 if side < 0.0 else 2)
	direction.font_size = 30
	direction.pixel_size = 0.008
	direction.position = Vector3(side * 5.65, 1.90, -15.0)
	direction.modulate = Color(0.92, 0.96, 1.0)
	add_child(direction)
	for z in [-5.0, -13.0, -21.0, -29.0]:
		var lamp := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.65, 0.07, 0.32)
		lamp.mesh = mesh
		lamp.position = Vector3(side * 5.65, 4.18, z)
		lamp.material_override = light_material
		add_child(lamp)
		if z == -5.0 or z == -21.0:
			var glow := OmniLight3D.new()
			glow.position = Vector3(side * 5.65, 3.95, z)
			glow.light_color = Color(1.0, 0.78, 0.52)
			glow.light_energy = 0.65
			glow.omni_range = 5.5
			glow.shadow_enabled = false
			add_child(glow)

func _build_station_sign(_rng: RandomNumberGenerator) -> void:
	_add_box(Vector3(3.5, 1.15, 0.18), Vector3(0, 5.35, -13.0), sign_material)
	var title := Label3D.new()
	title.text = str(StationCatalog.get_definition(station_variant)["name"])
	title.font_size = 48
	title.pixel_size = 0.009
	title.position = Vector3(0, 5.28, -12.88)
	title.modulate = Color(0.82, 0.94, 1.0)
	add_child(title)
	_add_box(Vector3(3.7, 0.08, 0.24), Vector3(0, 4.74, -13.0), trim_material)

func _build_overhead_bridge() -> void:
	_add_box(Vector3(14.5, 0.42, 2.2), Vector3(0, 7.0, -31.0), metal_material)
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.28, 7.0, 0.28), Vector3(side * 6.8, 3.5, -31.0), metal_material)
	_add_box(Vector3(13.7, 0.12, 1.7), Vector3(0, 7.27, -31.0), trim_material)

func _build_tunnel_arches() -> void:
	var arch_material := _material(Color(0.24, 0.29, 0.34), 0.72, 0.22)
	for z in [-3.0, -11.0, -19.0, -27.0, -34.0]:
		_add_box(Vector3(14.0, 0.28, 0.36), Vector3(0, 7.2, z), arch_material)
		for side in [-1.0, 1.0]:
			_add_box(Vector3(0.28, 7.0, 0.36), Vector3(side * 6.85, 3.65, z), arch_material)
	_add_box(Vector3(13.5, 0.18, 33.0), Vector3(0, 7.38, -18.0), arch_material)

func _build_terminal_roof() -> void:
	_add_box(Vector3(15.0, 0.42, 33.0), Vector3(0, 8.0, -18.0), metal_material)
	for side in [-1.0, 1.0]:
		for z in [-4.0, -12.0, -20.0, -28.0]:
			_add_box(Vector3(0.24, 7.8, 0.24), Vector3(side * 6.8, 3.9, z), metal_material)
	for z in [-8.0, -18.0, -28.0]:
		_add_box(Vector3(14.2, 0.12, 0.20), Vector3(0, 7.72, z), trim_material)

func _build_open_air_platform() -> void:
	var canopy := _material(Color(0.18, 0.25, 0.31), 0.48, 0.52)
	for side in [-1.0, 1.0]:
		for z in [-6.0, -18.0, -30.0]:
			_add_box(Vector3(0.22, 5.4, 0.22), Vector3(side * 6.7, 2.7, z), metal_material)
			_add_box(Vector3(3.2, 0.18, 3.8), Vector3(side * 5.5, 5.45, z), canopy)
	_add_box(Vector3(0.18, 0.12, 32.0), Vector3(0.0, 5.1, -18.0), trim_material)

func _build_interchange_concourse() -> void:
	var concourse := _material(Color(0.16, 0.20, 0.25), 0.68, 0.18)
	_add_box(Vector3(13.8, 0.32, 34.0), Vector3(0.0, 7.8, -18.0), concourse)
	for z in [-5.0, -13.0, -21.0, -29.0]:
		for side in [-1.0, 1.0]:
			_add_box(Vector3(0.55, 7.4, 0.65), Vector3(side * 3.9, 3.7, z), metal_material)
	for side in [-1.0, 1.0]:
		_add_box(Vector3(2.2, 0.14, 0.28), Vector3(side * 5.1, 6.8, -18.0), sign_material)
		_add_box(Vector3(2.3, 0.08, 0.32), Vector3(side * 5.1, 6.68, -18.0), trim_material)

func _build_freight_depot() -> void:
	var cargo := _material(Color(0.62, 0.31, 0.14), 0.8, 0.12)
	for side in [-1.0, 1.0]:
		for z in [-6.0, -18.0, -30.0]:
			_add_box(Vector3(1.25, 1.3, 2.4), Vector3(side * 5.55, 1.0, z), cargo)
			_add_box(Vector3(1.35, 0.10, 2.5), Vector3(side * 5.55, 1.7, z), metal_material)
		_add_box(Vector3(0.20, 0.20, 30.0), Vector3(side * 6.6, 5.0, -18.0), metal_material)
	for z in [-8.0, -28.0]:
		_add_box(Vector3(14.0, 0.35, 0.45), Vector3(0, 6.6, z), metal_material)
		for side in [-1.0, 1.0]:
			_add_box(Vector3(0.35, 6.6, 0.35), Vector3(side * 6.8, 3.3, z), metal_material)

func _add_bench(at: Vector3) -> void:
	_add_box(Vector3(1.25, 0.12, 0.42), at, trim_material)
	_add_box(Vector3(1.25, 0.48, 0.10), at + Vector3(0, 0.30, 0.16), metal_material)
	for x in [-0.48, 0.48]:
		_add_box(Vector3(0.10, 0.48, 0.10), at + Vector3(x, -0.05, 0), metal_material)

func _add_box(size: Vector3, at: Vector3, material: Material) -> void:
	var key := "%s:%s" % [str(size), str(material.get_instance_id())]
	if not _box_batches.has(key):
		_box_batches[key] = {"size": size, "material": material, "positions": []}
	_box_batches[key]["positions"].append(at)

func _flush_box_batches() -> void:
	for batch in _box_batches.values():
		var mesh := BoxMesh.new()
		mesh.size = batch["size"]
		var positions: Array = batch["positions"]
		if positions.size() == 1:
			var part := MeshInstance3D.new()
			part.mesh = mesh
			part.position = positions[0]
			part.material_override = batch["material"]
			add_child(part)
		else:
			var data := MultiMesh.new()
			data.transform_format = MultiMesh.TRANSFORM_3D
			data.mesh = mesh
			data.instance_count = positions.size()
			for index in range(positions.size()):
				data.set_instance_transform(index, Transform3D(Basis(), positions[index]))
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = data
			instance.material_override = batch["material"]
			add_child(instance)
	_box_batches.clear()

func _material(color: Color, roughness_value: float, metallic_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	material.metallic = metallic_value
	return material

