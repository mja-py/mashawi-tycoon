class_name ModelLib
extends RefCounted
## Loads Kenney GLB scenes by short name ("roads/road-straight") with caching.

static var _cache := {}
static var _appearance_materials := {}
static var _crew_libraries := {}
static var _playback_clips := {}
const GUEST_HEIGHTS := {
	"souq-man": 1.75,
	"souq-abaya": 1.63,
	"creek-kandura": 1.74, "creek-abaya": 1.63,
	"beach-walker": 1.67, "city-commuter": 1.76,
	"jbr-modest-swimmer": 1.65, "jbr-local-swimmer": 1.76, "village-evening": 1.66,
	"downtown-fashion": 1.71, "downtown-tailored": 1.79,
}
const GUEST_VARIANTS := {
	"souq-abaya": {"base": "creek-abaya", "appearance": "souq-abaya"},
}
const CLOTHING_PALETTE := preload("res://scripts/world/clothing_palette.gdshader")

static func scene(name: String) -> PackedScene:
	if _cache.has(name):
		return _cache[name]
	var path := "res://assets/models/%s.glb" % name
	var ps: PackedScene = load(path) if ResourceLoader.exists(path) else null
	if ps == null:
		push_warning("Model missing: " + path)
	_cache[name] = ps
	return ps

static func spawn(name: String, parent: Node, pos: Vector3 = Vector3.ZERO, rot_y_deg: float = 0.0, scale: float = 1.0) -> Node3D:
	var ps := scene(name)
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.position = pos
	n.rotation.y = deg_to_rad(rot_y_deg)
	n.scale = Vector3.ONE * scale
	parent.add_child(n)
	return n

static func animation_player(root: Node) -> AnimationPlayer:
	if root.has_meta("_animation_player"):
		return root.get_meta("_animation_player") as AnimationPlayer
	var player := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	root.set_meta("_animation_player", player)
	return player

static func spawn_guest(id: String, parent: Node, pos := Vector3.ZERO, height := 0.66) -> Node3D:
	var actor: Node3D
	if GUEST_VARIANTS.has(id):
		var variant: Dictionary = GUEST_VARIANTS[id]
		actor = _spawn_appearance(variant["base"], variant["appearance"], parent, pos, 0, height)
	else:
		actor = spawn("customers/" + id, parent, pos, 0, height / float(GUEST_HEIGHTS[id]))
	GroundShade.attach(actor, height * SHADE_PER_HEIGHT)
	return actor

## A person's contact patch on the ground, as a share of their height.
const SHADE_PER_HEIGHT := 0.5

## Maryam, the cook: her own model (tools/build_maryam.mjs), 1.6 m at rest. She is sixteen, so she
## stands a little under the grown helper beside her.
const MARYAM := "crew/maryam"
const MARYAM_HEIGHT := 1.60
const MARYAM_STATURE := 0.95

## Fit the rigged stand crew to the scale of the cart and kiosk. The woman of the crew is always Maryam.
static func spawn_crew(female: bool, parent: Node, pos: Vector3, rot_y_deg: float, height: float) -> Node3D:
	var base := MARYAM if female else "creek-kandura"
	var actor: Node3D
	if female:
		actor = spawn(MARYAM, parent, pos, rot_y_deg, height * MARYAM_STATURE / MARYAM_HEIGHT)
	else:
		actor = _spawn_appearance(base, "vendor-kandura", parent, pos, rot_y_deg, height)
	if actor == null:
		return null
	GroundShade.attach(actor, height * SHADE_PER_HEIGHT)
	# The guest rig's hand-over is the vendor's interaction pose.
	var ap := animation_player(actor)
	if ap == null:
		return actor
	if not _crew_libraries.has(base):
		var library := ap.get_animation_library("").duplicate() as AnimationLibrary
		library.add_animation("interact-right", ap.get_animation("collect"))
		_crew_libraries[base] = library
	ap.remove_animation_library("")
	ap.add_animation_library("", _crew_libraries[base])
	return actor

static func _spawn_appearance(base: String, appearance: String, parent: Node, pos: Vector3, angle: float, height: float) -> Node3D:
	var actor := spawn("customers/" + base, parent, pos, angle, height / float(GUEST_HEIGHTS[base]))
	if actor == null:
		return null
	if appearance == "vendor-kandura":
		return actor # Preserve the reviewed man's original skin, beard and kandura.
	for mesh in actor.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var key := appearance + "|" + str(source.get_rid())
			if not _appearance_materials.has(key):
				var material := ShaderMaterial.new()
				material.shader = CLOTHING_PALETTE
				material.set_shader_parameter("atlas", source.albedo_texture)
				var color: Color = {"vendor-abaya": Color("242b2c"), "souq-abaya": Color("22484b")}[appearance]
				material.set_shader_parameter("target_hsv", Vector3(color.h, color.s, color.v))
				_appearance_materials[key] = material
			mesh.set_surface_override_material(surface, _appearance_materials[key])
	return actor

## Standing and seated loops belong to the person, not to the business day: they keep
## a natural pace at every playback speed and never start in step with their neighbours.
const AMBIENT_CLIPS := ["idle", "sit"]
## One-shots that are a person's own fidget rather than part of a sale.
const AMBIENT_ONCE := ["glance"]
static var sim_speed := 1.0
static var ambient_variety := true
static var _ambient_keys := {}
static var _ambient_rng := RandomNumberGenerator.new()

static func ambient_wait(shortest: float, longest: float) -> float:
	return _ambient_rng.randf_range(shortest, longest)

static func _ambient_rate(ap: AnimationPlayer) -> float:
	if not ambient_variety:
		return 1.0
	if not ap.has_meta("_ambient_rate"):
		ap.set_meta("_ambient_rate", _ambient_rng.randf_range(0.94, 1.06))
	return float(ap.get_meta("_ambient_rate"))

static func _reset_pose_clock(ap: AnimationPlayer) -> void:
	ap.set_meta("_pose_delta", 0.0)
	ap.set_meta("_pose_real", 0.0)

static func play_loop(root: Node, anim: String, speed: float = 1.0) -> void:
	var ap := animation_player(root)
	if ap == null or not ap.has_animation(anim):
		return
	var key := _playback_key(ap, anim, Animation.LOOP_LINEAR)
	var ambient := anim in AMBIENT_CLIPS
	if ambient:
		_ambient_keys[key] = true
		speed *= _ambient_rate(ap)
	ap.speed_scale = speed
	if ap.current_animation != key:
		ap.clear_queue()
		_reset_pose_clock(ap)
		ap.play(key, 0.15)
		if ambient and ambient_variety:
			ap.seek(_ambient_rng.randf() * ap.current_animation_length, false)

static func play_once(root: Node, anim: String, then: String = "idle", speed: float = 1.0) -> void:
	var ap := animation_player(root)
	if ap == null or not ap.has_animation(anim):
		return
	var key := _playback_key(ap, anim, Animation.LOOP_NONE)
	if anim in AMBIENT_ONCE:
		_ambient_keys[key] = true
	ap.clear_queue()
	ap.speed_scale = speed
	_reset_pose_clock(ap)
	if ap.current_animation == key:
		ap.seek(0.0)
	ap.play(key, 0.1)
	if then != "" and ap.has_animation(then):
		var next := _playback_key(ap, then, Animation.LOOP_LINEAR)
		if then in AMBIENT_CLIPS:
			_ambient_keys[next] = true
		ap.set_blend_time(key, next, 0.18)
		ap.queue(next)
		if not ap.has_meta("_queue_watch"):
			ap.set_meta("_queue_watch", true)
			# The loop that follows a one-shot starts at its own pace, whatever speed
			# the gesture before it used.
			ap.animation_changed.connect(func(_old: StringName, started: StringName) -> void:
				ap.speed_scale = _ambient_rate(ap) if _ambient_keys.has(String(started)) else 1.0)

## Imported animation resources are shared by every instance of the rig.
static func _playback_key(ap: AnimationPlayer, clip: String, mode: Animation.LoopMode) -> String:
	var source := ap.get_animation(clip)
	if source.loop_mode == mode:
		return clip
	var alias := "%s_%d" % [clip, mode]
	var library: AnimationLibrary
	if ap.has_animation_library("playback"):
		library = ap.get_animation_library("playback")
	else:
		library = AnimationLibrary.new()
		ap.add_animation_library("playback", library)
	if not library.has_animation(alias):
		var key := "%d:%d" % [source.get_instance_id(), mode]
		if not _playback_clips.has(key):
			var copy := source.duplicate() as Animation
			copy.loop_mode = mode
			_playback_clips[key] = copy
		library.add_animation(alias, _playback_clips[key])
	return "playback/" + alias

static func is_playing_loop(ap: AnimationPlayer, clip: String) -> bool:
	return ap.has_animation(clip) and ap.current_animation == _playback_key(ap, clip, Animation.LOOP_LINEAR)

## Business actors accumulate only ticks spent in their current pose. Sampling once
## per rendered frame keeps skeleton work bounded at Skip speed. Ambient loops use the
## same ticks converted back to wall-clock time.
static func set_manual_pose(actor: Node3D, manual: bool) -> void:
	if is_instance_valid(actor):
		var ap := animation_player(actor)
		if ap:
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if manual else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			_reset_pose_clock(ap)

static func step_pose(actor: Node3D, delta: float) -> void:
	if is_instance_valid(actor):
		var ap := animation_player(actor)
		if ap and ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			ap.set_meta("_pose_delta", float(ap.get_meta("_pose_delta", 0.0)) + delta)
			ap.set_meta("_pose_real", float(ap.get_meta("_pose_real", 0.0)) + delta / maxf(sim_speed, 0.01))

static func render_pose(actor: Node3D) -> void:
	if is_instance_valid(actor):
		var ap := animation_player(actor)
		if ap and ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			var clock := "_pose_real" if _ambient_keys.has(ap.current_animation) else "_pose_delta"
			ap.advance(float(ap.get_meta(clock, 0.0)))
			_reset_pose_clock(ap)

static func hand_position(actor: Node3D, bone_name: String = "RightHand") -> Vector3:
	var skeleton: Skeleton3D
	if actor.has_meta("_hand_skeleton"):
		skeleton = actor.get_meta("_hand_skeleton") as Skeleton3D
	if skeleton == null and not actor.has_meta("_no_hand_skeleton"):
		var rigs := actor.find_children("*", "Skeleton3D", true, false)
		if rigs.is_empty():
			actor.set_meta("_no_hand_skeleton", true)
		else:
			skeleton = rigs[0] as Skeleton3D
			actor.set_meta("_hand_skeleton", skeleton)
	if skeleton:
		var hand := skeleton.find_bone(bone_name)
		if hand >= 0:
			return skeleton.to_global(skeleton.get_bone_global_pose(hand).origin)
	return actor.to_global(Vector3(-0.17, 0.41, 0.16))

static func served_food(parent: Node3D, item_id: String, width: float = 0.145) -> Node3D:
	var path: String = Data.MENU_ITEMS[item_id]["model"]
	var bounds := AABB()
	for part in meshes_of(path):
		var box: AABB = part[1] * (part[0] as Mesh).get_aabb()
		bounds = box if not bounds.has_volume() else bounds.merge(box)
	var span := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if span <= 0.001:
		return null
	var fit := width / span
	var anchor := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	var food := spawn(path, parent, Vector3.UP * 0.028 - anchor * fit, 0, fit)
	if food:
		food.name = "Served_" + item_id
		PlotBuilders.no_shadow(food)
	return food

## Shared flat material per (colour, emission). Callers must not mutate the
## result; use flat_material_unique() when the material is changed later.
static var _mats := {}
static var _meshes := {}
static var _model_meshes := {}

static func flat_material(color: Color, emission: float = 0.0) -> StandardMaterial3D:
	var key := material_key(color, emission)
	var m: StandardMaterial3D = _mats.get(key)
	if m == null:
		m = flat_material_unique(color, emission)
		_mats[key] = m
	return m

static func material_key(color: Color, emission: float = 0.0) -> String:
	return "%d|%.2f" % [color.to_rgba32(), maxf(emission, 0.0)]

## Every flat surface carries the same subtle render-and-sand grain (tools/make_world_textures.py),
## sampled in world space: the batched boxes are one unit mesh scaled per instance, so object
## UVs would stretch it, and world space keeps one texel density across the whole street.
const GRAIN := preload("res://assets/textures/world/grain.png")
## Grain repeats per metre of street.
const GRAIN_SCALE := 0.55

static func flat_material_unique(color: Color, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = GRAIN
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * GRAIN_SCALE
	m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 0.85
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

static func _k(v: float) -> String:
	return "%.4f" % v

## Shared primitive meshes keyed by rounded size (never mutate them).
static func box_mesh(size: Vector3) -> BoxMesh:
	var key := "box|%s|%s|%s" % [_k(size.x), _k(size.y), _k(size.z)]
	var mesh: BoxMesh = _meshes.get(key)
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = size
		_meshes[key] = mesh
	return mesh

static func cylinder_mesh(radius: float, height: float, segs: int = 16) -> CylinderMesh:
	var key := "cyl|%s|%s|%d" % [_k(radius), _k(height), segs]
	var mesh: CylinderMesh = _meshes.get(key)
	if mesh == null:
		mesh = CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = segs
		_meshes[key] = mesh
	return mesh

static func plane_mesh(size: Vector2) -> PlaneMesh:
	var key := "plane|%s|%s" % [_k(size.x), _k(size.y)]
	var mesh: PlaneMesh = _meshes.get(key)
	if mesh == null:
		mesh = PlaneMesh.new()
		mesh.size = size
		_meshes[key] = mesh
	return mesh

## Every mesh of a model as [Mesh, Transform3D relative to the model root],
## with surface override materials baked into a duplicated mesh. Cached.
static func meshes_of(name: String) -> Array:
	if _model_meshes.has(name):
		return _model_meshes[name]
	var out := []
	var ps := scene(name)
	if ps != null:
		var root := ps.instantiate() as Node3D
		_collect_meshes(root, Transform3D.IDENTITY, out, true)
		root.free()
	_model_meshes[name] = out
	return out

## The first mesh of a model (see meshes_of), or null.
static func mesh_of(name: String) -> Mesh:
	var all := meshes_of(name)
	return all[0][0] if not all.is_empty() else null

static func _collect_meshes(n: Node, xf: Transform3D, out: Array, is_root: bool) -> void:
	var here := xf
	if n is Node3D and not is_root:
		here = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		var mesh: Mesh = mi.mesh
		var needs := mi.material_override != null
		for s in range(mesh.get_surface_count()):
			if mi.get_surface_override_material(s) != null:
				needs = true
		if needs and mesh is ArrayMesh:
			var am := (mesh as ArrayMesh).duplicate() as ArrayMesh
			for s in range(am.get_surface_count()):
				var mat: Material = mi.material_override
				if mat == null:
					mat = mi.get_surface_override_material(s)
				if mat != null:
					am.surface_set_material(s, mat)
			mesh = am
		out.append([mesh, here])
	for c in n.get_children():
		_collect_meshes(c, here, out, false)

static func box(parent: Node, size: Vector3, pos: Vector3, color: Color, emission: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = box_mesh(size)
	mi.material_override = flat_material(color, emission)
	mi.position = pos
	parent.add_child(mi)
	return mi

static func cylinder(parent: Node, radius: float, height: float, pos: Vector3, color: Color, emission: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = cylinder_mesh(radius, height)
	mi.material_override = flat_material(color, emission)
	mi.position = pos
	parent.add_child(mi)
	return mi

static func plane(parent: Node, size: Vector2, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = plane_mesh(size)
	mi.material_override = flat_material(color)
	mi.position = pos
	parent.add_child(mi)
	return mi

## Collapse rigid primitive details by material, retaining the transform hierarchy
## for animated joints and independently hidden upgrades. Shared meshes stay intact.
static func batch_primitives(root: Node3D, skip: Array = [], shadows: bool = true) -> void:
	var batch := MeshBatch.new()
	_batch_primitives(root, Transform3D.IDENTITY, batch, skip, true)
	for mi in batch.flush(root):
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _batch_primitives(n: Node, xf: Transform3D, batch: MeshBatch, skip: Array, is_root: bool = false) -> void:
	if n in skip:
		return
	var here := xf
	if n is Node3D and not is_root:
		here = xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var mat := mi.material_override as StandardMaterial3D
		if mat and mi.mesh is BoxMesh:
			var emission := mat.emission_energy_multiplier if mat.emission_enabled else 0.0
			batch.add_box((mi.mesh as BoxMesh).size, mat.albedo_color, here, emission)
			mi.mesh = null
	for child in n.get_children():
		_batch_primitives(child, here, batch, skip)
