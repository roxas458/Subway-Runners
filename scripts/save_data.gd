extends RefCounted
## Local profile storage for coins, records, character unlocks and preferences.

const SAVE_PATH := "user://subway_runners_profile.cfg"
const SKINS := {
	"runner": {"name": "STREET RUNNER", "price": 0, "jacket": Color(0.06, 0.55, 0.82), "accent": Color(1.0, 0.72, 0.12)},
	"neon": {"name": "NEON RIDER", "price": 250, "jacket": Color(0.55, 0.18, 0.92), "accent": Color(0.12, 0.95, 1.0)},
	"sunset": {"name": "SUNSET SPRINTER", "price": 450, "jacket": Color(0.92, 0.28, 0.12), "accent": Color(1.0, 0.78, 0.18)},
	"forest": {"name": "FOREST DASH", "price": 700, "jacket": Color(0.10, 0.48, 0.28), "accent": Color(0.72, 1.0, 0.36)}
}

var config := ConfigFile.new()

func _init() -> void:
	load_profile()

func load_profile() -> void:
	var error := config.load(SAVE_PATH)
	if error != OK:
		config = ConfigFile.new()
		config.set_value("profile", "coins", 0)
		config.set_value("profile", "best_distance", 0)
		config.set_value("profile", "runs_completed", 0)
		config.set_value("profile", "lifetime_coins", 0)
		config.set_value("profile", "selected_skin", "runner")
		config.set_value("profile", "unlocked_skins", PackedStringArray(["runner"]))
		config.set_value("settings", "music", true)
		config.set_value("settings", "sound", true)
		config.set_value("settings", "quality", "balanced")
		save_profile()

func save_profile() -> void:
	config.save(SAVE_PATH)

func get_coins() -> int:
	return int(config.get_value("profile", "coins", 0))

func add_coins(amount: int) -> void:
	config.set_value("profile", "coins", maxi(0, get_coins() + amount))
	save_profile()

func get_best_distance() -> int:
	return int(config.get_value("profile", "best_distance", 0))

func save_run(distance: int, earned_coins: int) -> void:
	var safe_earned := maxi(0, earned_coins)
	config.set_value("profile", "coins", get_coins() + safe_earned)
	config.set_value("profile", "lifetime_coins", int(config.get_value("profile", "lifetime_coins", 0)) + safe_earned)
	config.set_value("profile", "runs_completed", int(config.get_value("profile", "runs_completed", 0)) + 1)
	config.set_value("profile", "best_distance", maxi(get_best_distance(), distance))
	save_profile()

func get_unlocked_skins() -> PackedStringArray:
	return config.get_value("profile", "unlocked_skins", PackedStringArray(["runner"]))

func is_skin_unlocked(skin_id: String) -> bool:
	return get_unlocked_skins().has(skin_id)

func get_selected_skin() -> String:
	return str(config.get_value("profile", "selected_skin", "runner"))

func select_skin(skin_id: String) -> void:
	if SKINS.has(skin_id) and is_skin_unlocked(skin_id):
		config.set_value("profile", "selected_skin", skin_id)
		save_profile()

func purchase_skin(skin_id: String) -> bool:
	if not SKINS.has(skin_id) or is_skin_unlocked(skin_id):
		return false
	var price: int = SKINS[skin_id]["price"]
	if get_coins() < price:
		return false
	config.set_value("profile", "coins", get_coins() - price)
	var unlocked := get_unlocked_skins()
	unlocked.append(skin_id)
	config.set_value("profile", "unlocked_skins", unlocked)
	config.set_value("profile", "selected_skin", skin_id)
	save_profile()
	return true

func get_setting(key: String, fallback: Variant = null) -> Variant:
	return config.get_value("settings", key, fallback)

func set_setting(key: String, value: Variant) -> void:
	config.set_value("settings", key, value)
	save_profile()
