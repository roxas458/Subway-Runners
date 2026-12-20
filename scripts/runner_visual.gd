extends Node3D
## Procedural low-poly runner assembled from original primitive geometry.

var torso: MeshInstance3D
var head: MeshInstance3D
var left_arm: MeshInstance3D
var right_arm: MeshInstance3D
var left_leg: MeshInstance3D
var right_leg: MeshInstance3D
var run_time := 0.0
var mode := "run"
var jacket_material: StandardMaterial3D
var accent_material: StandardMaterial3D

func _ready() -> void:
	_build_model()

func _process(delta: float) -> void:
	run_time += delta
	if mode == "run":
		var swing := sin(run_time * 12.0) * 0.62
		left_leg.rotation.x = swing
		right_leg.rotation.x = -swing
		left_arm.rotation.x = -swing * 0.72
		right_arm.rotation.x = swing * 0.72
		torso.position.y = 1.02 + absf(sin(run_time * 12.0)) * 0.035
	elif mode == "jump":
		left_arm.rotation.x = -2.35
		right_arm.rotation.x = -2.35
		left_leg.rotation.x = -0.25
		right_leg.rotation.x = 0.35
	elif mode == "slide":
		torso.rotation.x = -0.85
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
		torso.position.y = 1.02
		left_leg.rotation = Vector3.ZERO
		right_leg.rotation = Vector3.ZERO
		left_arm.rotation = Vector3.ZERO
		right_arm.rotation = Vector3.ZERO
	elif mode == "slide":
		torso.position.y = 0.72

func apply_skin(jacket_color: Color, accent_color: Color) -> void:
	if is_instance_valid(jacket_material):
		jacket_material.albedo_color = jacket_color
	if is_instance_valid(accent_material):
		accent_material.albedo_color = accent_color

func _build_model() -> void:
	jacket_material = _material(Color(0.06, 0.55, 0.82), 0.72)
	var dark := _material(Color(0.08, 0.10, 0.15), 0.82)
	var skin := _material(Color(0.78, 0.54, 0.38), 0.9)
	accent_material = _material(Color(1.0, 0.72, 0.12), 0.55)

	torso = _part(BoxMesh.new(), Vector3(0, 1.02, 0), Vector3(0.66, 0.72, 0.34), jacket_material)
	head = _part(SphereMesh.new(), Vector3(0, 1.58, -0.015), Vector3(0.38, 0.42, 0.38), skin)
	_part(SphereMesh.new(), Vector3(0, 1.73, 0), Vector3(0.40, 0.23, 0.40), dark)
	_part(BoxMesh.new(), Vector3(0, 1.78, -0.07), Vector3(0.48, 0.10, 0.48), accent_material)
	left_arm = _limb(Vector3(-0.43, 1.05, 0), jacket_material)
	right_arm = _limb(Vector3(0.43, 1.05, 0), jacket_material)
	left_leg = _limb(Vector3(-0.18, 0.43, 0), dark)
	right_leg = _limb(Vector3(0.18, 0.43, 0), dark)

func _limb(at: Vector3, material: Material) -> MeshInstance3D:
	return _part(CapsuleMesh.new(), at, Vector3(0.22, 0.58, 0.22), material)

func _part(mesh: PrimitiveMesh, at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = dimensions
	elif mesh is CapsuleMesh:
		(mesh as CapsuleMesh).radius = dimensions.x * 0.5
		(mesh as CapsuleMesh).height = dimensions.y
	elif mesh is SphereMesh:
		(mesh as SphereMesh).radius = 0.5
		(mesh as SphereMesh).height = 1.0
	var node := MeshInstance3D.new()
	node.mesh = mesh
	if mesh is SphereMesh:
		node.scale = dimensions
	node.position = at
	node.material_override = material
	add_child(node)
	return node

func _material(color: Color, roughness_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	return material
