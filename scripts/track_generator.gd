extends Node3D

const SEGMENT_LENGTH := 36.0
const SEGMENT_COUNT := 8
const LANE_WIDTH := 2.4
const Obstacle = preload("res://scripts/world_obstacle.gd")
const Coin = preload("res://scripts/world_coin.gd")

var segments: Array[Node3D] = []
var next_z := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	for i in SEGMENT_COUNT:
		_create_segment(-float(i) * SEGMENT_LENGTH)

func update_ahead(player_z: float) -> void:
	while next_z > player_z - SEGMENT_LENGTH * 5.0:
		_create_segment(next_z)
		if segments.size() > SEGMENT_COUNT + 2:
			segments.pop_front().queue_free()

func _create_segment(z_position: float) -> void:
	var segment := Node3D.new()
	segment.position.z = z_position
	add_child(segment)
	segments.append(segment)
	var ground_body := StaticBody3D.new()
	ground_body.position = Vector3(0, -0.15, -SEGMENT_LENGTH / 2.0)
	segment.add_child(ground_body)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(9.0, 0.3, SEGMENT_LENGTH)
	ground_shape.shape = ground_box
	ground_body.add_child(ground_shape)
	var ground := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = ground_box.size
	ground.mesh = box
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.20, 0.23, 0.28)
	ground.material_override = ground_mat
	ground_body.add_child(ground)
	for lane_index in range(3):
		var rail := MeshInstance3D.new()
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(0.08, 0.04, SEGMENT_LENGTH)
		rail.mesh = rail_mesh
		rail.position = Vector3((lane_index - 1) * LANE_WIDTH, 0.03, -SEGMENT_LENGTH / 2.0)
		var rail_mat := StandardMaterial3D.new()
		rail_mat.albedo_color = Color(0.72, 0.76, 0.82)
		rail.material_override = rail_mat
		segment.add_child(rail)
	for _i in range(3):
		var obstacle := Obstacle.new()
		var obstacle_lane := rng.randi_range(0, 2)
		obstacle.position = Vector3((obstacle_lane - 1) * LANE_WIDTH, 0.65, -rng.randf_range(8.0, SEGMENT_LENGTH - 3.0))
		segment.add_child(obstacle)
	for coin_index in range(5):
		var coin := Coin.new()
		var coin_lane := rng.randi_range(0, 2)
		coin.position = Vector3((coin_lane - 1) * LANE_WIDTH, 1.15, -12.0 - coin_index * 2.0)
		segment.add_child(coin)
	next_z = z_position - SEGMENT_LENGTH
