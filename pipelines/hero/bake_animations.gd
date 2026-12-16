extends SceneTree
# Builds walk and idle animations on the MakeHuman game rig and saves model + animations as one GLB.

const WALK_PERIOD := 1.1
const STRIDE := 1.05  # metres travelled per full walk cycle
const STANCE := 0.62  # fraction of the cycle each foot spends on the ground
const FPS := 30.0
const PELVIS_DROP := 0.06
const SIDE := {"l": 1.0, "r": -1.0}

var skel: Skeleton3D
var rest_g: Dictionary = {}  # bone index -> global rest Transform3D
var order: Array[int] = []


func _init() -> void:
	var scene: Node3D = (load("res://hero.fbx") as PackedScene).instantiate()
	scene.name = "Hero"
	skel = scene.find_children("*", "Skeleton3D", true, false)[0]
	for i in skel.get_bone_count():
		rest_g[i] = skel.get_bone_global_rest(i)
		order.append(i)
	_tune_materials(scene)

	var library := AnimationLibrary.new()
	library.add_animation("walk", _bake("walk", WALK_PERIOD))
	library.add_animation("idle", _bake("idle", 3.2))
	var old: Node = scene.find_child("AnimationPlayer", true, false)
	if old:
		old.get_parent().remove_child(old)
		old.free()
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	scene.add_child(player)
	player.owner = scene
	player.add_animation_library("", library)

	get_root().add_child(scene)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(scene, state)
	print("append: ", err)
	err = doc.write_to_filesystem(state, "res://out/hero.glb")
	print("write: ", err, "  walk speed m/s: ", STRIDE / WALK_PERIOD)
	quit()


func _tune_materials(scene: Node) -> void:
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if mat == null:
				continue
			mat.metallic = 0.0
			mat.roughness = 0.65
			var n := String(mi.name).to_lower()
			if n.begins_with("hero"):
				mat.roughness = 0.5
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = 0.3
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			if n.begins_with("high-poly") or n.begins_with("teeth"):
				mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED


func _b(bone_name: String) -> int:
	var i := skel.find_bone(bone_name)
	assert(i >= 0, bone_name)
	return i


func _rest_dir(from: String, to: String) -> Vector3:
	return (rest_g[_b(to)].origin - rest_g[_b(from)].origin).normalized()


func _arc(from: Vector3, to: Vector3) -> Basis:
	return Basis(Quaternion(from.normalized(), to.normalized()))


func _rx(deg: float) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(deg))


func _ry(deg: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(deg))


func _rz(deg: float) -> Basis:
	return Basis(Vector3.BACK, deg_to_rad(deg))


## Where the ankle is, relative to its rest position, and the foot pitch (degrees, toes down is
## positive) for a foot at the given point in its own cycle (0 = heel strike).
func _foot(p: float) -> Array:
	var half := STRIDE * STANCE * 0.5
	var z: float
	var lift := 0.0
	var pitch: float
	if p < STANCE:
		var u := p / STANCE
		z = lerpf(half, -half, u)
		if u < 0.16:
			pitch = lerpf(-14.0, 0.0, smoothstep(0.0, 0.16, u))
		elif u < 0.62:
			pitch = 0.0
		else:
			pitch = lerpf(0.0, 34.0, smoothstep(0.62, 1.0, u))
	else:
		var u := (p - STANCE) / (1.0 - STANCE)
		var e := u * u * (3.0 - 2.0 * u)
		z = lerpf(-half, half, e)
		lift = 0.075 * sin(PI * u)
		pitch = lerpf(34.0, -14.0, smoothstep(0.0, 0.85, u))
	# Heel rises around the ball of the foot while the toes stay planted.
	lift += 0.15 * sin(deg_to_rad(maxf(pitch, 0.0)))
	return [z, lift, pitch]


## Returns {"abs": {bone: global delta Basis}, "rel": {bone: Basis in rest-global frame},
## "pelvis_offset": Vector3, "ankles": {side: Vector3}} for time fraction p of the clip.
func _pose(clip: String, p: float) -> Dictionary:
	var abs_d: Dictionary = {}
	var rel_d: Dictionary = {}
	var pelvis_offset := Vector3(0.0, -PELVIS_DROP, 0.0)
	var feet: Dictionary = {}
	var swing: Dictionary = {"l": 0.0, "r": 0.0}  # arm swing, forward positive, degrees
	var breath := 0.0
	var chest_yaw := 0.0
	var chest_roll := 0.0
	var pelvis_yaw := 0.0
	var pelvis_roll := 0.0

	if clip == "walk":
		var a := TAU * p
		feet["l"] = _foot(p)
		feet["r"] = _foot(fposmod(p + 0.5, 1.0))
		pelvis_offset.y += -0.02 * cos(2.0 * a)
		pelvis_offset.x = 0.04 * sin(a - 0.4)
		pelvis_offset.z = 0.01 * sin(2.0 * a)
		pelvis_yaw = -7.0 * cos(a)
		pelvis_roll = 4.0 * sin(a - 0.4)
		chest_yaw = 10.0 * cos(a)
		chest_roll = -3.0 * sin(a - 0.4)
		swing["l"] = -22.0 * cos(a)
		swing["r"] = 22.0 * cos(a)
	else:
		var a := TAU * p
		feet["l"] = [0.0, 0.0, 0.0]
		feet["r"] = [0.0, 0.0, 0.0]
		breath = sin(a)
		pelvis_offset.y = -0.03 - 0.004 * breath
		pelvis_offset.x = 0.012 * sin(a * 0.5 + 0.6)
		pelvis_roll = 0.8 * sin(a * 0.5 + 0.6)
		chest_roll = -0.8 * sin(a * 0.5 + 0.6)
		swing["l"] = 2.0 * breath
		swing["r"] = 2.0 * breath

	# Hips and a proud, chest-out spine that counter-rotates against the hips.
	abs_d[_b("pelvis")] = _ry(pelvis_yaw) * _rz(pelvis_roll) * _rx(3.0)
	abs_d[_b("spine_01")] = _ry(lerpf(pelvis_yaw, chest_yaw, 0.3)) * _rz(pelvis_roll * 0.4) * _rx(1.0)
	abs_d[_b("spine_02")] = _ry(lerpf(pelvis_yaw, chest_yaw, 0.7)) * _rz(chest_roll * 0.6) * _rx(-3.0)
	abs_d[_b("spine_03")] = _ry(chest_yaw) * _rz(chest_roll) * _rx(-6.0 - 1.5 * breath)
	abs_d[_b("neck_01")] = _ry(chest_yaw * 0.4) * _rx(2.0)
	abs_d[_b("head")] = _rx(1.0)

	for side: String in ["l", "r"]:
		var s: float = SIDE[side]
		# Arms: hang down, pushed out from the body by the lats, swinging from the shoulder.
		abs_d[_b("clavicle_" + side)] = _ry(chest_yaw) * _rz(s * (5.0 + 1.5 * breath))
		var flare := deg_to_rad(15.0)
		var hang := Vector3(s * sin(flare), -cos(flare), 0.0)
		var sw: float = swing[side]
		var upper_dir: Vector3 = _ry(chest_yaw * 0.6) * _rx(-sw) * hang
		var d_upper: Basis = _arc(_rest_dir("upperarm_" + side, "lowerarm_" + side), upper_dir)
		# Turn the arm about its own length so the elbow bends forward and palms face back.
		d_upper = Basis(upper_dir, s * deg_to_rad(-35.0)) * d_upper
		abs_d[_b("upperarm_" + side)] = d_upper
		var bend := 30.0 + 0.5 * maxf(sw, 0.0) + 4.0 * breath
		var lower_rest: Vector3 = d_upper * _rest_dir("lowerarm_" + side, "hand_" + side)
		var lower_dir: Vector3 = _rx(-bend) * upper_dir
		lower_dir = (lower_dir + Vector3(-s * 0.16, 0.0, 0.0)).normalized()
		abs_d[_b("lowerarm_" + side)] = _arc(lower_rest, lower_dir) * d_upper
		# Loose fists.
		var finger_dir := _rest_dir("hand_" + side, "middle_01_" + side)
		var curl_axis := finger_dir.cross(Vector3.DOWN).normalized()
		for finger: String in ["index", "middle", "ring", "pinky"]:
			for joint: int in [1, 2, 3]:
				rel_d[_b("%s_0%d_%s" % [finger, joint, side])] = Basis(curl_axis, deg_to_rad(38.0))
		for joint: int in [2, 3]:
			rel_d[_b("thumb_0%d_%s" % [joint, side])] = Basis(curl_axis, deg_to_rad(18.0))

	return {"abs": abs_d, "rel": rel_d, "pelvis_offset": pelvis_offset, "feet": feet}


## Turns a pose description into local bone transforms, solving the legs so each ankle lands on
## its planned spot.
func _solve(pose: Dictionary) -> Dictionary:
	var abs_d: Dictionary = pose["abs"]
	var rel_d: Dictionary = pose["rel"]
	var local: Dictionary = {}
	var glob: Dictionary = {}
	for i in order:
		var parent := skel.get_bone_parent(i)
		var parent_g: Transform3D = glob[parent] if parent >= 0 else Transform3D.IDENTITY
		var rest_local: Transform3D = skel.get_bone_rest(i)
		var origin := rest_local.origin
		var bone_name := skel.get_bone_name(i)
		if bone_name == "pelvis":
			origin += parent_g.basis.inverse() * (pose["pelvis_offset"] as Vector3)
		var side := bone_name.right(1)
		if bone_name.begins_with("thigh_"):
			_solve_leg(side, parent_g * origin, pose["feet"][side], abs_d)
		var basis: Basis
		if abs_d.has(i):
			var g: Basis = (abs_d[i] as Basis) * (rest_g[i] as Transform3D).basis
			basis = parent_g.basis.inverse() * g
		elif rel_d.has(i):
			var rg: Basis = (rest_g[i] as Transform3D).basis
			basis = rest_local.basis * (rg.inverse() * (rel_d[i] as Basis) * rg)
		else:
			basis = rest_local.basis
		local[i] = Transform3D(basis.orthonormalized(), origin)
		glob[i] = parent_g * (local[i] as Transform3D)
	return local


func _solve_leg(side: String, hip: Vector3, foot: Array, abs_d: Dictionary) -> void:
	var s: float = SIDE[side]
	var thigh := "thigh_" + side
	var calf := "calf_" + side
	var foot_bone := "foot_" + side
	var rest_ankle: Vector3 = rest_g[_b(foot_bone)].origin
	var target := Vector3(rest_ankle.x * 0.92, rest_ankle.y + foot[1], foot[0])
	var l1: float = (rest_g[_b(calf)].origin - rest_g[_b(thigh)].origin).length()
	var l2: float = (rest_ankle - rest_g[_b(calf)].origin).length()
	var to_target := target - hip
	var dist := clampf(to_target.length(), 0.05, (l1 + l2) * 0.998)
	var dir := to_target.normalized()
	# Knee points forward and slightly outward.
	var pole := (Vector3(s * 0.12, 0.0, 1.0)).normalized()
	var side_axis := dir.cross(pole).normalized()
	var bend_dir := side_axis.cross(dir).normalized()
	var along := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var out := sqrt(maxf(l1 * l1 - along * along, 0.0))
	var knee := hip + dir * along + bend_dir * out
	var ankle := hip + dir * dist
	var d_thigh := _arc(_rest_dir(thigh, calf), knee - hip)
	abs_d[_b(thigh)] = d_thigh
	abs_d[_b(calf)] = _arc(d_thigh * _rest_dir(calf, foot_bone), ankle - knee) * d_thigh
	var pitch: float = foot[2]
	abs_d[_b(foot_bone)] = _ry(s * 9.0) * _rx(pitch)
	abs_d[_b("ball_" + side)] = _ry(s * 9.0) * _rx(minf(pitch, 0.0))


func _bake(clip: String, length: float) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR
	var steps := int(round(length * FPS))
	var rot_tracks: Dictionary = {}
	var pelvis := _b("pelvis")
	var pos_track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pos_track, NodePath("%s:pelvis" % _skeleton_path()))
	for step in steps + 1:
		var p := float(step % steps) / float(steps)
		var t := length * float(step) / float(steps)
		var local := _solve(_pose(clip, p))
		anim.position_track_insert_key(pos_track, t, (local[pelvis] as Transform3D).origin)
		for i: int in local:
			var q := (local[i] as Transform3D).basis.get_rotation_quaternion()
			var rest_q := skel.get_bone_rest(i).basis.get_rotation_quaternion()
			if not rot_tracks.has(i):
				if q.is_equal_approx(rest_q) and step == 0:
					rot_tracks[i] = -1
				else:
					var track := anim.add_track(Animation.TYPE_ROTATION_3D)
					anim.track_set_path(track, NodePath("%s:%s" % [_skeleton_path(), skel.get_bone_name(i)]))
					rot_tracks[i] = track
			if rot_tracks[i] >= 0:
				anim.rotation_track_insert_key(rot_tracks[i], t, q)
	return anim


func _skeleton_path() -> String:
	var path := ""
	var n: Node = skel
	while n.get_parent() != null:
		path = String(n.name) if path == "" else String(n.name) + "/" + path
		n = n.get_parent()
	return path
