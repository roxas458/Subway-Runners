extends CharacterBody3D

signal coin_collected(coin_id: String)
signal crashed
signal powerup_changed(kind: String, seconds_left: float)

const RunnerVisual = preload("res://scripts/runner_visual.gd")
const LANE_WIDTH := 2.4
const GRAVITY := 24.0
const JUMP_VELOCITY := 9.0
const LANE_SMOOTHING := 13.0
const MAGNET_RADIUS := 8.0
const MAGNET_DURATION := 9.0
const SHIELD_DURATION := 12.0
const BOOST_DURATION := 5.0

var lane := 1
var base_speed := 13.0
var forward_speed := 13.0
var sliding := false
var slide_timer := 0.0
var alive := true
var visual: Node3D
var camera: Camera3D
var body_shape: CollisionShape3D
var touch_start := Vector2.ZERO
var touch_active := false
var magnet_time := 0.0
var shield_time := 0.0
var boost_time := 0.0
var shield_charges := 0
var displayed_powerup := ""
var network_authoritative := false
var network_jump_requested := false
var network_slide_requested := false

func _ready() -> void:
	name = "Runner"
	add_to_group("players")
	collision_layer = 1
	collision_mask = 1
	_build_character()
	_build_camera()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_start = event.position
			touch_active = true
		else:
			if touch_active:
				_handle_swipe(event.position - touch_start)
			touch_active = false

func _handle_swipe(delta: Vector2) -> void:
	if network_authoritative:
		if absf(delta.x) > absf(delta.y) and absf(delta.x) > 42.0:
			lane = maxi(0, lane - 1) if delta.x < 0.0 else mini(2, lane + 1)
		elif delta.y < -48.0:
			network_jump_requested = true
		elif delta.y > 48.0:
			network_slide_requested = true
		return
	if absf(delta.x) > absf(delta.y) and absf(delta.x) > 42.0:
		lane = maxi(0, lane - 1) if delta.x < 0.0 else mini(2, lane + 1)
	elif delta.y < -48.0 and is_on_floor() and not sliding:
		velocity.y = JUMP_VELOCITY
		visual.set_mode("jump")
	elif delta.y > 48.0 and is_on_floor() and not sliding:
		_start_slide()

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if network_authoritative:
		if Input.is_action_just_pressed("move_left"):
			lane = maxi(0, lane - 1)
		if Input.is_action_just_pressed("move_right"):
			lane = mini(2, lane + 1)
		if Input.is_action_just_pressed("jump") and not sliding:
			network_jump_requested = true
		if Input.is_action_just_pressed("slide") and not sliding:
			network_slide_requested = true
		_update_camera()
		return
	if Input.is_action_just_pressed("move_left"):
		lane = maxi(0, lane - 1)
	if Input.is_action_just_pressed("move_right"):
		lane = mini(2, lane + 1)

	magnet_time = maxf(0.0, magnet_time - delta)
	shield_time = maxf(0.0, shield_time - delta)
	if shield_time == 0.0:
		shield_charges = 0
	boost_time = maxf(0.0, boost_time - delta)
	forward_speed = base_speed * (1.45 if boost_time > 0.0 else 1.0)
	if magnet_time > 0.0:
		_attract_nearby_coins(delta)
	_update_powerup_signal()

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	velocity.z = -forward_speed
	global_position.x = move_toward(global_position.x, float(lane - 1) * LANE_WIDTH, LANE_SMOOTHING * delta)

	if Input.is_action_just_pressed("jump") and is_on_floor() and not sliding:
		velocity.y = JUMP_VELOCITY
		visual.set_mode("jump")
	if Input.is_action_just_pressed("slide") and is_on_floor() and not sliding:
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
			if shield_charges > 0 or shield_time > 0.0:
				shield_charges = 0
				shield_time = 0.0
				powerup_changed.emit("shield_used", 0.0)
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
	if not is_instance_valid(coin) or bool(coin.get("collected")):
		return
	var coin_id := str(coin.get("network_id"))
	var managers := get_tree().get_nodes_in_group("network_manager")
	if not managers.is_empty() and managers[0].room_active:
		managers[0].request_coin_claim(coin_id)
		return
	coin.set("collected", true)
	coin_collected.emit(coin_id)
	coin.queue_free()

func apply_skin(jacket_color: Color, accent_color: Color) -> void:
	if is_instance_valid(visual):
		visual.apply_skin(jacket_color, accent_color)

func apply_character_style(style_id: String) -> void:
	if is_instance_valid(visual) and visual.has_method("apply_character_style"):
		visual.apply_character_style(style_id)

func set_base_speed(value: float) -> void:
	base_speed = clampf(value, 13.0, 25.0)

func apply_powerup(kind: String) -> void:
	match kind:
		"magnet":
			magnet_time = MAGNET_DURATION
		"shield":
			shield_time = SHIELD_DURATION
			shield_charges = 1
		"boost":
			boost_time = BOOST_DURATION
	powerup_changed.emit(kind, _powerup_seconds_left())

func _powerup_seconds_left() -> float:
	return maxf(magnet_time, maxf(shield_time, boost_time))

func _update_powerup_signal() -> void:
	var current := ""
	var seconds_left := 0.0
	if magnet_time > 0.0:
		current = "magnet"
		seconds_left = magnet_time
	elif shield_time > 0.0:
		current = "shield"
		seconds_left = shield_time
	elif boost_time > 0.0:
		current = "boost"
		seconds_left = boost_time
	if current != displayed_powerup:
		displayed_powerup = current
		powerup_changed.emit(current, seconds_left)

func _attract_nearby_coins(delta: float) -> void:
	for coin in get_tree().get_nodes_in_group("coins"):
		if not is_instance_valid(coin) or coin.get("collected"):
			continue
		var distance_to_coin := global_position.distance_to(coin.global_position)
		if distance_to_coin <= MAGNET_RADIUS:
			coin.global_position = coin.global_position.move_toward(global_position + Vector3(0, 1.0, 0), 16.0 * delta)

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
