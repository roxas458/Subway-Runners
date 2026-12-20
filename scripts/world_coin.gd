extends Area3D

var collected := false
var network_id := ""

func _ready() -> void:
	add_to_group("coins")
	collision_layer = 2
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	var shape_node := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.55
	shape_node.shape = shape
	add_child(shape_node)
	var mesh_node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.38
	mesh.bottom_radius = 0.38
	mesh.height = 0.12
	mesh.radial_segments = 24
	mesh_node.mesh = mesh
	mesh_node.rotation_degrees.x = 90
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.78, 0.12)
	material.metallic = 0.7
	material.roughness = 0.25
	mesh_node.material_override = material
	add_child(mesh_node)

func _process(delta: float) -> void:
	rotate_y(delta * 2.5)

func _on_body_entered(body: Node3D) -> void:
	if collected or not body.is_in_group("players"):
		return
	if body.has_method("try_collect_coin"):
		body.try_collect_coin(self)
	else:
		queue_free()

func pool_deactivate() -> void:
	collected = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	remove_from_group("coins")
	process_mode = Node.PROCESS_MODE_DISABLED
	visible = false

func pool_activate() -> void:
	collected = false
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	set_deferred("collision_layer", 2)
	set_deferred("collision_mask", 1)
	add_to_group("coins")
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
	network_id = ""
