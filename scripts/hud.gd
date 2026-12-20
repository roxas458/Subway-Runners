extends CanvasLayer

var score_label: Label
var coin_label: Label
var record_label: Label
var powerup_label: Label
var message_label: Label
var hint_panel: PanelContainer
var hint_elapsed := 0.0

func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var stats_panel := PanelContainer.new()
	stats_panel.position = Vector2(22, 20)
	stats_panel.custom_minimum_size = Vector2(245, 112)
	stats_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.055, 0.10, 0.82), Color(0.35, 0.72, 0.92, 0.72)))
	root.add_child(stats_panel)
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 3)
	stats_panel.add_child(stats)
	score_label = _make_label(stats, "DISTANCE  0 m", 25, Color.WHITE)
	coin_label = _make_label(stats, "COINS  0", 19, Color(1.0, 0.80, 0.24))
	record_label = _make_label(stats, "BEST  0 m", 15, Color(0.72, 0.84, 0.96))

	var power_panel := PanelContainer.new()
	power_panel.anchor_left = 1.0
	power_panel.anchor_right = 1.0
	power_panel.offset_left = -220
	power_panel.offset_right = -22
	power_panel.offset_top = 20
	power_panel.offset_bottom = 68
	power_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.055, 0.10, 0.82), Color(0.96, 0.72, 0.20, 0.65)))
	root.add_child(power_panel)
	powerup_label = _make_label(power_panel, " ", 17, Color(0.42, 0.88, 1.0))
	powerup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	powerup_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	powerup_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	hint_panel = PanelContainer.new()
	hint_panel.anchor_left = 0.5
	hint_panel.anchor_right = 0.5
	hint_panel.offset_left = -245
	hint_panel.offset_right = 245
	hint_panel.offset_top = 20
	hint_panel.offset_bottom = 62
	hint_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.055, 0.10, 0.72), Color(0.45, 0.72, 0.88, 0.42)))
	root.add_child(hint_panel)
	message_label = _make_label(hint_panel, "A / D  MOVE     SPACE  JUMP     S  SLIDE", 13, Color(0.88, 0.94, 1.0))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	if is_instance_valid(hint_panel) and hint_panel.visible:
		hint_elapsed += delta
		if hint_elapsed >= 8.0:
			hint_panel.hide()

func _make_label(parent: Control, text_value: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func set_values(score: int, coins: int, best_distance: int = 0) -> void:
	score_label.text = "DISTANCE  %d m" % score
	coin_label.text = "COINS  %d" % coins
	record_label.text = "BEST  %d m" % best_distance

func set_powerup(label_text: String) -> void:
	powerup_label.text = label_text if not label_text.is_empty() else "NO BOOST ACTIVE"

func show_game_over(final_distance: int, best_distance: int) -> void:
	hint_panel.show()
	message_label.text = "RUN OVER  ·  %d m  ·  BEST %d m  ·  PRESS R TO RESTART" % [final_distance, best_distance]

func _panel_style(fill: Color, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style
