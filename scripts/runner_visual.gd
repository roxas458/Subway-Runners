extends Node3D
## Procedural low-poly runner assembled from original primitive geometry.

var torso: MeshInstance3D
var head: MeshInstance3D
var left_arm: MeshInstance3D
var right_arm: MeshInstance3D
var left_leg: MeshInstance3D
var right_leg: MeshInstance3D
var board: MeshInstance3D
var run_time := 0.0
var mode := "run"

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

func _build_model() -> void:
	var jacket := _material(Color(0.06, 0.55, 0.82), 0.72)
	var dark := _material(Color(0.08, 0.10, 0.15), 0.82)
	var skin := _material(Color(0.78, 0.54, 0.38), 0.9)
	var accent := _material(Color(1.0, 0.72, 0.12), 0.55)

	torso = _part(BoxMesh.new(), Vector3(0.0, 1.02, 0.0), Vector3(0.66, 0.72, 0.34), jacket)
	head = _part(SphereMesh.new(), Vector3(0.0, 1.58, -0.015), Vector3(0.38, 0.42, 0.38), skin)
	var hair := _part(SphereMesh.new(), Vector3(0.0, 1.73, 0.0), Vector3(0.40, 0.23, 0.40), dark)
	var cap := _part(BoxMesh.new(), Vector3(0.0, 1.78, -0.07), Vector3(0.48, 0.10, 0.48), accent)
	cap.rotation.x = -0.12

	left_arm = _limb(Vector3(-0.43, 1.05, 0.0), jacket)
	right_arm = _limb(Vector3(0.43, 1.05, 0.0), jacket)
	left_leg = _limb(Vector3(-0.18, 0.43, 0.0), dark)
	right_leg = _limb(Vector3(0.18, 0.43, 0.0), dark)
	board = _part(BoxMesh.new(), Vector3(0.0, 0.10, 0.08), Vector3(0.72, 0.10, 1.25), accent)
	board.visible = false

func _limb(at: Vector3, material: Material) -> MeshInstance3D:
	var limb := _part(CapsuleMesh.new(), at, Vector3(0.22, 0.58, 0.22), material)
	return limb

func _part(mesh: PrimitiveMesh, at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	mesh.size = dimensions if mesh is BoxMesh else mesh.size
	if mesh is CapsuleMesh:
		mesh.radius = 0.12 * maxf(dimensions.x, dimensions.z) / 0.22
		mesh.height = dimensions.y
	elif mesh is SphereMesh:
		mesh.radius = 0.5
		mesh.height = 1.0
	node.mesh = mesh
	node.position = at
	node.material_override = material
	add_child(node)
	return node

func _material(color: Color, roughness_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	return material
