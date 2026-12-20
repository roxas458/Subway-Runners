extends Node3D
## Original stylized runner assembled from smooth low-poly meshes.

var torso: MeshInstance3D
var head: MeshInstance3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var run_time := 0.0
var mode := "run"
var jacket_material: StandardMaterial3D
var accent_material: StandardMaterial3D
var dark_material: StandardMaterial3D
var shoe_material: StandardMaterial3D

func _ready() -> void:
	_build_model()

func _process(delta: float) -> void:
	run_time += delta
	if mode == "run":
		var swing := sin(run_time * 12.0) * 0.58
		left_leg.rotation.x = swing
		right_leg.rotation.x = -swing
		left_arm.rotation.x = -swing * 0.82
		right_arm.rotation.x = swing * 0.82
		torso.position.y = 1.03 + absf(sin(run_time * 12.0)) * 0.035
	elif mode == "jump":
		left_arm.rotation.x = -2.15
		right_arm.rotation.x = -2.15
		left_leg.rotation.x = -0.35
		right_leg.rotation.x = 0.48
	elif mode == "slide":
		torso.position.y = 0.70
		torso.rotation.x = -0.82
		left_arm.rotation.x = -0.35
		right_arm.rotation.x = -0.35
		left_leg.rotation.x = 0.9
		right_leg.rotation.x = 0.9

func set_mode(next_mode: String) -> void:
	if mode == next_mode:
		return
	mode = next_mode
	if mode == "run":
		torso.rotation = Vector3.ZERO
		torso.position.y = 1.03
		left_leg.rotation = Vector3.ZERO
		right_leg.rotation = Vector3.ZERO
		left_arm.rotation = Vector3.ZERO
		right_arm.rotation = Vector3.ZERO
	elif mode == "slide":
		torso.position.y = 0.70

func apply_skin(jacket_color: Color, accent_color: Color) -> void:
	if is_instance_valid(jacket_material):
		jacket_material.albedo_color = jacket_color
	if is_instance_valid(accent_material):
		accent_material.albedo_color = accent_color

func _build_model() -> void:
	jacket_material = _material(Color(0.06, 0.55, 0.82), 0.72)
	dark_material = _material(Color(0.075, 0.09, 0.14), 0.82)
	shoe_material = _material(Color(0.94, 0.95, 0.98), 0.48)
	var skin := _material(Color(0.78, 0.54, 0.38), 0.9)
	accent_material = _material(Color(1.0, 0.72, 0.12), 0.55)

	# Rounded hoodie torso and neck.
	torso = _capsule_part(Vector3(0, 1.04, 0), 0.34, 0.82, jacket_material)
	_sphere_part(Vector3(0, 1.48, 0), Vector3(0.16, 0.15, 0.16), skin)
	head = _sphere_part(Vector3(0, 1.72, -0.015), Vector3(0.31, 0.35, 0.29), skin)

	# Hair, cap brim and a small front-facing emblem.
	_sphere_part(Vector3(0, 1.94, 0.015), Vector3(0.32, 0.18, 0.30), dark_material)
	_box_part(Vector3(0, 1.91, -0.27), Vector3(0.42, 0.045, 0.20), accent_material)
	_box_part(Vector3(0, 1.94, -0.31), Vector3(0.12, 0.08, 0.035), shoe_material)
	_sphere_part(Vector3(-0.105, 1.73, -0.275), Vector3(0.035, 0.045, 0.025), dark_material)
	_sphere_part(Vector3(0.105, 1.73, -0.275), Vector3(0.035, 0.045, 0.025), dark_material)

	# Hoodie pocket, drawstrings and backpack add a readable silhouette.
	_box_part(Vector3(0, 0.96, -0.19), Vector3(0.34, 0.19, 0.045), accent_material)
	_box_part(Vector3(0.0, 1.12, 0.20), Vector3(0.42, 0.48, 0.22), dark_material)
	_box_part(Vector3(-0.12, 1.47, 0.20), Vector3(0.06, 0.18, 0.08), accent_material)
	_box_part(Vector3(0.12, 1.47, 0.20), Vector3(0.06, 0.18, 0.08), accent_material)

	left_arm = _make_limb_pivot(Vector3(-0.39, 1.31, 0), jacket_material, skin, shoe_material, true)
	right_arm = _make_limb_pivot(Vector3(0.39, 1.31, 0), jacket_material, skin, shoe_material, true)
	left_leg = _make_limb_pivot(Vector3(-0.17, 0.64, 0), dark_material, skin, shoe_material, false)
	right_leg = _make_limb_pivot(Vector3(0.17, 0.64, 0), dark_material, skin, shoe_material, false)

func _make_limb_pivot(at: Vector3, material: Material, hand_material: Material, foot_material: Material, is_arm: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	add_child(pivot)
	var length := 0.48 if is_arm else 0.48
	var radius := 0.115 if is_arm else 0.13
	var limb := _capsule_mesh(radius, length, material)
	limb.position.y = -length * 0.42
	pivot.add_child(limb)
	if is_arm:
		var hand := _sphere_part_local(pivot, Vector3(0, -0.78, -0.015), Vector3(0.115, 0.12, 0.12), hand_material)
	else:
		var shoe := _sphere_part_local(pivot, Vector3(0, -0.72, -0.10), Vector3(0.17, 0.12, 0.25), foot_material)
		shoe.rotation.x = 0.0
	return pivot

func _capsule_part(at: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
	var part := _capsule_mesh(radius, height, material)
	part.position = at
	add_child(part)
	return part

func _capsule_mesh(radius: float, height: float, material: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 6
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	return part

func _sphere_part(at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var part := _sphere_mesh(dimensions, material)
	part.position = at
	add_child(part)
	return part

func _sphere_part_local(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var part := _sphere_mesh(dimensions, material)
	part.position = at
	parent.add_child(part)
	return part

func _sphere_mesh(dimensions: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.scale = dimensions
	part.material_override = material
	return part

func _box_part(at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	add_child(part)
	return part

func _material(color: Color, roughness_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	return material
