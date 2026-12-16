extends Camera3D
## Third-person camera that trails a target from a fixed direction.

@export var target: Node3D
@export var offset: Vector3 = Vector3(0.0, 2.0, 3.4)
@export var look_height: float = 1.15
@export var smoothing: float = 6.0


func _ready() -> void:
	if target:
		global_position = target.global_position + offset
		look_at(target.global_position + Vector3.UP * look_height)


func _process(delta: float) -> void:
	if target == null:
		return
	var wanted: Vector3 = target.global_position + offset
	global_position = global_position.lerp(wanted, minf(smoothing * delta, 1.0))
	look_at(global_position - offset + Vector3.UP * look_height)
