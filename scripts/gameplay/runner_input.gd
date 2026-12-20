extends Node
## Reads keyboard and touch gestures and exposes frame-based runner commands.
signal lane_changed(lane: int)

const SWIPE_HORIZONTAL_MIN := 42.0
const SWIPE_VERTICAL_MIN := 48.0

var touch_start := Vector2.ZERO
var touch_active := false
var pending_lane_delta := 0
var jump_requested := false
var slide_requested := false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_start = event.position
			touch_active = true
		elif touch_active:
			_handle_swipe(event.position - touch_start)
			touch_active = false

func consume_commands() -> Dictionary:
	if Input.is_action_just_pressed("move_left"):
		pending_lane_delta -= 1
	if Input.is_action_just_pressed("move_right"):
		pending_lane_delta += 1
	if Input.is_action_just_pressed("jump"):
		jump_requested = true
	if Input.is_action_just_pressed("slide"):
		slide_requested = true
	var commands := {
		"lane_delta": clampi(pending_lane_delta, -2, 2),
		"jump": jump_requested,
		"slide": slide_requested
	}
	pending_lane_delta = 0
	jump_requested = false
	slide_requested = false
	return commands

func _handle_swipe(delta: Vector2) -> void:
	if absf(delta.x) > absf(delta.y) and absf(delta.x) > SWIPE_HORIZONTAL_MIN:
		pending_lane_delta += -1 if delta.x < 0.0 else 1
	elif delta.y < -SWIPE_VERTICAL_MIN:
		jump_requested = true
	elif delta.y > SWIPE_VERTICAL_MIN:
		slide_requested = true
