class_name Customer
extends Node3D
## A passer-by who may become a customer. Walks along the sidewalk, decides at the
## stand, queues, buys, maybe sits down to eat, reacts, leaves. Pure visuals + movement;
## DaySim decides.

signal reached_decision(customer: Customer)
signal arrived(customer: Customer)
signal gone(customer: Customer)

enum State { WALK, TO_SLOT, QUEUED, TO_SEAT, SEATED, REACT, LEAVE, DONE }

const WALK_SPEED := 0.8
const WALK_ANIMATION_SPEED := 1.30
const DINING_SLOT := 200

var state: State = State.WALK
var dir: int = 1
var speed: float = WALK_SPEED
var decided := false
var decision_x := 0.0
var exit_x := 7.0
var target := Vector3.ZERO
var model: Node3D
var bubble: Label3D
var wants: String = "food"
var forced_stop := false
var decision_roll := -1.0
var on_promenade := false
var order_facing := World.CART_POS
var pickup_facing := World.CART_POS
var item: String = ""
## Portions this buyer orders for their party (a family, an office): one entry in line.
var portions := 1
## Why DaySim gave this walker a body: "buyer" may stop and buy; "rival" and "pricey" only
## show their refusal at the stand.
var visit := "buyer"
var slot: int = -1
var seat: Dictionary = {}
var _path: Array[Vector3] = []
var _seat_trail: Array[Vector3] = []
var _bubble_tween: Tween
var eating_left := 0.0
var purchase_shown := false
var order_shown := false
## Where the current tick started (render_between draws between it and `position`).
var _step_from := Vector3.ZERO
var beat_left := 0.0
var _yaw := 0.0
var _after_beat: Callable
var _bag: Node3D
var _glance_left := 0.0
## great / ok / bad once this guest has been served (the face on their chip).
var sale_mood := ""
## Wall-clock time before which nobody in the line may glance again (ambient only).
static var _next_glance_ms := 0

func setup(model_id: String, direction: int, start: Vector3, end_x: float, decide_x: float, walk_speed: float) -> void:
	dir = direction
	position = start
	exit_x = end_x
	decision_x = decide_x
	speed = walk_speed
	# Only guests with a model can take part in service.
	if model_id.is_empty():
		return
	model = ModelLib.spawn_guest(model_id, self)
	if model:
		ModelLib.play_loop(model, "walk", speed / WALK_SPEED * WALK_ANIMATION_SPEED)
	_face_direction()
	if model:
		model.rotation.y = _yaw

## Fallback speech bubble (no HUD float layer, e.g. tools that build a street on its own).
func _ensure_bubble() -> Label3D:
	if bubble == null:
		bubble = Label3D.new()
		bubble.font = UiTheme.font()
		bubble.font_size = 44
		bubble.pixel_size = 0.0028
		bubble.outline_size = 12
		bubble.outline_modulate = Color(0.22, 0.1, 0.04, 0.95)
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.no_depth_test = true
		bubble.visible = false
		add_child(bubble)
	return bubble

func _face_direction() -> void:
	_yaw = deg_to_rad(90 if dir > 0 else -90)

func face_point(point: Vector3) -> void:
	var d := point - global_position
	if absf(d.x) + absf(d.z) > 0.01:
		_yaw = atan2(d.x, d.z)

func _walk_towards(pos: Vector3) -> void:
	if model:
		ModelLib.play_loop(model, "walk", speed / WALK_SPEED * WALK_ANIMATION_SPEED)
		face_point(pos)

func go_to_slot(index: int, pos: Vector3) -> void:
	slot = index
	target = pos
	_path.clear()
	if on_promenade and index < 100 and position.z >= World.ARRIVAL_Z - 0.1:
		# Walk alongside the line first, then turn into the assigned spot.
		if absf(pos.x - position.x) > 0.25:
			target = Vector3(pos.x, 0.0, World.ARRIVAL_Z)
			_path.append(pos)
	state = State.TO_SLOT
	_walk_towards(target)

## Follow the terrace aisles, then step into the chair.
func go_to_seat(s: Dictionary) -> void:
	seat = s
	_seat_trail.clear()
	_path.assign(s["route"])
	_path.append(s["pos"])
	target = _path.pop_front()
	state = State.TO_SEAT
	_walk_towards(target)

func _sit_down() -> void:
	state = State.SEATED
	position = seat["pos"]
	if model:
		_yaw = float(seat.get("facing", PI))
		model.position.y = float(seat.get("y_off", 0.0))
		ModelLib.play_loop(model, "sit")
	if is_instance_valid(_bag):
		_bag.queue_free()
	arrived.emit(self)

## Stand up from the table and walk off along the sidewalk.
func leave_from_seat(text: String = "", color: Color = Color.WHITE, mood: String = "") -> void:
	if text != "" or mood != "":
		say(text, color, 1.0 if text != "" else 1.3, 0.78, mood)
	if model:
		model.position.y = 0.0
	if state == State.SEATED:
		_seat_trail.pop_back()
	seat = {}
	_seat_trail.reverse()
	_path.assign(_seat_trail)
	_seat_trail.clear()
	if _path.is_empty():
		_start_leaving()
		return
	target = _path.pop_front()
	state = State.TO_SEAT
	_leaving_after_path = true
	_walk_towards(target)

var _leaving_after_path := false

func leave(text: String = "", color: Color = Color.WHITE, hold: bool = false, mood: String = "") -> void:
	if text != "":
		say(text, color, 1.0, 0.78, mood)
	if hold:
		perform("idle", "idle", 0.4, _start_leaving)
		return
	_start_leaving()

## Hold the pose at the counter before moving on to the next part of the visit.
func perform(clip: String, fallback: String, seconds: float, then: Callable = Callable()) -> void:
	if model:
		var player := ModelLib.animation_player(model)
		var anim := clip if player and player.has_animation(clip) else fallback
		ModelLib.play_once(model, anim)
	beat_left = seconds
	if then.is_valid():
		state = State.REACT
		_after_beat = then

func reject(point: Vector3, reason: String, text: String, color: Color, mood: String = "") -> void:
	# Look across at the line, then pivot away. The side angle keeps hands readable.
	face_point(Vector3(point.x, position.y, position.z + 0.24))
	dir = -dir
	exit_x = -exit_x
	say(text, color, 1.0, 0.78, mood)
	perform(reason, "emote-no", 1.18, _start_leaving)

func take_bag(bag: Node3D) -> void:
	_bag = bag
	bag.reparent(self)

func _start_leaving() -> void:
	if state == State.DONE:
		return
	var lane_z := World.WALK_Z
	var step_to_lane := position.z < World.WALK_Z - 0.1
	if on_promenade:
		if slot >= 100:
			# Pickup is on the left. Exit past the vendor rather than across the line.
			dir = -1
			exit_x = -World.WALK_EDGE
		lane_z = World.PROMENADE_Z if slot >= 0 else World.ARRIVAL_Z
		step_to_lane = absf(position.z - lane_z) > 0.12
	if step_to_lane:
		target = Vector3(position.x, 0, lane_z)
		_path.clear()
		_leaving_after_path = true
		state = State.TO_SEAT
		_walk_towards(target)
		return
	state = State.LEAVE
	target = Vector3(exit_x, 0, position.z)
	if model:
		ModelLib.play_loop(model, "walk", speed / WALK_SPEED * WALK_ANIMATION_SPEED)
	_face_direction()

## The HUD's float layer draws the line as a backed chip that never overlaps another one.
func say(text: String, color: Color = Color.WHITE, duration: float = 1.0, height: float = 0.78, mood: String = "") -> void:
	if model == null or not is_inside_tree():
		return
	var layer := get_tree().get_first_node_in_group(FloatLayer.GROUP) as FloatLayer
	if layer:
		layer.say(self, text, color, duration, height, mood)
		return
	_ensure_bubble()
	bubble.text = text
	bubble.position.y = height
	bubble.modulate = Color(color.r, color.g, color.b, 1.0)
	bubble.visible = true
	bubble.scale = Vector3.ONE * 0.6
	if _bubble_tween:
		_bubble_tween.kill()
	_bubble_tween = create_tween()
	_bubble_tween.tween_property(bubble, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bubble_tween.tween_interval(duration)
	_bubble_tween.tween_property(bubble, "modulate:a", 0.0, 0.4)
	_bubble_tween.tween_callback(func(): bubble.visible = false)

func _process(delta: float) -> void:
	step(delta)
	render_service()

func set_day_managed(managed: bool) -> void:
	set_process(not managed)
	ModelLib.set_manual_pose(model, managed)

func render_service() -> void:
	ModelLib.render_pose(model)
	if is_instance_valid(_bag):
		_bag.global_position = ModelLib.hand_position(model) + Vector3.DOWN * 0.062

## Draw the body between the last two ticks. The day moves in fixed 60 Hz steps; a frame
## that holds two steps followed by one that holds three made walkers stutter. `alpha` is how
## far the frame stands into the next step. Presentation only: `position` is untouched.
func render_between(alpha: float) -> void:
	if model == null:
		return
	var back := (_step_from - position) * (1.0 - alpha)
	# a seat change or a spawn is a jump, not a walk: never glide across it
	if back.length_squared() > 0.04:
		back = Vector3.ZERO
	model.position.x = back.x
	model.position.z = back.z

func step(delta: float) -> void:
	_step_from = position
	eating_left = move_toward(eating_left, 0.0, delta)
	if model:
		ModelLib.step_pose(model, delta)
		model.rotation.y = rotate_toward(model.rotation.y, _yaw, 10.0 * delta)
	if beat_left > 0.0:
		beat_left = move_toward(beat_left, 0.0, delta)
		if beat_left == 0.0 and _after_beat.is_valid():
			var next := _after_beat
			_after_beat = Callable()
			next.call()
		return
	match state:
		State.WALK:
			position.x += dir * speed * delta
			if not decided and (position.x - decision_x) * dir >= 0.0:
				decided = true
				reached_decision.emit(self)
			if (position.x - exit_x) * dir >= 0.0:
				_finish()
		State.TO_SLOT:
			var d := target - position
			d.y = 0
			if d.length() < 0.03:
				position = target
				if not _path.is_empty():
					target = _path.pop_front()
					_walk_towards(target)
					return
				state = State.QUEUED
				face_point(pickup_facing if slot >= 100 else order_facing)
				_glance_left = ModelLib.ambient_wait(8.0, 20.0)
				if model:
					ModelLib.play_loop(model, "idle")
				arrived.emit(self)
			else:
				position += d.normalized() * minf(speed * 1.1 * delta, d.length())
		State.TO_SEAT:
			var d := target - position
			d.y = 0
			if d.length() < 0.03:
				position = target
				if not _leaving_after_path:
					_seat_trail.append(position)
				if not _path.is_empty():
					target = _path.pop_front()
					_walk_towards(target)
				elif _leaving_after_path:
					_leaving_after_path = false
					_start_leaving()
				else:
					_sit_down()
			else:
				position += d.normalized() * minf(speed * 1.1 * delta, d.length())
		State.LEAVE:
			position.x += dir * speed * delta
			if (position.x - exit_x) * dir >= 0.0:
				_finish()
		State.QUEUED:
			# Now and then someone further back looks around. Never the person being
			# served or the next one due at the pickup spot.
			if model and slot > 0 and slot != 100:
				_glance_left -= delta / maxf(ModelLib.sim_speed, 0.01)
				if _glance_left <= 0.0:
					_glance_left = ModelLib.ambient_wait(12.0, 26.0)
					# One person in the whole line at a time, well apart: a waiting line stands
					# calmly, it does not look around in chorus.
					var now := Time.get_ticks_msec()
					if now >= _next_glance_ms:
						_next_glance_ms = now + int(ModelLib.ambient_wait(15.0, 30.0) * 1000.0)
						ModelLib.play_once(model, "glance")
		_:
			pass

func _finish() -> void:
	if state == State.DONE:
		return
	state = State.DONE
	gone.emit(self)
	queue_free()
