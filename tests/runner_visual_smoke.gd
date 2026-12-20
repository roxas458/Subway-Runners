extends SceneTree

const RunnerVisual = preload("res://scripts/runner_visual.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var visual := RunnerVisual.new()
	root.add_child(visual)
	await process_frame
	var skeleton := visual.get_node_or_null("MotionRoot/RunnerSkeleton") as Skeleton3D
	var animation_player := visual.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if not is_instance_valid(skeleton):
		_fail("Runner Skeleton3D was not created.")
		return
	if skeleton.get_bone_count() < 11:
		_fail("Runner skeleton is missing expected body bones.")
		return
	if not is_instance_valid(animation_player):
		_fail("Runner AnimationPlayer was not created.")
		return
	for animation_name in ["idle", "run", "jump", "slide", "fall"]:
		if not animation_player.has_animation(animation_name):
			_fail("Missing character animation: " + animation_name)
			return
	for skin_id in ["runner", "neon", "sunset", "forest"]:
		visual.apply_character_style(skin_id)
		visual.apply_skin(Color(0.2, 0.4, 0.7), Color(1.0, 0.7, 0.2))
		await process_frame
		for mode in ["idle", "run", "jump", "slide", "fall"]:
			visual.set_mode(mode)
			await process_frame
			if animation_player.current_animation != skin_id + "_" + mode:
				_fail("Character-specific AnimationPlayer clip did not switch: " + skin_id + "_" + mode)
				return
	var bone_count := skeleton.get_bone_count()
	visual.queue_free()
	await process_frame
	print("RUNNER_VISUAL_SMOKE_OK bones=%d style_animations=20 outfits=4" % bone_count)
	quit(0)

func _fail(message: String) -> void:
	push_error("RUNNER_VISUAL_SMOKE_FAILED: " + message)
	quit(1)
