class_name VirtualJoystick
extends Control
## On-screen thumb stick. Read [member value]: x is right, y is down, length 0 to 1.
##
## This node is the touch zone. Touch anywhere inside it and the stick jumps under your thumb;
## let go and it returns to its resting spot.

@export var dead_zone: float = 0.15

var value: Vector2 = Vector2.ZERO

var _touch_index: int = -1
var _rest_position: Vector2 = Vector2.ZERO

@onready var _base: Panel = $Base
@onready var _knob: Panel = $Base/Knob


func _ready() -> void:
	_rest_position = _base.position
	_centre_knob()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and _touch_index == -1 and get_global_rect().has_point(touch.position):
			_touch_index = touch.index
			_base.global_position = touch.position - _base.size * 0.5
			_move_knob(touch.position)
		elif not touch.pressed and touch.index == _touch_index:
			_release()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if drag.index == _touch_index:
			_move_knob(drag.position)


## How far the knob centre can move from the middle of the base, in pixels.
func _travel() -> float:
	return maxf((_base.size.x - _knob.size.x) * 0.5, 1.0)


func _move_knob(screen_position: Vector2) -> void:
	var centre: Vector2 = _base.global_position + _base.size * 0.5
	var travel: float = _travel()
	var offset: Vector2 = (screen_position - centre).limit_length(travel)
	_knob.position = (_base.size - _knob.size) * 0.5 + offset
	var raw: Vector2 = offset / travel
	if raw.length() > dead_zone:
		value = raw.normalized() * inverse_lerp(dead_zone, 1.0, raw.length())
	else:
		value = Vector2.ZERO


func _centre_knob() -> void:
	_knob.position = (_base.size - _knob.size) * 0.5


func _release() -> void:
	_touch_index = -1
	value = Vector2.ZERO
	_base.position = _rest_position
	_centre_knob()
