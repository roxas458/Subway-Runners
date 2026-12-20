extends CanvasLayer
## Responsive main menu, character selection, cosmetics shop, settings and results.

signal play_requested
signal host_room_requested(port: int)
signal join_room_requested(address: String, port: int)
signal disconnect_room_requested
signal ready_requested(value: bool)
signal lobby_opened
signal settings_changed(music_enabled: bool, sound_enabled: bool, quality: String)

const RunnerVisual = preload("res://scripts/runner_visual.gd")
const SaveData = preload("res://scripts/save_data.gd")
const CityBuilding = preload("res://scripts/city_building.gd")

var save_data: RefCounted
var menu_root: Control
var main_frame: PanelContainer
var hero_grid: GridContainer
var preview_card: PanelContainer
var preview_container: SubViewportContainer
var action_grid: GridContainer
var modal_panel: PanelContainer
var result_panel: PanelContainer
var coop_results_label: Label
var coin_label: Label
var skin_name_label: Label
var skin_status_label: Label
var skin_action_button: Button
var preview_visual: Node3D
var preview_rotation_speed := 0.22
var skin_index := 0
var skin_ids: Array[String] = ["runner", "neon", "sunset", "forest"]
var music_toggle: CheckButton
var sound_toggle: CheckButton
var quality_option: OptionButton
var network_status_label: Label
var invite_code_label: Label
var address_input: LineEdit
var port_input: SpinBox
var lobby_state_label: Label
var lobby_roster_label: Label
var ready_button: Button
var lobby_ready_toggle := false
var menu_animation_tween: Tween
var ui_audio_player: AudioStreamPlayer

func _ready() -> void:
	layer = 20

func _process(delta: float) -> void:
	if is_instance_valid(preview_visual) and menu_root.visible:
		preview_visual.rotation.y += delta * preview_rotation_speed

func setup(profile: RefCounted) -> void:
	save_data = profile
	_setup_ui_audio()
	skin_index = maxi(0, skin_ids.find(save_data.get_selected_skin()))
	_build_interface()
	_refresh_menu()

func _build_interface() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	menu_root = Control.new()
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(menu_root)

	var background := ColorRect.new()
	background.color = Color(0.025, 0.055, 0.11, 1.0)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_root.add_child(background)
	_build_menu_backdrop(menu_root)
	var tint := ColorRect.new()
	tint.color = Color(0.015, 0.035, 0.075, 0.48)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(tint)
	_add_glow(menu_root, Vector2(0.08, 0.18), Vector2(0.28, 0.48), Color(0.04, 0.32, 0.52, 0.35))
	_add_glow(menu_root, Vector2(0.70, 0.58), Vector2(0.26, 0.40), Color(0.34, 0.12, 0.48, 0.28))
	main_frame = PanelContainer.new()
	var frame := main_frame
	frame.anchor_left = 0.5
	frame.anchor_top = 0.5
	frame.anchor_right = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -520
	frame.offset_top = -315
	frame.offset_right = 520
	frame.offset_bottom = 315
	frame.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.075, 0.13, 0.94), Color(0.15, 0.55, 0.78, 0.65), 24))
	menu_root.add_child(frame)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	frame.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := _label("SUBWAY RUNNERS", 42, Color(0.96, 0.98, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	coin_label = _label("◉ 0", 22, Color(1.0, 0.78, 0.24))
	coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(coin_label)

	var subtitle := _label("CITY DASH  ·  RUN FAST. STAY FREE.", 15, Color(0.42, 0.82, 0.98))
	layout.add_child(subtitle)

	var hero_grid := GridContainer.new()
	self.hero_grid = hero_grid
	hero_grid.columns = 2
	hero_grid.add_theme_constant_override("h_separation", 24)
	hero_grid.add_theme_constant_override("v_separation", 12)
	hero_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(hero_grid)
	_build_preview(hero_grid)

	var character_column := VBoxContainer.new()
	character_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	character_column.alignment = BoxContainer.ALIGNMENT_CENTER
	character_column.add_theme_constant_override("separation", 12)
	hero_grid.add_child(character_column)
	character_column.add_child(_label("YOUR RUNNER", 13, Color(0.48, 0.75, 0.88)))
	skin_name_label = _label("STREET RUNNER", 27, Color.WHITE)
	character_column.add_child(skin_name_label)
	skin_status_label = _label("READY TO RUN", 14, Color(0.56, 0.86, 0.74))
	character_column.add_child(skin_status_label)
	var selection_row := HBoxContainer.new()
	selection_row.alignment = BoxContainer.ALIGNMENT_CENTER
	character_column.add_child(selection_row)
	var previous := _button("‹", Vector2(58, 48))
	previous.pressed.connect(_previous_skin)
	selection_row.add_child(previous)
	var next := _button("›", Vector2(58, 48))
	next.pressed.connect(_next_skin)
	selection_row.add_child(next)
	skin_action_button = _button("UNLOCK", Vector2(230, 48), true)
	skin_action_button.pressed.connect(_select_or_buy_skin)
	character_column.add_child(skin_action_button)
	character_column.add_child(_label("Collect coins during runs to unlock new looks.", 12, Color(0.58, 0.68, 0.78)))

	action_grid = GridContainer.new()
	action_grid.columns = 7
	action_grid.add_theme_constant_override("h_separation", 12)
	action_grid.add_theme_constant_override("v_separation", 10)
	layout.add_child(action_grid)
	var play := _button("▶   START RUN", Vector2(230, 58), true)
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(func(): play_requested.emit())
	action_grid.add_child(play)
	var runners := _button("RUNNERS", Vector2(130, 58))
	runners.pressed.connect(_open_runners)
	action_grid.add_child(runners)
	var shop := _button("SHOP", Vector2(115, 58))
	shop.pressed.connect(_open_shop)
	action_grid.add_child(shop)
	var profile := _button("PROFILE", Vector2(120, 58))
	profile.pressed.connect(_open_profile)
	action_grid.add_child(profile)
	var achievements := _button("AWARDS", Vector2(120, 58))
	achievements.pressed.connect(_open_achievements)
	action_grid.add_child(achievements)
	var settings := _button("SETTINGS", Vector2(130, 58))
	settings.pressed.connect(_open_settings)
	action_grid.add_child(settings)
	var coop := _button("CO-OP", Vector2(135, 58))
	coop.pressed.connect(_open_coop_preview)
	action_grid.add_child(coop)

	modal_panel = PanelContainer.new()
	modal_panel.set_anchors_preset(Control.PRESET_CENTER)
	modal_panel.size = Vector2(620, 580)
	modal_panel.position = Vector2(-310, -290)
	modal_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.075, 0.13, 0.99), Color(0.16, 0.62, 0.82, 0.9), 20))
	root.add_child(modal_panel)
	modal_panel.hide()

	result_panel = PanelContainer.new()
	result_panel.set_anchors_preset(Control.PRESET_CENTER)
	result_panel.size = Vector2(600, 440)
	result_panel.position = Vector2(-300, -220)
	result_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.075, 0.13, 0.98), Color(0.96, 0.67, 0.20, 0.9), 22))
	root.add_child(result_panel)
	result_panel.hide()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()

func _build_menu_backdrop(parent: Control) -> void:
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(container)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 6.2, 15.5)
	camera.fov = 58.0
	world.add_child(camera)
	camera.look_at(Vector3(0, 1.2, -7.0), Vector3.UP)
	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-38, -24, 0)
	sunlight.light_energy = 1.35
	world.add_child(sunlight)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-3.5, 5.0, 5.0)
	fill.light_energy = 1.0
	fill.omni_range = 22.0
	world.add_child(fill)

	var road := MeshInstance3D.new()
	var road_mesh := BoxMesh.new()
	road_mesh.size = Vector3(9.0, 0.22, 48.0)
	road.mesh = road_mesh
	road.position = Vector3(0, -0.12, -9.0)
	var road_material := StandardMaterial3D.new()
	road_material.albedo_color = Color(0.18, 0.22, 0.32)
	road_material.roughness = 0.9
	road.material_override = road_material
	world.add_child(road)
	for lane_x in [-1.2, 1.2]:
		var line := MeshInstance3D.new()
		var line_mesh := BoxMesh.new()
		line_mesh.size = Vector3(0.045, 0.025, 46.0)
		line.mesh = line_mesh
		line.position = Vector3(lane_x, 0.015, -9.0)
		var line_material := StandardMaterial3D.new()
		line_material.albedo_color = Color(0.72, 0.84, 0.94)
		line.material_override = line_material
		world.add_child(line)
	for side in [-1.0, 1.0]:
		for index in range(3):
			var building := CityBuilding.new()
			building.position = Vector3(side * (7.2 + float(index % 2) * 1.2), 0, -float(index) * 12.0 - 8.0)
			world.add_child(building)
			building.configure(5.5, 12.0 + float(index % 2) * 4.0, 9.0, [Color(0.16, 0.28, 0.42), Color(0.38, 0.29, 0.25), Color(0.20, 0.34, 0.34)][index], 700 + index * 19 + int(side))
	var runner := RunnerVisual.new()
	runner.position = Vector3(0, 0, 1.2)
	world.add_child(runner)
	runner.set_mode("run")

func _build_preview(parent: GridContainer) -> void:
	preview_card = PanelContainer.new()
	preview_card.custom_minimum_size = Vector2(300, 290)
	preview_card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.14, 0.22, 0.85), Color(0.16, 0.42, 0.58, 0.7), 18))
	parent.add_child(preview_card)
	if DisplayServer.get_name() == "headless":
		var fallback := ColorRect.new()
		fallback.color = Color(0.08, 0.20, 0.30, 0.9)
		fallback.custom_minimum_size = Vector2(280, 270)
		preview_card.add_child(fallback)
		var fallback_label := _label("3D RUNNER PREVIEW", 16, Color(0.55, 0.85, 1.0))
		fallback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback.add_child(fallback_label)
		return
	preview_container = SubViewportContainer.new()
	preview_container.stretch = true
	preview_container.custom_minimum_size = Vector2(280, 270)
	preview_card.add_child(preview_container)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(320, 300)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview_container.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.42, -5.8)
	camera.fov = 34.0
	world.add_child(camera)
	camera.look_at(Vector3(0, 1.12, 0), Vector3.UP)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-28, -25, 0)
	key_light.light_energy = 1.5
	world.add_child(key_light)
	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(-2, 2, 2)
	fill_light.light_energy = 0.65
	world.add_child(fill_light)
	preview_visual = RunnerVisual.new()
	world.add_child(preview_visual)

func _refresh_menu() -> void:
	if not is_instance_valid(coin_label) or save_data == null:
		return
	coin_label.text = "◉  %d" % save_data.get_coins()
	var skin_id := skin_ids[skin_index]
	var skin: Dictionary = SaveData.SKINS[skin_id]
	skin_name_label.text = skin["name"]
	var unlocked: bool = save_data.is_skin_unlocked(skin_id)
	if not unlocked:
		skin_status_label.text = "LOCKED  ·  %d COINS" % int(skin["price"])
		skin_status_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.28))
	elif save_data.get_selected_skin() == skin_id:
		skin_status_label.text = "CURRENT OUTFIT"
		skin_status_label.add_theme_color_override("font_color", Color(0.45, 0.92, 0.68))
	else:
		skin_status_label.text = "UNLOCKED"
		skin_status_label.add_theme_color_override("font_color", Color(0.56, 0.82, 0.98))
	if is_instance_valid(preview_visual):
		preview_visual.apply_skin(skin["jacket"], skin["accent"])
		preview_visual.apply_character_style(skin_id)
		preview_visual.set_mode("idle")
	if is_instance_valid(skin_action_button):
		if not unlocked:
			skin_action_button.text = "UNLOCK · %d COINS" % int(skin["price"])
			skin_action_button.disabled = save_data.get_coins() < int(skin["price"])
		elif save_data.get_selected_skin() == skin_id:
			skin_action_button.text = "EQUIPPED"
			skin_action_button.disabled = true
		else:
			skin_action_button.text = "EQUIP"
			skin_action_button.disabled = false

func _previous_skin() -> void:
	skin_index = (skin_index - 1 + skin_ids.size()) % skin_ids.size()
	_refresh_menu()

func _next_skin() -> void:
	skin_index = (skin_index + 1) % skin_ids.size()
	_refresh_menu()

func _select_or_buy_skin() -> void:
	var skin_id := skin_ids[skin_index]
	if save_data.is_skin_unlocked(skin_id):
		save_data.select_skin(skin_id)
	else:
		save_data.purchase_skin(skin_id)
	_refresh_menu()

func _open_runners() -> void:
	_clear_modal()
	var content := _modal_content("RUNNER COLLECTION", "Choose a runner identity. Each look has its own silhouette, outfit and animation style.")
	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation", 12)
	content.add_child(summary)
	summary.add_child(_label("WALLET  %d ◉" % save_data.get_coins(), 15, Color(1.0, 0.78, 0.24)))
	summary.add_child(_label("BEST  %d m" % save_data.get_best_distance(), 15, Color(0.55, 0.82, 0.98)))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	content.add_child(list)
	for skin_id in skin_ids:
		var skin: Dictionary = SaveData.SKINS[skin_id]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.12, 0.19, 0.94), Color(0.15, 0.38, 0.52, 0.7), 12))
		list.add_child(row)
		var row_content := HBoxContainer.new()
		row_content.add_theme_constant_override("separation", 12)
		row.add_child(row_content)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_content.add_child(details)
		details.add_child(_label(str(skin["name"]), 15, Color.WHITE))
		var status := "OWNED" if save_data.is_skin_unlocked(skin_id) else "LOCKED  ·  %d COINS" % int(skin["price"])
		if save_data.get_selected_skin() == skin_id:
			status = "EQUIPPED  ·  ACTIVE RUNNER"
		details.add_child(_label(status, 11, Color(0.48, 0.82, 0.96)))
		var action_text := _skin_action_text(skin_id)
		if not save_data.is_skin_unlocked(skin_id):
			action_text = "UNLOCK · %d" % int(skin["price"])
		var action := _button(action_text, Vector2(138, 40))
		action.disabled = save_data.is_skin_unlocked(skin_id) and save_data.get_selected_skin() == skin_id
		action.pressed.connect(_shop_skin_action.bind(skin_id))
		row_content.add_child(action)
	_add_close_button(content)

func _open_shop() -> void:
	_clear_modal()
	var margin := _modal_content("RUNNER COLLECTION", "Wallet: %d coins · unlock outfits earned in your runs." % save_data.get_coins())
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	margin.add_child(list)
	for skin_id in skin_ids:
		var skin: Dictionary = SaveData.SKINS[skin_id]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.12, 0.19, 0.96), Color(0.16, 0.42, 0.58, 0.75), 14))
		list.add_child(row)
		var row_content := HBoxContainer.new()
		row_content.add_theme_constant_override("separation", 14)
		row.add_child(row_content)
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(12, 58)
		swatch.color = skin["jacket"]
		row_content.add_child(swatch)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_content.add_child(details)
		details.add_child(_label(str(skin["name"]), 14, Color.WHITE))
		details.add_child(_label("OWNED" if save_data.is_skin_unlocked(skin_id) else "PRICE  %d COINS" % int(skin["price"]), 11, Color(0.56, 0.78, 0.88)))
		var action_text := _skin_action_text(skin_id)
		if not save_data.is_skin_unlocked(skin_id):
			action_text = "BUY"
		var action := _button(action_text, Vector2(112, 42))
		action.disabled = save_data.is_skin_unlocked(skin_id) and save_data.get_selected_skin() == skin_id
		action.pressed.connect(_shop_skin_action.bind(skin_id))
		row_content.add_child(action)
	_add_close_button(list)

func _skin_action_text(skin_id: String) -> String:
	if not save_data.is_skin_unlocked(skin_id):
		return "UNLOCK"
	if save_data.get_selected_skin() == skin_id:
		return "EQUIPPED"
	return "EQUIP"

func _shop_skin_action(skin_id: String) -> void:
	if save_data.is_skin_unlocked(skin_id):
		save_data.select_skin(skin_id)
	else:
		save_data.purchase_skin(skin_id)
	skin_index = skin_ids.find(skin_id)
	_open_shop()
	_refresh_menu()

func _open_profile() -> void:
	_clear_modal()
	var content := _modal_content("RUNNER PROFILE", "Your progress across every run.")
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.13, 0.21, 0.96), Color(0.18, 0.58, 0.78, 0.8), 16))
	content.add_child(card)
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 20)
	stats.add_theme_constant_override("v_separation", 14)
	card.add_child(stats)
	_add_stat(stats, "TOTAL COINS", str(save_data.get_coins()))
	_add_stat(stats, "BEST DISTANCE", "%d m" % save_data.get_best_distance())
	_add_stat(stats, "RUNS COMPLETED", str(int(save_data.config.get_value("profile", "runs_completed", 0))))
	_add_stat(stats, "OUTFITS OWNED", str(save_data.get_unlocked_skins().size()))
	content.add_child(_label("ACTIVE RUNNER  ·  %s" % SaveData.SKINS[save_data.get_selected_skin()]["name"], 14, Color(0.46, 0.84, 0.98)))
	_add_close_button(content)

func _add_stat(parent: GridContainer, heading: String, value: String) -> void:
	var cell := VBoxContainer.new()
	cell.add_child(_label(heading, 10, Color(0.48, 0.72, 0.84)))
	cell.add_child(_label(value, 23, Color.WHITE))
	parent.add_child(cell)

func _open_achievements() -> void:
	_clear_modal()
	var content := _modal_content("ACHIEVEMENTS", "Milestones earned during your subway runs.")
	var best: int = int(save_data.get_best_distance())
	var runs := int(save_data.config.get_value("profile", "runs_completed", 0))
	var total_coins := int(save_data.config.get_value("profile", "lifetime_coins", 0))
	var unlocked: int = save_data.get_unlocked_skins().size()
	var achievements := [
		["FIRST STEPS", "Complete your first run", runs >= 1],
		["CITY EXPLORER", "Travel 1,000 metres in one run", best >= 1000],
		["LONG DISTANCE", "Travel 5,000 metres in one run", best >= 5000],
		["COIN COLLECTOR", "Collect 500 coins across runs", total_coins >= 500],
		["STYLE ICON", "Unlock all four runner outfits", unlocked >= 4]
	]
	for achievement in achievements:
		var row := HBoxContainer.new()
		content.add_child(row)
		var state := "UNLOCKED  ✓" if achievement[2] else "LOCKED"
		var color := Color(0.44, 0.91, 0.68) if achievement[2] else Color(0.56, 0.66, 0.75)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_child(_label(achievement[0], 14, Color.WHITE))
		details.add_child(_label(achievement[1], 11, Color(0.58, 0.72, 0.82)))
		row.add_child(details)
		row.add_child(_label(state, 11, color))
	_add_close_button(content)

func _setup_ui_audio() -> void:
	ui_audio_player = AudioStreamPlayer.new()
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = 22050
	audio.stereo = false
	var samples := PackedByteArray()
	for index in range(1102):
		var envelope := 1.0 - float(index) / 1102.0
		var sample := sin(TAU * 660.0 * float(index) / 22050.0) * envelope * 0.12
		var value := int(clampi(int(sample * 32767.0), -32768, 32767))
		samples.append(value & 0xff)
		samples.append((value >> 8) & 0xff)
	audio.data = samples
	ui_audio_player.stream = audio
	add_child(ui_audio_player)

func _play_ui_sound() -> void:
	if bool(save_data.get_setting("sound", true)) and is_instance_valid(ui_audio_player):
		ui_audio_player.play()

func _open_coop_preview() -> void:
	_clear_modal()
	var content := _modal_content("CO-OP RUNS", "Host a room or join with a six-character online room code or direct IP.")
	network_status_label = _label("Not connected", 14, Color(0.58, 0.84, 0.96))
	content.add_child(network_status_label)
	lobby_state_label = _label("Lobby · waiting for players", 13, Color(0.62, 0.88, 0.76))
	content.add_child(lobby_state_label)
	lobby_roster_label = _label("🔵 PLAYER 1 · Street Runner · READY", 12, Color(0.84, 0.91, 0.98))
	lobby_roster_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(lobby_roster_label)
	ready_button = _button("MARK READY", Vector2(190, 44), true)
	ready_button.pressed.connect(_toggle_lobby_ready)
	content.add_child(ready_button)
	invite_code_label = _label("Invite code appears here after hosting.", 13, Color(1.0, 0.78, 0.24))
	invite_code_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(invite_code_label)
	var port_row := HBoxContainer.new()
	content.add_child(port_row)
	port_row.add_child(_label("Port", 14, Color.WHITE))
	port_input = SpinBox.new()
	port_input.min_value = 1024
	port_input.max_value = 65535
	port_input.value = 27015
	port_input.custom_minimum_size = Vector2(130, 40)
	port_row.add_child(port_input)
	var host_button := _button("HOST ROOM", Vector2(190, 48), true)
	host_button.pressed.connect(func(): host_room_requested.emit(int(port_input.value)))
	content.add_child(host_button)
	var divider_label := _label("OR JOIN A FRIEND", 13, Color(0.55, 0.76, 0.87))
	content.add_child(divider_label)
	address_input = LineEdit.new()
	address_input.placeholder_text = "Room code or host IP address"
	address_input.custom_minimum_size = Vector2(0, 42)
	content.add_child(address_input)
	var join_button := _button("JOIN ROOM", Vector2(190, 48))
	join_button.pressed.connect(_submit_join_request)
	content.add_child(join_button)
	var disconnect_button := _button("DISCONNECT", Vector2(160, 40))
	disconnect_button.pressed.connect(func(): disconnect_room_requested.emit())
	content.add_child(disconnect_button)
	content.add_child(_label("Room codes require the configured online directory and a reachable dedicated UDP server.", 11, Color(0.58, 0.68, 0.78)))
	_add_close_button(content)
	lobby_opened.emit()

func _toggle_lobby_ready() -> void:
	lobby_ready_toggle = not lobby_ready_toggle
	ready_button.text = "READY ✓" if lobby_ready_toggle else "MARK READY"
	ready_requested.emit(lobby_ready_toggle)

func set_ready_button_state(value: bool) -> void:
	lobby_ready_toggle = value
	if is_instance_valid(ready_button):
		ready_button.text = "READY ✓" if value else "MARK READY"

func set_lobby_state(summary: String, all_ready: bool, roster_text: String = "") -> void:
	if is_instance_valid(lobby_state_label):
		lobby_state_label.text = summary + (" · ALL READY" if all_ready else " · WAITING")
	if is_instance_valid(lobby_roster_label) and not roster_text.is_empty():
		lobby_roster_label.text = roster_text
func set_network_status(message: String, invite_code: String = "") -> void:
	if is_instance_valid(network_status_label):
		network_status_label.text = message
	if is_instance_valid(invite_code_label) and not invite_code.is_empty():
		invite_code_label.text = "INVITE  %s" % invite_code

func _open_settings() -> void:
	_clear_modal()
	var margin := _modal_content("SETTINGS", "Tune the game to your device and preferences.")
	var options := VBoxContainer.new()
	options.add_theme_constant_override("separation", 18)
	margin.add_child(options)
	music_toggle = CheckButton.new()
	music_toggle.text = "Music"
	music_toggle.button_pressed = bool(save_data.get_setting("music", true))
	options.add_child(music_toggle)
	sound_toggle = CheckButton.new()
	sound_toggle.text = "Sound effects"
	sound_toggle.button_pressed = bool(save_data.get_setting("sound", true))
	options.add_child(sound_toggle)
	var quality_row := HBoxContainer.new()
	options.add_child(quality_row)
	quality_row.add_child(_label("Graphics quality", 15, Color.WHITE))
	quality_option = OptionButton.new()
	quality_option.add_item("Performance", 0)
	quality_option.add_item("Balanced", 1)
	quality_option.add_item("Quality", 2)
	var quality := str(save_data.get_setting("quality", "balanced"))
	quality_option.select({"performance": 0, "balanced": 1, "quality": 2}.get(quality, 1))
	quality_row.add_child(quality_option)
	music_toggle.toggled.connect(_on_music_toggled)
	sound_toggle.toggled.connect(_on_sound_toggled)
	quality_option.item_selected.connect(_on_quality_selected)
	_add_close_button(options)

func _on_music_toggled(value: bool) -> void:
	save_data.set_setting("music", value)
	_emit_settings()

func _on_sound_toggled(value: bool) -> void:
	save_data.set_setting("sound", value)
	_emit_settings()

func _on_quality_selected(index: int) -> void:
	var values := ["performance", "balanced", "quality"]
	save_data.set_setting("quality", values[index])
	_emit_settings()

func _emit_settings() -> void:
	settings_changed.emit(bool(save_data.get_setting("music", true)), bool(save_data.get_setting("sound", true)), str(save_data.get_setting("quality", "balanced")))

func _modal_content(heading: String, description: String) -> VBoxContainer:
	modal_panel.show()
	modal_panel.modulate.a = 0.0
	modal_panel.scale = Vector2(0.97, 0.97)
	if is_instance_valid(menu_animation_tween):
		menu_animation_tween.kill()
	menu_animation_tween = create_tween().set_parallel(true)
	menu_animation_tween.tween_property(modal_panel, "modulate:a", 1.0, 0.16)
	menu_animation_tween.tween_property(modal_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	modal_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)
	column.add_child(_label(heading, 26, Color.WHITE))
	column.add_child(_label(description, 13, Color(0.6, 0.76, 0.86)))
	return column

func _add_close_button(parent: VBoxContainer) -> void:
	var close := _button("CLOSE", Vector2(140, 44))
	close.pressed.connect(func(): modal_panel.hide())
	parent.add_child(close)

func _clear_modal() -> void:
	for child in modal_panel.get_children():
		child.queue_free()
	modal_panel.show()

func show_menu() -> void:
	menu_root.show()
	modal_panel.hide()
	result_panel.hide()
	_refresh_menu()

func hide_menu() -> void:
	menu_root.hide()
	modal_panel.hide()
	result_panel.hide()

func show_results(distance: int, earned: int, best: int, total_coins: int, coop_results: Dictionary = {}) -> void:
	menu_root.hide()
	modal_panel.hide()
	result_panel.show()
	for child in result_panel.get_children():
		child.queue_free()
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	result_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)
	column.add_child(_label("RUN OVER", 30, Color.WHITE))
	column.add_child(_label("%d m" % distance, 42, Color(0.35, 0.82, 1.0)))
	column.add_child(_label("COINS EARNED   +%d" % earned, 20, Color(1.0, 0.78, 0.24)))
	column.add_child(_label("PERSONAL BEST   %d m" % best, 16, Color(0.68, 0.82, 0.94)))
	column.add_child(_label("WALLET   %d ◉" % total_coins, 15, Color(0.9, 0.92, 0.96)))
	coop_results_label = _label("", 13, Color(0.70, 0.86, 0.96))
	coop_results_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(coop_results_label)
	set_coop_results(coop_results)
	var again := _button("▶  RUN AGAIN", Vector2(260, 52), true)
	again.pressed.connect(func():
		result_panel.hide()
		play_requested.emit()
	)
	column.add_child(again)
	var home := _button("MAIN MENU", Vector2(260, 46))
	home.pressed.connect(show_menu)
	column.add_child(home)

func set_coop_results(results: Dictionary) -> void:
	if not is_instance_valid(coop_results_label) or results.is_empty():
		return
	var peer_ids: Array = results.keys()
	peer_ids.sort()
	var rows := PackedStringArray(["CO-OP RESULTS"])
	for peer_id in peer_ids:
		var result: Dictionary = results[peer_id]
		rows.append("PLAYER %s  ·  %d m  ·  %d coins" % [str(peer_id), int(result.get("distance", 0)), int(result.get("coins", 0))])
	coop_results_label.text = "\n".join(rows)

func _add_glow(parent: Control, anchor: Vector2, extent: Vector2, tint: Color) -> void:
	var glow := ColorRect.new()
	glow.color = tint
	glow.anchor_left = anchor.x
	glow.anchor_top = anchor.y
	glow.anchor_right = anchor.x + extent.x
	glow.anchor_bottom = anchor.y + extent.y
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(glow)

func _label(text_value: String, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label

func _button(text_value: String, minimum: Vector2, primary: bool = false) -> Button:
	var button := Button.new()
	button.pressed.connect(_play_ui_sound)
	button.text = text_value
	button.custom_minimum_size = minimum
	button.add_theme_font_size_override("font_size", 15 if primary else 13)
	var normal := _panel_style(Color(0.05, 0.29, 0.43, 0.95) if primary else Color(0.08, 0.15, 0.24, 0.95), Color(0.20, 0.72, 0.92, 0.9), 12)
	var hover := _panel_style(Color(0.08, 0.40, 0.56, 1.0), Color(0.48, 0.86, 1.0, 1.0), 12)
	var pressed := _panel_style(Color(0.03, 0.20, 0.32, 1.0), Color(0.12, 0.52, 0.72, 1.0), 12)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", _panel_style(Color(0.08, 0.10, 0.14, 0.8), Color(0.18, 0.22, 0.28, 0.8), 12))
	button.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(0.48, 0.55, 0.62))
	return button

func _panel_style(fill: Color, border_color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _on_viewport_resized() -> void:
	if not is_instance_valid(main_frame):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var half_width := minf(520.0, viewport_size.x * 0.46)
	var half_height := minf(315.0, viewport_size.y * 0.46)
	main_frame.offset_left = -half_width
	main_frame.offset_right = half_width
	main_frame.offset_top = -half_height
	main_frame.offset_bottom = half_height
	var compact := viewport_size.x < 760.0
	if is_instance_valid(modal_panel):
		var modal_width := minf(620.0, viewport_size.x - 32.0)
		var modal_height := minf(580.0, viewport_size.y - 32.0)
		modal_panel.size = Vector2(maxf(300.0, modal_width), maxf(300.0, modal_height))
		modal_panel.position = -modal_panel.size * 0.5
	if is_instance_valid(result_panel):
		var result_width := minf(600.0, viewport_size.x - 32.0)
		var result_height := minf(440.0, viewport_size.y - 32.0)
		result_panel.size = Vector2(maxf(300.0, result_width), maxf(300.0, result_height))
		result_panel.position = -result_panel.size * 0.5
	if is_instance_valid(hero_grid):
		hero_grid.columns = 1 if compact else 2
	if is_instance_valid(preview_card):
		preview_card.custom_minimum_size = Vector2(210, 175) if compact else Vector2(300, 290)
	if is_instance_valid(preview_container):
		preview_container.custom_minimum_size = Vector2(190, 160) if compact else Vector2(280, 270)
	if is_instance_valid(action_grid):
		action_grid.columns = 2 if compact else 4
		if compact:
			for action_button in action_grid.get_children():
				action_button.custom_minimum_size = Vector2(maxf(118.0, (viewport_size.x - 100.0) * 0.5), 48)
		else:
			for action_index in range(action_grid.get_child_count()):
				action_grid.get_child(action_index).custom_minimum_size = [Vector2(220, 58), Vector2(130, 58), Vector2(115, 58), Vector2(120, 58), Vector2(120, 58), Vector2(130, 58), Vector2(135, 58)][action_index]

func _submit_join_request() -> void:
	var address := address_input.text.strip_edges()
	var port := int(port_input.value)
	var parts := address.split(":")
	if parts.size() == 2 and parts[1].is_valid_int():
		address = parts[0]
		port = clampi(int(parts[1]), 1024, 65535)
		port_input.value = port
	join_room_requested.emit(address, port)
