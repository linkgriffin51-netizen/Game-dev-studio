class_name GrassField
extends Node3D
## Scatters grass cards over a flat field and feeds wind and push data to the grass shader.
##
## The field is split into square chunks, one MultiMesh each, so chunks outside the camera view
## are skipped. Chunks far from the camera get fewer, wider cards.

const MAX_PUSHERS: int = 8
const FLOATS_PER_INSTANCE: int = 16
const BLADE_HEIGHT: float = 0.0254  # one inch, in metres

@export var blade_mesh: Mesh
@export var grass_material: ShaderMaterial
@export var camera: Camera3D
@export var field_size: Vector2 = Vector2(5.0, 5.0)
@export var chunk_size: float = 0.5
@export var cards_per_square_metre: float = 12000.0
@export var random_seed: int = 7

@export_group("Wind")
@export_range(0.0, 360.0, 1.0, "degrees") var wind_direction_degrees: float = 25.0
@export_range(0.0, 1.0, 0.01) var wind_strength: float = 0.14
@export var wind_speed: float = 0.5

@export_group("Pushing")
@export var recover_time: float = 1.4

var _pushers: PackedVector4Array = PackedVector4Array()
var _last_pusher: int = -1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_pushers.resize(MAX_PUSHERS)
	_rng.seed = random_seed
	_apply_wind()
	_build_chunks()


func _process(delta: float) -> void:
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
	var slot: int = _last_pusher
	var reuse: bool = false
	if slot >= 0:
		var last: Vector4 = _pushers[slot]
		reuse = last.w > 0.5 and Vector2(last.x, last.y).distance_to(point) < radius * 0.5
	if not reuse:
		slot = _weakest_pusher()
	_pushers[slot] = Vector4(point.x, point.y, radius, 1.0)
	_last_pusher = slot


func _weakest_pusher() -> int:
	var weakest: int = 0
	for i: int in MAX_PUSHERS:
		if _pushers[i].w < _pushers[weakest].w:
			weakest = i
	return weakest


func _apply_wind() -> void:
	var angle: float = deg_to_rad(wind_direction_degrees)
	grass_material.set_shader_parameter(&"wind_direction", Vector2(cos(angle), sin(angle)))
	grass_material.set_shader_parameter(&"wind_strength", wind_strength)
	grass_material.set_shader_parameter(&"wind_speed", wind_speed)


func _build_chunks() -> void:
	var viewer: Vector3 = camera.global_position if camera else global_position
	var columns: int = ceili(field_size.x / chunk_size)
	var rows: int = ceili(field_size.y / chunk_size)
	var corner: Vector2 = -field_size * 0.5
	for row: int in rows:
		for column: int in columns:
			var chunk_origin: Vector2 = corner + Vector2(column, row) * chunk_size
			_add_chunk(chunk_origin, viewer)


func _add_chunk(chunk_origin: Vector2, viewer: Vector3) -> void:
	var centre: Vector3 = to_global(
		Vector3(chunk_origin.x + chunk_size * 0.5, 0.0, chunk_origin.y + chunk_size * 0.5)
	)
	var distance: float = Vector2(centre.x - viewer.x, centre.z - viewer.z).length()
	# Density falls off with distance squared, which keeps on-screen coverage roughly even.
	var density: float = clampf(1.0 / (distance * distance), 0.1, 1.0)
	var wanted: float = cards_per_square_metre * chunk_size * chunk_size * density
	# Cards sit on a jittered grid: random enough to hide the pattern, even enough to leave no
	# bald patches.
	var side: int = maxi(ceili(sqrt(wanted)), 1)
	var count: int = side * side
	var cell: float = chunk_size / side
	var widen: float = minf(1.0 / sqrt(density), 2.0)

	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(count * FLOATS_PER_INSTANCE)
	for i: int in count:
		var x: float = chunk_origin.x + (float(i % side) + _rng.randf()) * cell
		var z: float = chunk_origin.y + (float(i / side) + _rng.randf()) * cell
		var yaw: float = _rng.randf() * TAU
		var height: float = _rng.randf_range(0.7, 1.0)
		var width: float = _rng.randf_range(0.85, 1.15) * widen
		var cos_yaw: float = cos(yaw)
		var sin_yaw: float = sin(yaw)
		var o: int = i * FLOATS_PER_INSTANCE
		# Transform rows (basis x, y, z columns then origin), then the custom data.
		buffer[o] = cos_yaw * width
		buffer[o + 1] = 0.0
		buffer[o + 2] = sin_yaw
		buffer[o + 3] = x
		buffer[o + 4] = 0.0
		buffer[o + 5] = height
		buffer[o + 6] = 0.0
		buffer[o + 7] = 0.0
		buffer[o + 8] = -sin_yaw * width
		buffer[o + 9] = 0.0
		buffer[o + 10] = cos_yaw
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
	# Blades can lean outside the chunk, so pad the culling box.
	var margin: float = BLADE_HEIGHT * 2.0
	multimesh.custom_aabb = AABB(
		Vector3(chunk_origin.x - margin, -0.01, chunk_origin.y - margin),
		Vector3(chunk_size + margin * 2.0, BLADE_HEIGHT + 0.02, chunk_size + margin * 2.0)
	)

	var chunk: MultiMeshInstance3D = MultiMeshInstance3D.new()
	chunk.multimesh = multimesh
	chunk.material_override = grass_material
	chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chunk)
