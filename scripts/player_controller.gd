extends CharacterBody3D

signal coin_collected
signal crashed

const RunnerVisual = preload("res://scripts/runner_visual.gd")
const LANE_WIDTH := 2.4
const GRAVITY := 24.0
const JUMP_VELOCITY := 9.0
const LANE_SMOOTHING := 13.0

var lane := 1
var forward_speed := 13.0
var sliding := false
var slide_timer := 0.0
var alive := true
var visual: Node3D
var camera: Camera3D
var body_shape: CollisionShape3D
var touch_start := Vector2.ZERO
var touch_active := false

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
	if absf(delta.x) > absf(delta.y) and absf(delta.x) > 42.0:
		if delta.x < 0.0:
			lane = maxi(0, lane - 1)
		else:
			lane = mini(2, lane + 1)
	elif delta.y < -48.0:
		if is_on_floor() and not sliding:
			velocity.y = JUMP_VELOCITY
			visual.set_mode("jump")
	elif delta.y > 48.0:
		if is_on_floor() and not sliding:
			_start_slide()

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if Input.is_action_just_pressed("move_left"):
		lane = maxi(0, lane - 1)
	if Input.is_action_just_pressed("move_right"):
		lane = mini(2, lane + 1)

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
			alive = false
			crashed.emit()
			return

	if camera:
		camera.position = Vector3(0, 5.4, 10.5)
		camera.look_at(global_position + Vector3(0, 1.0, -6.0), Vector3.UP)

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
	camera.fov = 70.0
	add_child(camera)
	camera.position = Vector3(0, 5.4, 10.5)
	camera.look_at(global_position + Vector3(0, 1.0, -6.0), Vector3.UP)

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
