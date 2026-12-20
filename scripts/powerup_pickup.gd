extends Area3D
## Collectible temporary ability pickup: magnet, shield, or boost.

var powerup_type := "magnet"
var collected := false
var network_id := ""
var base_height := 1.35

func configure(kind: String) -> void:
	powerup_type = kind

func _ready() -> void:
	base_height = position.y
	add_to_group("powerups")
	collision_layer = 4
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	var shape_node := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.72
	shape_node.shape = shape
	add_child(shape_node)
	var pickup := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.42
	mesh.height = 0.84
	pickup.mesh = mesh
	var material := StandardMaterial3D.new()
	match powerup_type:
		"magnet":
			material.albedo_color = Color(0.25, 0.75, 1.0)
			material.emission_enabled = true
			material.emission = Color(0.05, 0.3, 0.8)
		"shield":
			material.albedo_color = Color(0.35, 1.0, 0.55)
			material.emission_enabled = true
			material.emission = Color(0.05, 0.55, 0.18)
		"boost":
			material.albedo_color = Color(1.0, 0.45, 0.12)
			material.emission_enabled = true
			material.emission = Color(0.8, 0.12, 0.02)
	pickup.material_override = material
	add_child(pickup)

func _process(delta: float) -> void:
	rotate_y(delta * 2.8)
	position.y = base_height + sin(Time.get_ticks_msec() * 0.003) * 0.16

func _on_body_entered(body: Node3D) -> void:
	if collected or not body.is_in_group("players"):
		return
	collected = true
	var managers := get_tree().get_nodes_in_group("network_manager")
	if not managers.is_empty() and managers[0].room_active:
		managers[0].request_powerup_claim(network_id, powerup_type)
		return
	if body.has_method("apply_powerup"):
		body.apply_powerup(powerup_type)
	var segment := get_parent()
	var generator := segment.get_parent() if is_instance_valid(segment) else null
	if is_instance_valid(generator) and generator.has_method("release_gameplay_object"):
		generator.call("release_gameplay_object", self)
	else:
		queue_free()

func pool_deactivate() -> void:
	collected = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	remove_from_group("powerups")
	process_mode = Node.PROCESS_MODE_DISABLED
	visible = false

func pool_activate() -> void:
	collected = false
	base_height = position.y
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	set_deferred("collision_layer", 4)
	set_deferred("collision_mask", 1)
	add_to_group("powerups")
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
	network_id = ""
