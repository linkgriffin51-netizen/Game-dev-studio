extends Label
## Small on-screen readout for checking the game on a device. Hide this node to turn it off.

@export var joystick: VirtualJoystick
@export var grass: GrassField
@export var player: Node3D

var _touches: Dictionary = {}


func _input(event: InputEvent) -> void:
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
	var lines: PackedStringArray = PackedStringArray()
	lines.append("fps %d" % Engine.get_frames_per_second())
	lines.append("screen %s" % get_viewport_rect().size)
	lines.append("grass cells %d" % (grass.get_child_count() if grass else -1))
	lines.append("stick %s" % (joystick.value.snapped(Vector2(0.01, 0.01)) if joystick else "none"))
	lines.append("touches %s" % str(_touches.values()))
	if player:
		lines.append("player %s" % player.global_position.snapped(Vector3(0.1, 0.1, 0.1)))
	text = "\n".join(lines)
