extends Node3D
## Procedural low-poly runner driven by a real Skeleton3D and bone poses.

var skeleton: Skeleton3D
var motion_root: Node3D
var animation_player: AnimationPlayer
var run_time := 0.0
var mode := "run"
var style_id := "runner"
var style_phase_offsets := {"runner": 0.0, "neon": 0.32, "sunset": -0.24, "forest": 0.16}
var jacket_material: StandardMaterial3D
var accent_material: StandardMaterial3D
var dark_material: StandardMaterial3D
var skin_material: StandardMaterial3D
var shoe_material: StandardMaterial3D
var requested_jacket_color := Color(0.06, 0.55, 0.82)
var requested_accent_color := Color(1.0, 0.72, 0.12)
var dust_particles: CPUParticles3D
var bone_ids := {}
var base_bone_rests := {}
var target_bone_rotations := {}
var style_accessories := {}
var outfit_accessories := {}
var pose_blend_speed := 14.0

func _ready() -> void:
	_build_model()

func _process(delta: float) -> void:
	run_time += delta
	if not is_instance_valid(skeleton):
		return
	var style_speed: float = float({"runner": 11.5, "neon": 12.2, "sunset": 10.8, "forest": 11.1}.get(style_id, 11.5))
	var phase: float = run_time * style_speed + float(style_phase_offsets.get(style_id, 0.0))
	var swing := sin(phase) * (0.62 if style_id != "forest" else 0.54)
	target_bone_rotations.clear()
	var animation_clip := _animation_clip_name()
	if is_instance_valid(animation_player) and animation_player.current_animation != animation_clip:
		animation_player.play(animation_clip)
	match mode:
		"idle":
			_pose("head", Vector3(sin(run_time * 1.2) * 0.025, sin(run_time * 0.7) * 0.035, 0))
			_pose("spine", Vector3(sin(run_time * 1.8) * 0.012, 0, 0))
			dust_particles.emitting = false
		"run":
			_pose("left_thigh", Vector3(swing, 0, 0))
			_pose("right_thigh", Vector3(-swing, 0, 0))
			_pose("left_shin", Vector3(maxf(0.0, -swing) * 0.85, 0, 0))
			_pose("right_shin", Vector3(maxf(0.0, swing) * 0.85, 0, 0))
			_pose("left_upper_arm", Vector3(-swing * 0.82, 0, 0))
			_pose("right_upper_arm", Vector3(swing * 0.82, 0, 0))
			_pose("left_forearm", Vector3(-0.25, 0, 0))
			_pose("right_forearm", Vector3(-0.25, 0, 0))
			_pose("spine", Vector3(0.035 + absf(sin(phase)) * 0.025, 0, 0))
			dust_particles.emitting = true
		"jump":
			_pose("left_thigh", Vector3(-0.42, 0, 0))
			_pose("right_thigh", Vector3(0.48, 0, 0))
			_pose("left_shin", Vector3(0.65, 0, 0))
			_pose("right_shin", Vector3(0.35, 0, 0))
			_pose("left_upper_arm", Vector3(-2.0, 0, 0))
			_pose("right_upper_arm", Vector3(-2.0, 0, 0))
			_pose("left_forearm", Vector3(-0.35, 0, 0))
			_pose("right_forearm", Vector3(-0.35, 0, 0))
			_pose("spine", Vector3(-0.12, 0, 0))
			dust_particles.emitting = false
		"slide":
			_pose("spine", Vector3(-0.88, 0, 0))
			_pose("left_thigh", Vector3(0.9, 0, 0))
			_pose("right_thigh", Vector3(0.9, 0, 0))
			_pose("left_shin", Vector3(-0.55, 0, 0))
			_pose("right_shin", Vector3(-0.55, 0, 0))
			_pose("left_upper_arm", Vector3(-0.25, 0, -0.3))
			_pose("right_upper_arm", Vector3(-0.25, 0, 0.3))
			_pose("left_forearm", Vector3(-0.45, 0, 0))
			_pose("right_forearm", Vector3(-0.45, 0, 0))
			dust_particles.emitting = true
		"fall":
			_pose("spine", Vector3(0.9, 0, 0.35))
			_pose("head", Vector3(-0.3, 0, 0))
			_pose("left_thigh", Vector3(-0.7, 0, -0.3))
			_pose("right_thigh", Vector3(0.65, 0, 0.3))
			_pose("left_upper_arm", Vector3(-1.3, 0, -0.8))
			_pose("right_upper_arm", Vector3(-1.3, 0, 0.8))
			_pose("left_forearm", Vector3(-0.5, 0, 0))
			_pose("right_forearm", Vector3(-0.5, 0, 0))
			dust_particles.emitting = false
	_apply_pose_blend(delta)

func set_mode(next_mode: String) -> void:
	if mode == next_mode:
		return
	mode = next_mode

func _animation_clip_name() -> String:
	var variant_clip := style_id + "_" + mode
	if is_instance_valid(animation_player) and animation_player.has_animation(variant_clip):
		return variant_clip
	return mode

func apply_skin(jacket_color: Color, accent_color: Color) -> void:
	requested_jacket_color = jacket_color
	requested_accent_color = accent_color
	if is_instance_valid(jacket_material):
		jacket_material.albedo_color = jacket_color
	if is_instance_valid(accent_material):
		accent_material.albedo_color = accent_color

func apply_character_style(next_style_id: String) -> void:
	style_id = next_style_id if ["runner", "neon", "sunset", "forest"].has(next_style_id) else "runner"
	for accessory_id in style_accessories:
		style_accessories[accessory_id].visible = accessory_id == style_id
	for outfit_id in outfit_accessories:
		outfit_accessories[outfit_id].visible = outfit_id == style_id
	match style_id:
		"neon":
			_set_material_color(jacket_material, Color(0.34, 0.08, 0.66))
			_set_material_color(accent_material, Color(0.10, 0.95, 1.0))
		"sunset":
			_set_material_color(jacket_material, Color(0.78, 0.22, 0.10))
			_set_material_color(accent_material, Color(1.0, 0.78, 0.18))
		"forest":
			_set_material_color(jacket_material, Color(0.12, 0.30, 0.20))
			_set_material_color(accent_material, Color(0.72, 0.88, 0.38))
		_:
			_set_material_color(jacket_material, Color(0.06, 0.42, 0.66))
			_set_material_color(accent_material, Color(1.0, 0.72, 0.12))
	_apply_style_proportions()
	if is_instance_valid(animation_player):
		animation_player.play(_animation_clip_name())

func _apply_style_proportions() -> void:
	var scale_by_bone := {}
	match style_id:
		"neon":
			scale_by_bone = {"spine": Vector3(0.96, 1.02, 1.0), "head": Vector3(1.02, 1.02, 1.02), "left_upper_arm": Vector3(1.0, 1.06, 1.0), "right_upper_arm": Vector3(1.0, 1.06, 1.0)}
		"sunset":
			scale_by_bone = {"spine": Vector3(0.96, 1.0, 1.0), "head": Vector3(0.98, 0.98, 0.98), "left_thigh": Vector3(1.0, 1.08, 1.0), "right_thigh": Vector3(1.0, 1.08, 1.0), "left_shin": Vector3(1.0, 1.05, 1.0), "right_shin": Vector3(1.0, 1.05, 1.0)}
		"forest":
			scale_by_bone = {"spine": Vector3(1.10, 1.02, 1.06), "head": Vector3(1.04, 1.04, 1.04), "left_upper_arm": Vector3(1.08, 1.0, 1.08), "right_upper_arm": Vector3(1.08, 1.0, 1.08), "left_thigh": Vector3(1.04, 0.96, 1.04), "right_thigh": Vector3(1.04, 0.96, 1.04)}
	for bone_name in base_bone_rests:
		var bone_index := int(bone_ids[bone_name])
		var rest: Transform3D = base_bone_rests[bone_name]
		var bone_scale: Vector3 = scale_by_bone.get(bone_name, Vector3.ONE)
		skeleton.set_bone_rest(bone_index, Transform3D(rest.basis.scaled(bone_scale), rest.origin))

func _set_material_color(material: StandardMaterial3D, color: Color) -> void:
	if is_instance_valid(material):
		material.albedo_color = color

func _build_model() -> void:
	motion_root = Node3D.new()
	motion_root.name = "MotionRoot"
	add_child(motion_root)
	animation_player = AnimationPlayer.new()
	animation_player.name = "AnimationPlayer"
	add_child(animation_player)
	_create_animation_library()

	jacket_material = _fabric_material(Color(0.06, 0.55, 0.82), 0.72, 401)
	dark_material = _material(Color(0.075, 0.09, 0.14), 0.82)
	skin_material = _material(Color(0.78, 0.54, 0.38), 0.9)
	shoe_material = _fabric_material(Color(0.94, 0.95, 0.98), 0.48, 402)
	accent_material = _material(Color(1.0, 0.72, 0.12), 0.55)
	var trim_material := _material(Color(0.92, 0.94, 0.96), 0.58)

	skeleton = Skeleton3D.new()
	skeleton.name = "RunnerSkeleton"
	motion_root.add_child(skeleton)
	_add_bone("root", -1, Vector3.ZERO)
	_add_bone("spine", 0, Vector3(0, 1.02, 0))
	_add_bone("head", 1, Vector3(0, 0.68, 0))
	_add_bone("left_upper_arm", 1, Vector3(-0.38, 0.27, 0))
	_add_bone("left_forearm", 3, Vector3(0, -0.46, 0))
	_add_bone("right_upper_arm", 1, Vector3(0.38, 0.27, 0))
	_add_bone("right_forearm", 5, Vector3(0, -0.46, 0))
	_add_bone("left_thigh", 0, Vector3(-0.17, 0.68, 0))
	_add_bone("left_shin", 7, Vector3(0, -0.48, 0))
	_add_bone("right_thigh", 0, Vector3(0.17, 0.68, 0))
	_add_bone("right_shin", 9, Vector3(0, -0.48, 0))

	_attach_capsule("spine", Vector3(0, 0, 0), 0.34, 0.82, jacket_material)
	_attach_sphere("spine", Vector3(0, 0.49, 0), Vector3(0.16, 0.15, 0.16), skin_material)
	_attach_sphere("head", Vector3.ZERO, Vector3(0.31, 0.35, 0.29), skin_material)
	_attach_sphere("head", Vector3(0, 0.20, 0.02), Vector3(0.32, 0.18, 0.30), dark_material)
	_attach_box("head", Vector3(0, 0.18, -0.27), Vector3(0.42, 0.045, 0.20), accent_material)
	_attach_sphere("head", Vector3(-0.105, 0.01, -0.275), Vector3(0.035, 0.045, 0.025), dark_material)
	_attach_sphere("head", Vector3(0.105, 0.01, -0.275), Vector3(0.035, 0.045, 0.025), dark_material)
	var eye_white := _material(Color(0.96, 0.97, 0.98), 0.35)
	_attach_sphere("head", Vector3(-0.105, -0.035, -0.258), Vector3(0.078, 0.062, 0.035), eye_white)
	_attach_sphere("head", Vector3(0.105, -0.035, -0.258), Vector3(0.078, 0.062, 0.035), eye_white)
	_attach_sphere("head", Vector3(-0.105, -0.035, -0.289), Vector3(0.034, 0.043, 0.018), dark_material)
	_attach_sphere("head", Vector3(0.105, -0.035, -0.289), Vector3(0.034, 0.043, 0.018), dark_material)
	_attach_box("head", Vector3(0, -0.145, -0.27), Vector3(0.105, 0.018, 0.025), dark_material)
	_attach_box("head", Vector3(-0.105, 0.075, -0.245), Vector3(0.12, 0.025, 0.045), dark_material)
	_attach_box("head", Vector3(0.105, 0.075, -0.245), Vector3(0.12, 0.025, 0.045), dark_material)
	_attach_sphere("head", Vector3(-0.30, -0.02, -0.005), Vector3(0.075, 0.11, 0.085), skin_material)
	_attach_sphere("head", Vector3(0.30, -0.02, -0.005), Vector3(0.075, 0.11, 0.085), skin_material)
	_attach_sphere("head", Vector3(0, -0.055, -0.315), Vector3(0.055, 0.045, 0.045), skin_material)
	_attach_sphere("head", Vector3(0, 0.245, 0.015), Vector3(0.285, 0.16, 0.275), dark_material)
	_attach_box("head", Vector3(0, 0.12, 0.245), Vector3(0.48, 0.09, 0.12), dark_material)
	var runner_accessory := _accessory_container("runner")
	var runner_outfit: Node3D = _outfit_container("runner")
	_add_accessory_box(runner_outfit, Vector3(-0.18, 0.18, -0.22), Vector3(0.035, 0.30, 0.035), accent_material)
	_add_accessory_box(runner_outfit, Vector3(0.18, 0.18, -0.22), Vector3(0.035, 0.30, 0.035), accent_material)
	var neon_accessory := _accessory_container("neon")
	_add_accessory_box(neon_accessory, Vector3(0, 0.02, -0.30), Vector3(0.62, 0.08, 0.08), _material(Color(0.08, 0.92, 1.0), 0.25))
	var sunset_accessory := _accessory_container("sunset")
	_add_accessory_box(sunset_accessory, Vector3(0, 0.14, 0.02), Vector3(0.64, 0.09, 0.58), _material(Color(0.88, 0.20, 0.12), 0.8))
	var forest_accessory := _accessory_container("forest")
	_add_accessory_sphere(forest_accessory, Vector3(-0.31, 0.02, 0.02), Vector3(0.12, 0.22, 0.22), _material(Color(0.20, 0.62, 0.32), 0.65))
	_add_accessory_sphere(forest_accessory, Vector3(0.31, 0.02, 0.02), Vector3(0.12, 0.22, 0.22), _material(Color(0.20, 0.62, 0.32), 0.65))
	var neon_outfit: Node3D = _outfit_container("neon")
	_add_accessory_box(neon_outfit, Vector3(-0.19, 0.20, -0.22), Vector3(0.045, 0.34, 0.045), _material(Color(0.08, 0.92, 1.0), 0.25))
	_add_accessory_box(neon_outfit, Vector3(0.19, 0.20, -0.22), Vector3(0.045, 0.34, 0.045), _material(Color(0.08, 0.92, 1.0), 0.25))
	_add_accessory_box(neon_outfit, Vector3(0, -0.20, -0.23), Vector3(0.42, 0.06, 0.05), _material(Color(0.08, 0.92, 1.0), 0.25))
	var sunset_outfit: Node3D = _outfit_container("sunset")
	_add_accessory_box(sunset_outfit, Vector3(0, 0.34, -0.22), Vector3(0.48, 0.12, 0.08), _material(Color(0.95, 0.26, 0.12), 0.75))
	_add_accessory_box(sunset_outfit, Vector3(0, -0.30, -0.23), Vector3(0.46, 0.12, 0.07), _material(Color(0.96, 0.72, 0.20), 0.55))
	var forest_outfit: Node3D = _outfit_container("forest")
	_add_accessory_box(forest_outfit, Vector3(0, 0.05, 0.24), Vector3(0.34, 0.48, 0.18), _material(Color(0.12, 0.30, 0.20), 0.82))
	_add_accessory_box(forest_outfit, Vector3(-0.24, 0.30, 0.02), Vector3(0.12, 0.22, 0.20), _material(Color(0.20, 0.62, 0.32), 0.65))
	_add_accessory_box(forest_outfit, Vector3(0.24, 0.30, 0.02), Vector3(0.12, 0.22, 0.20), _material(Color(0.20, 0.62, 0.32), 0.65))
	_attach_box("spine", Vector3(0, -0.08, -0.19), Vector3(0.34, 0.19, 0.045), accent_material)
	_attach_box("spine", Vector3(0, 0.02, 0.20), Vector3(0.42, 0.48, 0.22), dark_material)
	_attach_sphere("spine", Vector3(0, 0.30, 0.27), Vector3(0.29, 0.30, 0.16), dark_material)
	_attach_box("spine", Vector3(0, 0.02, -0.215), Vector3(0.045, 0.38, 0.025), accent_material)
	_attach_box("spine", Vector3(-0.12, 0.44, 0.20), Vector3(0.06, 0.18, 0.08), accent_material)
	_attach_box("spine", Vector3(0.12, 0.44, 0.20), Vector3(0.06, 0.18, 0.08), accent_material)
	# Layered streetwear details: front zip, chest pockets, drawstrings and shoulder panels.
	var zipper_material := _material(Color(0.78, 0.84, 0.88), 0.32)
	var seam_material := _material(Color(0.035, 0.31, 0.48), 0.78)
	_attach_box("spine", Vector3(0, 0.03, -0.239), Vector3(0.025, 0.60, 0.018), zipper_material)
	_attach_box("spine", Vector3(-0.205, -0.12, -0.238), Vector3(0.17, 0.16, 0.035), seam_material)
	_attach_box("spine", Vector3(0.205, -0.12, -0.238), Vector3(0.17, 0.16, 0.035), seam_material)
	_attach_box("spine", Vector3(-0.205, -0.025, -0.259), Vector3(0.13, 0.018, 0.012), trim_material)
	_attach_box("spine", Vector3(0.205, -0.025, -0.259), Vector3(0.13, 0.018, 0.012), trim_material)
	_attach_capsule("spine", Vector3(-0.13, 0.30, -0.18), 0.025, 0.22, accent_material)
	_attach_capsule("spine", Vector3(0.13, 0.30, -0.18), 0.025, 0.22, accent_material)
	_attach_box("spine", Vector3(-0.285, 0.34, -0.015), Vector3(0.16, 0.13, 0.28), seam_material)
	_attach_box("spine", Vector3(0.285, 0.34, -0.015), Vector3(0.16, 0.13, 0.28), seam_material)
	_attach_box("spine", Vector3(-0.19, -0.22, -0.205), Vector3(0.12, 0.17, 0.045), dark_material)
	_attach_box("spine", Vector3(0.19, -0.22, -0.205), Vector3(0.12, 0.17, 0.045), dark_material)
	_attach_box("spine", Vector3(0, -0.38, -0.015), Vector3(0.52, 0.075, 0.32), accent_material)
	_attach_box("spine", Vector3(-0.095, 0.12, -0.226), Vector3(0.018, 0.16, 0.018), trim_material)
	_attach_box("spine", Vector3(0.095, 0.12, -0.226), Vector3(0.018, 0.16, 0.018), trim_material)
	_build_character_variants()

	_attach_capsule("left_upper_arm", Vector3(0, -0.21, 0), 0.115, 0.48, jacket_material)
	_attach_capsule("left_forearm", Vector3(0, -0.20, 0), 0.095, 0.43, jacket_material)
	_attach_sphere("left_forearm", Vector3(0, -0.45, -0.015), Vector3(0.115, 0.12, 0.12), skin_material)
	_attach_capsule("right_upper_arm", Vector3(0, -0.21, 0), 0.115, 0.48, jacket_material)
	_attach_capsule("right_forearm", Vector3(0, -0.20, 0), 0.095, 0.43, jacket_material)
	_attach_sphere("right_forearm", Vector3(0, -0.45, -0.015), Vector3(0.115, 0.12, 0.12), skin_material)
	_attach_box("left_forearm", Vector3(0, -0.34, 0), Vector3(0.22, 0.10, 0.22), accent_material)
	_attach_box("right_forearm", Vector3(0, -0.34, 0), Vector3(0.22, 0.10, 0.22), accent_material)
	_attach_sphere("left_forearm", Vector3(0, -0.47, -0.015), Vector3(0.13, 0.09, 0.13), dark_material)
	_attach_sphere("right_forearm", Vector3(0, -0.47, -0.015), Vector3(0.13, 0.09, 0.13), dark_material)

	_attach_capsule("left_thigh", Vector3(0, -0.22, 0), 0.13, 0.50, dark_material)
	_attach_capsule("left_shin", Vector3(0, -0.22, 0), 0.105, 0.48, dark_material)
	_attach_sphere("left_shin", Vector3(0, -0.45, -0.10), Vector3(0.17, 0.12, 0.25), shoe_material)
	_attach_capsule("right_thigh", Vector3(0, -0.22, 0), 0.13, 0.50, dark_material)
	_attach_capsule("right_shin", Vector3(0, -0.22, 0), 0.105, 0.48, dark_material)
	_attach_sphere("right_shin", Vector3(0, -0.45, -0.10), Vector3(0.17, 0.12, 0.25), shoe_material)
	var sole_material := _material(Color(0.08, 0.09, 0.12), 0.88)
	_attach_box("left_shin", Vector3(0, -0.51, -0.10), Vector3(0.29, 0.055, 0.38), sole_material)
	_attach_box("right_shin", Vector3(0, -0.51, -0.10), Vector3(0.29, 0.055, 0.38), sole_material)
	_attach_box("left_thigh", Vector3(-0.12, -0.18, -0.105), Vector3(0.035, 0.26, 0.025), accent_material)
	_attach_box("right_thigh", Vector3(0.12, -0.18, -0.105), Vector3(0.035, 0.26, 0.025), accent_material)

	dust_particles = CPUParticles3D.new()
	dust_particles.name = "FootstepDust"
	dust_particles.position = Vector3(0, 0.08, 0.22)
	dust_particles.amount = 12
	dust_particles.lifetime = 0.42
	dust_particles.emitting = true
	dust_particles.direction = Vector3(0, 1, 1)
	dust_particles.spread = 32.0
	dust_particles.gravity = Vector3(0, -2.0, 0)
	dust_particles.initial_velocity_min = 0.25
	dust_particles.initial_velocity_max = 0.8
	dust_particles.scale_amount_min = 0.035
	dust_particles.scale_amount_max = 0.09
	var dust_mesh := SphereMesh.new()
	dust_mesh.radius = 0.5
	dust_mesh.height = 1.0
	var dust_material := StandardMaterial3D.new()
	dust_material.albedo_color = Color(0.65, 0.72, 0.78, 0.45)
	dust_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mesh.material = dust_material
	dust_particles.mesh = dust_mesh
	motion_root.add_child(dust_particles)
	apply_skin(requested_jacket_color, requested_accent_color)
	apply_character_style(style_id)
	animation_player.play(_animation_clip_name())


func _build_character_variants() -> void:
	var runner_hair: Node3D = style_accessories["runner"]
	_add_accessory_sphere(runner_hair, Vector3(0, 0.30, 0.03), Vector3(0.29, 0.15, 0.27), _material(Color(0.10, 0.075, 0.06), 0.92))
	_add_accessory_box(runner_hair, Vector3(0, 0.22, -0.22), Vector3(0.40, 0.10, 0.16), _material(Color(0.10, 0.075, 0.06), 0.9))

	var neon_hair: Node3D = style_accessories["neon"]
	_add_accessory_box(neon_hair, Vector3(0, -0.035, -0.325), Vector3(0.60, 0.075, 0.045), _material(Color(0.05, 0.85, 0.98), 0.28))
	_add_accessory_box(neon_hair, Vector3(-0.13, -0.035, -0.352), Vector3(0.19, 0.10, 0.025), _material(Color(0.10, 0.20, 0.30, 0.72), 0.18))
	_add_accessory_box(neon_hair, Vector3(0.13, -0.035, -0.352), Vector3(0.19, 0.10, 0.025), _material(Color(0.10, 0.20, 0.30, 0.72), 0.18))
	var neon_hair_material := _material(Color(0.10, 0.12, 0.20), 0.68)
	_add_accessory_sphere(neon_hair, Vector3(0, 0.30, 0.02), Vector3(0.30, 0.19, 0.29), neon_hair_material)
	for spike_index in range(5):
		var spike := MeshInstance3D.new()
		var spike_mesh := PrismMesh.new()
		spike_mesh.size = Vector3(0.13, 0.34, 0.14)
		spike.mesh = spike_mesh
		spike.position = Vector3(-0.19 + float(spike_index) * 0.095, 0.43 + (0.04 if spike_index % 2 == 0 else 0.0), 0.015)
		spike.rotation_degrees.z = -12.0 + float(spike_index) * 5.0
		spike.material_override = _material(Color(0.10, 0.90, 1.0) if spike_index % 2 == 0 else Color(0.50, 0.18, 0.90), 0.5)
		neon_hair.add_child(spike)

	var sunset_hair: Node3D = style_accessories["sunset"]
	_add_accessory_box(sunset_hair, Vector3(0, -0.15, -0.30), Vector3(0.43, 0.12, 0.035), _material(Color(0.82, 0.24, 0.12), 0.94))
	_add_accessory_box(sunset_hair, Vector3(0, -0.205, -0.305), Vector3(0.20, 0.025, 0.018), _material(Color(0.96, 0.78, 0.42), 0.7))
	_add_accessory_sphere(sunset_hair, Vector3(0, 0.29, 0.03), Vector3(0.29, 0.16, 0.28), _material(Color(0.28, 0.10, 0.055), 0.9))
	_add_accessory_box(sunset_hair, Vector3(0, 0.22, -0.29), Vector3(0.48, 0.07, 0.30), _material(Color(0.92, 0.25, 0.10), 0.7))
	_add_accessory_sphere(sunset_hair, Vector3(0.22, 0.02, 0.08), Vector3(0.12, 0.28, 0.12), _material(Color(0.34, 0.12, 0.06), 0.9))

	var forest_hair: Node3D = style_accessories["forest"]
	_add_accessory_box(forest_hair, Vector3(0, -0.19, -0.30), Vector3(0.48, 0.10, 0.06), _material(Color(0.16, 0.28, 0.18), 0.98))
	_add_accessory_box(forest_hair, Vector3(0, -0.24, -0.305), Vector3(0.24, 0.025, 0.02), _material(Color(0.58, 0.65, 0.36), 0.88))
	_add_accessory_sphere(forest_hair, Vector3(0, 0.25, 0.12), Vector3(0.37, 0.37, 0.34), _material(Color(0.13, 0.25, 0.18), 0.96))
	_add_accessory_box(forest_hair, Vector3(0, 0.15, -0.26), Vector3(0.58, 0.16, 0.16), _material(Color(0.20, 0.38, 0.23), 0.92))
	_add_accessory_box(forest_hair, Vector3(0, 0.04, 0.26), Vector3(0.42, 0.28, 0.10), _material(Color(0.11, 0.20, 0.15), 0.98))

	var neon_outfit: Node3D = outfit_accessories["neon"]
	var neon_fabric := _fabric_material(Color(0.16, 0.055, 0.28), 0.82, 410)
	_add_accessory_box(neon_outfit, Vector3(0, 0.10, -0.245), Vector3(0.56, 0.46, 0.075), neon_fabric)
	_add_accessory_box(neon_outfit, Vector3(-0.31, 0.26, -0.02), Vector3(0.12, 0.34, 0.28), _material(Color(0.08, 0.82, 0.96), 0.48))
	_add_accessory_box(neon_outfit, Vector3(0.31, 0.26, -0.02), Vector3(0.12, 0.34, 0.28), _material(Color(0.08, 0.82, 0.96), 0.48))
	_add_accessory_box(neon_outfit, Vector3(0, -0.22, -0.27), Vector3(0.50, 0.07, 0.07), _material(Color(0.10, 0.90, 1.0), 0.5))

	var sunset_outfit: Node3D = outfit_accessories["sunset"]
	_add_accessory_box(sunset_outfit, Vector3(0, 0.08, -0.255), Vector3(0.56, 0.52, 0.065), _fabric_material(Color(0.82, 0.24, 0.10), 0.88, 420))
	_add_accessory_box(sunset_outfit, Vector3(-0.30, 0.10, -0.19), Vector3(0.09, 0.46, 0.08), _material(Color(0.96, 0.78, 0.42), 0.82))
	_add_accessory_box(sunset_outfit, Vector3(0.30, 0.10, -0.19), Vector3(0.09, 0.46, 0.08), _material(Color(0.96, 0.78, 0.42), 0.82))
	_add_accessory_box(sunset_outfit, Vector3(0, -0.29, -0.27), Vector3(0.58, 0.10, 0.08), _material(Color(0.24, 0.12, 0.08), 0.86))

	var forest_outfit: Node3D = outfit_accessories["forest"]
	_add_accessory_box(forest_outfit, Vector3(0, 0.04, 0.28), Vector3(0.48, 0.56, 0.20), _fabric_material(Color(0.10, 0.24, 0.16), 0.98, 430))
	_add_accessory_box(forest_outfit, Vector3(-0.25, 0.08, -0.25), Vector3(0.13, 0.48, 0.07), _material(Color(0.48, 0.55, 0.30), 0.94))
	_add_accessory_box(forest_outfit, Vector3(0.25, 0.08, -0.25), Vector3(0.13, 0.48, 0.07), _material(Color(0.48, 0.55, 0.30), 0.94))
	_add_accessory_box(forest_outfit, Vector3(0, 0.32, 0.38), Vector3(0.38, 0.20, 0.14), _material(Color(0.18, 0.30, 0.20), 0.96))
	_add_accessory_box(forest_outfit, Vector3(-0.22, -0.26, -0.25), Vector3(0.12, 0.16, 0.09), _material(Color(0.60, 0.62, 0.34), 0.85))
	_add_accessory_box(forest_outfit, Vector3(0.22, -0.26, -0.25), Vector3(0.12, 0.16, 0.09), _material(Color(0.60, 0.62, 0.34), 0.85))

func _fabric_material(color: Color, roughness_value: float, seed_value: int) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.075
	noise.fractal_octaves = 3
	var texture := NoiseTexture2D.new()
	texture.width = 128
	texture.height = 128
	texture.seamless = true
	texture.noise = noise
	var material := _material(color, roughness_value)
	material.albedo_texture = texture
	material.uv1_scale = Vector3(3.0, 3.0, 3.0)
	return material

func _add_style_motion_animation(library: AnimationLibrary, animation_name: String, looping: bool, keys: Array, phase_offset: float) -> void:
	var adjusted_keys: Array = []
	for key in keys:
		var at := float(key[0])
		var position: Vector3 = key[1]
		var rotation: Vector3 = key[2]
		var amount := sin(at * 4.0 + phase_offset)
		position += Vector3(amount * 0.012, absf(amount) * 0.008, 0)
		rotation.z += amount * 0.018
		adjusted_keys.append([at, position, rotation])
	_add_motion_animation(library, animation_name, looping, adjusted_keys)

func _create_animation_library() -> void:
	var library := AnimationLibrary.new()
	_add_motion_animation(library, "idle", true, [[0.0, Vector3.ZERO, Vector3.ZERO], [0.8, Vector3(0, 0.025, 0), Vector3(0, 0.012, 0)], [1.6, Vector3.ZERO, Vector3.ZERO]])
	_add_motion_animation(library, "run", true, [[0.0, Vector3.ZERO, Vector3(0.035, 0, 0)], [0.22, Vector3(0, 0.055, 0), Vector3(0.045, 0, 0)], [0.44, Vector3.ZERO, Vector3(0.035, 0, 0)]])
	_add_motion_animation(library, "jump", false, [[0.0, Vector3.ZERO, Vector3.ZERO], [0.18, Vector3(0, 0.10, 0), Vector3(-0.08, 0, 0)], [0.52, Vector3(0, 0.14, 0), Vector3(-0.04, 0, 0)], [0.85, Vector3.ZERO, Vector3.ZERO]])
	_add_motion_animation(library, "slide", false, [[0.0, Vector3.ZERO, Vector3.ZERO], [0.16, Vector3(0, -0.10, 0), Vector3(0.12, 0, 0)], [0.78, Vector3(0, -0.10, 0), Vector3(0.12, 0, 0)]])
	_add_motion_animation(library, "fall", false, [[0.0, Vector3.ZERO, Vector3.ZERO], [0.22, Vector3(0, -0.08, 0), Vector3(0.25, 0, 0.18)], [0.9, Vector3(0, -0.16, 0), Vector3(0.55, 0, 0.45)]])
	var base_poses := {
		"idle": [[0.0, Vector3.ZERO, Vector3.ZERO], [0.8, Vector3(0, 0.025, 0), Vector3(0, 0.012, 0)], [1.6, Vector3.ZERO, Vector3.ZERO]],
		"run": [[0.0, Vector3.ZERO, Vector3(0.035, 0, 0)], [0.22, Vector3(0, 0.055, 0), Vector3(0.045, 0, 0)], [0.44, Vector3.ZERO, Vector3(0.035, 0, 0)]],
		"jump": [[0.0, Vector3.ZERO, Vector3.ZERO], [0.18, Vector3(0, 0.10, 0), Vector3(-0.08, 0, 0)], [0.52, Vector3(0, 0.14, 0), Vector3(-0.04, 0, 0)], [0.85, Vector3.ZERO, Vector3.ZERO]],
		"slide": [[0.0, Vector3.ZERO, Vector3.ZERO], [0.16, Vector3(0, -0.10, 0), Vector3(0.12, 0, 0)], [0.78, Vector3(0, -0.10, 0), Vector3(0.12, 0, 0)]],
		"fall": [[0.0, Vector3.ZERO, Vector3.ZERO], [0.22, Vector3(0, -0.08, 0), Vector3(0.25, 0, 0.18)], [0.9, Vector3(0, -0.16, 0), Vector3(0.55, 0, 0.45)]]
	}
	for variant_id in ["runner", "neon", "sunset", "forest"]:
		var style_offset := float(style_phase_offsets[variant_id])
		for state_name in base_poses:
			_add_style_motion_animation(library, variant_id + "_" + state_name, state_name != "jump" and state_name != "slide" and state_name != "fall", base_poses[state_name], style_offset)
	animation_player.add_animation_library("", library)

func _add_motion_animation(library: AnimationLibrary, animation_name: String, looping: bool, keys: Array) -> void:
	var animation := Animation.new()
	animation.length = float(keys[keys.size() - 1][0])
	animation.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
	var position_track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(position_track, NodePath("MotionRoot:position"))
	var rotation_track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(rotation_track, NodePath("MotionRoot:rotation"))
	for key in keys:
		animation.track_insert_key(position_track, float(key[0]), key[1])
		animation.track_insert_key(rotation_track, float(key[0]), key[2])
	library.add_animation(animation_name, animation)

func _add_bone(bone_name: String, parent_index: int, origin: Vector3) -> void:
	var index := skeleton.get_bone_count()
	skeleton.add_bone(bone_name)
	if parent_index >= 0:
		skeleton.set_bone_parent(index, parent_index)
	var rest := Transform3D(Basis.IDENTITY, origin)
	skeleton.set_bone_rest(index, rest)
	base_bone_rests[bone_name] = rest
	bone_ids[bone_name] = index

func _accessory_container(style_id: String) -> Node3D:
	var attachment := _attachment("head")
	var container := Node3D.new()
	container.name = style_id + "_accessory"
	container.visible = false
	attachment.add_child(container)
	style_accessories[style_id] = container
	return container

func _outfit_container(style_id: String) -> Node3D:
	var attachment := _attachment("spine")
	var container := Node3D.new()
	container.name = style_id + "_outfit"
	container.visible = false
	attachment.add_child(container)
	outfit_accessories[style_id] = container
	return container

func _add_accessory_box(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	parent.add_child(part)

func _add_accessory_sphere(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 20
	mesh.rings = 10
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.scale = dimensions
	part.material_override = material
	parent.add_child(part)

func _attach_capsule(bone_name: String, at: Vector3, radius: float, height: float, material: Material) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 6
	_attach_mesh(bone_name, at, mesh, material)

func _attach_sphere(bone_name: String, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 24
	mesh.rings = 16
	var attachment := _attachment(bone_name)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.scale = dimensions
	part.material_override = material
	attachment.add_child(part)

func _attach_box(bone_name: String, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	_attach_mesh(bone_name, at, mesh, material)

func _attach_mesh(bone_name: String, at: Vector3, mesh: Mesh, material: Material) -> void:
	var attachment := _attachment(bone_name)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	attachment.add_child(part)

func _attachment(bone_name: String) -> BoneAttachment3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone_name
	skeleton.add_child(attachment)
	return attachment

func _pose(bone_name: String, euler: Vector3) -> void:
	if bone_ids.has(bone_name):
		target_bone_rotations[bone_name] = Quaternion.from_euler(euler)

func _apply_pose_blend(delta: float) -> void:
	var blend := clampf(delta * pose_blend_speed, 0.0, 1.0)
	for bone_name in bone_ids:
		var bone_index := int(bone_ids[bone_name])
		var target: Quaternion = target_bone_rotations.get(bone_name, Quaternion.IDENTITY)
		var current: Quaternion = skeleton.get_bone_pose_rotation(bone_index)
		skeleton.set_bone_pose_rotation(bone_index, current.slerp(target, blend))

func _material(color: Color, roughness_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	return material
