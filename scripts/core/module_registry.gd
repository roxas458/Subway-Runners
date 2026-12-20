extends Node
## Small service locator for modules that need shared runtime services.
## Services are registered by stable string IDs and can be replaced during scene changes.

var _services: Dictionary = {}

func register_service(service_id: StringName, service: Object) -> void:
	if service_id == StringName() or not is_instance_valid(service):
		push_warning("ModuleRegistry: rejected invalid service registration.")
		return
	_services[service_id] = weakref(service)

func get_service(service_id: StringName) -> Object:
	if not _services.has(service_id):
		return null
	var reference: WeakRef = _services[service_id]
	var service: Object = reference.get_ref()
	if not is_instance_valid(service):
		_services.erase(service_id)
		return null
	return service

func has_service(service_id: StringName) -> bool:
	return get_service(service_id) != null

func unregister_service(service_id: StringName) -> void:
	_services.erase(service_id)

func clear_services() -> void:
	_services.clear()
