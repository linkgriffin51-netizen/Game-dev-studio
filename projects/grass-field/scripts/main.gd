extends Node3D
## Grass field demo: a breeze blows across the field, and touching the screen presses the grass
## down under your finger.

@export var finger_radius: float = 0.06

var _touches: Dictionary[int, Vector2] = {}

@onready var _camera: Camera3D = $Camera3D
@onready var _grass: GrassField = $GrassField


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			_touches[touch.index] = touch.position
		else:
			_touches.erase(touch.index)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		_touches[drag.index] = drag.position


func _process(_delta: float) -> void:
	for screen_position: Vector2 in _touches.values():
		var origin: Vector3 = _camera.project_ray_origin(screen_position)
		var direction: Vector3 = _camera.project_ray_normal(screen_position)
		var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
		if hit != null:
			_grass.push(hit, finger_radius)
