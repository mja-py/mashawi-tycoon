extends SceneTree
## Renders Maryam (the cook) full length on a transparent background, clip by clip, as PNG frames
## for the studio site (cybergyr.com). Same model, light and camera family as the in-game mentor
## portrait (scripts/ui/character_portrait.gd). Needs a window (no --headless):
##   Godot --path . --resolution 480x320 --script tools/site_character.gd -- --out=/abs/dir [--clips=idle,collect] [--fps=8]
## Writes <out>/<clip>/f000.png ... and prints every clip's length, then <out>/talk/: her open-hand gesture at
## --talk-fps (24) and --talk-speed (0.8 of the game's), eased out of idle's first pose until the hand is open, then
## --back frames (18) easing back into idle, ending exactly on idle at back/talk-fps seconds (idle frame 6 at 8 a
## second), so the site can carry on with the idle strip without a jump. <out>/talk.json gives the counts.
## Pack them with the site's tools/pack_character.py.

const FRAME := Vector2i(720, 1200) # 2x the packed frame; the packer downsamples
const HEIGHT := 1.65

func _initialize() -> void:
	call_deferred("_run")

func _flag(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
	return fallback

func _run() -> void:
	var out := _flag("out", "")
	if out == "":
		push_error("--out=<dir> is required")
		quit(1)
		return
	var fps := float(_flag("fps", "8"))
	var vp := SubViewport.new()
	vp.size = FRAME
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.mesh_lod_threshold = 0.0
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	# loaded at run time: the autoloads ModelLib leans on do not exist yet when this script is compiled
	var lib = load("res://scripts/world/model_lib.gd")
	lib.ambient_variety = false
	var actor: Node3D = lib.spawn_crew(true, vp, Vector3.ZERO, float(_flag("turn", "-5")), HEIGHT)
	var ap: AnimationPlayer = lib.animation_player(actor)
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.0 # metres top to bottom: her 1.65 m plus head and foot room
	camera.position = Vector3(0, 0.86, 3)
	vp.add_child(camera)
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-25, -28, 0)
	light.light_energy = 1.1
	vp.add_child(light)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("fff0df")
	environment.environment.ambient_light_energy = 0.8
	vp.add_child(environment)
	for i in 4:
		await process_frame
	var names := ap.get_animation_list()
	for n in names:
		print("[site_character] clip ", n, " ", snappedf(ap.get_animation(n).length, 0.01), " s")
	var wanted := _flag("clips", "idle").split(",")
	for clip in wanted:
		if not ap.has_animation(clip):
			push_error("no clip " + clip)
			continue
		var length := ap.get_animation(clip).length
		var count := maxi(1, int(round(length * fps)))
		DirAccess.make_dir_recursive_absolute(out.path_join(clip))
		ap.play(clip)
		for f in count:
			ap.seek(length * float(f) / float(count), true)
			await process_frame
			await RenderingServer.frame_post_draw
			var image := vp.get_texture().get_image()
			image.save_png(out.path_join(clip).path_join("f%03d.png" % f))
		print("[site_character] wrote ", count, " frames of ", clip)
	# the talking gesture, blended by the engine itself from and back to the idle loop
	var tfps := float(_flag("talk-fps", "24"))
	var speed := float(_flag("talk-speed", "0.8"))
	var back := int(_flag("back", "18"))
	ap.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
	ap.get_animation("collect").loop_mode = Animation.LOOP_NONE
	DirAccess.make_dir_recursive_absolute(out.path_join("talk"))
	var length := ap.get_animation("collect").length
	var out_frames := int(ceil(length / speed * tfps))
	var skeleton: Skeleton3D = actor.find_children("*", "Skeleton3D", true, false)[0]
	var pose := func() -> Array:
		var p := []
		for b in skeleton.get_bone_count():
			p.append([skeleton.get_bone_pose_position(b), skeleton.get_bone_pose_rotation(b)])
		return p
	# mix two poses on the skeleton: the one there now (weight w) over `from`
	var mix := func(from: Array, w: float) -> void:
		for b in skeleton.get_bone_count():
			skeleton.set_bone_pose_position(b, (from[b][0] as Vector3).lerp(skeleton.get_bone_pose_position(b), w))
			skeleton.set_bone_pose_rotation(b, (from[b][1] as Quaternion).slerp(skeleton.get_bone_pose_rotation(b), w))
	var ease := func(u: float) -> float: return 0.5 - 0.5 * cos(PI * clampf(u, 0.0, 1.0))
	ap.play("idle")
	ap.seek(0.0, true)
	var standing: Array = pose.call()
	var n := [0] # (a lambda copies a plain int it closes over)
	var shot := func() -> void:
		await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(out.path_join("talk").path_join("f%03d.png" % n[0]))
		n[0] += 1
	# Going out: the clip played on an eased clock (slow, quicker, settling) and mixed in from the standing
	# pose over its first third, so the hand never starts with a jolt. Godot's own cross-blend is linear, and
	# its capture blending snapped these bone tracks, so the mixing is done here on the skeleton.
	ap.play("collect")
	for f in out_frames:
		var u := float(f + 1) / float(out_frames)
		ap.seek(length * ease.call(u), true)
		mix.call(standing, ease.call(u / 0.4))
		await shot.call()
	# The return: the held pose eased into idle bone by bone, ending exactly on idle at back/talk-fps seconds.
	var held: Array = pose.call()
	ap.play("idle")
	for f in back:
		ap.seek(float(f + 1) / tfps, true)
		mix.call(held, ease.call(float(f + 1) / float(back - 1)))
		await shot.call()
	var info := FileAccess.open(out.path_join("talk.json"), FileAccess.WRITE)
	info.store_string(JSON.stringify({"fps": tfps, "out": out_frames, "back": back, "idle_fps": fps, "ends_on_idle": back / tfps * fps}))
	info.close()
	print("[site_character] wrote ", n[0], " frames of talk (", out_frames, " out, ", back, " back)")
	quit(0)
