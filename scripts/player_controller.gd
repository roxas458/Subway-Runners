extends CharacterBody3D

signal coin_collected(coin_id: String)
signal crashed
signal powerup_changed(kind: String, seconds_left: float)

const RunnerVisual = preload("res://scripts/runner_visual.gd")
const LANE_WIDTH := 2.4
const GRAVITY := 24.0
const JUMP_VELOCITY := 9.0
const LANE_SMOOTHING := 13.0
const RunnerInput = preload("res://scripts/gameplay/runner_input.gd")
const CoinSystem = preload("res://scripts/gameplay/coin_system.gd")
const PowerUpSystem = preload("res://scripts/gameplay/powerup_system.gd")

var lane := 1
var base_speed := 13.0
var forward_speed := 13.0
var sliding := false
var slide_timer := 0.0
var alive := true
var visual: Node3D
var camera: Camera3D
var body_shape: CollisionShape3D
var input_module: Node
var coin_system: Node
var powerup_system: Node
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
	_build_character()
	_build_camera()

func _physics_process(delta: float) -> void:
	if not alive:
		return
	var commands: Dictionary = input_module.consume_commands()
	var lane_delta := int(commands.get("lane_delta", 0))
	if lane_delta != 0:
		lane = clampi(lane + lane_delta, 0, 2)
	if network_authoritative:
		if bool(commands.get("jump", false)) and not sliding:
			network_jump_requested = true
		if bool(commands.get("slide", false)) and not sliding:
			network_slide_requested = true
		_update_camera()
		return

	powerup_system.tick(delta)
	forward_speed = base_speed * (1.45 if powerup_system.is_boost_active() else 1.0)
	if powerup_system.is_magnet_active():
		coin_system.attract_nearby(delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	velocity.z = -forward_speed
	global_position.x = move_toward(global_position.x, float(lane - 1) * LANE_WIDTH, LANE_SMOOTHING * delta)

	if bool(commands.get("jump", false)) and is_on_floor() and not sliding:
		velocity.y = JUMP_VELOCITY
		visual.set_mode("jump")
	if bool(commands.get("slide", false)) and is_on_floor() and not sliding:
		_start_slide()
	if sliding:
		slide_timer -= delta
		if slide_timer <= 0.0:
			_stop_slide()
	elif is_on_floor():
		visual.set_mode("run")

	move_and_slide()
	for index in get_slide_collision_count():
		var collider := get_slide_collision(index).get_collider()
		if collider and collider.is_in_group("hazards"):
			if powerup_system.consume_shield():
				if collider is Node:
					collider.queue_free()
				continue
			alive = false
			visual.set_mode("fall")
			crashed.emit()
			return

	_update_camera()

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
	lane = clampi(authoritative_lane, 0, 2)
	forward_speed = speed
	sliding = is_sliding
	magnet_time = seconds_left if powerup == "magnet" else 0.0
	shield_time = seconds_left if powerup == "shield" else 0.0
	boost_time = seconds_left if powerup == "boost" else 0.0
	displayed_powerup = powerup
	if is_instance_valid(visual):
		visual.set_mode(animation)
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

func apply_powerup(kind: String) -> void:
	powerup_system.activate(kind)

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

func _start_slide() -> void:
	sliding = true
	slide_timer = 0.85
	(body_shape.shape as CapsuleShape3D).height = 0.9
	body_shape.position.y = 0.45
	visual.set_mode("slide")

func _stop_slide() -> void:
	sliding = false
	(body_shape.shape as CapsuleShape3D).height = 1.65
	body_shape.position.y = 0.83
	visual.set_mode("run")
