extends CharacterBody3D

signal coin_collected(coin_id: String)
signal crashed
signal powerup_changed(kind: String, seconds_left: float)

const RunnerVisual = preload("res://scripts/runner_visual.gd")
const RunnerMovement = preload("res://scripts/gameplay/runner_movement.gd")
const CollisionSystem = preload("res://scripts/gameplay/collision_system.gd")
const RunnerInput = preload("res://scripts/gameplay/runner_input.gd")
const CoinSystem = preload("res://scripts/gameplay/coin_system.gd")
const PowerUpSystem = preload("res://scripts/gameplay/powerup_system.gd")

var lane := 1
var base_speed := 13.0
var forward_speed := 13.0
var sliding := false
var alive := true
var visual: Node3D
var camera: Camera3D
var body_shape: CollisionShape3D
var input_module: Node
var coin_system: Node
var powerup_system: Node
var movement_system: Node
var collision_system: Node
var displayed_powerup: String:
	get:
		return powerup_system.active_kind() if is_instance_valid(powerup_system) else ""
var network_authoritative := false
var network_jump_requested := false
var network_slide_requested := false

func _ready() -> void:
	name = "Runner"
	add_to_group("players")
	collision_layer = 1
	collision_mask = 1
	input_module = RunnerInput.new()
	input_module.name = "RunnerInput"
	add_child(input_module)
	coin_system = CoinSystem.new()
	coin_system.name = "CoinSystem"
	add_child(coin_system)
	coin_system.configure(self)
	coin_system.coin_collected.connect(func(coin_id: String) -> void: coin_collected.emit(coin_id))
	powerup_system = PowerUpSystem.new()
	powerup_system.name = "PowerUpSystem"
	add_child(powerup_system)
	powerup_system.changed.connect(func(kind: String, seconds_left: float) -> void: powerup_changed.emit(kind, seconds_left))
	movement_system = RunnerMovement.new()
	movement_system.name = "RunnerMovement"
	add_child(movement_system)
	collision_system = CollisionSystem.new()
	collision_system.name = "CollisionSystem"
	add_child(collision_system)
	_build_character()
	movement_system.configure(self, body_shape, visual)
	collision_system.configure(self, movement_system, powerup_system)
	movement_system.crashed.connect(func() -> void: alive = false)
	collision_system.runner_crashed.connect(func() -> void: crashed.emit())
	_build_camera()

func _physics_process(delta: float) -> void:
	if not alive:
		return
	var commands: Dictionary = input_module.consume_commands()
	var lane_delta := int(commands.get("lane_delta", 0))
	if lane_delta != 0:
		movement_system.set_lane_delta(lane_delta)
	if network_authoritative:
		if bool(commands.get("jump", false)) and not sliding:
			network_jump_requested = true
		if bool(commands.get("slide", false)) and not sliding:
			network_slide_requested = true
		_sync_movement_state()
		_update_camera()
		return

	powerup_system.tick(delta)
	forward_speed = base_speed * (1.45 if powerup_system.is_boost_active() else 1.0)
	movement_system.set_forward_speed(forward_speed)
	if powerup_system.is_magnet_active():
		coin_system.attract_nearby(delta)
	movement_system.tick(delta, commands)
	collision_system.resolve_motion_collisions()
	_sync_movement_state()
	_update_camera()

func _sync_movement_state() -> void:
	lane = movement_system.lane
	sliding = movement_system.sliding
	forward_speed = movement_system.forward_speed

func _update_camera() -> void:
	if camera:
		var target_position := Vector3(0, 4.45, 8.8)
		camera.position = camera.position.lerp(target_position, 1.0 - exp(-7.5 * get_physics_process_delta_time()))
		var look_target := global_position + Vector3(0, 1.15, -5.8)
		camera.look_at(look_target, Vector3.UP)
		camera.fov = lerpf(camera.fov, 63.0 + minf(forward_speed - 13.0, 7.0) * 0.45, 1.0 - exp(-4.0 * get_physics_process_delta_time()))

func consume_network_input() -> Dictionary:
	var input_state := {
		"lane": lane,
		"jump": network_jump_requested,
		"slide": network_slide_requested
	}
	network_jump_requested = false
	network_slide_requested = false
	return input_state

func apply_authoritative_state(position: Vector3, authoritative_velocity: Vector3, authoritative_lane: int, animation: String, powerup: String, seconds_left: float, speed: float, is_sliding: bool) -> void:
	global_position = position
	velocity = authoritative_velocity
	movement_system.apply_authoritative_state(authoritative_lane, speed, is_sliding, animation)
	_sync_movement_state()
	powerup_system.apply_authoritative_state(powerup, seconds_left)
	_update_camera()

func try_collect_coin(coin: Area3D) -> void:
	coin_system.try_collect(coin)

func apply_skin(jacket_color: Color, accent_color: Color) -> void:
	if is_instance_valid(visual):
		visual.apply_skin(jacket_color, accent_color)

func apply_character_style(style_id: String) -> void:
	if is_instance_valid(visual) and visual.has_method("apply_character_style"):
		visual.apply_character_style(style_id)

func set_base_speed(value: float) -> void:
	base_speed = clampf(value, 13.0, 25.0)
	if is_instance_valid(movement_system):
		movement_system.set_forward_speed(base_speed)

func apply_powerup(kind: String) -> void:
	powerup_system.activate(kind)

func _powerup_seconds_left() -> float:
	return powerup_system.seconds_left() if is_instance_valid(powerup_system) else 0.0

func _build_character() -> void:
	body_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.65
	body_shape.shape = capsule
	body_shape.position.y = 0.83
	add_child(body_shape)
	visual = RunnerVisual.new()
	add_child(visual)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 63.0
	add_child(camera)
	camera.position = Vector3(0, 4.45, 8.8)
	camera.look_at(global_position + Vector3(0, 1.15, -5.8), Vector3.UP)

