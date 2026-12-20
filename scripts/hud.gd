extends CanvasLayer

var score_label: Label
var coin_label: Label
var record_label: Label
var powerup_label: Label
var message_label: Label

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	score_label = _make_label(root, Vector2(28, 22), 28, Color.WHITE)
	coin_label = _make_label(root, Vector2(28, 62), 22, Color(1.0, 0.82, 0.22))
	record_label = _make_label(root, Vector2(28, 94), 18, Color(0.82, 0.9, 1.0))
	powerup_label = _make_label(root, Vector2(28, 128), 20, Color(0.35, 0.9, 1.0))
	message_label = Label.new()
	message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 28)
	message_label.add_theme_color_override("font_color", Color.WHITE)
	message_label.custom_minimum_size = Vector2(720, 140)
	root.add_child(message_label)
	message_label.text = "A/D or arrows: lanes   •   Space: jump   •   S: slide"

func _make_label(parent: Control, at: Vector2, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func set_values(score: int, coins: int, best_distance: int = 0) -> void:
	score_label.text = "DISTANCE  %d m" % score
	coin_label.text = "COINS  %d" % coins
	record_label.text = "BEST  %d m" % best_distance

func set_powerup(label_text: String) -> void:
	powerup_label.text = label_text

func show_game_over(final_distance: int, best_distance: int) -> void:
	message_label.text = "RUN OVER\nDISTANCE  %d m   •   BEST  %d m\nPress R to restart" % [final_distance, best_distance]
