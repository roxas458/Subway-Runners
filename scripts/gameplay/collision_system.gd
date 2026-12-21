extends Node
## Centralizes hazard collision policy and shield/crash outcomes.
signal runner_crashed
signal hazard_blocked(hazard: Node)

var runner: CharacterBody3D
var movement: Node
var powerups: Node

func configure(owner: CharacterBody3D, movement_module: Node, powerup_module: Node) -> void:
	runner = owner
	movement = movement_module
	powerups = powerup_module

func resolve_motion_collisions() -> void:
	if not is_instance_valid(runner) or not is_instance_valid(movement):
		return
	for index in runner.get_slide_collision_count():
		var collider := runner.get_slide_collision(index).get_collider()
		if not is_instance_valid(collider) or not collider.is_in_group("hazards"):
			continue
		if is_instance_valid(powerups) and powerups.consume_shield():
			if collider is Node:
				var segment: Node = collider.get_parent()
				var generator: Node = segment.get_parent() if is_instance_valid(segment) else null
				if is_instance_valid(generator) and generator.has_method("release_gameplay_object"):
					generator.call_deferred("release_gameplay_object", collider)
				else:
					(collider as Node).queue_free()
			hazard_blocked.emit(collider)
			continue
		movement.stop_after_crash()
		runner_crashed.emit()
		return

