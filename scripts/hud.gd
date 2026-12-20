extends CanvasLayer

var score_label: Label
var coin_label: Label
var message_label: Label

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	score_label = Label.new()
	score_label.position = Vector2(28, 22)
	score_label.add_theme_font_size_override("font_size", 28)
	score_label.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(score_label)
	coin_label = Label.new()
	coin_label.position = Vector2(28, 62)
	coin_label.add_theme_font_size_override("font_size", 22)
	coin_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.22))
	root.add_child(coin_label)
	message_label = Label.new()
	message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 28)
	message_label.add_theme_color_override("font_color", Color.WHITE)
	message_label.custom_minimum_size = Vector2(720, 120)
	root.add_child(message_label)
	message_label.text = "A/D or arrows: lanes   •   Space: jump   •   S: slide"

func set_values(score: int, coins: int) -> void:
	if is_instance_valid(score_label):
		score_label.text = "DISTANCE  %d m" % score
	if is_instance_valid(coin_label):
		coin_label.text = "COINS  %d" % coins

func show_game_over() -> void:
	message_label.text = "RUN OVER\nPress R to restart"
