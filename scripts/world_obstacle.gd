extends StaticBody3D
## Configurable obstacle geometry. Overhead gates are intentionally slide-under hazards.

var obstacle_kind := "barrier"

func configure(kind: String) -> void:
	obstacle_kind = kind if ["barrier", "crate", "overhead_gate"].has(kind) else "barrier"

func _ready() -> void:
	add_to_group("hazards")
	var dimensions := Vector3(1.35, 1.3, 0.9)
	var center_y := 0.65
	var tint := Color(0.92, 0.31, 0.12)
	match obstacle_kind:
		"crate":
			dimensions = Vector3(1.15, 1.1, 1.15)
			center_y = 0.55
			tint = Color(0.62, 0.38, 0.20)
		"overhead_gate":
			dimensions = Vector3(1.55, 0.28, 0.95)
			center_y = 1.84
			tint = Color(0.95, 0.72, 0.16)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	shape_node.shape = shape
	shape_node.position.y = center_y
	add_child(shape_node)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh_node.mesh = mesh
	mesh_node.position.y = center_y
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = 0.08
	material.roughness = 0.72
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
