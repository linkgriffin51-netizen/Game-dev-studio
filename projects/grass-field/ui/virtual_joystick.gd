class_name VirtualJoystick
extends Control
## On-screen thumb stick. Read [member value]: x is right, y is down, length 0 to 1.

@export var knob_radius: float = 60.0
@export var dead_zone: float = 0.15
@export var base_color: Color = Color(1.0, 1.0, 1.0, 0.18)
@export var ring_color: Color = Color(1.0, 1.0, 1.0, 0.45)
@export var knob_color: Color = Color(1.0, 1.0, 1.0, 0.6)

var value: Vector2 = Vector2.ZERO

var _touch_index: int = -1
var _knob_offset: Vector2 = Vector2.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and _touch_index == -1 and get_global_rect().has_point(touch.position):
			_touch_index = touch.index
			_move_knob(touch.position)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _touch_index:
			_release()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if drag.index == _touch_index:
			_move_knob(drag.position)
			get_viewport().set_input_as_handled()


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var radius: float = _travel() + knob_radius
	draw_circle(centre, radius, base_color)
	draw_arc(centre, radius, 0.0, TAU, 64, ring_color, 4.0, true)
	draw_circle(centre + _knob_offset, knob_radius, knob_color)


## How far the knob centre can move from the middle of the stick, in pixels.
func _travel() -> float:
	return maxf(minf(size.x, size.y) * 0.5 - knob_radius, 1.0)


func _move_knob(screen_position: Vector2) -> void:
	var centre: Vector2 = get_global_rect().get_center()
	var travel: float = _travel()
	_knob_offset = (screen_position - centre).limit_length(travel)
	var raw: Vector2 = _knob_offset / travel
	var strength: float = inverse_lerp(dead_zone, 1.0, raw.length())
	value = (
		raw.normalized() * clampf(strength, 0.0, 1.0) if raw.length() > dead_zone else Vector2.ZERO
	)
	queue_redraw()


func _release() -> void:
	_touch_index = -1
	_knob_offset = Vector2.ZERO
	value = Vector2.ZERO
	queue_redraw()
