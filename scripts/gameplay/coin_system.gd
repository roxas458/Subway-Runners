extends Node
## Owns coin claim requests and magnet attraction for one local runner.
signal coin_collected(coin_id: String)

const MAGNET_RADIUS := 8.0
const MAGNET_PULL_SPEED := 16.0

var runner: CharacterBody3D

func configure(owner_runner: CharacterBody3D) -> void:
	runner = owner_runner

func try_collect(coin: Area3D) -> void:
	if not is_instance_valid(coin) or bool(coin.get("collected")):
		return
	var coin_id := str(coin.get("network_id"))
	var managers := runner.get_tree().get_nodes_in_group("network_manager")
	if not managers.is_empty() and managers[0].room_active:
		managers[0].request_coin_claim(coin_id)
		return
	coin.set("collected", true)
	coin_collected.emit(coin_id)
	var segment := coin.get_parent()\n\tvar generator := segment.get_parent() if is_instance_valid(segment) else null\n\tif is_instance_valid(generator) and generator.has_method("release_gameplay_object"):\n\t\tgenerator.release_gameplay_object(coin)\n\telse:\n\t\tcoin.queue_free()

func attract_nearby(delta: float) -> void:
	if not is_instance_valid(runner):
		return
	for coin in runner.get_tree().get_nodes_in_group("coins"):
		if not is_instance_valid(coin) or coin.get("collected"):
			continue
		if runner.global_position.distance_to(coin.global_position) <= MAGNET_RADIUS:
			coin.global_position = coin.global_position.move_toward(runner.global_position + Vector3(0, 1.0, 0), MAGNET_PULL_SPEED * delta)
