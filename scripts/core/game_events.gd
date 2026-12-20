extends Node
## Global, typed event boundary between independent game modules.

signal run_started(seed: int)
signal run_finished(distance: int, coins: int)
signal coin_collected(coin_id: String)
signal powerup_activated(kind: String, duration: float)
signal profile_changed()
signal settings_changed(music_enabled: bool, sound_enabled: bool, quality: String)
signal network_status_changed(message: String)
signal lobby_changed(summary: String, all_ready: bool, roster: String)
signal scene_module_changed(module_name: String)

func publish_module_changed(module_name: String) -> void:
	scene_module_changed.emit(module_name)
