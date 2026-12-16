class_name GrassField
extends Node3D
## Keeps a carpet of grass cards around a target and feeds wind and push data to the grass shader.
##
## The carpet is a grid of square cells that follows the target in whole-cell steps. Every cell
## at the same level of detail shares one MultiMesh, so grass at a given spot looks the same as
## the carpet moves, and memory stays small. Cells further from the target use fewer, wider cards.

const MAX_PUSHERS: int = 8
const FLOATS_PER_INSTANCE: int = 16
const BLADE_HEIGHT: float = 0.0254  # one inch, in metres

@export var blade_mesh: Mesh
@export var grass_material: ShaderMaterial
## The carpet stays centred on this node (usually the player).
@export var target: Node3D
@export var cell_size: float = 2.0
## Outer distance of each level of detail, in metres from the target.
@export var lod_distances: PackedFloat32Array = PackedFloat32Array([3.0, 6.0, 10.0, 16.0])
## Cards per square metre for each level of detail.
@export var lod_densities: PackedFloat32Array = PackedFloat32Array([4000.0, 1500.0, 500.0, 150.0])
## Most a card leans away from upright, in radians.
@export_range(0.0, 1.2, 0.01, "radians_as_degrees") var max_tilt: float = 0.75
@export var random_seed: int = 7

@export_group("Wind")
@export_range(0.0, 360.0, 1.0, "degrees") var wind_direction_degrees: float = 25.0
@export_range(0.0, 1.0, 0.01) var wind_strength: float = 0.14
@export var wind_speed: float = 0.5

@export_group("Pushing")
@export var recover_time: float = 1.4

var _pushers: PackedVector4Array = PackedVector4Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_pushers.resize(MAX_PUSHERS)
	_rng.seed = random_seed
	_apply_wind()
	_build_cells()
	_follow_target()


func _process(delta: float) -> void:
	_follow_target()
	var fade: float = delta / maxf(recover_time, 0.01)
	for i: int in MAX_PUSHERS:
		var pusher: Vector4 = _pushers[i]
		if pusher.w > 0.0:
			pusher.w = maxf(pusher.w - fade, 0.0)
			_pushers[i] = pusher
	grass_material.set_shader_parameter(&"pushers", _pushers)


## Presses the grass down around a point on the ground. Call it every frame something stands on
## or moves through the grass; the grass springs back over [member recover_time] seconds.
func push(ground_position: Vector3, radius: float) -> void:
	var point: Vector2 = Vector2(ground_position.x, ground_position.z)
	var slot: int = -1
	var weakest: int = 0
	for i: int in MAX_PUSHERS:
		var pusher: Vector4 = _pushers[i]
		if pusher.w > 0.0 and Vector2(pusher.x, pusher.y).distance_to(point) < radius * 0.5:
			slot = i
			break
		if pusher.w < _pushers[weakest].w:
			weakest = i
	if slot < 0:
		slot = weakest
	_pushers[slot] = Vector4(point.x, point.y, radius, 1.0)


func _follow_target() -> void:
	if target == null:
		return
	var focus: Vector3 = target.global_position
	global_position = Vector3(
		floorf(focus.x / cell_size) * cell_size, 0.0, floorf(focus.z / cell_size) * cell_size
	)


func _apply_wind() -> void:
	var angle: float = deg_to_rad(wind_direction_degrees)
	grass_material.set_shader_parameter(&"wind_direction", Vector2(cos(angle), sin(angle)))
	grass_material.set_shader_parameter(&"wind_strength", wind_strength)
	grass_material.set_shader_parameter(&"wind_speed", wind_speed)


func _build_cells() -> void:
	var levels: int = mini(lod_distances.size(), lod_densities.size())
	if levels == 0:
		return
	var cell_meshes: Array[MultiMesh] = []
	for level: int in levels:
		var widen: float = minf(sqrt(lod_densities[0] / lod_densities[level]), 2.5)
		cell_meshes.append(_make_cell_mesh(lod_densities[level], widen))

	var reach: int = ceili(lod_distances[levels - 1] / cell_size)
	for row: int in range(-reach, reach + 1):
		for column: int in range(-reach, reach + 1):
			# The target is somewhere inside cell (0, 0), so measure from that cell's centre.
			var distance: float = Vector2(column, row).length() * cell_size
			var level: int = _level_for(distance, levels)
			if level < 0:
				continue
			var cell: MultiMeshInstance3D = MultiMeshInstance3D.new()
			cell.multimesh = cell_meshes[level]
			cell.material_override = grass_material
			cell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cell.position = Vector3(column * cell_size, 0.0, row * cell_size)
			add_child(cell)


func _level_for(distance: float, levels: int) -> int:
	for level: int in levels:
		if distance < lod_distances[level]:
			return level
	return -1


func _make_cell_mesh(cards_per_square_metre: float, widen: float) -> MultiMesh:
	# Cards sit on a jittered grid: random enough to hide the pattern, even enough to leave no
	# bald patches.
	var side: int = maxi(ceili(sqrt(cards_per_square_metre) * cell_size), 1)
	var count: int = side * side
	var spacing: float = cell_size / side

	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(count * FLOATS_PER_INSTANCE)
	for i: int in count:
		var x: float = (float(i % side) + _rng.randf()) * spacing
		var z: float = (float(i / side) + _rng.randf()) * spacing
		var yaw: float = _rng.randf() * TAU
		var height: float = _rng.randf_range(0.7, 1.0)
		var width: float = _rng.randf_range(0.85, 1.15) * widen
		# Lean each card back a little so the grass still covers the ground when seen from above.
		var tilt: float = _rng.randf_range(0.0, max_tilt)
		var cos_yaw: float = cos(yaw)
		var sin_yaw: float = sin(yaw)
		var cos_tilt: float = cos(tilt)
		var sin_tilt: float = sin(tilt)
		var o: int = i * FLOATS_PER_INSTANCE
		# Transform rows (basis x, y, z columns then origin), then the custom data.
		buffer[o] = cos_yaw * width
		buffer[o + 1] = sin_tilt * sin_yaw * height
		buffer[o + 2] = cos_tilt * sin_yaw
		buffer[o + 3] = x
		buffer[o + 4] = 0.0
		buffer[o + 5] = cos_tilt * height
		buffer[o + 6] = -sin_tilt
		buffer[o + 7] = 0.0
		buffer[o + 8] = -sin_yaw * width
		buffer[o + 9] = sin_tilt * cos_yaw * height
		buffer[o + 10] = cos_tilt * cos_yaw
		buffer[o + 11] = z
		buffer[o + 12] = _rng.randf()  # sway phase
		buffer[o + 13] = _rng.randf()  # colour tint
		buffer[o + 14] = 0.0
		buffer[o + 15] = 0.0

	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = blade_mesh
	multimesh.instance_count = count
	multimesh.buffer = buffer
	# Blades can lean outside the cell, so pad the culling box.
	var margin: float = BLADE_HEIGHT * 2.0
	multimesh.custom_aabb = AABB(
		Vector3(-margin, -0.01, -margin),
		Vector3(cell_size + margin * 2.0, BLADE_HEIGHT + 0.02, cell_size + margin * 2.0)
	)
	return multimesh
