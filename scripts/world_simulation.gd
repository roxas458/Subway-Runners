extends Node
## Seeded day/night and weather controller. Uses low-cost CPU particles for GL Compatibility.

const DAY_LENGTH := 240.0
const WEATHER_LENGTH := 75.0

var target_environment: Environment
var sun: DirectionalLight3D
var sky_material: ProceduralSkyMaterial
var rain: CPUParticles3D
var snow: CPUParticles3D
var world_seed := 1
var elapsed := 0.0
var weather_id := "clear"
var _weather_slot := -1

func configure(environment: Environment, directional_light: DirectionalLight3D) -> void:
	target_environment = environment
	sun = directional_light
	if environment.sky != null and environment.sky.sky_material is ProceduralSkyMaterial:
		sky_material = environment.sky.sky_material
	_create_precipitation()
	set_seed(1)

func set_seed(seed_value: int) -> void:
	world_seed = maxi(1, seed_value)
	elapsed = 0.0
	_weather_slot = -1
	_update_weather_slot()
	_apply_environment(0.0)

func tick(delta: float) -> void:
	if not is_instance_valid(target_environment) or not is_instance_valid(sun):
		return
	elapsed += delta
	var slot := int(floor(elapsed / WEATHER_LENGTH))
	if slot != _weather_slot:
		_update_weather_slot()
	_apply_environment(delta)

func set_quality(quality: String) -> void:
	var particle_amount := 55
	match quality:
		"performance":
			particle_amount = 24
		"quality":
			particle_amount = 100
		_:
			particle_amount = 55
	if is_instance_valid(rain):
		rain.amount = particle_amount
	if is_instance_valid(snow):
		snow.amount = maxi(16, int(particle_amount * 0.55))

func get_weather_id() -> String:
	return weather_id

func get_time_of_day() -> String:
	var phase := fposmod(elapsed + float(world_seed % int(DAY_LENGTH)), DAY_LENGTH) / DAY_LENGTH
	if phase < 0.20 or phase >= 0.82:
		return "night"
	if phase < 0.30:
		return "sunrise"
	if phase < 0.70:
		return "day"
	return "sunset"

func _update_weather_slot() -> void:
	_weather_slot = int(floor(elapsed / WEATHER_LENGTH))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(float(world_seed) + float(_weather_slot + 1) * 65537.0))
	var roll := rng.randf()
	if roll < 0.48:
		weather_id = "clear"
	elif roll < 0.70:
		weather_id = "rain"
	elif roll < 0.87:
		weather_id = "fog"
	else:
		weather_id = "snow"
	if is_instance_valid(rain):
		rain.emitting = weather_id == "rain"
	if is_instance_valid(snow):
		snow.emitting = weather_id == "snow"

func _apply_environment(_delta: float) -> void:
	var phase := fposmod(elapsed + float(world_seed % int(DAY_LENGTH)), DAY_LENGTH) / DAY_LENGTH
	var daylight := 0.5 - 0.5 * cos(phase * TAU)
	var night_top := Color(0.012, 0.025, 0.075)
	var day_top := Color(0.12, 0.30, 0.52)
	var night_horizon := Color(0.055, 0.075, 0.14)
	var day_horizon := Color(0.65, 0.78, 0.88)
	var weather_dim := 0.68 if weather_id in ["rain", "fog", "snow"] else 1.0
	if is_instance_valid(sky_material):
		sky_material.sky_top_color = night_top.lerp(day_top, daylight)
		sky_material.sky_horizon_color = night_horizon.lerp(day_horizon, daylight)
		sky_material.ground_bottom_color = Color(0.025, 0.035, 0.055).lerp(Color(0.22, 0.25, 0.27), daylight)
		sky_material.ground_horizon_color = sky_material.sky_horizon_color
	if is_instance_valid(sun):
		sun.rotation_degrees = Vector3(lerpf(-12.0, -72.0, daylight), -28.0 + sin(phase * TAU) * 12.0, 0.0)
		sun.light_energy = lerpf(0.08, 1.25, daylight) * weather_dim
		sun.light_color = Color(0.56, 0.66, 0.92).lerp(Color(1.0, 0.91, 0.78), daylight)
	target_environment.ambient_light_energy = lerpf(0.22, 0.78, daylight) * (0.82 if weather_id == "fog" else 1.0)
	match weather_id:
		"rain":
			target_environment.fog_enabled = true
			target_environment.fog_density = 0.012
			target_environment.fog_light_color = Color(0.36, 0.43, 0.52)
		"fog":
			target_environment.fog_enabled = true
			target_environment.fog_density = 0.026
			target_environment.fog_light_color = Color(0.62, 0.66, 0.70)
		"snow":
			target_environment.fog_enabled = true
			target_environment.fog_density = 0.009
			target_environment.fog_light_color = Color(0.72, 0.78, 0.84)
		_:
			target_environment.fog_enabled = true
			target_environment.fog_density = lerpf(0.003, 0.007, 1.0 - daylight)

func _create_precipitation() -> void:
	var rain_mesh := QuadMesh.new()
	rain_mesh.size = Vector2(0.025, 0.32)
	var rain_material := StandardMaterial3D.new()
	rain_material.albedo_color = Color(0.62, 0.76, 0.92, 0.62)
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mesh.material = rain_material
	rain = CPUParticles3D.new()
	rain.name = "RainParticles"
	rain.amount = 100
	rain.lifetime = 1.0
	rain.emitting = false
	rain.direction = Vector3(0.04, -1.0, 0.02)
	rain.spread = 5.0
	rain.initial_velocity_min = 17.0
	rain.initial_velocity_max = 23.0
	rain.gravity = Vector3(0.0, -5.0, 0.0)
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(12.0, 1.0, 18.0)
	rain.draw_pass_1 = rain_mesh
	rain.position = Vector3(0.0, 9.0, -9.0)
	add_child(rain)

	var snow_mesh := SphereMesh.new()
	snow_mesh.radius = 0.045
	snow_mesh.height = 0.09
	var snow_material := StandardMaterial3D.new()
	snow_material.albedo_color = Color(0.92, 0.96, 1.0, 0.9)
	snow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	snow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	snow_mesh.material = snow_material
	snow = CPUParticles3D.new()
	snow.name = "SnowParticles"
	snow.amount = 55
	snow.lifetime = 5.0
	snow.emitting = false
	snow.direction = Vector3(0.0, -1.0, 0.0)
	snow.spread = 18.0
	snow.initial_velocity_min = 1.0
	snow.initial_velocity_max = 2.2
	snow.gravity = Vector3(0.0, -0.5, 0.0)
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(12.0, 3.0, 18.0)
	snow.draw_pass_1 = snow_mesh
	snow.position = Vector3(0.0, 8.0, -9.0)
	add_child(snow)
