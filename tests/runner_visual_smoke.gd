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
	var style_mesh_counts := {}
	for skin_id in ["runner", "neon", "sunset", "forest"]:
		visual.apply_character_style(skin_id)
		visual.apply_skin(Color(0.2, 0.4, 0.7), Color(1.0, 0.7, 0.2))
		await process_frame
		var style_accessories: Dictionary = visual.get("style_accessories")
		var outfit_accessories: Dictionary = visual.get("outfit_accessories")
		var active_accessory: Node3D = style_accessories.get(skin_id)
		var active_outfit: Node3D = outfit_accessories.get(skin_id)
		if not is_instance_valid(active_accessory) or not active_accessory.visible:
			_fail("Character-specific head accessory is missing or hidden: " + skin_id)
			return
		if not is_instance_valid(active_outfit) or not active_outfit.visible:
			_fail("Character-specific outfit is missing or hidden: " + skin_id)
			return
		var mesh_count := 0
		for node in active_accessory.find_children("*", "MeshInstance3D", true, false):
			mesh_count += 1
		for node in active_outfit.find_children("*", "MeshInstance3D", true, false):
			mesh_count += 1
		style_mesh_counts[skin_id] = mesh_count
		if mesh_count < 3:
			_fail("Character identity has too few unique visual parts: " + skin_id)
			return
		for mode in ["idle", "run", "jump", "slide", "fall"]:
			var expected_clip: String = skin_id + "_" + mode
			if not animation_player.has_animation(expected_clip):
				_fail("Missing character-specific animation clip: " + expected_clip)
				return
			visual.set_mode(mode)
			await process_frame
			if animation_player.current_animation != expected_clip:
				_fail("AnimationPlayer did not switch to state: " + expected_clip)
				return
	if style_mesh_counts["runner"] == style_mesh_counts["neon"] or style_mesh_counts["neon"] == style_mesh_counts["sunset"]:
		_fail("Character accessory geometry is not sufficiently differentiated.")
		return
	# Matchmaking creates remote visuals before their _ready callback runs.
	var remote_visual := RunnerVisual.new()
	remote_visual.apply_skin(Color(0.55, 0.18, 0.92), Color(0.12, 0.95, 1.0))
	remote_visual.apply_character_style("neon")
	root.add_child(remote_visual)
	await process_frame
	var remote_styles: Dictionary = remote_visual.get("style_accessories")
	var remote_outfits: Dictionary = remote_visual.get("outfit_accessories")
	if not remote_styles["neon"].visible or not remote_outfits["neon"].visible:
		_fail("Remote runner lost its selected appearance during initialization.")
		return
	var remote_jacket: StandardMaterial3D = remote_visual.get("jacket_material")
	if remote_jacket.albedo_color != Color(0.34, 0.08, 0.66):
		_fail("Remote runner did not preserve its selected jacket material.")
		return
	remote_visual.queue_free()
	await process_frame
	var bone_count := skeleton.get_bone_count()
	visual.queue_free()
	await process_frame
	print("RUNNER_VISUAL_SMOKE_OK bones=%d style_animations=20 outfits=4 unique_meshes=%s" % [bone_count, str(style_mesh_counts)])
	quit(0)

func _fail(message: String) -> void:
	push_error("RUNNER_VISUAL_SMOKE_FAILED: " + message)
	quit(1)
