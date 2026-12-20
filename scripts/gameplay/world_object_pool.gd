extends Node
## Reuses already-initialized gameplay nodes instead of repeatedly allocating them.

var _available: Dictionary = {}
var _active_count: Dictionary = {}
var _created_count: Dictionary = {}

func acquire(pool_key: String, factory: Callable, parent: Node, world_position: Vector3) -> Node:
	var bucket: Array = _available.get(pool_key, [])
	var instance: Node
	if not bucket.is_empty():
		instance = bucket.pop_back()
		_available[pool_key] = bucket
	else:
		instance = factory.call()
		_created_count[pool_key] = int(_created_count.get(pool_key, 0)) + 1
		if instance is Node3D:
			instance.position = world_position
		parent.add_child(instance)
		_active_count[pool_key] = int(_active_count.get(pool_key, 0)) + 1
		return instance
	if instance.get_parent() != parent:
		instance.reparent(parent)
	if instance is Node3D:
		instance.position = world_position
	if instance.has_method("pool_activate"):
		instance.pool_activate()
	else:
		instance.process_mode = Node.PROCESS_MODE_INHERIT
		if instance is Node3D:
			instance.visible = true
	_active_count[pool_key] = int(_active_count.get(pool_key, 0)) + 1
	return instance

func release(pool_key: String, instance: Node) -> void:
	if not is_instance_valid(instance) or instance.get_parent() == self:
		return
	if instance.has_method("pool_deactivate"):
		instance.pool_deactivate()
	else:
		instance.process_mode = Node.PROCESS_MODE_DISABLED
		if instance is Node3D:
			instance.visible = false
	instance.reparent(self)
	var bucket: Array = _available.get(pool_key, [])
	bucket.append(instance)
	_available[pool_key] = bucket
	_active_count[pool_key] = maxi(0, int(_active_count.get(pool_key, 0)) - 1)

func release_segment(segment: Node) -> void:
	for child in segment.get_children():
		var key := str(child.get_meta("pool_key", ""))
		if not key.is_empty():
			release(key, child)

func get_stats() -> Dictionary:
	var result := {}
	for key in _created_count:
		var bucket: Array = _available.get(key, [])
		result[key] = {
			"created": int(_created_count[key]),
			"active": int(_active_count.get(key, 0)),
			"available": bucket.size()
		}
	return result

func clear() -> void:
	for bucket in _available.values():
		for instance in bucket:
			if is_instance_valid(instance):
				instance.queue_free()
	_available.clear()
	_active_count.clear()
	_created_count.clear()
