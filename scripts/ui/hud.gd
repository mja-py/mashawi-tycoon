extends CanvasLayer
## All 2D UI: top bar, prep tabs + panels, day controls, end-of-day report, title screen.
## Built in code so the layout stays touch-friendly at any phone aspect ratio.

var main: Node
var curtain: Control
var _curtain_left: ColorRect
var _curtain_right: ColorRect
var _curtain_badge: CenterContainer
var _curtain_amount := 0.0
var _fade_tween: Tween
var root: Control
var top_bar: PanelContainer
var money_label: Label
var day_label: Label
var loc_label: Label
var weather_icon: TextureRect
var weather_label: Label
var fame_name_label: Label
var fame_bar: ProgressBar
var rep_button: Button
var mood_counts := {}
var mood_trend: Label
## The advisor's tip of the day, above the planning screen once the tutorial is over.
var advisor_strip: PanelContainer
var _advisor_words: Label
var _advisor_face: TextureRect
var _advisor_hidden_day := -1
var clock_label: Label
var _clock_minute := -1
var clock_chip: PanelContainer
var costs_chip: PanelContainer
var costs_label: Label
var prep_bar: PanelContainer
var day_bar: PanelContainer
var tabs := {}
var speed_buttons := {}
## The two playback speeds a player can pick; the day opens at the last one chosen.
const DAY_SPEEDS := [2.0, 4.0]
var day_speed := 2.0
var live_label: Label
var ticker_label: Label
var closing_progress: ProgressBar
var _closing_from := 0.0
var _closing_until := 0.0
var _sale_tween: Tween
var _purchase_badge: PanelContainer
var _purchase_tween: Tween
var _panel_revision := 0
var panel_dim: Panel
## Plain (non-container) holder of the panel: slides and fades are tweened here, where no
## container re-sort can reset them.
var panel_slot: Control
var panel_stage: Control
var panel: PanelContainer
var panel_title: Label
var stock_button: Button
var stock_outlook_button: Button
const TouchScroll := preload("res://scripts/ui/touch_scroll.gd")
const CardRoll := preload("res://scripts/ui/card_roll.gd")
const MenuArt := preload("res://scripts/ui/menu_art.gd")
const GameGuide := preload("res://scripts/ui/game_guide.gd")
var guide_step := 0
var _guide: Control
const PlayGuide := preload("res://scripts/ui/play_guide.gd")
var coach: Control

var panel_scroll: ScrollContainer
var panel_roll: CardRoll
var _fps_label: Label
var panel_body: VBoxContainer
## Filter chips under the panel title (menu groups); hidden for the other panels.
var panel_chips: HBoxContainer
## Cards of the open panel are laid out in a grid: two columns on wide screens.
var panel_grid: GridContainer
var menu_group := "food"
var selected_dish := ""
var _browse_dish := ""
var _browse_place := ""
var _browse_prep := {}
var _prep_detail := ""
var _build_group := "front"
var _roll_ids: Array[String] = []
var current_panel := ""
## Width (logical px) from which panels show two columns of cards.
const TWO_COLUMNS_FROM := 1100.0
const TOP_BAR_HEIGHT := 60.0
const BOTTOM_BAR_HEIGHT := 84.0
const PANEL_GAP := 6.0
## Where toasts settle (logical px from the top).
const TOAST_Y := 74.0
## Header controls: 60 logical px is about 40 pt on an iPhone in landscape.
const HEAD_BUTTON := 60.0
var report_dim: PanelContainer
var report_panel: PanelContainer
var report_body: VBoxContainer
var _graphics_open := false
var title_screen: Control
var title_card: PanelContainer
var toast: PanelContainer
var toast_label: Label
var continue_btn: Button
var _toast_tween: Tween
var _panel_tween: Tween
var _panel_top_tween: Tween
var _sheet_tween: Tween
var _panel_area := Vector2.ZERO
var _last_tap := ""
var _grill_until := 0.0
var _tight := false
var _report_tween: Tween
var _money_tween: Tween
var _last_money := NAN
var _shown_money := 0.0
var _title_shown := false
var banner: PanelContainer
var banner_label: Label
var _banner_tween: Tween
var _refreshing := false
## Customer lines and sale pops above the street (drawn under the bars and panels).
var float_layer: FloatLayer
## Small dots on the prep tabs: something to claim, to afford, or to restock.
var _tab_badges := {}
var _badge_state := {}
## A stage / tier purchase holds the street until the Build panel has closed (main checks it).
var _reveal_hold := false
var _reveal_token := 0
var _build_return: Control
var _build_return_tween: Tween
## "gain" / "spend" / "loss" for the next money change _refresh notices ("" = by direction).
var _money_kind_next := ""
var _money_bounce_at := -1.0
var _money_flash_tween: Tween
var _toast_frame := -1
## The online-save buttons (title, Settings): shown only where a provider is configured.
var _cloud_title: Button
var _cloud_settings: Button
## A choice between the online save and this device's that arrived during a day.
var _cloud_choice := {}
## Bar and backdrop styles of this HUD only: their expand margins carry the colour out to
## the screen edges while the contents stay inside the safe area (notch, home bar).
var _bleed_top: StyleBoxFlat
var _bleed_bottom: StyleBoxFlat
var _bleed_dim: StyleBoxFlat

const PANELS := {
	"supplies": "ui.supplies", "menu": "ui.menu", "place": "ui.place", "build": "ui.build", "promote": "ui.promote", "goals": "ui.goals",
}

func _ready() -> void:
	_build_all()
	if DevTools.has("fps"):
		_build_fps_overlay()
	get_viewport().size_changed.connect(_apply_safe_area)
	Game.changed.connect(_refresh)
	Game.notify.connect(_toast)
	Game.goal_claimed.connect(_on_goal_claimed)
	Game.fame_level_up.connect(_on_fame_level_up)
	Loc.language_changed.connect(_on_language_changed)
	if main and main.cloud:
		main.cloud.changed.connect(_refresh_cloud)
		main.cloud.conflict.connect(_on_cloud_conflict)
		main.cloud.adopted.connect(_on_cloud_adopted)
	if main and main.sim:
		main.sim.clock_changed.connect(_on_clock)
		main.sim.stats_changed.connect(_on_stats)
		main.sim.event.connect(_toast)
		main.sim.sale_completed.connect(_on_sale)
	_refresh()

func _build_all() -> void:
	_bleed_top = null
	root = Control.new()
	root.theme = UiTheme.build()
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if Loc.is_rtl() else Control.LAYOUT_DIRECTION_LTR
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_apply_safe_area()
	float_layer = FloatLayer.new()
	root.add_child(float_layer)
	_build_top_bar()
	_build_prep_bar()
	_build_day_bar()
	_build_build_return()
	_build_panel()
	_build_title()
	_build_advisor_strip()
	_build_report() # above the title so its dialogs (new-game confirm) show over it
	_build_toast()
	_build_fade()
	_build_purchase_badge()
	_bleed_edges()

## Rebuild every control in the new language and direction (only offered on the title screen).
func _on_language_changed() -> void:
	if is_instance_valid(coach):
		coach.dispose()
		coach = null
	current_panel = ""
	float_layer.remove_from_group(FloatLayer.GROUP)
	_tab_badges.clear()
	_badge_state.clear()
	root.queue_free()
	_build_all()
	if main.world:
		main.world.reload()
	show_title()
	_refresh()

## Full-screen curtain for scene rebuilds (new place, bigger plot): fade out, swap, fade in.
func _build_fade() -> void:
	curtain = Control.new()
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.clip_contents = true
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	curtain.z_index = 20
	curtain.hide()
	root.add_child(curtain)
	_curtain_left = _curtain_leaf()
	_curtain_right = _curtain_leaf()
	_curtain_badge = CenterContainer.new()
	_curtain_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.add_child(_curtain_badge)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UiTheme.flat(UiTheme.PALM_DARK, 42, UiTheme.GOLD_LIGHT, 2))
	badge.custom_minimum_size = Vector2(84, 84)
	_curtain_badge.add_child(badge)
	badge.add_child(MenuArt.new("tab:menu"))
	curtain.resized.connect(func(): _move_curtain(_curtain_amount))

func _curtain_leaf() -> ColorRect:
	var leaf := ColorRect.new()
	leaf.color = UiTheme.PALM_DARK
	leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.add_child(leaf)
	_lattice_bg(leaf)
	return leaf

func _move_curtain(amount: float) -> void:
	_curtain_amount = amount
	var half_width := ceilf(curtain.size.x * 0.5)
	var width := half_width + 1.0
	_curtain_left.size = Vector2(width, curtain.size.y)
	_curtain_right.size = _curtain_left.size
	_curtain_left.position.x = -width * (1.0 - amount)
	_curtain_right.position.x = half_width + width * (1.0 - amount)
	_curtain_badge.modulate.a = smoothstep(0.68, 1.0, amount)

func is_transitioning() -> bool:
	return curtain.visible

func fade_through(action: Callable, out_dur: float = 0.26, in_dur: float = 0.34) -> void:
	if _fade_tween:
		_fade_tween.kill()
	_move_curtain(0.0)
	curtain.show()
	_fade_tween = curtain.create_tween().set_ignore_time_scale()
	_fade_tween.tween_method(_move_curtain, 0.0, 1.0, out_dur).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_interval(0.05)
	_fade_tween.tween_callback(action)
	_fade_tween.tween_interval(0.05)
	_fade_tween.tween_method(_move_curtain, 1.0, 0.0, in_dur).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_callback(curtain.hide)

## `--fps` dev flag: frame rate and draw calls in the top-left corner (web: `?dev=--fps`).
func _build_fps_overlay() -> void:
	_fps_label = Label.new()
	_fps_label.position = Vector2(8, 90)
	_fps_label.add_theme_color_override("font_color", Color.YELLOW)
	_fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps_label.add_theme_constant_override("outline_size", 6)
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fps_label)

func _process(_delta: float) -> void:
	if OS.has_feature("web") and DevTools.has("uitest") and Engine.get_process_frames() % 15 == 0:
		_publish_menu_targets()
	if _fps_label and Engine.get_process_frames() % 15 == 0:
		_fps_label.text = "%d fps  %d draws  %dx%d" % [Engine.get_frames_per_second(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			DisplayServer.window_get_size().x, DisplayServer.window_get_size().y]

## Stable control IDs for mentor highlights; geometry is published only in test mode.
func _menu_target(b: Button, id: String) -> Button:
	b.set_meta("menu_target", id)
	return b

func _publish_menu_targets() -> void:
	var targets := {}
	var vp := root.get_viewport_rect().size
	var buttons := panel.find_children("*", "Button", true, false)
	buttons.append_array(prep_bar.find_children("*", "Button", true, false))
	buttons.append_array(day_bar.find_children("*", "Button", true, false))
	buttons.append_array(report_dim.find_children("*", "Button", true, false))
	buttons.append_array(title_screen.find_children("*", "Button", true, false))
	buttons.append_array(top_bar.find_children("*", "Button", true, false))
	if is_instance_valid(_build_return):
		buttons.append_array(_build_return.find_children("*", "Button", true, false))
	if is_instance_valid(coach):
		buttons.append_array(coach.find_children("*", "Button", true, false))
	for node in buttons:
		var b := node as Button
		if not b.is_visible_in_tree() or not b.has_meta("menu_target"):
			continue
		var center := b.get_global_rect().get_center()
		if panel_scroll.is_ancestor_of(b) and not panel_scroll.get_global_rect().encloses(b.get_global_rect()):
			continue
		if panel_roll.is_ancestor_of(b) and not panel_roll.is_focused_control(b):
			continue
		var shown := b.get_global_transform_with_canvas().get_scale() * b.size
		targets[b.get_meta("menu_target")] = {"x": center.x / vp.x, "y": center.y / vp.y, "disabled": b.disabled,
			"w": shown.x, "h": shown.y}
	JavaScriptBridge.eval("window.godotMenuTargets = " + JSON.stringify(targets))
	var bounds := panel_dim.get_global_rect()
	var panel_bounds := panel.get_global_rect()
	var view := {"menuTop": panel_bounds.position.y, "menuBottom": panel_bounds.end.y / vp.y,
		# The real rectangle, not the part the backdrop happens to clip.
		"panelClipped": panel_dim.visible and not bounds.grow(1.0).encloses(panel_bounds),
		"stage": {"w": panel_stage.size.x, "h": panel_stage.size.y},
		"roll": panel_roll.test_view() if panel_roll.is_visible_in_tree() else {},
		"tabsTop": prep_bar.get_global_rect().position.y / vp.y,
		"curtain": _curtain_amount if curtain.visible else 0.0, "closing": closing_progress.value if closing_progress.visible and day_bar.visible else -1.0,
		"purchase": _purchase_badge.modulate.a if _purchase_badge.visible else 0.0, "sale": ticker_label.text,
		"badges": _badge_state.duplicate(), "floats": float_layer.live_count(), "moods": float_layer.live_moods(), "buildReturn": _build_return.visible}
	if main:
		view["service"] = main.sim.service_view()
		view["warmedCast"] = main.world.warmed_cast.keys()
		view["graphics"] = {"cap": Engine.max_fps, "choice": main.render_scale, "scale": get_viewport().scaling_3d_scale,
			"fps": Engine.get_frames_per_second(), "open": _graphics_open, "clock": main.sim.hour}
	view["portraitCount"] = root.find_children("*", "SubViewport", true, false).size()
	view["logicalSize"] = {"width": vp.x, "height": vp.y}
	if is_instance_valid(coach):
		view["coach"] = coach.test_view()
	if is_instance_valid(_guide) and _guide.is_visible_in_tree():
		view["guide"] = _guide.test_view()
	JavaScriptBridge.eval("window.godotPresentation = " + JSON.stringify(view))

## Keep bars and panels out of notches / rounded corners on phones.
func _apply_safe_area() -> void:
	var vp := root.get_viewport_rect().size
	# The safe area is in screen pixels; only meaningful where the window is the screen.
	if OS.has_feature("mobile"):
		var win := DisplayServer.window_get_size()
		if win.x > 0 and win.y > 0:
			var safe := DisplayServer.get_display_safe_area()
			var sx := vp.x / float(win.x)
			var sy := vp.y / float(win.y)
			root.offset_left = maxf(0.0, safe.position.x) * sx
			root.offset_top = maxf(0.0, safe.position.y) * sy
			root.offset_right = -maxf(0.0, win.x - safe.end.x) * sx
			root.offset_bottom = -maxf(0.0, win.y - safe.end.y) * sy
	elif OS.has_feature("web"):
		# The HTML shell measures the CSS safe-area insets (notch, home bar) in canvas pixels.
		var win := DisplayServer.window_get_size()
		var r: Variant = JavaScriptBridge.eval("window.godotSafeInsets ? window.godotSafeInsets() : ''")
		if win.x > 0 and win.y > 0 and r is String and String(r) != "":
			var ins := String(r).split(",")
			if ins.size() == 4:
				var sx := vp.x / float(win.x)
				var sy := vp.y / float(win.y)
				root.offset_top = maxf(0.0, float(ins[0])) * sy
				root.offset_right = -maxf(0.0, float(ins[1])) * sx
				root.offset_bottom = -maxf(0.0, float(ins[2])) * sy
				root.offset_left = maxf(0.0, float(ins[3])) * sx
	if DevTools.has("safe"):
		# Layout tests emulate a notch and home bar: --safe=top,right,bottom,left in logical px.
		var forced := String(DevTools.get_flag("safe")).split(",")
		if forced.size() == 4:
			root.offset_top = float(forced[0])
			root.offset_right = -float(forced[1])
			root.offset_bottom = -float(forced[2])
			root.offset_left = float(forced[3])
	var w := vp.x - root.offset_left + root.offset_right
	var h := vp.y - root.offset_top + root.offset_bottom
	# Panels use the whole width between the bars: phones are wide but short.
	_layout_prep_panel(Vector2(w, h))
	_refresh_advisor_strip()
	if report_panel:
		# Full width on every phone (a 20:9 Android is about 1280 wide here): a narrower sheet
		# leaves slivers of the bars showing beside it. Only a very wide window is capped.
		report_panel.custom_minimum_size = Vector2(minf(1320.0, w - 16.0), maxf(300.0, h - 16.0))
	_bleed_edges()

## The safe area insets the HUD's contents, not its colours: bars and dim backdrops run to
## the screen edges, so no strip of street shows around them on a notched phone.
func _bleed_edges() -> void:
	if top_bar == null or prep_bar == null or day_bar == null:
		return
	var l := maxf(0.0, root.offset_left)
	var t := maxf(0.0, root.offset_top)
	var r := maxf(0.0, -root.offset_right)
	var b := maxf(0.0, -root.offset_bottom)
	if _bleed_top == null:
		_bleed_top = root.get_theme_stylebox("panel", "Bar").duplicate()
		_bleed_bottom = _bleed_top.duplicate()
		_bleed_dim = root.get_theme_stylebox("panel", "Dim").duplicate()
	for style: StyleBoxFlat in [_bleed_top, _bleed_bottom, _bleed_dim]:
		style.expand_margin_left = l
		style.expand_margin_right = r
	_bleed_top.expand_margin_top = t
	_bleed_bottom.expand_margin_bottom = b
	_bleed_dim.expand_margin_top = t
	_bleed_dim.expand_margin_bottom = b
	for pair in [[top_bar, _bleed_top], [prep_bar, _bleed_bottom], [day_bar, _bleed_bottom], [title_screen, _bleed_dim], [report_dim, _bleed_dim]]:
		var c: Control = pair[0]
		if c != null and not c.has_theme_stylebox_override("panel"):
			c.add_theme_stylebox_override("panel", pair[1])
	if curtain != null:
		# The curtain hides a street rebuild: it has to cover the whole screen.
		curtain.offset_left = -l
		curtain.offset_top = -t
		curtain.offset_right = r
		curtain.offset_bottom = b

func _layout_prep_panel(area: Vector2 = Vector2.ZERO) -> void:
	if not panel: return
	if area == Vector2.ZERO: area = root.size
	_panel_area = area
	# A closing panel keeps its place; close_panel lays out again once it is hidden.
	if panel_dim.visible and current_panel == "":
		return
	var top := maxf(TOP_BAR_HEIGHT, top_bar.get_combined_minimum_size().y) + PANEL_GAP
	if is_instance_valid(coach):
		top += coach.reserve_height()
	panel_dim.offset_bottom = -maxf(BOTTOM_BAR_HEIGHT, prep_bar.get_combined_minimum_size().y) - PANEL_GAP
	if _panel_top_tween:
		_panel_top_tween.kill()
	if panel_dim.visible and is_inside_tree() and absf(top - panel_dim.offset_top) > 1.0:
		_panel_top_tween = create_tween()
		_panel_top_tween.tween_method(_set_panel_top, panel_dim.offset_top, top, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_set_panel_top(top)

func _set_panel_top(top: float) -> void:
	panel_dim.offset_top = top
	panel.custom_minimum_size = Vector2(_panel_area.x - 16.0, maxf(0.0, _panel_area.y + panel_dim.offset_bottom - top))

## Where a toast or banner may sit without hiding under the guide card.
func _below_guide(y: float) -> float:
	if is_instance_valid(coach) and coach.card.visible and coach.card.get_parent() == coach:
		return maxf(y, coach.card.position.y + coach.card.size.y + 8.0)
	if advisor_strip != null and advisor_strip.visible:
		return maxf(y, advisor_strip.position.y + advisor_strip.size.y + 8.0)
	return y

## Where a toast sits: below the guide or advisor strip, and with a menu open below its
## header row, so Close and the header shortcuts stay readable and tappable-looking.
func _toast_top() -> float:
	# Over a short dialog (a goal's thank-you) the toast sits just above the card, in front of
	# the backdrop. A full-height report leaves no room: there it stays behind, as before.
	toast.z_index = 0
	if report_dim.visible and is_instance_valid(report_panel):
		var card_top := report_panel.get_global_rect().position.y - root.global_position.y
		if card_top >= toast.size.y + 12.0:
			toast.z_index = 12
			return card_top - toast.size.y - 6.0
	var y := _below_guide(TOAST_Y)
	if panel_dim.visible and current_panel != "" and is_instance_valid(panel_stage) and not report_dim.visible:
		y = maxf(y, panel_stage.get_global_rect().position.y - root.global_position.y + 6.0)
	return y

# ================================================================= builders

func _label(text: String, variation: String = "", align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	l.horizontal_alignment = align
	# long descriptions wrap; short value labels never do
	if variation == "Muted" or text.length() > 48:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _bottom_bar() -> PanelContainer:
	var bar := PanelContainer.new()
	bar.theme_type_variation = "Bar"
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -BOTTOM_BAR_HEIGHT
	bar.offset_bottom = 0
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bar)
	return bar

func _button(text: String, variation: String = "", min_size: Vector2 = Vector2(0, 56)) -> Button:
	var b := Button.new()
	b.text = text
	if variation != "":
		b.theme_type_variation = variation
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.button_down.connect(_pulse.bind(b))
	b.button_down.connect(func(): _last_tap = String(b.get_meta("menu_target", "")))
	return b

func _card() -> PanelContainer:
	var c := PanelContainer.new()
	c.theme_type_variation = "Card"
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

func _chip(text: String, icon: Texture2D = null, dark: bool = false) -> PanelContainer:
	var c := PanelContainer.new()
	c.theme_type_variation = "Card" if dark else "Chip"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	c.add_child(h)
	if icon:
		var t := TextureRect.new()
		t.texture = icon
		t.custom_minimum_size = Vector2(26, 26)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(t)
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "Light"
	l.add_theme_font_size_override("font_size", 19)
	if dark:
		l.add_theme_color_override("font_color", UiTheme.INK)
	h.add_child(l)
	return c

func _icon(tex: Texture2D, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return t

func _spacer(h: bool = true) -> Control:
	var c := Control.new()
	if h:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _build_top_bar() -> void:
	top_bar = PanelContainer.new()
	top_bar.theme_type_variation = "Bar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = TOP_BAR_HEIGHT
	root.add_child(top_bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	top_bar.add_child(h)
	money_label = _label(Loc.money(0), "Light")
	money_label.size_flags_horizontal = 0
	money_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	money_label.add_theme_font_size_override("font_size", 28)
	money_label.add_theme_color_override("font_color", UiTheme.GOLD_LIGHT)
	h.add_child(money_label)
	var day_chip := _chip(tr("ui.day") % 1)
	day_label = day_chip.get_child(0).get_child(0)
	h.add_child(day_chip)
	var loc_chip := _chip("")
	loc_label = loc_chip.get_child(0).get_child(0)
	h.add_child(loc_chip)
	var w_chip := _chip(tr("weather.sunny"), Icons.weather_icon("sunny"))
	weather_icon = w_chip.get_child(0).get_child(0)
	weather_label = w_chip.get_child(0).get_child(1)
	h.add_child(w_chip)
	costs_chip = _chip(tr("ui.costs_today") % Loc.money(0))
	costs_label = costs_chip.get_child(0).get_child(0)
	costs_chip.visible = false
	h.add_child(costs_chip)
	h.add_child(_spacer())
	# Fame: a named level with a bar towards the next one. Five stars read as a rating
	# ("one star = a bad restaurant"); a level that only climbs does not. A tap explains it.
	rep_button = _menu_target(Button.new(), "reputation")
	rep_button.focus_mode = Control.FOCUS_NONE
	rep_button.tooltip_text = tr("rep.title")
	rep_button.accessibility_name = tr("rep.title")
	var chip_style := root.get_theme_stylebox("panel", "Chip")
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		rep_button.add_theme_stylebox_override(state, chip_style)
	rep_button.button_down.connect(_pulse.bind(rep_button))
	rep_button.pressed.connect(show_reputation)
	rep_button.custom_minimum_size = Vector2(212, 48)
	var rep_col := VBoxContainer.new()
	rep_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rep_col.alignment = BoxContainer.ALIGNMENT_CENTER
	rep_col.add_theme_constant_override("separation", -3)
	rep_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rep_col.offset_left = 12
	rep_col.offset_right = -12
	rep_col.offset_bottom = -5
	rep_button.add_child(rep_col)
	fame_name_label = _label("", "Light", HORIZONTAL_ALIGNMENT_CENTER)
	fame_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fame_name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	fame_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fame_name_label.add_theme_font_size_override("font_size", 16)
	fame_name_label.add_theme_color_override("font_color", UiTheme.GOLD_LIGHT)
	rep_col.add_child(fame_name_label)
	fame_bar = _fame_bar(8.0)
	rep_col.add_child(fame_bar)
	h.add_child(rep_button)
	clock_chip = _chip("10:00")
	clock_label = clock_chip.get_child(0).get_child(0)
	_clock_minute = -1
	clock_label.add_theme_font_size_override("font_size", 24)
	clock_chip.visible = false
	h.add_child(clock_chip)
	var graphics := _graphics_button("graphics_hud", "")
	graphics.custom_minimum_size = Vector2(48, 48)
	var sliders := MenuArt.new("tab:graphics")
	sliders.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 9)
	graphics.add_child(sliders)
	h.add_child(graphics)

func _build_prep_bar() -> void:
	prep_bar = _bottom_bar()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	prep_bar.add_child(h)
	for id in PANELS:
		var b := _button("", "Tab", Vector2(108, 64))
		_menu_target(b, "tab_" + id)
		b.tooltip_text = tr(PANELS[id])
		b.toggle_mode = true
		b.pressed.connect(func(): _toggle_panel(id))
		h.add_child(b)
		tabs[id] = b
		var face := VBoxContainer.new()
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.alignment = BoxContainer.ALIGNMENT_CENTER
		face.add_theme_constant_override("separation", 0)
		b.add_child(face)
		var glyph := MenuArt.new("tab:" + id)
		glyph.custom_minimum_size.y = 24.0
		face.add_child(glyph)
		var caption := _label(tr(PANELS[id]), "Light", HORIZONTAL_ALIGNMENT_CENTER)
		caption.add_theme_font_size_override("font_size", 16)
		face.add_child(caption)
		if id in ["supplies", "build", "goals"]:
			_tab_badges[id] = _tab_badge(b)
	h.add_child(_spacer())
	var open := _button(tr("ui.open_shop"), "Primary", Vector2(220, 64))
	_menu_target(open, "open_shop")
	open.pressed.connect(_on_open_shop)
	h.add_child(open)

func _build_day_bar() -> void:
	day_bar = _bottom_bar()
	day_bar.visible = false
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	day_bar.add_child(h)
	for s in DAY_SPEEDS:
		var b := _button(tr("ui.speed_x") % int(s), "Tab", Vector2(84, 64))
		b.toggle_mode = true
		b.pressed.connect(func(): _set_speed(s))
		h.add_child(b)
		speed_buttons[s] = b
		_menu_target(b, "speed_%d" % int(s))
	# Guest mood so far today: three drawn faces with counts, and where reputation is heading.
	var mood := HBoxContainer.new()
	mood.add_theme_constant_override("separation", 5)
	mood.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mood.tooltip_text = tr("ui.mood_today")
	h.add_child(mood)
	for kind in ["great", "ok", "bad"]:
		mood.add_child(_icon(Icons.mood_icon(kind), 32))
		var count := _label("0", "Light")
		count.size_flags_horizontal = 0
		count.custom_minimum_size.x = 30
		count.add_theme_font_size_override("font_size", 21)
		mood.add_child(count)
		mood_counts[kind] = count
	mood_trend = _label("", "Light")
	mood_trend.size_flags_horizontal = 0
	mood_trend.add_theme_font_size_override("font_size", 18)
	mood.add_child(mood_trend)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	live_label = _label(tr("ui.live") % [0, Loc.money(0), 0, 0, 0], "Light", HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_child(live_label)
	ticker_label = _label("", "Muted", HORIZONTAL_ALIGNMENT_RIGHT)
	ticker_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	ticker_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ticker_label.add_theme_color_override("font_color", UiTheme.GOLD_LIGHT)
	v.add_child(ticker_label)
	closing_progress = ProgressBar.new()
	closing_progress.max_value = 1.0
	closing_progress.show_percentage = false
	closing_progress.custom_minimum_size.y = 7.0
	closing_progress.add_theme_stylebox_override("background", UiTheme.flat(Color("5b5043"), 3))
	closing_progress.add_theme_stylebox_override("fill", UiTheme.flat(UiTheme.GOLD_LIGHT, 3))
	closing_progress.hide()
	v.add_child(closing_progress)

## A dot in the tab's top corner (the end corner, so it mirrors in Arabic). Hidden until
## _refresh_badges finds something waiting behind the tab.
func _tab_badge(tab: Button) -> Control:
	var frame := MarginContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 6)
	tab.add_child(frame)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(column)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(row)
	var dot := Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.custom_minimum_size = Vector2(15, 15)
	dot.add_theme_stylebox_override("panel", UiTheme.flat(Color("e8b25a"), 8, UiTheme.NIGHT_DARK, 2))
	dot.visible = false
	row.add_child(dot)
	return dot

## Recomputed when the game changes during preparation (never per frame).
func _refresh_badges() -> void:
	if _tab_badges.is_empty():
		return
	var prep: bool = main != null and main.phase == main.Phase.PREP
	var state := {
		"goals": prep and Game.goal_ready(),
		"build": prep and _something_affordable(),
		"supplies": prep and float(Game.daily_stock_plan()["cost"]) > 0.0,
	}
	for id in state:
		var dot: Control = _tab_badges.get(id)
		if dot == null:
			continue
		var on: bool = state[id]
		if on and not bool(_badge_state.get(id, false)):
			dot.visible = true
			dot.pivot_offset = dot.custom_minimum_size * 0.5
			dot.scale = Vector2.ONE * 0.2
			dot.create_tween().tween_property(dot, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		elif not on:
			dot.visible = false
		_badge_state[id] = on

func _something_affordable() -> bool:
	if Game.stage_lock_reason().is_empty() and float(Game.next_stage_def().get("cost", INF)) <= Game.money:
		return true
	for id in Data.STATIONS:
		var def: Dictionary = Data.STATIONS[id]
		if def.get("virtual", false) or def.get("later", false):
			continue
		if Game.station_lock_reason(id).is_empty() and Game.station_cost(id) <= Game.money:
			return true
	return false

## After a stage or tier purchase closes the panel: a small way back to Build, above the
## Open button at the end of the bar, so the stand and the crew stay in clear view.
func _build_build_return() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_bottom = -BOTTOM_BAR_HEIGHT - 12.0
	row.offset_top = row.offset_bottom - 52.0
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.visible = false
	root.add_child(row)
	var back := _menu_target(_button(tr("ui.back_to_build"), "Ghost", Vector2(0, 52)), "reveal_build")
	back.pressed.connect(func():
		_hide_build_return()
		open_panel("build"))
	row.add_child(back)
	var edge := Control.new()
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.custom_minimum_size.x = 16.0 # the bar's own side margin
	row.add_child(edge)
	_build_return = row

func _show_build_return() -> void:
	if _build_return_tween:
		_build_return_tween.kill()
	# It exists only once it can be used: after the curtain when the street was rebuilt.
	_build_return.visible = false
	_build_return.modulate.a = 0.0
	_build_return_tween = _build_return.create_tween()
	_build_return_tween.tween_interval(0.85 if is_transitioning() else 0.5)
	_build_return_tween.tween_callback(_build_return.show)
	_build_return_tween.tween_property(_build_return, "modulate:a", 1.0, 0.25)
	# Long enough to look at the result, then the street is the player's again.
	_build_return_tween.tween_interval(7.0)
	_build_return_tween.tween_property(_build_return, "modulate:a", 0.0, 0.4)
	_build_return_tween.tween_callback(_build_return.hide)

func _hide_build_return() -> void:
	if _build_return_tween:
		_build_return_tween.kill()
	if _build_return:
		_build_return.hide()

func _build_panel() -> void:
	panel_dim = Panel.new()
	panel_dim.add_theme_stylebox_override("panel", root.get_theme_stylebox("panel", "Dim"))
	panel_dim.clip_contents = true
	panel_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_dim.visible = false
	panel_dim.gui_input.connect(func(ev: InputEvent):
		# mouse-wheel / trackpad scrolling bubbles up through the panel as button events, so only
		# a real tap on the backdrop closes the panel
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT \
				and not panel.get_global_rect().has_point(ev.global_position):
			close_panel())
	root.add_child(panel_dim)
	panel_slot = Control.new()
	panel_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_dim.add_child(panel_slot)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_slot.add_child(center)
	panel = PanelContainer.new()
	center.add_child(panel)
	_lattice_bg(panel)
	_apply_safe_area()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	# One header row: title, back or filter chips, shortcuts and Close. A phone in landscape
	# has no height to spare for a second row.
	var head_box := PanelContainer.new()
	head_box.theme_type_variation = "Head"
	var head_style := (root.get_theme_stylebox("panel", "Head").duplicate()) as StyleBox
	head_style.content_margin_top = 4.0
	head_style.content_margin_bottom = 4.0
	head_box.add_theme_stylebox_override("panel", head_style)
	v.add_child(head_box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head_box.add_child(head)
	panel_title = _label(tr("ui.supplies"), "Heading")
	panel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(panel_title)
	panel_chips = HBoxContainer.new()
	panel_chips.add_theme_constant_override("separation", 8)
	panel_chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_chips.visible = false
	head.add_child(panel_chips)
	stock_outlook_button = _menu_target(_button(tr("ui.stock_outlook"), "Ghost", Vector2(0, HEAD_BUTTON)), "stock_outlook")
	stock_outlook_button.visible = false
	stock_outlook_button.pressed.connect(_open_prep_detail.bind("outlook"))
	head.add_child(stock_outlook_button)
	stock_button = _button("", "Primary", Vector2(180, HEAD_BUTTON))
	_menu_target(stock_button, "stock_today")
	stock_button.visible = false
	stock_button.pressed.connect(func(): _confirm_purchase(stock_button, Game.stock_for_today))
	head.add_child(stock_button)
	var close := _button(tr("ui.close"), "Ghost", Vector2(110, HEAD_BUTTON))
	_menu_target(close, "close_panel")
	close.pressed.connect(close_panel)
	head.add_child(close)
	# The content stage is a plain Control: its children's minimum sizes cannot push the
	# panel past the space it has, and they can slide without a container resetting them.
	panel_stage = Control.new()
	panel_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_stage.custom_minimum_size.y = 120.0
	panel_stage.clip_contents = true
	panel_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(panel_stage)
	panel_scroll = TouchScroll.new()
	panel_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_stage.add_child(panel_scroll)
	panel_body = VBoxContainer.new()
	panel_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_body.add_theme_constant_override("separation", 10)
	panel_scroll.add_child(panel_body)
	panel_roll = CardRoll.new()
	panel_roll.hide()
	panel_roll.index_changed.connect(func(index: int):
		if current_panel == "menu":
			_browse_dish = _roll_ids[index]
		elif current_panel == "place":
			_browse_place = _roll_ids[index]
		else:
			_browse_prep[current_panel] = _roll_ids[index])
	panel_stage.add_child(panel_roll)
	panel_roll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _build_report() -> void:
	report_dim = PanelContainer.new()
	report_dim.theme_type_variation = "Dim"
	# Carousel cards use a local stacking order. Keep the whole modal above it.
	report_dim.z_index = 10
	report_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	report_dim.visible = false
	root.add_child(report_dim)
	report_dim.visibility_changed.connect(func():
		# The roll and scroller listen to raw gestures before GUI hit testing.
		panel_dim.process_mode = Node.PROCESS_MODE_DISABLED if report_dim.visible else Node.PROCESS_MODE_INHERIT
		if _graphics_open and not report_dim.visible:
			_graphics_open = false
			main.set_graphics_open(false)
		_refresh_advisor_strip())
	var center := CenterContainer.new()
	report_dim.add_child(center)
	report_panel = PanelContainer.new()
	center.add_child(report_panel)
	_lattice_bg(report_panel)
	report_body = VBoxContainer.new()
	report_body.add_theme_constant_override("separation", 8)
	report_panel.add_child(report_body)
	_apply_safe_area()

func _build_advisor_strip() -> void:
	advisor_strip = PanelContainer.new()
	advisor_strip.add_theme_stylebox_override("panel", UiTheme.flat(UiTheme.PALM_DARK, 18, UiTheme.GOLD_LIGHT, 2))
	advisor_strip.visible = false
	root.add_child(advisor_strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	advisor_strip.add_child(row)
	_advisor_face = _icon(Icons.mood_icon("ok"), 38)
	_advisor_face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_advisor_face)
	_advisor_words = _label("", "Light")
	_advisor_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advisor_words.add_theme_font_size_override("font_size", 18)
	_advisor_words.add_theme_constant_override("line_spacing", -6)
	_advisor_words.max_lines_visible = 2
	_advisor_words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_advisor_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_advisor_words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_advisor_words)
	var more := _menu_target(_button(tr("adv.title"), "Primary", Vector2(140, 60)), "advisor_open")
	more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	more.pressed.connect(show_advisor)
	row.add_child(more)
	var hide := _menu_target(_button("×", "Ghost", Vector2(60, 60)), "advisor_hide")
	hide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hide.tooltip_text = tr("adv.hide")
	hide.accessibility_name = tr("adv.hide")
	hide.pressed.connect(func():
		_advisor_hidden_day = Game.day
		_refresh_advisor_strip())
	row.add_child(hide)

## The strip shows only over the open street in planning: never over a menu, a report, the
## title, a running day or the tutorial's own card.
func _refresh_advisor_strip() -> void:
	if advisor_strip == null or main == null:
		return
	var show: bool = main.phase == main.Phase.PREP and current_panel == "" and not panel_dim.visible and not report_dim.visible \
		and not title_screen.visible and not Game.tutorial["active"] and _advisor_hidden_day != Game.day
	if not show:
		advisor_strip.visible = false
		return
	# Advisor.headline() remembers its answer until the stand, menu, money or day changes.
	var tip := Advisor.headline()
	var lesson := String(tip.get("lesson", ""))
	if lesson != "" and not (Game.tutorial["lessons"] as Dictionary).has(lesson):
		# the mentor's milestone lesson leads today's strip, then gives way to the usual advice
		Game.tutorial["lessons"][lesson] = Game.day
		Game.save()
	_advisor_words.text = String(tip.get("text", ""))
	_advisor_face.texture = Icons.mood_icon(String(tip.get("mood", "ok")))
	var appearing := not advisor_strip.visible
	advisor_strip.visible = _advisor_words.text != ""
	advisor_strip.position = Vector2(8, maxf(TOP_BAR_HEIGHT, top_bar.size.y) + 6)
	advisor_strip.size = Vector2(root.size.x - 16, advisor_strip.get_combined_minimum_size().y)
	if appearing and advisor_strip.visible:
		_fade_in(advisor_strip, 0.25)
		if toast != null and toast.visible:
			# a toast already up moves clear of the strip (its rise tween would pull it back)
			if _toast_tween:
				_toast_tween.kill()
			toast.position.y = _below_guide(TOAST_Y)
			toast.modulate.a = 1.0
			_toast_tween = create_tween()
			_toast_tween.tween_interval(2.0)
			_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.4)
			_toast_tween.tween_callback(func(): toast.visible = false)

func _build_toast() -> void:
	toast = PanelContainer.new()
	toast.theme_type_variation = "Toast"
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.position = Vector2(0, TOAST_Y)
	toast.visible = false
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast)
	toast_label = _label("", "Light", HORIZONTAL_ALIGNMENT_CENTER)
	toast_label.custom_minimum_size = Vector2(420, 0)
	toast.add_child(toast_label)

func _build_title() -> void:
	title_screen = PanelContainer.new()
	title_screen.theme_type_variation = "Dim"
	title_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_screen.visible = false
	root.add_child(title_screen)
	var center := CenterContainer.new()
	title_screen.add_child(center)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(560, 0)
	center.add_child(p)
	_lattice_bg(p)
	title_card = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	# The title reads like the painted name above a neighbourhood cafeteria.
	var band := PanelContainer.new()
	band.theme_type_variation = "Plain"
	v.add_child(band)
	var logo := _label(tr("ui.title"), "Title", HORIZONTAL_ALIGNMENT_CENTER)
	logo.add_theme_font_size_override("font_size", 64)
	logo.add_theme_color_override("font_color", UiTheme.INK)
	logo.add_theme_color_override("font_outline_color", UiTheme.NIGHT_DARK)
	logo.add_theme_constant_override("outline_size", 0)
	var wordmark := PlotBuilders.sign_texture("logo")
	if wordmark:
		# the painted wordmark; the lettering above stays as the fallback
		var art := TextureRect.new()
		art.texture = wordmark
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# a fifth of the screen: a short phone with a Continue button still fits the card
		art.custom_minimum_size = Vector2(0, clampf(get_viewport().get_visible_rect().size.y * 0.2, 96.0, 150.0))
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.add_child(art)
		logo.free()
	else:
		band.add_child(logo)
	v.add_child(_divider())
	v.add_child(_label(tr("ui.subtitle"), "Muted", HORIZONTAL_ALIGNMENT_CENTER))
	var new_btn := _button(tr("ui.new_game"), "Primary", Vector2(0, 64))
	_menu_target(new_btn, "new_game")
	new_btn.pressed.connect(func():
		Sfx.play("confirm")
		var s: Dictionary = Game.save_summary()
		if s.is_empty():
			main.new_game()
		else:
			# don't let a stray tap wipe days of progress
			show_dialog(tr("ui.new_game"), [tr("ui.ng_confirm") % int(s["day"])], tr("ui.ng_yes"),
				func(): main.new_game(), tr("ui.cancel")))
	v.add_child(new_btn)
	var cont := _button(tr("ui.continue"), "", Vector2(0, 60))
	continue_btn = cont
	_menu_target(cont, "continue_game")
	cont.pressed.connect(func():
		Sfx.play("confirm")
		main.continue_game())
	v.add_child(cont)
	var tools_row := HBoxContainer.new()
	tools_row.add_theme_constant_override("separation", 8)
	v.add_child(tools_row)
	var lang := _button(tr("ui.lang_toggle"), "Ghost", Vector2(0, 54))
	lang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang.pressed.connect(func():
		Sfx.play("switch")
		Loc.toggle())
	tools_row.add_child(lang)
	var graphics := _graphics_button("graphics_title", tr("ui.settings"))
	graphics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools_row.add_child(graphics)
	var help := _menu_target(_button(tr("guide.help"), "Ghost", Vector2(0, 54)), "guide_title")
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.pressed.connect(func(): show_guide(true))
	tools_row.add_child(help)
	var credits := _menu_target(_button(tr("ui.credits_button"), "Ghost", Vector2(0, 54)), "credits_title")
	credits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	credits.pressed.connect(_show_credits)
	tools_row.add_child(credits)
	_cloud_title = _menu_target(_button("", "Ghost", Vector2(0, 52)), "cloud_title")
	_cloud_title.pressed.connect(_cloud_pressed)
	v.add_child(_cloud_title)
	_refresh_cloud()

# ================================================================= phases

func show_title() -> void:
	if is_instance_valid(coach):
		coach.dispose()
		coach = null
	close_panel()
	_hide_build_return()
	float_layer.clear()
	report_dim.visible = false
	prep_bar.visible = false
	day_bar.visible = false
	top_bar.visible = false
	title_screen.visible = true
	_fade_in(title_screen, 0.35)
	Sfx.play_music("title")
	Sfx.set_loop("sizzle", false)
	Sfx.set_ambience(Game.location)
	if _title_shown:
		_pop_in(title_card, 0.4)
	_title_shown = true
	var s: Dictionary = Game.save_summary()
	continue_btn.visible = not s.is_empty()
	if not s.is_empty():
		continue_btn.text = tr("ui.continue_day") % [int(s["day"]), Loc.money(float(s["money"]))]

func show_prep() -> void:
	title_screen.visible = false
	report_dim.visible = false
	top_bar.visible = true
	prep_bar.visible = true
	day_bar.visible = false
	clock_chip.visible = false
	close_panel()
	_hide_build_return()
	float_layer.clear()
	_slide_in(top_bar, -1)
	_slide_in(prep_bar, 1)
	Sfx.play_music("prep")
	Sfx.set_loop("sizzle", false)
	_refresh()

func show_day() -> void:
	for b in speed_buttons.values():
		b.disabled = false
	close_panel()
	title_screen.visible = false
	report_dim.visible = false
	top_bar.visible = true
	prep_bar.visible = false
	day_bar.visible = true
	clock_chip.visible = true
	_hide_build_return()
	float_layer.clear()
	_slide_in(day_bar, 1)
	_banner("%s  ·  %s" % [tr("ui.day") % Game.day, tr(Game.loc()["name"])])
	Sfx.stinger("day_open")
	Sfx.play_music("day")
	_grill_until = 0.0 # the grill is heard only while an order is cooking (see _on_stats)
	ticker_label.text = ""
	ticker_label.modulate.a = 1.0
	closing_progress.hide()
	_set_speed(day_speed)
	_refresh()

## The fast close that tests drive through `main.skip_day()`; players have no Skip button.
func show_finishing(from_hour: float, end_hour: float) -> void:
	for b in speed_buttons.values():
		b.disabled = true
		b.button_pressed = false
	if _sale_tween:
		_sale_tween.kill()
	_closing_from = from_hour
	_closing_until = end_hour
	ticker_label.text = ""
	closing_progress.value = 0.0
	closing_progress.show()

func show_report(r: Dictionary) -> void:
	day_bar.visible = false
	float_layer.clear()
	Sfx.set_loop("sizzle", false)
	var profit := float(r["profit"])
	# Paying rent and wages is spending; only a losing day flashes as a loss.
	_money_kind_next = "loss" if profit < 0.0 else "spend"
	_refresh()
	_money_kind_next = ""
	_detach_coach_card()
	for c in report_body.get_children():
		c.queue_free()
	var yesterday := _report_before(r)
	var best := _is_best_day(r)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	report_body.add_child(head)
	# A landscape phone has about 370 points of height: the title is a heading, not a banner.
	var rt := _label(tr("ui.r_title") % [r["day"], tr(Data.LOCATIONS[r["location"]]["name"])], "Heading")
	rt.add_theme_font_size_override("font_size", 28)
	rt.autowrap_mode = TextServer.AUTOWRAP_OFF
	rt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(rt)
	var best_chip: PanelContainer
	if best:
		best_chip = PanelContainer.new()
		best_chip.add_theme_stylebox_override("panel", UiTheme.flat(UiTheme.PALM_DARK, 8, UiTheme.GOLD_LIGHT, 2))
		best_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bl := _label("◆  " + tr("ui.r_best_day"), "Light")
		bl.autowrap_mode = TextServer.AUTOWRAP_OFF
		bl.add_theme_font_size_override("font_size", 19)
		bl.add_theme_color_override("font_color", UiTheme.GOLD_LIGHT)
		best_chip.add_child(bl)
		best_chip.modulate.a = 0.0
		head.add_child(best_chip)
	var wchip := _chip(tr(Data.WEATHER[r["weather"]]["name"]), Icons.weather_icon(r["weather"]), true)
	wchip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(wchip)
	# --- verdict: one face, the profit against yesterday, the guests' mood, the stars
	var sat := float(r["satisfaction"])
	var pd := float(r["pop_delta"])
	var lost_total := int(r["left_wait"]) + int(r["queue_full"]) + int(r["sold_out"]) + int(r.get("too_pricey", 0)) + int(r.get("lost_rival", 0))
	var verdict := "bad" if profit < 0.0 else ("great" if best or (sat >= 0.7 and lost_total == 0) else ("good" if sat >= 0.5 else "ok"))
	var vcard := _card()
	report_body.add_child(vcard)
	var vrow := HBoxContainer.new()
	vrow.add_theme_constant_override("separation", 14)
	vcard.add_child(vrow)
	var vface := _icon(Icons.mood_icon("great" if verdict == "good" else verdict, 64), 52)
	vface.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vrow.add_child(vface)
	var vtext := VBoxContainer.new()
	vtext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vtext.add_theme_constant_override("separation", -4)
	vrow.add_child(vtext)
	var vhead := _label(tr("rpt.verdict_" + verdict), "Heading")
	vhead.add_theme_font_size_override("font_size", 22)
	vtext.add_child(vhead)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	vtext.add_child(prow)
	var pk := _label(tr("ui.r_profit"), "Muted")
	pk.autowrap_mode = TextServer.AUTOWRAP_OFF
	pk.size_flags_horizontal = 0
	prow.add_child(pk)
	var pl := _label(Loc.money(profit), "Big")
	pl.size_flags_horizontal = 0
	pl.add_theme_color_override("font_color", UiTheme.GOOD if profit >= 0 else UiTheme.BAD)
	prow.add_child(pl)
	var change := profit - float(yesterday.get("profit", 0.0))
	var dl := _label(tr("ui.r_first_day") if yesterday.is_empty() else ("%s  %s" % ["▲" if change > 0.004 else ("▼" if change < -0.004 else "="), _signed_money(change)]), "Small")
	dl.size_flags_horizontal = 0
	dl.add_theme_color_override("font_color", UiTheme.MUTED if yesterday.is_empty() or absf(change) < 0.005 else (UiTheme.GOOD if change > 0.0 else UiTheme.BAD))
	prow.add_child(dl)
	var moods := HBoxContainer.new()
	moods.add_theme_constant_override("separation", 5)
	moods.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for kind in ["great", "ok", "bad"]:
		moods.add_child(_icon(Icons.mood_icon(kind), 30))
		var ml := _label(str(int(r.get("mood_" + kind, 0))), "")
		ml.size_flags_horizontal = 0
		ml.add_theme_font_override("font", UiTheme.bold())
		moods.add_child(ml)
	vrow.add_child(moods)
	# Fame after the day: the level, its bar, and which way the day moved it.
	var review := float(r.get("review", 0.0))
	var moved := pd + review
	var rep := VBoxContainer.new()
	rep.add_theme_constant_override("separation", 0)
	rep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rep.custom_minimum_size.x = 176
	var fame_now := int(r.get("fame_level", Game.fame_level()))
	var repl := _label("%s  %s" % [Game.fame_name(fame_now), "▲" if moved > 0.0005 else ("▼" if moved < -0.0005 else "=")], "", HORIZONTAL_ALIGNMENT_CENTER)
	repl.autowrap_mode = TextServer.AUTOWRAP_OFF
	repl.add_theme_font_size_override("font_size", 17)
	repl.add_theme_font_override("font", UiTheme.bold())
	repl.add_theme_color_override("font_color", UiTheme.GOOD if moved >= -0.0005 else UiTheme.BAD)
	rep.add_child(repl)
	var day_bar_fame := _fame_bar(10.0, true)
	day_bar_fame.value = Game.fame_progress()
	rep.add_child(day_bar_fame)
	vrow.add_child(rep)
	var level_chip: PanelContainer
	if bool(r.get("fame_up", false)) or bool(r.get("local_fame_up", false)):
		var city := bool(r.get("fame_up", false))
		level_chip = PanelContainer.new()
		level_chip.add_theme_stylebox_override("panel", UiTheme.flat(UiTheme.PALM_DARK, 8, UiTheme.GOLD_LIGHT, 2))
		var ll := _label("◆  " + (tr("fame.ui.levelup") % Game.fame_name(fame_now) if city
			else tr("fame.ui.local_up") % Game.fame_name(int(r.get("local_fame_level", 0)))), "Light", HORIZONTAL_ALIGNMENT_CENTER)
		ll.add_theme_font_size_override("font_size", 20)
		ll.add_theme_color_override("font_color", UiTheme.GOLD_LIGHT)
		level_chip.add_child(ll)
		report_body.add_child(level_chip)
	var cols_scroll: ScrollContainer = TouchScroll.new()
	cols_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	report_body.add_child(cols_scroll)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols_scroll.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	cols.add_child(left)
	# --- what happened: who came, and every guest lost with the reason
	var c1 := _card()
	left.add_child(c1)
	var v1 := VBoxContainer.new()
	v1.add_theme_constant_override("separation", 6)
	c1.add_child(v1)
	v1.add_child(_heading(tr("rpt.why")))
	var passers := int(r["passers"])
	var funnel := _label(tr("rpt.funnel") % [passers, int(r["served"]), roundi(100.0 * int(r["served"]) / maxf(passers, 1))], "")
	funnel.add_theme_font_override("font", UiTheme.bold())
	v1.add_child(funnel)
	var shown := 0
	for reason in [["left_wait", "ui.r_left_wait", "slow"], ["queue_full", "ui.r_left_full", "full"], ["sold_out", "ui.r_sold_out", "sold_out"],
			["too_pricey", "ui.r_too_pricey", "pricey"], ["lost_rival", "ui.r_lost_rival", "rival"], ["crowd", "ui.r_crowd", "full"],
			["no_item", "rpt.no_item", "bad"], ["closing", "rpt.closing", "ok"]]:
		var n := int(r.get(reason[0], 0))
		if n <= 0:
			continue
		shown += 1
		var lost_row := HBoxContainer.new()
		lost_row.add_theme_constant_override("separation", 8)
		lost_row.add_child(_icon(Icons.mood_icon(reason[2]), 28))
		var lost_name := _label(tr(reason[1]), "")
		lost_name.autowrap_mode = TextServer.AUTOWRAP_OFF
		lost_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lost_row.add_child(lost_name)
		var lost_n := _label(str(n), "")
		lost_n.size_flags_horizontal = 0
		lost_n.add_theme_font_override("font", UiTheme.bold())
		lost_n.add_theme_color_override("font_color", UiTheme.BAD)
		lost_row.add_child(lost_n)
		v1.add_child(lost_row)
	if shown == 0:
		var none := _label(tr("rpt.lost_none"), "")
		none.add_theme_color_override("font_color", UiTheme.GOOD)
		v1.add_child(none)
	var g1 := _grid()
	v1.add_child(g1)
	# One buyer may order for a family or an office: show the portions when they differ.
	if int(r.get("portions", r["served"])) != int(r["served"]):
		_row(g1, tr("ui.r_portions"), str(r["portions"]), UiTheme.GOOD)
	if int(r.get("dine_in", 0)) > 0:
		_row(g1, tr("ui.r_dine_in"), str(r["dine_in"]), UiTheme.GOOD)
	_row(g1, tr("ui.r_satisfaction"), "%d%%" % int(round(sat * 100.0)))
	if review != 0.0:
		_row(g1, tr("rpt.review"), "▲" if review > 0.0 else "▼", UiTheme.GOOD if review > 0.0 else UiTheme.BAD)
	var ld := float(r.get("local_delta", 0.0))
	_row(g1, tr("rpt.local_fame"), "%s  %s" % [Game.fame_name(int(r.get("local_fame_level", Game.local_fame_level()))), "▲" if ld > 0.0005 else ("▼" if ld < -0.0005 else "=")],
		UiTheme.GOOD if ld >= -0.0005 else UiTheme.BAD)
	# the sold list can get long, so it gets its own wrapped line under the table
	var sold_lines := []
	for id in r["sold"]:
		sold_lines.append("%d %s" % [r["sold"][id], tr(Data.MENU_ITEMS[id]["name"])])
	var sold := _label(tr("ui.r_sold") % (_join(sold_lines) if not sold_lines.is_empty() else tr("ui.r_nothing")), "Small")
	sold.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sold.add_theme_font_override("font", UiTheme.bold())
	v1.add_child(sold)
	# --- money
	var c2 := _card()
	left.add_child(c2)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 6)
	c2.add_child(v2)
	v2.add_child(_heading(tr("rpt.money")))
	var g2 := _grid()
	v2.add_child(g2)
	# The books: every row signed, in whole fils, and they add up to the profit row.
	var revenue_label := _row(g2, tr("ui.r_revenue"), _signed_money(float(r["revenue"])), UiTheme.GOOD)
	_row(g2, tr("ui.r_cogs"), _signed_money(-float(r["cogs"])), UiTheme.BAD)
	var sp: Dictionary = r["spoiled"]
	if not sp.is_empty():
		var parts := []
		for ing in sp:
			parts.append("%d %s" % [sp[ing], tr(Data.INGREDIENTS[ing]["name"])])
		_row(g2, tr("ui.r_spoiled") % _join(parts), _signed_money(-float(r["spoil_cost"])), UiTheme.BAD)
	if float(r["rent"]) > 0.0:
		_row(g2, tr("ui.r_rent"), _signed_money(-float(r["rent"])), UiTheme.BAD)
	if float(r["wages"]) > 0.0:
		_row(g2, tr("ui.r_wages"), _signed_money(-float(r["wages"])), UiTheme.BAD)
	if float(r.get("promo_cost", 0.0)) > 0.0:
		_row(g2, tr("rpt.campaigns"), _signed_money(-float(r["promo_cost"])), UiTheme.BAD)
	_row(g2, tr("rpt.profit_line"), _signed_money(float(r["profit"])), UiTheme.GOOD if float(r["profit"]) >= 0.0 else UiTheme.BAD)
	# The till: this morning's cash to tonight's, with what planning bought. Profit counts the
	# ingredients used; the till counts the stock paid for, so the two differ by the store.
	var cash: Dictionary = r.get("cash", {})
	if cash.is_empty():
		_row(g2, tr("ui.r_cash"), Loc.money(r["money"]))
	else:
		v2.add_child(_heading(tr("rpt.till")))
		var g3 := _grid()
		v2.add_child(g3)
		_row(g3, tr("rpt.till_start"), Loc.money(float(cash["start"])))
		_row(g3, tr("rpt.till_takings"), _signed_money(float(cash["revenue"])), UiTheme.GOOD)
		for line in [["stock", "rpt.till_stock", -1.0], ["build", "rpt.till_build", -1.0], ["promo", "rpt.campaigns", -1.0],
				["rewards", "rpt.till_rewards", 1.0], ["bills", "rpt.till_bills", -1.0], ["other", "rpt.till_other", 1.0]]:
			var v := float(cash.get(line[0], 0.0)) * float(line[2])
			if absf(v) >= 0.005:
				_row(g3, tr(String(line[1])), _signed_money(v), UiTheme.GOOD if v > 0.0 else UiTheme.BAD)
		_row(g3, tr("rpt.till_end"), Loc.money(float(cash["end"])))
		var note := _label(tr("rpt.till_note"), "Small")
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_color_override("font_color", UiTheme.MUTED)
		v2.add_child(note)
	# --- do this next: the advisor's three, each with a way straight to it
	var c3 := _card()
	c3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c3.size_flags_stretch_ratio = 1.15
	cols.add_child(c3)
	var v3 := VBoxContainer.new()
	v3.add_theme_constant_override("separation", 10)
	c3.add_child(v3)
	v3.add_child(_heading(tr("adv.next")))
	_fill_report_advice(v3, r)
	# footer: tomorrow's weather, a goal waiting to be claimed, and on to the next day
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	report_body.add_child(foot)
	var fc := _chip(tr("ui.r_forecast") % tr(Data.WEATHER[Game.forecast]["name"]), Icons.weather_icon(Game.forecast), true)
	foot.add_child(fc)
	foot.add_child(_spacer())
	if bool(r.get("goal_ready", false)) or Game.goal_ready():
		var to_goals := _menu_target(_button("◆  " + tr("ui.r_goal_ready"), "Ghost", Vector2(0, 64)), "report_goals")
		to_goals.add_theme_color_override("font_color", UiTheme.GOOD)
		to_goals.pressed.connect(func():
			Sfx.play("confirm")
			fade_through(func():
				main.show_prep()
				open_panel("goals")))
		foot.add_child(to_goals)
	var next := _button(tr("ui.next_day"), "Primary", Vector2(220, 64))
	_menu_target(next, "next_day")
	next.pressed.connect(func():
		Sfx.play("confirm")
		fade_through(main.show_prep))
	foot.add_child(next)
	_apply_safe_area()
	_show_report_overlay()
	Sfx.stinger("day_close")
	# The headline figures count up once the sheet has landed, then a best day is called out.
	_count_up(revenue_label, float(r["revenue"]), _signed_money, 0.35)
	var counting := _count_up(pl, profit, Loc.money, 0.45, 1.0)
	if best_chip:
		counting.tween_callback(func():
			best_chip.modulate.a = 1.0
			_pop_in(best_chip, 0.45)
			Sfx.stinger("best_day"))
	if level_chip:
		level_chip.modulate.a = 0.0
		counting.tween_callback(func():
			_fade_in(level_chip, 0.4)
			Sfx.stinger("tier_up"))

func _heading(text: String) -> Label:
	var l := _label(text, "Heading")
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", UiTheme.GOLD)
	return l

## The report is built while the closing curtain is shut (main._on_day_finished), so the
## advisor's ranking (dozens of estimates, about 0.15 s on a desktop) costs no visible frame.
## The planning screen that follows has the same state and reuses the answer.
func _fill_report_advice(into: VBoxContainer, r: Dictionary) -> void:
	var advice := Advisor.for_report(r)
	for i in range(advice.size()):
		into.add_child(_insight_row(advice[i], "advice_%d" % i))
	Advisor.for_prep()

## One piece of advice: its face, the sentence, what it is worth, and a button that opens
## the exact menu it talks about.
func _insight_row(it: Dictionary, target: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var face := _icon(Icons.mood_icon(String(it["mood"])), 34)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(face)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", -2)
	row.add_child(text)
	var words := _label(String(it["text"]), "")
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_font_size_override("font_size", 19)
	words.add_theme_constant_override("line_spacing", -6)
	text.add_child(words)
	if float(it["gain"]) >= 3.0 and bool(it.get("daily", true)):
		var worth := _label(tr("adv.gain") % Loc.money(roundf(float(it["gain"]))), "Small")
		worth.add_theme_color_override("font_color", UiTheme.GOOD)
		worth.add_theme_font_override("font", UiTheme.bold())
		text.add_child(worth)
	if String(it["panel"]) != "":
		var go := _menu_target(_button(tr("adv.show"), "Ghost", Vector2(124, 56)), target)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		go.pressed.connect(_advisor_go.bind(it))
		row.add_child(go)
	return row

## Leave the report or the advisor sheet and open the menu a piece of advice points at.
func _advisor_go(it: Dictionary) -> void:
	Sfx.play("confirm")
	var go := func():
		report_dim.visible = false
		if main.phase != main.Phase.PREP:
			main.show_prep()
		var panel_id := String(it["panel"])
		var detail := String(it["detail"])
		open_panel(panel_id)
		if String(it["dish"]) != "" and Game.item_available(String(it["dish"])):
			_select_dish(String(it["dish"]))
		elif detail == "stage" or (panel_id == "build" and Data.STATIONS.has(detail) and (Game.stage_def()["stations"] as Array).has(detail)) \
				or (panel_id == "promote" and Data.MARKETING.has(detail)):
			_open_prep_detail(detail)
	if main.phase == main.Phase.REPORT:
		fade_through(go)
	else:
		go.call()

## The advisor's sheet in planning: what to do next, and how the last days went.
func show_advisor() -> void:
	if main == null or main.phase != main.Phase.PREP or report_dim.visible:
		return
	Sfx.play("open")
	_detach_coach_card()
	for c in report_body.get_children():
		c.queue_free()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(_label(tr("adv.title"), "Title"))
	var ok := _menu_target(_button(tr("rep.ok"), "Primary", Vector2(170, HEAD_BUTTON)), "dialog_ok")
	ok.pressed.connect(func():
		Sfx.play("close")
		report_dim.visible = false)
	head.add_child(ok)
	report_body.add_child(head)
	var scroll: ScrollContainer = TouchScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	report_body.add_child(scroll)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(cols)
	var c1 := _card()
	c1.size_flags_stretch_ratio = 1.4
	cols.add_child(c1)
	var v1 := VBoxContainer.new()
	v1.add_theme_constant_override("separation", 12)
	c1.add_child(v1)
	v1.add_child(_heading(tr("adv.next")))
	var advice := Advisor.for_prep()
	for i in range(advice.size()):
		v1.add_child(_insight_row(advice[i], "advice_%d" % i))
	var c2 := _card()
	cols.add_child(c2)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 8)
	c2.add_child(v2)
	var t := Advisor.trends()
	if int(t["days"]) == 0:
		v2.add_child(_heading(tr("adv.trends") % 0))
		var none := _label(tr("adv.none"), "Muted")
		v2.add_child(none)
	else:
		v2.add_child(_heading(tr("adv.trends_1") if int(t["days"]) == 1 else (tr("adv.trends") % int(t["days"]))))
		var served: Array[float] = t["served"]
		var profits: Array[float] = t["profit"]
		var happy: Array[float] = t["happy"]
		v2.add_child(_trend_row(tr("adv.t_served"), served, str(int(served.back())), UiTheme.PALM))
		v2.add_child(_trend_row(tr("adv.t_profit"), profits, Loc.money(roundf(profits.back())), UiTheme.PALM))
		v2.add_child(_trend_row(tr("adv.t_happy"), happy, "%d%%" % roundi(happy.back() * 100.0), UiTheme.PALM))
		if String(t["best_dish"]) != "" and Data.MENU_ITEMS.has(t["best_dish"]):
			var best := _label(tr("adv.t_best") % [tr(Data.MENU_ITEMS[t["best_dish"]]["name"]), int(t["best_count"]), roundi(float(t["share"]) * 100.0)], "Small")
			best.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			best.add_theme_font_override("font", UiTheme.bold())
			v2.add_child(best)
	_apply_safe_area()
	_show_report_overlay()

func _trend_row(title: String, series: Array[float], latest: String, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var name := _label(title, "Muted")
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	name.size_flags_horizontal = 0
	name.custom_minimum_size.x = 108
	row.add_child(name)
	var bars := Spark.new(series, color)
	bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bars)
	var value := _label(latest, "", HORIZONTAL_ALIGNMENT_RIGHT)
	value.size_flags_horizontal = 0
	value.custom_minimum_size.x = 92
	value.add_theme_font_override("font", UiTheme.bold())
	row.add_child(value)
	return row

## The report that came before `r` in the history ({} on the first day).
func _report_before(r: Dictionary) -> Dictionary:
	var previous := {}
	for entry in Game.history:
		if not entry is Dictionary:
			continue
		if int(entry.get("day", -1)) >= int(r["day"]):
			break
		previous = entry
	return previous

## A new best day: the best profit so far, not the first day, and better than every earlier day.
func _is_best_day(r: Dictionary) -> bool:
	var profit := float(r["profit"])
	if profit <= 0.0 or int(Game.stats.get("days_played", 0)) < 2 or profit + 0.01 < float(Game.stats.get("best_day_profit", 0.0)):
		return false
	var earlier := 0
	for entry in Game.history:
		if entry is Dictionary and int(entry.get("day", -1)) < int(r["day"]):
			earlier += 1
			if float(entry.get("profit", 0.0)) >= profit:
				return false
	return earlier > 0

## "vs yesterday" under a headline row: an arrow and a sign as well as the colour.
func _delta_row(g: GridContainer, delta: float, first_day: bool, fmt: Callable) -> void:
	if first_day:
		_row(g, tr("ui.r_vs_yesterday"), tr("ui.r_first_day"), UiTheme.MUTED)
		return
	var up := delta > 0.004
	var down := delta < -0.004
	var arrow := "▲" if up else ("▼" if down else "=")
	var text: String = arrow + "  " + (fmt.call(delta) if up or down else fmt.call(0.0))
	var vl := _row(g, tr("ui.r_vs_yesterday"), text, UiTheme.GOOD if up else (UiTheme.BAD if down else UiTheme.MUTED))
	vl.add_theme_font_size_override("font_size", 17)

## Counts a label from zero to `value`; the label keeps its final width so the table holds still.
func _count_up(l: Label, value: float, fmt: Callable, delay: float = 0.3, dur: float = 0.8) -> Tween:
	l.custom_minimum_size.x = maxf(l.custom_minimum_size.x, l.get_minimum_size().x)
	l.text = fmt.call(0.0)
	var tw := l.create_tween()
	tw.tween_interval(delay)
	# whole numbers while counting (money shows decimals only for the exact final figure)
	tw.tween_method(func(v: float): l.text = fmt.call(roundf(v)), 0.0, value, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): l.text = fmt.call(value))
	return tw

## Money with an explicit sign: "+AED 40" / "−AED 40" (kept in reading order in Arabic).
func _signed_money(v: float) -> String:
	if absf(v) < 0.005:
		return ("\u200e" if Loc.is_rtl() else "") + Loc.money(0.0) # nothing, so no sign
	var sign := "+" if v >= 0.0 else "−"
	return ("\u200e" if Loc.is_rtl() else "") + sign + Loc.money(absf(v))

## A list in the reader's language: "a, b" / "a، b".
func _join(parts: Array) -> String:
	var out := PackedStringArray()
	for p in parts:
		out.append(String(p))
	return (tr("ui.list_sep") + " ").join(out)

func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return g

func _row(g: GridContainer, k: String, v: String, color: Color = UiTheme.INK) -> Label:
	var kl := _label(k, "Muted")
	if k.length() <= 40:
		kl.autowrap_mode = TextServer.AUTOWRAP_OFF
	g.add_child(kl)
	var vl := _label(v, "", HORIZONTAL_ALIGNMENT_RIGHT)
	vl.autowrap_mode = TextServer.AUTOWRAP_OFF
	vl.add_theme_color_override("font_color", color)
	vl.add_theme_font_override("font", UiTheme.bold())
	vl.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	g.add_child(vl)
	return vl

# ================================================================= top bar / live

func _refresh() -> void:
	# Settlement saves immediately. Reveal the next day’s header only after
	# the curtain has covered the previous day’s street.
	if _refreshing or (main and main.phase == main.Phase.REPORT and day_bar.visible):
		return
	_refreshing = true
	if not is_nan(_last_money) and not is_equal_approx(_last_money, Game.money):
		# Spending is neutral; red is kept for a real loss (show_report marks a losing day).
		var kind := _money_kind_next
		if kind.is_empty():
			kind = "gain" if Game.money > _last_money else "spend"
		_money_pop(kind)
	elif not (_money_tween and _money_tween.is_running()):
		money_label.text = Loc.money(Game.money)
		_shown_money = Game.money
	_last_money = Game.money
	Sfx.set_ambience(Game.location)
	day_label.text = tr("ui.day") % Game.day
	loc_label.text = tr(Game.loc()["name"])
	var in_day: bool = main != null and main.phase == main.Phase.DAY
	var w: String = Game.weather if in_day else Game.forecast
	weather_icon.texture = Icons.weather_icon(w)
	weather_label.text = tr(Data.WEATHER[w]["name"]) if in_day else tr("ui.forecast") % tr(Data.WEATHER[w]["name"])
	var daily := float(Game.loc()["rent"]) + Game.daily_wages()
	costs_chip.visible = daily > 0.0 and not in_day
	costs_label.text = tr("ui.costs_today") % Loc.money(daily)
	fame_name_label.text = Game.fame_name(Game.fame_level())
	fame_bar.value = Game.fame_progress()
	# A small phone with rent or wages to show has no room for every chip at full length:
	# shorten the forecast first, then the costs, so Settings never leaves the screen.
	# (48 px spare: the cash figure counts up after this and may gain digits)
	if top_bar.get_combined_minimum_size().x + 48.0 > root.size.x and not in_day:
		weather_label.text = tr(Data.WEATHER[w]["name"])
	if top_bar.get_combined_minimum_size().x + 48.0 > root.size.x and costs_chip.visible:
		costs_label.text = Loc.ltr("−") + Loc.money(daily)
	_refresh_advisor_strip()
	rep_button.disabled = main == null or main.phase != main.Phase.PREP
	if current_panel != "":
		_rebuild_panel()
	_refresh_badges()
	_refreshing = false

func _on_clock(hour: float) -> void:
	var minute := floori(hour * 60.0)
	if minute != _clock_minute:
		_clock_minute = minute
		clock_label.text = Loc.ltr(tr("ui.clock") % [floori(hour) % 24, minute % 60])
	if closing_progress.visible:
		closing_progress.value = clampf(inverse_lerp(_closing_from, maxf(_closing_until, _closing_from + 0.01), hour), 0.0, 1.0)

func _on_sale(items: Array[String], total: float) -> void:
	# The till counts up with a small bounce (rate-limited: a 12x day sells several times a second).
	if not is_equal_approx(_last_money, Game.money):
		_money_pop("gain", Time.get_ticks_msec() / 1000.0 - _money_bounce_at > 0.3)
		_last_money = Game.money
	_on_stats(main.sim.stats)
	var names := PackedStringArray()
	for id in items:
		names.append(tr(Data.MENU_ITEMS[id]["name"]))
	if _sale_tween:
		_sale_tween.kill()
	ticker_label.text = "%s  ·  %s" % [_join(Array(names)), _signed_money(total)]
	ticker_label.modulate.a = 0.0
	_pulse(ticker_label)
	_sale_tween = ticker_label.create_tween()
	_sale_tween.tween_property(ticker_label, "modulate:a", 1.0, 0.15)
	_sale_tween.tween_interval(1.1)
	_sale_tween.tween_property(ticker_label, "modulate:a", 0.0, 0.3)

func _on_stats(stats: Dictionary) -> void:
	if not (_money_tween and _money_tween.is_running()):
		money_label.text = Loc.money(Game.money)
		_shown_money = Game.money
	live_label.text = tr("ui.live") % [stats.get("served", 0), Loc.money(stats.get("revenue", 0.0)), stats.get("queue", 0), stats.get("kitchen", 0), stats.get("seated", 0)]
	_show_mood(stats)
	# The grill crackles while there is food on it and a moment after, never as a constant bed.
	var now := Time.get_ticks_msec() / 1000.0
	if int(stats.get("cooking", 0)) > 0:
		_grill_until = now + 1.5
	Sfx.set_loop("sizzle", main != null and main.phase == main.Phase.DAY and now < _grill_until)

func _show_mood(stats: Dictionary) -> void:
	for kind in mood_counts:
		var n := str(int(stats.get("mood_" + kind, 0)))
		if mood_counts[kind].text != n:
			mood_counts[kind].text = n
			if n != "0":
				_pulse(mood_counts[kind])
	if int(stats.get("served", 0)) == 0:
		mood_trend.text = ""
		return
	# The same formula the day settles with, on the day so far.
	var delta := Economy.popularity_delta(stats, Game.popularity)
	mood_trend.text = tr("ui.mood_up") if delta > 0.001 else (tr("ui.mood_down") if delta < -0.001 else tr("ui.mood_flat"))
	mood_trend.add_theme_color_override("font_color", Color("8fd6a3") if delta > 0.001 else (Color("f08c79") if delta < -0.001 else UiTheme.GOLD_LIGHT))

func _set_speed(s: float) -> void:
	if s in DAY_SPEEDS:
		day_speed = s
	for k in speed_buttons:
		speed_buttons[k].button_pressed = is_equal_approx(k, s)
	if main:
		main.set_speed(s)

## Toast kind -> [glyph, panel variation]. Glyphs are all in Baloo Bhaijaan 2.
const TOASTS := {
	"good": ["\u221a", "ToastGood"], "info": ["\u25c6", "Toast"],
	"warn": ["!", "ToastWarn"], "error": ["\u00d7", "ToastError"],
}

func _toast(text: String, kind: String = "info") -> void:
	var look: Array = TOASTS.get(kind, TOASTS["info"])
	toast_label.text = String(look[0]) + "  " + text
	toast.theme_type_variation = look[1]
	_toast_frame = Engine.get_process_frames()
	if kind == "error":
		Sfx.play("error")
	elif kind == "warn":
		Sfx.play("question")
	if main and main.phase == main.Phase.DAY:
		if _sale_tween:
			_sale_tween.kill()
		ticker_label.modulate.a = 1.0
		ticker_label.text = text
	toast.visible = true
	toast.modulate = Color(1, 1, 1, 0)
	toast.reset_size()
	var toast_y := _toast_top()
	toast.position = Vector2((root.size.x - toast.size.x) / 2.0, toast_y - 16.0)
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween().set_parallel(true)
	_toast_tween.tween_property(toast, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_property(toast, "position:y", toast_y, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.set_parallel(false)
	# While it is up it keeps clear of whatever opens or grows under it (a purchase closes
	# the menu and the guide card unfolds to its full height).
	_toast_tween.tween_method(func(_v: float): toast.position.y = _toast_top(), 0.0, 1.0, 2.4)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(func(): toast.visible = false)

func _on_open_shop() -> void:
	if Game.over != "":
		show_game_over()
		return
	if not Game.food_on_sale() and Game.close_if_stranded():
		# nothing to sell, no money for stock, no reward waiting: there is no day to open
		show_game_over()
		return
	if not Game.food_on_sale():
		var any_food_unlocked_off := false
		for id in Data.MENU_ITEMS:
			if Data.MENU_ITEMS[id]["kind"] == "food" and Game.menu[id]["unlocked"] and not Game.menu[id]["enabled"]:
				any_food_unlocked_off = true
		if any_food_unlocked_off:
			_toast(tr("ui.no_food"), "error")
			open_panel("menu")
		else:
			_toast(tr("ui.buy_first"), "error")
			open_panel("supplies")
		return
	# show_day plays the opening stinger
	main.start_day()

func _graphics_button(target: String, caption: String) -> Button:
	var b := _menu_target(_button(caption, "Ghost", Vector2(0, 54)), target)
	b.tooltip_text = tr("ui.settings")
	b.accessibility_name = tr("ui.settings")
	b.pressed.connect(_show_graphics)
	return b

func _show_graphics() -> void:
	if report_dim.visible or is_transitioning():
		return
	_graphics_open = true
	main.set_graphics_open(true)
	Sfx.play("open")
	_detach_coach_card()
	for child in report_body.get_children():
		report_body.remove_child(child)
		child.queue_free()
	var heading := HBoxContainer.new()
	report_body.add_child(heading)
	heading.add_child(_label(tr("ui.settings"), "Title"))
	var done := _menu_target(_button(tr("ui.close"), "Ghost", Vector2(105, 52)), "graphics_close")
	done.pressed.connect(close_graphics)
	heading.add_child(done)
	# Graphics and sound side by side on a phone in landscape; stacked (and scrolling) when narrow.
	var wide := root.size.x >= 1000.0
	var cols: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	cols.add_theme_constant_override("separation", 22 if wide else 10)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wide:
		report_body.add_child(cols)
	else:
		var scroll: ScrollContainer = TouchScroll.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		report_body.add_child(scroll)
		scroll.add_child(cols)
	var gfx := VBoxContainer.new()
	gfx.add_theme_constant_override("separation", 8)
	gfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(gfx)
	_graphics_choices(gfx, "ui.graphics_fps", "fps", main.FRAME_CAPS,
		[tr("ui.graphics_cool"), tr("ui.graphics_smooth")], main.frame_cap,
		func(value: int): main.set_graphics(value, main.render_scale))
	var names: Array[String] = [tr("ui.graphics_auto")]
	for scale in main.RENDER_SCALES.slice(1):
		names.append(Loc.ltr("%d%%" % scale))
	_graphics_choices(gfx, "ui.graphics_scale", "scale", main.RENDER_SCALES, names, main.render_scale,
		func(value: int): main.set_graphics(main.frame_cap, value))
	gfx.add_child(_label(tr("ui.graphics_hint"), "Muted"))
	var help := _menu_target(_button(tr("guide.help"), "Ghost", Vector2(0, 52)), "guide_settings")
	help.pressed.connect(show_guide)
	gfx.add_child(help)
	_cloud_settings = _menu_target(_button("", "Ghost", Vector2(0, 52)), "cloud_settings")
	_cloud_settings.pressed.connect(_cloud_pressed)
	gfx.add_child(_cloud_settings)
	_refresh_cloud()
	var sound := VBoxContainer.new()
	sound.add_theme_constant_override("separation", 8)
	sound.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(sound)
	_sound_settings(sound)
	var w := minf(1080.0 if wide else 680.0, root.size.x - 16.0)
	report_panel.custom_minimum_size = Vector2(w, 0.0 if wide else root.size.y - 16.0)
	_show_report_overlay()

## Mute switch and one slider per bus. Sfx persists them (like the graphics choices).
func _sound_settings(box: VBoxContainer) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	head.add_child(_label(tr("ui.sound"), "Heading"))
	var holder := []
	var on_toggle := func(on: bool) -> void:
		Sfx.set_muted(not on)
		var b: Button = holder[0]
		b.text = ("√  " + tr("ui.sound_on")) if on else ("×  " + tr("ui.sound_off"))
		if on:
			b.remove_theme_color_override("font_color")
			Sfx.play("toggle")
		else:
			b.add_theme_color_override("font_color", UiTheme.BAD)
	var mute := _toggle_button(not Sfx.muted, tr("ui.sound_on"), tr("ui.sound_off"), on_toggle, 190.0)
	holder.append(mute)
	head.add_child(_menu_target(mute, "sound_mute"))
	for bus in Sfx.BUSES:
		if bus == "Music" and not Sfx.has_music():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var name := _label(tr("ui.vol_" + String(bus).to_lower()), "Muted")
		name.autowrap_mode = TextServer.AUTOWRAP_OFF
		name.size_flags_horizontal = 0
		name.custom_minimum_size.x = 150
		row.add_child(name)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = float(Sfx.volume[bus])
		slider.custom_minimum_size = Vector2(160, 48)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		slider.accessibility_name = name.text
		row.add_child(slider)
		var pct := _label(Loc.ltr("%d%%" % roundi(slider.value * 100.0)), "Small", HORIZONTAL_ALIGNMENT_RIGHT)
		pct.autowrap_mode = TextServer.AUTOWRAP_OFF
		pct.size_flags_horizontal = 0
		pct.custom_minimum_size.x = 56
		pct.add_theme_font_override("font", UiTheme.bold())
		row.add_child(pct)
		slider.value_changed.connect(func(v: float):
			Sfx.set_volume(bus, v)
			pct.text = Loc.ltr("%d%%" % roundi(v * 100.0)))
		if bus == "SFX":
			slider.drag_ended.connect(func(_changed: bool): Sfx.play("tick"))

func _graphics_choices(box: VBoxContainer, label: String, target: String, values: Array, captions: Array, active: int, select: Callable) -> void:
	box.add_child(_label(tr(label), "Heading"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var group := ButtonGroup.new()
	for i in range(values.size()):
		var value: int = values[i]
		var b := _menu_target(_button(captions[i], "Filter", Vector2(0, 52)), "graphics_%s_%d" % [target, value])
		b.toggle_mode = true
		b.button_group = group
		b.set_pressed_no_signal(value == active)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			select.call(value)
			Sfx.play("tick"))
		row.add_child(b)

func close_graphics() -> bool:
	if not _graphics_open:
		return false
	report_dim.hide()
	# Release the portrait's 3D viewport as soon as the conversation closes.
	if is_instance_valid(_guide):
		_guide.get_parent().remove_child(_guide)
		_guide.queue_free()
		_guide = null
	Sfx.play("close")
	return true

func _detach_coach_card() -> void:
	if is_instance_valid(coach):
		coach.detach_card()

func start_tutorial(restart: bool = false) -> void:
	if main.phase == main.Phase.TITLE:
		return
	close_graphics()
	if restart or Game.tutorial["completed"]:
		Game.tutorial = GuideJourney.fresh()
		Game.tutorial["started_day"] = Game.day
	if int(Game.tutorial["step"]) == 0:
		Game.tutorial["started_day"] = Game.day
	Game.tutorial["active"] = true
	if not is_instance_valid(coach):
		coach = PlayGuide.new()
		root.add_child(coach)
		coach.setup(self)
	Game.save()
	_layout_prep_panel()
	_refresh_advisor_strip()

func pause_tutorial() -> void:
	Game.tutorial["active"] = false
	if is_instance_valid(coach):
		coach.dispose()
		coach = null
	if main.phase != main.Phase.DAY:
		Game.save()
	_layout_prep_panel()
	_refresh_advisor_strip()

func resume_tutorial() -> void:
	if Game.tutorial["active"]:
		# A live day is not restored by the game's save system. Recheck stock,
		# rather than leave a resumed lesson waiting for a non-existent buyer.
		if int(Game.tutorial["step"]) in range(7, 12) and Game.day <= int(Game.tutorial["started_day"]):
			Game.tutorial["step"] = 5
			Game.tutorial["done"] = false
		start_tutorial()

func guide_target(id: String, clipped: bool = true) -> Control:
	if id.is_empty(): return null
	for node in root.find_children("*", "Button", true, false):
		if not node.is_visible_in_tree() or node.is_queued_for_deletion() or node.get_meta("menu_target", "") != id:
			continue
		if panel_roll.is_ancestor_of(node) and not panel_roll.is_focused_control(node): continue
		if clipped and panel_scroll.is_ancestor_of(node) and not panel_scroll.get_global_rect().encloses(node.get_global_rect()): continue
		return node
	return null

func show_guide(restart: bool = false) -> void:
	if restart:
		guide_step = 0
	_graphics_open = true
	main.set_graphics_open(true)
	main.set_guide_open()
	_detach_coach_card()
	for child in report_body.get_children():
		report_body.remove_child(child)
		child.queue_free()
	_guide = GameGuide.new()
	report_body.add_child(_guide)
	_guide.setup(self, guide_step)
	_apply_safe_area()
	_show_report_overlay()

func _show_credits() -> void:
	show_dialog(tr("ui.credits_button"), [tr("ui.copyright"), tr("ui.credits_models"), tr("ui.credits"), tr("ui.credits_license")], tr("ui.close"))

## Simple modal with a title, a few lines and one button (reuses the report overlay).
## `on_ok` runs after the main button closes it; `alt` adds a second (ghost) button that
## just closes the dialog (or runs `on_alt`).
func show_dialog(title: String, lines: Array, button: String, on_ok: Callable = Callable(), alt: String = "", on_alt: Callable = Callable()) -> void:
	_detach_coach_card()
	for c in report_body.get_children():
		c.queue_free()
	report_body.add_child(_label(title, "Title"))
	for line in lines:
		var l := _label(String(line), "")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		report_body.add_child(l)
	report_body.add_child(_spacer(false))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	foot.add_child(_spacer())
	if alt != "":
		var cancel := _button(alt, "Ghost", Vector2(180, 64))
		cancel.pressed.connect(func():
			Sfx.play("close")
			report_dim.visible = false
			if on_alt.is_valid():
				on_alt.call())
		foot.add_child(cancel)
	var ok := _button(button, "Primary", Vector2(220, 64))
	_menu_target(ok, "dialog_ok")
	ok.pressed.connect(func():
		Sfx.play("confirm")
		report_dim.visible = false
		if on_ok.is_valid():
			on_ok.call())
	foot.add_child(ok)
	report_body.add_child(foot)
	_apply_safe_area()
	# a dialog is a short card, not the full-height report sheet
	report_panel.custom_minimum_size = Vector2(minf(720.0, report_panel.custom_minimum_size.x), 0.0)
	_show_report_overlay()

## What the stars are, what moved them, and what they open next. Planning phase only: it
## uses the report overlay, which the report itself owns after a day.
func show_reputation() -> void:
	if main == null or main.phase != main.Phase.PREP or report_dim.visible:
		return
	Sfx.play("open")
	_detach_coach_card()
	for c in report_body.get_children():
		c.queue_free()
	var level := Game.fame_level()
	var top := Data.FAME_LEVELS.size() - 1
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var title := _label(tr("rep.title"), "Heading")
	title.add_theme_font_size_override("font_size", 28)
	title.size_flags_horizontal = 0
	head.add_child(title)
	head.add_child(_spacer())
	var ok := _menu_target(_button(tr("rep.ok"), "Primary", Vector2(160, HEAD_BUTTON)), "dialog_ok")
	ok.pressed.connect(func():
		Sfx.play("confirm")
		report_dim.visible = false)
	head.add_child(ok)
	report_body.add_child(head)
	# The ladder: levels reached, the one you hold, and the ones ahead.
	var ladder := HBoxContainer.new()
	ladder.add_theme_constant_override("separation", 6)
	for i in range(Data.FAME_LEVELS.size()):
		var step := PanelContainer.new()
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var held := i == level
		var style := UiTheme.flat(UiTheme.PALM_DARK if i < level else (UiTheme.CARD if held else Color(UiTheme.CARD, 0.45)), 8,
			UiTheme.GOLD if held else Color("c9b18b"), 3 if held else 1)
		style.set_content_margin_all(6)
		step.add_theme_stylebox_override("panel", style)
		var name := _label(("√ " if i < level else "") + Game.fame_name(i), "", HORIZONTAL_ALIGNMENT_CENTER)
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.add_theme_font_size_override("font_size", 16)
		name.add_theme_constant_override("line_spacing", -7)
		name.add_theme_font_override("font", UiTheme.bold())
		name.add_theme_color_override("font_color", UiTheme.GOLD_LIGHT if i < level else (UiTheme.INK if held else UiTheme.MUTED))
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		step.add_child(name)
		ladder.add_child(step)
	report_body.add_child(ladder)
	var bar := _fame_bar(14.0, true)
	bar.value = Game.fame_progress()
	report_body.add_child(bar)
	report_body.add_child(_rep_line(tr(String(Data.FAME_LEVELS[level]["desc"]))))
	if level < top:
		report_body.add_child(_rep_line(tr("fame.ui.next") % [Game.fame_name(level + 1), tr(String(Data.FAME_LEVELS[level + 1]["desc"]))]))
	if not Game.history.is_empty():
		var r: Dictionary = Game.history.back()
		var happy := int(r.get("fame_happy", r.get("mood_great", 0)))
		var content := int(r.get("fame_content", r.get("mood_ok", 0)))
		var unhappy := int(r.get("fame_unhappy", int(r.get("mood_bad", 0)) + int(r.get("left_wait", 0)) + int(r.get("sold_out", 0))))
		report_body.add_child(_rep_line(tr("fame.ui.yesterday") % [happy, content, unhappy], "bad" if unhappy > happy else ("great" if happy >= content else "ok")))
	var here := Game.fame_name(Game.local_fame_level())
	var upgrade := Game.next_stage_def()
	if upgrade.has("requires_local_rep"):
		report_body.add_child(_rep_line(tr("rep.local_needs") % [here, tr(upgrade["name"]), Game.fame_name(Economy.fame_level_for(float(upgrade["requires_local_rep"])))]))
	else:
		report_body.add_child(_rep_line(tr("rep.local") % here))
	report_body.add_child(_rep_line(tr("rep.spend")))
	_apply_safe_area()
	report_panel.custom_minimum_size = Vector2(minf(960.0, report_panel.custom_minimum_size.x), 0.0)
	_show_report_overlay()

## The fame bar: gold on a dark (top bar) or paper (sheets) track. It fills from the
## leading edge, so it runs right-to-left in Arabic like the rest of the layout.
func _fame_bar(height: float, on_paper: bool = false) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(0, height)
	bar.add_theme_stylebox_override("background", UiTheme.flat(Color("d8c6a4") if on_paper else Color("5b5043"), int(height / 2.0)))
	bar.add_theme_stylebox_override("fill", UiTheme.flat(UiTheme.PALM if on_paper else UiTheme.GOLD_LIGHT, int(height / 2.0)))
	return bar

## A fame level reached outside a day's report (a goal's reward): say so at once.
func _on_fame_level_up(level: int, local: bool) -> void:
	if main == null or main.phase != main.Phase.PREP:
		return
	_toast((tr("fame.ui.local_up") if local else tr("fame.ui.levelup")) % Game.fame_name(level), "good")
	Sfx.stinger("tier_up")

## The face for a satisfaction score, on the thresholds the sale chips use.
func _mood_of(satisfaction: float) -> String:
	return "great" if satisfaction >= 0.7 else ("ok" if satisfaction >= 0.4 else "bad")

func _rep_line(text: String, mood: String = "") -> Control:
	var l := _label(text, "")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_constant_override("line_spacing", -6)
	if mood == "":
		return l
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var face := _icon(Icons.mood_icon(mood), 36)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(face)
	row.add_child(l)
	return row

# ================================================================= panels

func _toggle_panel(id: String) -> void:
	if current_panel == id:
		close_panel()
	else:
		open_panel(id)

func open_panel(id: String) -> void:
	var was := current_panel
	if current_panel != id:
		selected_dish = ""
		_prep_detail = ""
	_hide_build_return()
	Sfx.play("open")
	current_panel = id
	for k in tabs:
		tabs[k].button_pressed = (k == id)
	panel_title.text = tr(PANELS[id])
	if is_instance_valid(coach):
		coach.sync_now() # the guide folds to its strip before the panel takes its size
	_apply_safe_area()
	if tabs.has(id):
		_pulse(tabs[id])
	if _panel_tween:
		_panel_tween.kill()
	# From closed the panel rises from the tabs; between tabs it slides the way the tab lies.
	var from := Vector2(0.0, 34.0)
	var backdrop := panel_dim.self_modulate.a if panel_dim.visible else 0.0
	if panel_dim.visible and was != "" and was != id and tabs.has(was) and tabs.has(id):
		var order := tabs.keys()
		var dir := signf(order.find(id) - order.find(was)) * (-1.0 if root.is_layout_rtl() else 1.0)
		from = Vector2(64.0 * dir, 0.0)
	panel_dim.visible = true
	panel_dim.modulate.a = 1.0
	panel_dim.self_modulate.a = backdrop
	_shift(panel_slot, from)
	panel_slot.modulate.a = 0.0
	_panel_tween = create_tween().set_parallel(true)
	_panel_tween.tween_method(func(v: Vector2): _shift(panel_slot, v), from, Vector2.ZERO, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_panel_tween.tween_property(panel_slot, "modulate:a", 1.0, 0.2)
	_panel_tween.tween_property(panel_dim, "self_modulate:a", 1.0, 0.22)
	_rebuild_panel(true)
	panel_scroll.scroll_vertical = 0
	if main:
		main._publish_state()

func close_panel() -> void:
	if current_panel != "":
		Sfx.play("close")
	current_panel = ""
	for k in tabs:
		tabs[k].button_pressed = false
	if not panel_dim.visible:
		return
	if main:
		main._publish_state()
	if _panel_tween:
		_panel_tween.kill()
	_panel_tween = create_tween().set_parallel(true)
	_panel_tween.tween_method(func(v: Vector2): _shift(panel_slot, v), Vector2.ZERO, Vector2(0.0, 28.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_panel_tween.tween_property(panel_slot, "modulate:a", 0.0, 0.14)
	_panel_tween.tween_property(panel_dim, "self_modulate:a", 0.0, 0.18)
	_panel_tween.set_parallel(false)
	_panel_tween.tween_callback(func():
		panel_dim.visible = false
		panel_dim.self_modulate.a = 1.0
		_shift(panel_slot, Vector2.ZERO)
		panel_slot.modulate.a = 1.0
		_layout_prep_panel()
		_refresh_advisor_strip())

## `animate` staggers the cards in (used when the panel opens or the filter changes, not on
## every refresh after a purchase).
func _rebuild_panel(animate: bool = false) -> void:
	_panel_revision += 1
	var revision := _panel_revision
	var scroll := 0 if animate else panel_scroll.scroll_vertical
	for c in panel_body.get_children():
		panel_body.remove_child(c)
		c.queue_free()
	panel_grid = null
	stock_button.visible = current_panel == "supplies"
	stock_outlook_button.visible = stock_button.visible and _prep_detail.is_empty()
	panel_chips.visible = current_panel in ["menu", "build"] or not _prep_detail.is_empty()
	panel_title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if panel_chips.visible else Control.SIZE_EXPAND_FILL
	var was_roll := panel_roll.visible
	# A notch plus the guide strip leaves a short panel: cards trade art and a line of text
	# for staying at full size.
	_tight = panel.custom_minimum_size.y < 312.0
	panel_roll.tight = _tight
	panel_roll.visible = current_panel in ["place", "menu", "supplies", "build", "promote"] and selected_dish.is_empty() and _prep_detail.is_empty()
	panel_scroll.visible = not panel_roll.visible
	for c in panel_chips.get_children():
		panel_chips.remove_child(c)
		c.queue_free()
	match current_panel:
		"supplies": _fill_supplies()
		"menu": _fill_menu()
		"place": _fill_place()
		"build": _fill_build()
		"promote": _fill_promote()
		"goals": _fill_goals()
	# The card roll is the landing view of five tabs: it gets its own short entrance.
	if animate and panel_roll.visible:
		panel_roll.play_entrance()
	if _sheet_tween:
		_sheet_tween.kill()
	_shift(panel_scroll, Vector2.ZERO)
	panel_scroll.modulate.a = 1.0
	if animate and panel_scroll.visible:
		# A sheet rises out of the card that opened it (or the tab that was tapped).
		var rise := Vector2(0.0, 44.0 if was_roll else 22.0)
		_shift(panel_scroll, rise)
		panel_scroll.modulate.a = 0.0
		_sheet_tween = create_tween().set_parallel(true)
		_sheet_tween.tween_method(func(v: Vector2): _shift(panel_scroll, v), rise, Vector2.ZERO, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_sheet_tween.tween_property(panel_scroll, "modulate:a", 1.0, 0.18)
	elif scroll > 0:
		# Keep the reader's place through a refresh: no jump to the top for a frame.
		var bar := panel_scroll.get_v_scroll_bar()
		bar.max_value = maxf(bar.max_value, panel_body.get_combined_minimum_size().y)
		panel_scroll.scroll_vertical = scroll
	await get_tree().process_frame
	if revision != _panel_revision:
		return
	panel_scroll.scroll_vertical = scroll
	if animate:
		_stagger_cards()
	else:
		_echo_tap()
	if DevTools.has("dbg-layout"):
		print("TOPBAR min=", top_bar.get_combined_minimum_size().x, " root=", root.size.x)
		for c in top_bar.get_child(0).get_children():
			print("  bar child ", c.get_class(), " vis=", (c as Control).visible, " min=", (c as Control).get_combined_minimum_size().x)
		print("LAYOUT panel=", panel.size, " stage=", panel_stage.size, " scroll=", panel_scroll.size, " scrollmin=", panel_scroll.get_combined_minimum_size(), " body=", panel_body.size, " bodymin=", panel_body.get_combined_minimum_size())
		for c in panel_body.get_children():
			print("  child ", c.get_class(), " min=", (c as Control).get_combined_minimum_size())

## Slide a full-rect child by moving all four offsets together. Setting `position` instead
## would freeze whatever size the control had at that moment into its offsets.
func _shift(c: Control, by: Vector2) -> void:
	c.offset_left = by.x
	c.offset_right = by.x
	c.offset_top = by.y
	c.offset_bottom = by.y

## After a price, recipe or purchase tap rebuilt the sheet, the control that was tapped
## answers with a pulse, so the change reads as a response rather than a redraw.
func _echo_tap() -> void:
	if _last_tap == "" or not panel_dim.visible:
		return
	for node in panel_body.find_children("*", "Button", true, false):
		if String(node.get_meta("menu_target", "")) == _last_tap:
			_pulse(node)
			break
	_last_tap = ""

func _needed_ingredients() -> Array:
	var out := []
	for id in Data.MENU_ITEMS:
		if not Game.menu[id]["unlocked"]:
			continue
		for ing in Data.MENU_ITEMS[id]["ingredients"]:
			if not out.has(ing) and Game.ingredient_available(ing):
				out.append(ing)
	var ordered := []
	for ing in Data.INGREDIENTS:
		if out.has(ing):
			ordered.append(ing)
	return ordered

func _fill_supplies() -> void:
	var plan := Game.daily_stock_plan()
	var cost := float(plan["cost"])
	var partial := bool(plan.get("partial", false))
	if cost > 0.0:
		stock_button.text = tr("ui.stock_partial" if partial else "ui.stock_today") % Loc.money(cost)
	else:
		stock_button.text = tr("ui.stock_short") if partial else tr("ui.stock_ready")
	stock_button.disabled = cost <= 0.0 or cost > Game.stock_budget()
	stock_button.tooltip_text = tr("ui.stock_hint_partial" if partial else "ui.stock_hint")
	if not _prep_detail.is_empty():
		_prep_back()
		_supply_outlook()
		return
	_configure_prep_roll(_needed_ingredients(), _supply_roll_card)

func _supply_outlook() -> void:
	var hint := tr("ui.s_hint") % int(Game.spoil_rate("chicken") * 100)
	if Game.station_level("coldbox") < 3:
		hint += tr("ui.s_hint_fridge") % int(float(Data.STATIONS["coldbox"]["spoil_meat"][1]) * 100)
	else:
		hint += "."
	if not Game.history.is_empty():
		var last: Dictionary = Game.history.back()
		hint += tr("ui.s_yesterday") % int(last["served"])
	_hint(hint)
	var can := []
	for id in Data.MENU_ITEMS:
		if Game.is_on_sale(id):
			can.append("%d %s" % [Game.portions_possible(id), tr(Data.MENU_ITEMS[id]["name"])])
	var expect := Game.expected_portions()
	var summary := _label(tr("ui.s_can_make") % (_join(can) if not can.is_empty() else tr("ui.r_nothing")), "Small")
	summary.add_theme_font_override("font", UiTheme.bold())
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_body.add_child(summary)
	_hint(tr("ui.s_expect") % [Loc.ltr("%d-%d" % [int(expect * 0.8), int(expect * 1.2)]), tr(Data.WEATHER[Game.forecast]["name"])])

func _supply_roll_card(index: int) -> PanelContainer:
	var id := _roll_ids[index]
	var def: Dictionary = Data.INGREDIENTS[id]
	var stock := "%d %s" % [int(Game.inventory.get(id, 0)), tr(def["unit"])]
	var card := _model_roll_card("ingredient", def["model"], tr(def["name"]), stock, ["ing", id])
	# which dishes on the menu it goes into
	var used: Array[String] = []
	for item_id in Data.MENU_ITEMS:
		if Game.menu[item_id]["unlocked"] and Economy.portion_ingredients(item_id, Game.menu[item_id]).has(id):
			used.append(tr(Data.MENU_ITEMS[item_id]["name"]))
	if not used.is_empty():
		_roll_note(card, tr("ui.s_for") % ", ".join(used))
	var body := card.get_child(0)
	var spoil := Game.spoil_rate(id)
	if spoil > 0.0:
		var note := _label(tr("ui.s_spoils" if spoil >= 0.3 else "ui.s_loses") % int(spoil * 100.0), "Muted")
		note.add_theme_font_size_override("font_size", 16)
		body.add_child(note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	body.add_child(row)
	var packs: Array = def["packs"]
	for i in range(packs.size()):
		var cost := float(packs[i][1])
		var text := ("%s · %s" if _tight else "%s\n%s") % [Loc.ltr("+%d" % int(packs[i][0])), Loc.money(cost)]
		var buy := _buy_button(text, cost, func() -> bool:
			return index == panel_roll.selected_index() and Game.buy_pack(id, i), 0, "Primary")
		buy.add_theme_font_size_override("font_size", 16)
		buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _tight:
			buy.custom_minimum_size.y = 58.0
		row.add_child(_menu_target(buy, "pack_%s_%d" % [id, i]))
	return card

func _configure_prep_roll(ids: Array, factory: Callable) -> void:
	_roll_ids.assign(ids)
	panel_roll.configure(_roll_ids.size(), _roll_ids.find(_browse_prep.get(current_panel, "")), factory)

func _open_prep_detail(id: String) -> void:
	_prep_detail = id
	panel_scroll.scroll_vertical = 0
	_rebuild_panel(true)

func _prep_back() -> void:
	var back := _menu_target(_button(tr("ui.all_cards"), "Ghost", Vector2(0, HEAD_BUTTON)), "back_cards")
	back.pressed.connect(_open_prep_detail.bind(""))
	panel_chips.add_child(back)

func _quality_text(q: float) -> String:
	if q >= 1.1:
		return tr("ui.q_legendary")
	if q >= 0.95:
		return tr("ui.q_excellent")
	if q >= 0.82:
		return tr("ui.q_good")
	if q >= 0.7:
		return tr("ui.q_okay")
	if q >= 0.55:
		return tr("ui.q_poor")
	return tr("ui.q_awful")

func _select_dish(id: String) -> void:
	selected_dish = id
	panel_scroll.scroll_vertical = 0
	_rebuild_panel(true)
	if main:
		main._publish_state()

func _fill_menu() -> void:
	if selected_dish != "" and Data.MENU_ITEMS.has(selected_dish):
		var back := _button(tr("ui.m_back"), "Ghost", Vector2(0, HEAD_BUTTON))
		_menu_target(back, "back_dishes")
		back.pressed.connect(func(): _select_dish(""))
		panel_chips.add_child(back)
		_menu_detail(selected_dish)
		return
	var groups := {}
	for id in Data.MENU_ITEMS:
		if not Game.item_available(id):
			continue
		var kind: String = Data.MENU_ITEMS[id]["kind"]
		if not groups.has(kind):
			groups[kind] = []
		groups[kind].append(id)
	if not groups.has(menu_group):
		menu_group = "food"
	for group in Data.MENU_GROUPS:
		var gid: String = group[0]
		if not groups.has(gid):
			continue
		var b := _button(tr(group[1]), "Filter", Vector2(0, HEAD_BUTTON))
		_menu_target(b, "category_" + gid)
		b.toggle_mode = true
		b.button_pressed = gid == menu_group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			Sfx.play("switch")
			if menu_group != gid:
				_browse_dish = ""
			menu_group = gid
			_select_dish(""))
		panel_chips.add_child(b)
	_roll_ids.assign(groups.get(menu_group, []))
	panel_roll.configure(_roll_ids.size(), _roll_ids.find(_browse_dish), _dish_roll_card)

## Give most of the card to the art, with a short caption below.
func _roll_card(art_id: String, title: String, value: String, art_height: float = 94.0) -> PanelContainer:
	var card := _card()
	var frame := UiTheme.flat(UiTheme.CARD, 13, Color("a58258"), 2, 3)
	frame.set_content_margin_all(8.0)
	card.add_theme_stylebox_override("panel", frame)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	card.add_child(body)
	var art := MenuArt.new(art_id)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.custom_minimum_size.y = minf(art_height, 44.0 if _tight else 62.0)
	body.add_child(art)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	body.add_child(line)
	var name := _label(title, "Heading")
	name.add_theme_font_size_override("font_size", 24)
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(name)
	if value != "":
		var tag := _label(value, "Money", HORIZONTAL_ALIGNMENT_RIGHT)
		tag.size_flags_horizontal = Control.SIZE_SHRINK_END
		tag.add_theme_font_size_override("font_size", 19)
		line.add_child(tag)
	return card

func _dish_roll_card(index: int) -> PanelContainer:
	var id := _roll_ids[index]
	var def: Dictionary = Data.MENU_ITEMS[id]
	var m: Dictionary = Game.menu[id]
	var unlocked: bool = m["unlocked"]
	# Price is green only when the dish is sold; a locked dish shows its unlock cost quietly.
	var value := Loc.money(float(m["price"])) if unlocked else ""
	var card := _roll_card("dish:" + String(def["kind"]) + ("" if unlocked else ":locked"), tr(def["name"]), value)
	_roll_art_icon(card, Icons.dish_icon(id))
	var body: VBoxContainer = card.get_child(0)
	var status: Label
	if not unlocked:
		status = _label("\u25c6  " + tr("ui.m_add") % Loc.money(float(def["unlock_cost"])), "Muted")
	elif m["enabled"]:
		status = _label("\u221a  " + tr("ui.m_serving"), "Small")
		status.add_theme_color_override("font_color", UiTheme.GOOD)
	else:
		status = _label("\u00d7  " + tr("ui.m_resting"), "Muted")
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(status)
	var caption := tr("ui.m_edit_dish") if unlocked else tr("ui.m_view_dish")
	_roll_open(card, index, "select_" + id, caption, _select_dish.bind(id))
	return card

## `art` = [kind, id] of the card's painted picture (Icons.painted); the model is the fallback.
func _model_roll_card(kind: String, model: String, title: String, value: String, art: Array = []) -> PanelContainer:
	var card := _roll_card(kind, title, value, 62.0 if kind == "ingredient" else 94.0)
	_roll_art_icon(card, Icons.card_icon(String(art[0]), String(art[1]), model, 160) if art.size() == 2 else Icons.model_icon(model, 160))
	return card

## One quiet line under a roll card's name saying what the thing is for. Left out when the
## panel is short (notch plus guide): the picture and the name need the height more.
func _roll_note(card: PanelContainer, text: String) -> void:
	if _tight or text == "":
		return
	var note := _label(text, "Muted")
	note.add_theme_font_size_override("font_size", 16)
	note.autowrap_mode = TextServer.AUTOWRAP_OFF
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	(card.get_child(0) as VBoxContainer).add_child(note)

## The first sentence of a longer description (a card has one line).
func _first_sentence(text: String) -> String:
	for stop in [": ", ". ", "؛ ", "، "]:
		var at := text.find(stop)
		if at > 12:
			return text.substr(0, at)
	return text

func _roll_art_icon(card: PanelContainer, texture: Texture2D) -> void:
	_fill_art(card.get_child(0).get_child(0), texture)

func _fill_art(art: Control, texture: Texture2D) -> void:
	var icon := _icon(texture, 0)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(icon)

func _detail_art(texture: Texture2D, kind: String, size: float) -> Control:
	var art := MenuArt.new(kind)
	art.custom_minimum_size = Vector2(size, size)
	art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_fill_art(art, texture)
	return art

func _roll_open(card: PanelContainer, index: int, target: String, caption: String, select: Callable) -> void:
	var action := _menu_target(Button.new(), target)
	action.flat = true
	action.focus_mode = Control.FOCUS_NONE
	action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action.tooltip_text = caption
	action.pressed.connect(func():
		panel_roll.choose(index, func():
			Sfx.play("open")
			select.call()))
	card.add_child(action)

func _menu_sheet() -> VBoxContainer:
	var card := _card()
	panel_body.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	return v

## One dish at a time. Buying, selling, price and recipe have separate readable rows.
func _menu_detail(id: String) -> void:
	var def: Dictionary = Data.MENU_ITEMS[id]
	var m: Dictionary = Game.menu[id]
	var intro := _menu_sheet()
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation", 18)
	intro.add_child(hero)
	hero.add_child(_detail_art(Icons.dish_icon(id), "dish:" + String(def["kind"]), 104))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.add_child(info)
	info.add_child(_label(tr(def["name"]), "Heading"))
	if not m["unlocked"]:
		info.add_child(_label(tr(def["desc"]), "Muted"))
		var worth := _label(tr("ui.m_locked_info") % [Loc.money(float(def["base_price"])), Loc.money(Game.unit_cost(id))], "Small")
		worth.add_theme_color_override("font_color", UiTheme.GOOD)
		info.add_child(worth)
		if not Game.item_available(id):
			intro.add_child(_locked_button(tr("ui.locked_by") % tr(Data.STATIONS[Game.required_station(def)]["name"])))
		else:
			intro.add_child(_menu_target(_buy_button(tr("ui.m_add") % Loc.money(float(def["unlock_cost"])), float(def["unlock_cost"]), Game.unlock_item.bind(id)), "unlock"))
		return
	info.add_child(_label(tr("ui.m_quality") % _quality_text(Game.quality(id)), "Small"))
	var toggle := _toggle_button(m["enabled"], tr("ui.m_on"), tr("ui.m_off"), func(on: bool): Game.set_enabled(id, on))
	toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero.add_child(_menu_target(toggle, "on_sale"))
	var pricing := _menu_sheet()
	var price_row := HBoxContainer.new()
	price_row.add_theme_constant_override("separation", 12)
	pricing.add_child(price_row)
	var r := Game.price_range(id)
	var price := float(m["price"])
	var price_buttons := _stepper(price_row, tr("ui.m_price"), Loc.money(price), 130, "Big",
		func(d: int): Game.set_price(id, float(Game.menu[id]["price"]) + d), Vector2(64, 60), price > float(r[0]), price < float(r[1]))
	_menu_target(price_buttons[0], "price_down")
	_menu_target(price_buttons[1], "price_up")
	pricing.add_child(_label(tr("ui.m_range_cost") % [Loc.ltr("%d–%d" % [int(r[0]), int(r[1])]), Loc.money(Game.unit_cost(id))], "Muted"))
	# what each portion leaves after its ingredients, and what a seated guest pays
	var keep := price - Game.unit_cost(id)
	var money_line := tr("ui.m_keeps") % _signed_money(keep)
	var at_table := Game.table_price(id)
	if at_table > price:
		money_line += "   ·   " + tr("ui.m_table_price") % Loc.money(at_table)
	var keeps := _label(money_line, "Small")
	keeps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keeps.add_theme_color_override("font_color", UiTheme.GOOD if keep > 0.0 else UiTheme.BAD)
	pricing.add_child(keeps)
	if def["recipe"]:
		var recipe := _menu_sheet()
		recipe.add_child(_label(tr("ui.m_house_recipe"), "Heading"))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 24)
		flow.add_theme_constant_override("v_separation", 10)
		recipe.add_child(flow)
		for key in Data.RECIPE_SLIDERS:
			var group := VBoxContainer.new()
			group.custom_minimum_size.x = 240
			flow.add_child(group)
			var s: Dictionary = Data.RECIPE_SLIDERS[key]
			group.add_child(_label(tr(s["name"]), "Muted"))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			group.add_child(row)
			var cur := int(m["recipe"][key])
			var recipe_buttons := _stepper(row, "", str(cur), 50, "Big",
				func(d: int): Game.set_recipe(id, key, int(Game.menu[id]["recipe"][key]) + d), Vector2(60, 56),
				cur > int(s["min"]), cur < int(s["max"]))
			_menu_target(recipe_buttons[0], "recipe_" + key + "_down")
			_menu_target(recipe_buttons[1], "recipe_" + key + "_up")
	var enh: Array = def["enhance"]
	var level := int(m["level"])
	if level < enh.size():
		var upgrade := _menu_sheet()
		upgrade.add_child(_label(tr("ui.m_make_special"), "Heading"))
		var nxt: Dictionary = enh[level]
		upgrade.add_child(_label(tr("ui.m_special_effect") % roundi(float(nxt.get("quality", 0.0)) * 100.0), "Muted"))
		upgrade.add_child(_menu_target(_buy_button("%s  ·  %s" % [tr(nxt["name"]), Loc.money(float(nxt["cost"]))], float(nxt["cost"]), Game.enhance_item.bind(id)), "enhance"))
	else:
		intro.add_child(_label(tr("ui.m_full"), "Money"))


func _fill_place() -> void:
	_roll_ids.clear()
	# Open places first, then the locked ones with what each needs: hiding them left
	# players guessing what the stars were for.
	var locked: Array[String] = []
	for id in Game.stage_locations():
		if id == Game.location or (Game.location_unlocked(id) and Game.location_stage_ok(id)):
			_roll_ids.append(id)
		else:
			locked.append(id)
	_roll_ids.append_array(locked)
	var preferred := _browse_place if _browse_place in _roll_ids else Game.location
	panel_roll.configure(_roll_ids.size(), _roll_ids.find(preferred), _place_roll_card)

func _place_roll_card(index: int) -> PanelContainer:
	var id := _roll_ids[index]
	var def: Dictionary = Data.LOCATIONS[id]
	var rent := float(def["rent"])
	var card := _roll_card(id, tr(def["name"]), (tr("ui.p_rent") % Loc.money(rent)) if rent > 0 else tr("ui.p_free"))
	var body := card.get_child(0)
	var action: Button
	if Game.location == id:
		action = _locked_button(tr("ui.p_here"))
	elif not (Game.location_unlocked(id) and Game.location_stage_ok(id)):
		var needs: Array[String] = []
		if not Game.location_unlocked(id):
			needs.append(tr("ui.p_needs") % Game.fame_name(Economy.fame_level_for(float(def.get("unlock_pop", 0.0)))))
		if not Game.location_stage_ok(id):
			needs.append(tr("ui.p_needs_stage") % tr(Data.stage_def(int(def.get("min_stage", 0)))["name"]))
		action = _locked_button(" · ".join(needs))
		card.modulate = Color(1, 1, 1, 0.82)
	else:
		action = _button(tr("ui.p_move"), "Primary", Vector2(0, 49))
		action.pressed.connect(func():
			panel_roll.choose(index, func():
				fade_through(func():
					if Game.set_location(id):
						Sfx.play("confirm")
						main.world.set_location(id)
						main.world.set_time(Data.location_hours(id)[0], Game.forecast))))
	action.tooltip_text = tr(def["desc"])
	body.add_child(_menu_target(action, "move_" + id))
	return card

func _station_name(id: String) -> String:
	if Data.STATIONS.has(id):
		return tr(Data.STATIONS[id]["name"])
	return tr("station.seating") if id == "seating" else id

func _fill_build() -> void:
	if not _prep_detail.is_empty():
		_prep_back()
		if _prep_detail in ["stage", "next_stage"]:
			_build_stage_detail()
		else:
			_station_card(_prep_detail, Economy.throughput_estimate(Game.sim_context()))
		return
	var available := {}
	for id in Data.STATIONS:
		var def: Dictionary = Data.STATIONS[id]
		if def.get("virtual", false) or def.get("later", false) or not Game.station_available(id):
			continue
		var group: String = def["group"]
		if not available.has(group):
			available[group] = []
		available[group].append(id)
	var front: Array = ["stage"]
	if Game.stage_lock_reason().is_empty():
		front.append("next_stage")
	front.append_array(available.get("front", []))
	available["front"] = front
	for group in Data.STATION_GROUPS:
		var id: String = group[0]
		if not available.has(id):
			continue
		var tab := _menu_target(_button(tr(group[1]), "Filter", Vector2(0, HEAD_BUTTON)), "build_group_" + id)
		tab.toggle_mode = true
		tab.button_pressed = id == _build_group
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func():
			Sfx.play("switch")
			_build_group = id
			_rebuild_panel())
		panel_chips.add_child(tab)
	_configure_prep_roll(available.get(_build_group, front), _build_roll_card)

func _build_roll_card(index: int) -> PanelContainer:
	var id := _roll_ids[index]
	var def := {}
	var value := ""
	match id:
		"stage":
			def = Game.stage_def()
			value = tr("ui.b_fixed" if Game.is_fixed() else "ui.b_mobile")
		"next_stage":
			def = Game.next_stage_def()
			value = Loc.money(float(def["cost"]))
		_:
			def = Data.STATIONS[id]
			value = tr("ui.b_level") % [Game.station_level(id), Game.station_cap(id)]
	var title := tr(def["name"])
	var card := _model_roll_card("equipment", def["icon"], title, value, ["stage", String(def["id"])] if id in ["stage", "next_stage"] else ["station", id])
	_roll_note(card, _first_sentence(tr(def["desc"])))
	_roll_open(card, index, "inspect_" + id, title, _open_prep_detail.bind(id))
	return card

func _build_stage_detail() -> void:
	var sd := Game.stage_def()
	var nxt := Game.next_stage_def()
	var ctx := Game.sim_context()
	var est := Economy.throughput_estimate(ctx)
	var v := _item_card(Icons.card_icon("stage", String(sd["id"]), sd["icon"]), tr(sd["name"]), tr(sd["desc"]), 76, "equipment")
	panel_grid.columns = 1
	panel_grid = null
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 6)
	v.add_child(chips)
	chips.add_child(_chip(tr("ui.b_fixed") if Game.is_fixed() else tr("ui.b_mobile"), null, true))
	chips.add_child(_chip(tr("ui.b_appeal") % float(sd["appeal"]), null, true))
	chips.add_child(_chip(tr("ui.p_prices") % Data.price_cap_mult(Game.loc(), sd), null, true))
	chips.add_child(_chip(tr("ui.b_line") % Game.queue_capacity(), null, true))
	if float(sd["dine_in"]) > 0.0:
		# the share that really sits today (it grows with the chairs), not the stage's best
		var seats_now := Game.terrace_seats() if Data.stage_def(Game.stage_tier())["id"] == sd["id"] else 0
		chips.add_child(_chip(tr("ui.b_dine_of") % [int(round(Economy.dine_in_share(sd, seats_now) * 100.0)), int(round(float(sd["dine_in"]) * 100.0))], null, true))
	if not nxt.is_empty():
		var nl := _label(tr("ui.b_next") % [tr(nxt["name"]), tr(nxt["desc"])], "Small")
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(nl)
		var why := Game.stage_lock_reason()
		if why != "":
			_card_action(v, _locked_button(why, 260))
		else:
			var buy := _buy_button(tr("ui.b_build") % [tr(nxt["name"]), Loc.money(float(nxt["cost"]))], float(nxt["cost"]), Game.buy_stage, 260, "Primary", "stage")
			_card_action(v, _menu_target(buy, "buy_stage"))
	# where today's customers would get stuck
	var bn: String = est["bottleneck"]
	if bn == "arrivals":
		_hint(tr("ui.b_bn_arrivals"))
	elif bn != "":
		_hint(tr("ui.b_bn") % _station_name(bn))
	else:
		_hint(tr("ui.b_bn_none") % int(round(float(est["portions"]))))

func _station_card(id: String, est: Dictionary) -> void:
	var def: Dictionary = Data.STATIONS[id]
	var lvl := Game.station_level(id)
	var cap := Game.station_cap(id)
	var v := _item_card(Icons.card_icon("station", id, def["icon"]), tr(def["name"]), tr(def["desc"]), 76, "equipment")
	panel_grid.columns = 1
	v.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var lv := _label(tr("ui.b_level") % [lvl, cap], "Small")
	lv.add_theme_font_override("font", UiTheme.bold())
	row.add_child(lv)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 3)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var segs := mini(cap, 10)
	for i in range(segs):
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(14, 8)
		var filled := float(lvl) / float(cap) * segs > i + 0.01
		seg.color = UiTheme.GOLD if filled else Color(UiTheme.GOLD, 0.2)
		bar.add_child(seg)
	var eff := _label(tr(def["effect"]), "Small")
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(eff)
	var why := Game.station_lock_reason(id)
	if why != "":
		_card_action(v, _menu_target(_locked_button(why, 230), "buy_station"))
		return
	# what one more level would do to today's numbers
	var next := Economy.throughput_estimate(Game.what_if({"stations": {id: lvl + 1}}))
	var gain := float(next["portions"]) - float(est["portions"])
	var pgain := float(next["profit"]) - float(est["profit"])
	if gain >= 1.0 or pgain >= 5.0:
		var more := int(round(gain))
		var line := ""
		if pgain < 0.0:
			# more plates but less money: a new worker's wage outweighs them
			line = (tr("ui.b_gain_loss_1") % Loc.money(-pgain)) if more == 1 else (tr("ui.b_gain_loss") % [maxi(more, 0), Loc.money(-pgain)])
		else:
			line = (tr("ui.b_gain_1") % _signed_money(pgain)) if more == 1 else (tr("ui.b_gain") % [more, _signed_money(pgain)])
		var g := _label(line, "Small")
		g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		g.add_theme_color_override("font_color", UiTheme.GOOD if pgain >= 0.0 else UiTheme.BAD)
		v.add_child(g)
	var cost := Game.station_cost(id)
	var text := (tr("ui.b_unlock") % Loc.money(cost)) if lvl == 0 and int(def.get("owned_from", 0)) > 0 else (tr("ui.b_buy_level") % [lvl + 1, Loc.money(cost)])
	# Crossing a visual tier (levels 1/4/7/10) changes the stand: close the panel and show it.
	var reveal := "tier" if Data.station_tier(lvl + 1) > Data.station_tier(lvl) else ""
	_card_action(v, _menu_target(_buy_button(text, cost, Game.buy_station_level.bind(id), 230, "Primary", reveal), "buy_station"))

func _fill_goals() -> void:
	var g := Game.current_goal()
	if g.is_empty():
		_hint(tr("ui.g_all_done"))
	else:
		panel_grid = null
		var v := _item_card(null, tr("goal." + String(g["id"])), tr("goal." + String(g["id"]) + ".desc"))
		panel_grid.columns = 1
		panel_grid = null
		var prog := Game.goal_progress()
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.value = prog
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 12)
		v.add_child(bar)
		var reward: Dictionary = g["reward"]
		var rw := tr("ui.g_reward") % Loc.money(float(reward.get("money", 0.0)))
		if reward.has("popularity"):
			rw += "  " + tr("fame.ui.reward")
		v.add_child(_label(rw, "Small"))
		if Game.goal_ready():
			var b := _menu_target(_button(tr("ui.g_claim"), "Primary", Vector2(230, 52)), "claim_goal")
			# The goal_claimed signal plays the stinger and opens the mentor's line.
			b.pressed.connect(func(): Game.claim_goal())
			_card_action(v, b)
		else:
			_card_action(v, _locked_button(tr("ui.g_progress") % int(round(prog * 100.0)), 230))
	if not Game.goals_claimed.is_empty():
		_section(tr("ui.g_done"))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 6)
		panel_body.add_child(flow)
		for id in Game.goals_claimed:
			flow.add_child(_chip("\u221a " + tr("goal." + String(id)), null, true))
	_section(tr("story.title"))
	if Game.story.is_empty():
		_hint(tr("story.empty"))
	else:
		var pages := HFlowContainer.new()
		pages.add_theme_constant_override("h_separation", 8)
		pages.add_theme_constant_override("v_separation", 6)
		panel_body.add_child(pages)
		for id in Game.story:
			var page := _button(tr("story.%s.title" % String(id)), "Ghost", Vector2(0, 54))
			page.pressed.connect(show_story.bind(String(id)))
			pages.add_child(page)
	_section(tr("ui.x_title"))
	var card := _card()
	panel_body.add_child(card)
	var grid := _grid()
	card.add_child(grid)
	var st: Dictionary = Game.stats
	_row(grid, tr("ui.x_served"), str(Game.total_served))
	_row(grid, tr("ui.x_best_served"), str(int(st["best_day_served"])))
	_row(grid, tr("ui.x_best_profit"), Loc.money(float(st["best_day_profit"])))
	_row(grid, tr("ui.x_total_profit"), Loc.money(float(st["total_profit"])))
	_row(grid, tr("ui.x_days"), str(int(st["days_played"])))
	_row(grid, tr("ui.x_levels"), str(Game.levels_owned()))
	_row(grid, tr("ui.x_stages"), str(int(st["stages_built"])))
	_row(grid, tr("ui.x_places"), str(st["locations_visited"].size()))

func _on_goal_claimed(g: Dictionary) -> void:
	Sfx.stinger("goal_claimed")
	show_dialog(tr(Data.MENTOR), [tr(String(g.get("say", "")))], tr("ui.g_ok"))

# ================================================================= online save

## "Sign in to save online" / "Saved online: Name" on the title and in Settings.
func _refresh_cloud() -> void:
	var cloud: Node = main.cloud if main else null
	for b in [_cloud_title, _cloud_settings]:
		if not is_instance_valid(b):
			continue
		b.visible = cloud != null and cloud.available
		if not b.visible:
			continue
		b.disabled = cloud.status == "signing_in"
		b.text = (tr("cloud.signed_in") % cloud.player) if cloud.signed_in() else tr("cloud.sign_in")

func _cloud_pressed() -> void:
	var cloud: Node = main.cloud
	Sfx.play("switch")
	if not cloud.signed_in():
		cloud.sign_in()
		return
	# signing out is a choice, never a stray tap
	close_graphics()
	show_dialog(tr("cloud.title"), [tr("cloud.signed_in") % cloud.player, tr("cloud.out_note")], tr("cloud.stay"),
		Callable(), tr("cloud.sign_out"), func(): cloud.sign_out())

func _on_cloud_adopted() -> void:
	_toast(tr("cloud.loaded"), "good")
	if main.phase == main.Phase.TITLE:
		show_title()

## Two different saves: one online, one on this device. The player picks; nothing is merged.
func _on_cloud_conflict(choice: Dictionary) -> void:
	var cloud: Node = main.cloud
	var theirs: Dictionary = choice["cloud"]
	var ours: Dictionary = choice["local"]
	if main.phase == main.Phase.DAY:
		# never over a running day: asked at the next planning screen, nothing is sent until then
		_cloud_choice = choice
		return
	_cloud_choice = {}
	close_graphics()
	show_dialog(tr("cloud.choose"), [
			tr("cloud.choose.cloud") % [int(theirs["day"]), Loc.money(roundf(float(theirs["money"])))],
			tr("cloud.choose.local") % [int(ours["day"]), Loc.money(roundf(float(ours["money"])))],
			tr("cloud.choose.note")],
		tr("cloud.use_cloud"), func():
			if cloud.use_cloud() and main.phase != main.Phase.TITLE:
				main.continue_game(),
		tr("cloud.use_local"), func(): cloud.push_local())

## What a new morning brings before planning starts: the closed stand, else the next page of
## Maryam's story, else her warning about a till below zero. Direct-jump dev runs (`--phase`)
## skip the story page unless `--story` asks for it, so screenshots and tests open on the menus.
func morning_events() -> void:
	if Game.over != "":
		show_game_over()
		return
	if not _cloud_choice.is_empty():
		_on_cloud_conflict(_cloud_choice)
		return
	var page := Game.story_due()
	if page != "" and (not DevTools.has("phase") or DevTools.has("story")):
		show_story(page, func(): Game.tell_story(page))
	elif page != "":
		Game.tell_story(page)
	if Game.money < 0.0:
		_toast(Advisor.debt_text(), "warn")

## One page of Maryam's notebook, in her own words, with her beside it. `then` runs when the
## page is turned (the morning's new page is recorded then; a reread passes nothing).
func show_story(id: String, then: Callable = Callable()) -> void:
	_detach_coach_card()
	for c in report_body.get_children():
		c.queue_free()
	var number := 1
	for i in range(Data.STORY.size()):
		if String(Data.STORY[i]["id"]) == id:
			number = i + 1
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	report_body.add_child(row)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiTheme.flat(UiTheme.PALM_DARK, 16, UiTheme.GOLD_LIGHT, 2))
	frame.custom_minimum_size = Vector2(150, 196)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(frame)
	var portrait: TextureRect = preload("res://scripts/ui/character_portrait.gd").new()
	portrait.max_edge = 384
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(portrait)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 4)
	row.add_child(words)
	var kicker := _label("%s  ·  %s" % [tr("story.title"), tr("story.page") % [number, Data.STORY.size()]], "Small")
	kicker.add_theme_color_override("font_color", UiTheme.GOLD_DARK)
	words.add_child(kicker)
	var title := _label(tr("story.%s.title" % id), "Heading")
	title.add_theme_font_size_override("font_size", 30)
	words.add_child(title)
	var text := _label(tr("story.%s.text" % id), "")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override("line_spacing", -4)
	words.add_child(text)
	var foot := HBoxContainer.new()
	foot.add_child(_spacer())
	var ok := _menu_target(_button(tr("story.ok"), "Primary", Vector2(220, 60)), "dialog_ok")
	ok.pressed.connect(func():
		Sfx.play("confirm")
		# the portrait's viewport goes with the page, not at the next dialog
		frame.queue_free()
		report_dim.visible = false
		if then.is_valid():
			then.call())
	foot.add_child(ok)
	report_body.add_child(foot)
	_apply_safe_area()
	report_panel.custom_minimum_size = Vector2(minf(860.0, report_panel.custom_minimum_size.x), 0.0)
	Sfx.play("open")
	_show_report_overlay()

## The stand has closed for good (Game.over): what happened, what was built, and one way on.
func show_game_over() -> void:
	var st: Dictionary = Game.stats
	var lines := [tr("over.debt") % Data.DEBT_DAYS if Game.over == "debt" else tr("over.empty"),
		tr("over.stats") % [int(st["days_played"]), Game.total_served, Game.fame_name(Game.fame_level())]]
	if float(st["best_day_profit"]) > 0.0:
		lines.append(tr("over.best") % Loc.money(roundf(float(st["best_day_profit"]))))
	lines.append("%s: %s" % [tr(Data.MENTOR), tr("over.say")])
	Sfx.play("error")
	show_dialog(tr("over.title"), lines, tr("over.again"), func(): main.restart_after_close())

func _fill_promote() -> void:
	if _prep_detail.is_empty():
		_configure_prep_roll(Data.MARKETING.keys(), _promo_roll_card)
		return
	_prep_back()
	_hint(tr("ui.a_hint"))
	var eff: Label
	if Game.competition() > 0.0:
		eff = _label(tr("ui.a_effect") % [Game.promo_power(), int(round(Game.competition_loss() * 100.0))], "Heading")
		eff.add_theme_color_override("font_color", UiTheme.BAD if Game.competition_loss() > 0.2 else UiTheme.GOOD)
	else:
		eff = _label(tr("ui.a_effect_none") % Game.promo_power(), "Heading")
	panel_body.add_child(eff)
	var id := _prep_detail
	var def: Dictionary = Data.MARKETING[id]
	var cost := Game.campaign_cost(id)
	var v := _item_card(Icons.card_icon("promo", id, _promo_icon(id)), tr(def["name"]), tr(def["desc"]), 88, "campaign:" + id)
	panel_grid.columns = 1
	# What it should bring here, before a dirham is spent.
	var preview := Game.promo_preview(id)
	var worth: Label
	if bool(preview["capped"]):
		worth = _label(tr("ui.a_capped"), "Small")
		worth.add_theme_color_override("font_color", UiTheme.BAD)
	else:
		var extra := maxi(0, roundi(float(preview["extra_buyers_per_day"])))
		var net := float(preview["net"])
		worth = _label(tr("ui.a_gain" if net >= 0.0 else "ui.a_loss") % [extra, int(preview["days"]), Loc.money(roundf(absf(net)))], "Small")
		worth.add_theme_color_override("font_color", UiTheme.GOOD if net >= 0.0 else UiTheme.BAD)
	worth.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	worth.add_theme_font_override("font", UiTheme.bold())
	v.add_child(worth)
	var b: Button
	var why := Game.marketing_lock_reason(id)
	if Game.marketing.has(id):
		b = _locked_button(tr("ui.a_active") % int(Game.marketing[id]), 220)
	elif why != "":
		b = _locked_button(why, 220)
	else:
		b = _buy_button(tr("ui.a_start") % Loc.money(cost), cost, Game.start_marketing.bind(id), 220)
	_card_action(v, _menu_target(b, "start_promo"))

func _promo_icon(id: String) -> String:
	return String(Data.MARKETING[id]["icon"])

func _promo_roll_card(index: int) -> PanelContainer:
	var id := _roll_ids[index]
	var def: Dictionary = Data.MARKETING[id]
	var title := tr(def["name"])
	var why := Game.marketing_lock_reason(id)
	var value := Loc.money(Game.campaign_cost(id))
	if Game.marketing.has(id):
		value = tr("ui.a_active") % int(Game.marketing[id])
	elif why != "":
		value = ""
	var card := _model_roll_card("campaign:" + id, _promo_icon(id), title, value, ["promo", id])
	if why == "":
		_roll_note(card, _first_sentence(tr(def["desc"])))
	if value == "" and why != "":
		var lock := _label("\u25c6  " + why, "Muted")
		lock.autowrap_mode = TextServer.AUTOWRAP_OFF
		lock.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		(card.get_child(0) as VBoxContainer).add_child(lock)
	_roll_open(card, index, "inspect_" + id, title, _open_prep_detail.bind(id))
	return card

# ================================================================= card helpers

## One-line explanation at the top of a panel.
func _hint(text: String) -> void:
	var l := _label(text, "Muted")
	l.add_theme_font_size_override("font_size", 16)
	panel_body.add_child(l)

## A heading between two groups of cards; the next card starts a fresh grid under it.
func _section(title: String) -> void:
	panel_body.add_child(_label(title, "Heading"))
	panel_grid = null

## The grid the next card goes into: two equal columns on wide screens, one on narrow ones.
func _cards_grid() -> GridContainer:
	if panel_grid == null:
		panel_grid = GridContainer.new()
		panel_grid.columns = 2 if panel.custom_minimum_size.x >= TWO_COLUMNS_FROM else 1
		panel_grid.add_theme_constant_override("h_separation", 10)
		panel_grid.add_theme_constant_override("v_separation", 10)
		panel_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel_body.add_child(panel_grid)
	return panel_grid

## A card with an optional icon, a title and a description. Returns the text column so
## callers can add rows; the card's HBox is the column's parent for side buttons.
func _item_card(icon_tex: Texture2D, title: String, desc: String, icon_size: int = 48, art_kind: String = "") -> VBoxContainer:
	var card := _card()
	_cards_grid().add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	if icon_tex:
		var ic: Control = _icon(icon_tex, icon_size) if art_kind.is_empty() else _detail_art(icon_tex, art_kind, icon_size)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	if title != "":
		v.add_child(_label(title, "Heading"))
	if desc != "":
		var d := _label(desc, "Muted")
		d.add_theme_font_size_override("font_size", 15)
		v.add_child(d)
	return v

## Puts the card's action button beside the text column, vertically centred.
func _card_action(v: VBoxContainer, b: Button) -> void:
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.get_parent().add_child(b)

func _locked_button(text: String, width: float = 170.0) -> Button:
	var b := _button(text, "Ghost", Vector2(width, 52))
	b.disabled = true
	b.add_theme_font_size_override("font_size", 18)
	return b

## A buy button: disabled when unaffordable; `action` returns true when the purchase went through.
## `reveal` ("stage" / "tier") closes the panel afterwards and shows the result on the street.
func _buy_button(text: String, cost: float, action: Callable, width: float = 170.0, variation: String = "Primary", reveal: String = "") -> Button:
	var b := _button(text, variation, Vector2(width, 52))
	b.disabled = cost > Game.money
	b.pressed.connect(func(): _confirm_purchase(b, action, reveal))
	return b

## "√ Purchase confirmed · −AED 120" drops out under the money figure, clear of the cards.
func _build_purchase_badge() -> void:
	_purchase_badge = PanelContainer.new()
	var style := UiTheme.flat(UiTheme.PALM_DARK, 8, UiTheme.GOLD_LIGHT, 1)
	style.content_margin_top = 2
	style.content_margin_bottom = 3
	style.content_margin_left = 10
	style.content_margin_right = 10
	_purchase_badge.add_theme_stylebox_override("panel", style)
	_purchase_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_purchase_badge.z_index = 21
	_purchase_badge.hide()
	root.add_child(_purchase_badge)
	var l := _label(tr("ui.purchase_confirmed"), "Light", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", 15)
	_purchase_badge.add_child(l)

## Main asks before redrawing the stand: a stage / tier purchase is shown after the panel closes.
func holds_world_visual() -> bool:
	return _reveal_hold

## The day is about to open: show whatever was just bought now. A reveal still waiting
## for its panel to close must never rebuild the stand once customers are on the street.
func flush_reveal() -> void:
	_reveal_token += 1
	if not _reveal_hold:
		return
	_reveal_hold = false
	_hide_build_return()
	if main and main.world.cart:
		main.world.apply_visual()

func _confirm_purchase(button: Button, action: Callable, reveal: String = "") -> void:
	var before := Game.money
	_reveal_hold = not reveal.is_empty() and main != null and main.phase == main.Phase.PREP and main.world.cart != null
	if not action.call():
		_reveal_hold = false
		return
	if _reveal_hold:
		_reveal_purchase(reveal)
	else:
		Sfx.play("buy")
	_stamp_purchase(before - Game.money)

func _stamp_purchase(spent: float) -> void:
	# A purchase that announced itself ("Grill is now level 4.") carries its price in that
	# one toast; silent ones (supply packs) get the stamp under the money figure.
	if _toast_frame == Engine.get_process_frames() and toast.visible and spent > 0.004:
		toast_label.text = toast_label.text.trim_suffix(".") + "  ·  " + _signed_money(-spent)
		toast.reset_size()
		toast.position.x = (root.size.x - toast.size.x) / 2.0
		return
	if _purchase_tween:
		_purchase_tween.kill()
	var l: Label = _purchase_badge.get_child(0)
	l.text = "√  " + tr("ui.purchase_confirmed")
	if spent > 0.004:
		l.text += "  ·  " + _signed_money(-spent)
	_purchase_badge.show()
	_purchase_badge.reset_size()
	var badge_size := _purchase_badge.size
	var to_root := root.get_global_transform_with_canvas().affine_inverse()
	var money_rect := to_root * money_label.get_global_rect()
	var x := clampf(money_rect.end.x - badge_size.x if Loc.is_rtl() else money_rect.position.x, 8.0, maxf(8.0, root.size.x - badge_size.x - 8.0))
	# Flush with the bar's lower edge: clear of the bar's chips above and of an open
	# panel's title below.
	var y := top_bar.get_rect().end.y
	# Never touch the toast at the top centre (a long one on a narrow phone).
	if toast.visible:
		var toast_rect := Rect2(Vector2(toast.position.x, TOAST_Y), toast.size).grow(6.0)
		if toast_rect.intersects(Rect2(Vector2(x, y), badge_size)):
			y = toast_rect.end.y
	_purchase_badge.position = Vector2(x, y + 6.0)
	_purchase_badge.pivot_offset = Vector2(badge_size.x * 0.5, 0.0)
	_purchase_badge.scale = Vector2.ONE * 0.85
	_purchase_badge.modulate.a = 0.0
	_purchase_tween = _purchase_badge.create_tween()
	_purchase_tween.tween_property(_purchase_badge, "scale", Vector2.ONE, 0.27).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_purchase_tween.parallel().tween_property(_purchase_badge, "position:y", y, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_purchase_tween.parallel().tween_property(_purchase_badge, "modulate:a", 1.0, 0.12)
	_purchase_tween.tween_interval(0.9)
	_purchase_tween.tween_property(_purchase_badge, "modulate:a", 0.0, 0.3)
	_purchase_tween.parallel().tween_property(_purchase_badge, "position:y", y - 3.0, 0.3)
	_purchase_tween.tween_callback(_purchase_badge.hide)

## Close the panel first, then let the new piece rise and the camera frame it, with a stinger.
## A small "Back to Build" button stays for a few seconds (the street is the payoff, not the list).
func _reveal_purchase(kind: String) -> void:
	_reveal_token += 1
	var token := _reveal_token
	close_panel()
	await get_tree().create_timer(0.22).timeout
	if token != _reveal_token:
		return # a newer reveal, or the opening day, owns the hold and applied everything
	_reveal_hold = false
	if not main or not main.world.cart:
		return
	if main.phase != main.Phase.PREP:
		if main.phase != main.Phase.DAY:
			main.world.apply_visual()
		return
	var world: World = main.world
	var cue := "stage_up" if kind == "stage" else "tier_up"
	if world.visual_needs_reload() and not is_transitioning():
		# A wider plot rebuilds the street behind the curtain, then the camera settles on it.
		fade_through(func():
			world.apply_visual()
			world.push_in()
			Sfx.stinger(cue))
	else:
		world.apply_visual()
		if kind != "stage":
			world.reveal_push()
		Sfx.stinger(cue)
	if current_panel.is_empty() and main.phase == main.Phase.PREP:
		_show_build_return()

## label  [-]  value  [+]   with on_delta.call(-1 / +1). The buttons grey out at the ends.
func _stepper(parent: Container, label: String, value: String, value_w: float, variation: String, on_delta: Callable,
		btn: Vector2 = Vector2(60, 56), can_dec: bool = true, can_inc: bool = true) -> Array[Button]:
	var buttons: Array[Button] = []
	var nl := _label(label, "Muted")
	nl.size_flags_horizontal = 0
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	parent.add_child(nl)
	for d in [-1, 1]:
		if d == 1:
			var vl := _label(value, variation, HORIZONTAL_ALIGNMENT_CENTER)
			vl.custom_minimum_size = Vector2(value_w, 0)
			vl.size_flags_horizontal = 0
			vl.autowrap_mode = TextServer.AUTOWRAP_OFF
			parent.add_child(vl)
		var b := _button("\u2212" if d < 0 else "+", "Ghost", btn)
		b.add_theme_font_size_override("font_size", 26)
		b.disabled = not (can_dec if d < 0 else can_inc)
		b.pressed.connect(func():
			Sfx.play("tick")
			on_delta.call(d))
		parent.add_child(b)
		buttons.append(b)
	return buttons

# ================================================================= motion

## Short squash on every press so taps feel acknowledged (does not depend on the release,
## which a drag-to-scroll can swallow).
func _pulse(b: Control) -> void:
	b.pivot_offset = b.size / 2.0
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.92, 0.92), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _fade_in(c: Control, dur: float) -> void:
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, dur)

## Scale-and-fade a centred card into place.
func _pop_in(c: Control, dur: float = 0.35) -> void:
	c.modulate.a = 0.0
	await get_tree().process_frame # a card that was hidden has no size yet
	if not is_instance_valid(c) or not c.is_visible_in_tree():
		if is_instance_valid(c):
			c.modulate.a = 1.0
		return
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(0.96, 0.96)
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, dur * 0.5)

## Bars slide in from their screen edge (`dir` 1 = bottom, -1 = top). Anchored controls keep
## their layout position, so only the offsets are animated and restored.
func _slide_in(bar: Control, dir: int) -> void:
	var top := bar.offset_top
	var bottom := bar.offset_bottom
	var d := 24.0 * dir
	bar.offset_top = top + d
	bar.offset_bottom = bottom + d
	bar.modulate.a = 0.0
	var tw := bar.create_tween().set_parallel(true)
	tw.tween_property(bar, "offset_top", top, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(bar, "offset_bottom", bottom, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(bar, "modulate:a", 1.0, 0.25)

func _show_report_overlay() -> void:
	report_dim.visible = true
	_fade_in(report_dim, 0.2)
	_pop_in(report_panel, 0.4)

## Cards of the open panel fade up one after another (first eight only; the rest are below the fold).
func _stagger_cards() -> void:
	var cards: Array[Node] = []
	for n in panel_body.get_children():
		if n is GridContainer:
			cards.append_array(n.get_children())
		elif n is PanelContainer or n is HBoxContainer:
			cards.append(n)
	var i := 0
	for c in cards:
		if not c is Control:
			continue
		var ctl := c as Control
		if i >= 6:
			break
		ctl.modulate.a = 0.0
		ctl.create_tween().tween_property(ctl, "modulate:a", 1.0, 0.22).set_delay(0.05 * i)
		i += 1

## The money figure jumps and flashes green (gain) or coral (loss).
## "gain" bounces and flashes green, "spend" dips in a neutral ivory (buying is not losing),
## "loss" flashes coral (a losing day). `bounce` false only retargets the running count.
func _money_pop(kind: String = "gain", bounce: bool = true) -> void:
	if _money_tween:
		_money_tween.kill()
	var target := Game.money
	_money_tween = create_tween()
	# the figure counts towards the new value instead of jumping
	_money_tween.tween_method(func(v: float):
		_shown_money = v
		money_label.text = Loc.money(roundf(v)), _shown_money, target, 0.4)
	_money_tween.tween_callback(func():
		_shown_money = target
		money_label.text = Loc.money(target))
	if not bounce:
		return
	_money_bounce_at = Time.get_ticks_msec() / 1000.0
	if _money_flash_tween:
		_money_flash_tween.kill()
	var flash: Color = UiTheme.GAIN_LIGHT if kind == "gain" else (UiTheme.LOSS_LIGHT if kind == "loss" else UiTheme.IVORY)
	var peak := Vector2.ONE * (0.93 if kind == "spend" else 1.16)
	money_label.pivot_offset = money_label.size / 2.0
	money_label.scale = Vector2.ONE
	money_label.add_theme_color_override("font_color", flash)
	_money_flash_tween = create_tween()
	_money_flash_tween.tween_property(money_label, "scale", peak, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_money_flash_tween.tween_property(money_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_money_flash_tween.parallel().tween_method(func(k: float):
		money_label.add_theme_color_override("font_color", flash.lerp(UiTheme.GOLD_LIGHT, k)), 0.0, 1.0, 0.5)

## Faint woven-paper texture behind panels (one cached texture / draw call).
func _lattice_bg(p: Control) -> void:
	var t := TextureRect.new()
	t.texture = UiTheme.lattice()
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.modulate = Color(UiTheme.MUTED, 0.035)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(t)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## "Day 3 · Al Fahidi" strip that sweeps in at the top when a day starts.
func _banner(text: String) -> void:
	if banner == null:
		banner = PanelContainer.new()
		banner.theme_type_variation = "Toast"
		banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner.set_anchors_preset(Control.PRESET_CENTER)
		root.add_child(banner)
		banner_label = _label("", "Title", HORIZONTAL_ALIGNMENT_CENTER)
		banner_label.add_theme_font_size_override("font_size", 40)
		banner_label.add_theme_color_override("font_color", UiTheme.IVORY)
		banner_label.custom_minimum_size = Vector2(420, 0)
		banner.add_child(banner_label)
	banner_label.text = text
	banner.visible = true
	banner.modulate.a = 0.0
	await get_tree().process_frame # layout first: the strip and the root need their sizes
	banner.reset_size()
	var w := root.size.x
	var y := _below_guide(root.size.y * 0.3)
	banner.modulate.a = 0.0
	banner.position = Vector2((w - banner.size.x) / 2.0 + 80.0, y)
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner, "position:x", (w - banner.size.x) / 2.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(banner, "modulate:a", 1.0, 0.2)
	_banner_tween.set_parallel(false)
	_banner_tween.tween_interval(0.9)
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner, "position:x", (w - banner.size.x) / 2.0 - 80.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_banner_tween.tween_property(banner, "modulate:a", 0.0, 0.3)
	_banner_tween.set_parallel(false)
	_banner_tween.tween_callback(func(): banner.visible = false)

## On/off switch drawn as a proper button (Godot's CheckButton knob overlapped Arabic text).
func _toggle_button(on: bool, text_on: String, text_off: String, on_toggle: Callable, width: float = 150.0) -> Button:
	var b := _button(("\u221a  " + text_on) if on else ("\u00d7  " + text_off), "Toggle", Vector2(width, 48))
	b.toggle_mode = true
	b.button_pressed = on
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not on:
		b.add_theme_color_override("font_color", UiTheme.BAD)
	b.toggled.connect(func(v: bool):
		Sfx.play("toggle")
		on_toggle.call(v))
	return b

## Thin star-lattice strip used as an ornamental divider.
func _divider() -> TextureRect:
	var t := TextureRect.new()
	t.texture = UiTheme.lattice()
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(0, 10)
	t.modulate = Color(UiTheme.GOLD, 0.35)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
