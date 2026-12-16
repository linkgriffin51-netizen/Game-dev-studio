class_name Player
extends CharacterBody3D
## The playable character: walks where the joystick points and flattens grass under his feet.

## Ground speed, in metres per second, that the walk animation was made for.
const WALK_CLIP_SPEED: float = 0.955
const FOOT_BONES: Array[StringName] = [&"foot_l", &"foot_r"]

@export var joystick: VirtualJoystick
@export var grass: GrassField
@export var move_speed: float = 1.25
@export var turn_speed: float = 7.0
@export var foot_radius: float = 0.14
## A foot presses the grass while its ankle is below this height, in metres.
@export var foot_press_height: float = 0.12

var _animation_player: AnimationPlayer
var _skeleton: Skeleton3D
var _foot_bone_ids: Array[int] = []

@onready var _model: Node3D = $Model


func _ready() -> void:
	_animation_player = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	for clip: StringName in [&"idle", &"walk"]:
		_animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for bone: StringName in FOOT_BONES:
		_foot_bone_ids.append(_skeleton.find_bone(bone))
	_animation_player.play(&"idle")


func _physics_process(delta: float) -> void:
	var input: Vector2 = joystick.value if joystick else Vector2.ZERO
	# Joystick up walks away from the camera (-Z); right walks to +X.
	var direction: Vector3 = Vector3(input.x, 0.0, input.y)
	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity += get_gravity() * delta
	move_and_slide()

	var speed: float = Vector2(velocity.x, velocity.z).length()
	if speed > 0.05:
		# The model faces +Z, so yaw is measured from +Z.
		var target_yaw: float = atan2(direction.x, direction.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, target_yaw, minf(turn_speed * delta, 1.0))
		_play(&"walk", speed / WALK_CLIP_SPEED)
	else:
		_play(&"idle", 1.0)
	_press_grass()


func _play(clip: StringName, speed_scale: float) -> void:
	if _animation_player.current_animation != clip:
		_animation_player.play(clip, 0.25)
	_animation_player.speed_scale = speed_scale


func _press_grass() -> void:
	if grass == null:
		return
	for bone_id: int in _foot_bone_ids:
		var ankle: Vector3 = (
			_skeleton.global_transform * _skeleton.get_bone_global_pose(bone_id).origin
		)
		if ankle.y - global_position.y < foot_press_height:
			# The ankle sits above the heel; nudge forward to the middle of the foot.
			var foot_centre: Vector3 = ankle + _model.global_basis.z * 0.08
			grass.push(foot_centre, foot_radius)
