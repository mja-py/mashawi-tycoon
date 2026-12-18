class_name PlotBuilders
extends RefCounted
## Shared pieces for the stand and the plot build-out (shade-sail roofs, the name fascia,
## mangals, smoke, string lights, lanterns). All static; callers own the nodes.

## Every model the plot spawns, so tools/unused_assets.sh sees them as used.
const PROPS := {
	"barrel": "food/barrel", "carton": "food/carton", "bag": "food/bag", "pot": "food/pot",
	"bowl": "food/bowl", "board": "food/cutting-board", "cone": "cars/cone", "dumpster": "street/dumpster",
	"pole": "street/electricity-pole", "wires": "street/electricity-wires",
	"awning": "buildings/detail-awning-wide", "parasol_a": "buildings/detail-parasol-a", "parasol_b": "buildings/detail-parasol-b",
	"table": "furniture/table-set", "planter": "suburban/planter", "bush": "nature/plant_bush",
	"pita": "food/pita-stack", "tajine": "food/tajine", "doner": "food/doner-spit", "fries": "food/fries",
	"styrofoam": "food/styrofoam", "samovar": "props/samovar", "cup_tea": "food/cup-tea", "pot_stew": "food/pot-stew",
	"sweets": "food/sweets-counter", "cake": "food/cake", "plate": "food/plate", "cup": "food/cup",
	"neon_frame": "props/neon-frame", "pylon": "props/pylon-sign", "lantern": "props/lantern", "fan": "props/pedestal-fan",
	"skewer": "food/skewer", "skewer_veg": "food/skewer-vegetables", "charcoal": "food/charcoal-bag",
}

const RED := Color(0.52, 0.13, 0.16)
const CREAM := Color(0.97, 0.92, 0.80)
const WOOD := Color(0.50, 0.33, 0.18)
const GOLD := Color(0.85, 0.66, 0.25)
const DARK := Color(0.16, 0.14, 0.13)
const STEEL := Color(0.72, 0.74, 0.76)
const COAL := Color(1.0, 0.4, 0.05)

static func spawn(key: String, parent: Node, pos: Vector3, rot_y_deg: float = 0.0, scale: float = 1.0, shadow: bool = true) -> Node3D:
	var n := ModelLib.spawn(PROPS[key], parent, pos, rot_y_deg, scale)
	if n and not shadow:
		no_shadow(n)
	return n

## Small props do not need to cast shadows (each shadow caster is another draw call).
static func no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		no_shadow(c)

static var _sign_textures := {}

## Painted sign art for the current language (`assets/textures/signs/<name>-<lang>.png`),
## with mipmaps so it stays calm at street distance. Null when the file is missing.
static func sign_texture(name: String) -> Texture2D:
	var lang := "ar" if TranslationServer.get_locale().begins_with("ar") else "en"
	var path := "res://assets/textures/signs/%s-%s.png" % [name, lang]
	if not ResourceLoader.exists(path):
		path = "res://assets/textures/signs/%s.png" % name # art without lettering, or bilingual
	if not _sign_textures.has(path):
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			var img := (load(path) as Texture2D).get_image()
			if img:
				if img.is_compressed():
					img.decompress()
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
		_sign_textures[path] = tex
	return _sign_textures[path]

## A flat painted sign `width` wide facing +Z (the name board, the "finished" tag).
static func painted(parent: Node3D, pos: Vector3, name: String, width: float) -> Sprite3D:
	var tex := sign_texture(name)
	if tex == null:
		return null
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = width / float(tex.get_width())
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.position = pos
	parent.add_child(sp)
	return sp

## The neon name as glowing tube art, `width` wide (soft halo, so alpha-blended and unlit).
## Null when the language has no art; callers then fall back to outlined lettering.
static func neon(parent: Node3D, pos: Vector3, width: float) -> Sprite3D:
	var sp := painted(parent, pos, "neon", width)
	if sp:
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sp.shaded = false
		sp.modulate = NEON_DAY
	return sp

const NEON_DAY := Color(0.92, 0.42, 0.72, 1.0) # deeper by day so it reads on a pale board
const NEON_NIGHT := Color(1.0, 1.0, 1.0, 1.0)

## Day/night look of a neon name, whichever way it is drawn.
static func neon_night(sign: Node3D, night: bool, day_outline: int = 6) -> void:
	if sign is Sprite3D:
		(sign as Sprite3D).modulate = NEON_NIGHT if night else NEON_DAY
	elif sign is Label3D:
		(sign as Label3D).outline_size = 16 if night else day_outline

## The stand's name: a slim charcoal fascia carrying one trade name, Arabic above English,
## as Dubai's shopfront rules ask (one name, horizontal, Arabic first). The lettering is
## live text in the game's font, so it is sharp at any size, shaped correctly in Arabic and
## unlit like a backlit sign. It reads the same whatever language the player chose: a real
## sign does not change with your phone. `pos` is the face of the panel; the panel itself
## sits just behind it. Returns the node holding the whole sign.
## `band_h` fixes the panel's height where the stand has a band for it (kiosk, restaurant);
## otherwise the panel keeps the fascia's own proportion.
static func name_board(parent: Node3D, pos: Vector3, width: float, band_h: float = 0.0) -> Node3D:
	var height := band_h if band_h > 0.0 else width * FASCIA_ASPECT
	var n := Node3D.new()
	n.name = "NameFascia"
	n.position = pos
	parent.add_child(n)
	# panel, brass rules top and bottom, a timber cap that ties it to the stand's slats
	ModelLib.box(n, Vector3(width, height, 0.026), Vector3(0, 0, -0.016), CHARCOAL)
	ModelLib.box(n, Vector3(width, 0.008, 0.03), Vector3(0, height * 0.5 - 0.004, -0.014), BRASS)
	ModelLib.box(n, Vector3(width, 0.008, 0.03), Vector3(0, -height * 0.5 + 0.004, -0.014), BRASS)
	ModelLib.box(n, Vector3(width + 0.02, 0.016, 0.05), Vector3(0, height * 0.5 + 0.008, -0.02), TEAK)
	var ar := _fascia_line(n, _trade_name("ar"), Vector3(0, height * 0.19, 0.0), height * 0.64, width * 0.62, IVORY, 0.0, 9)
	ar.name = "Arabic"
	var en := _fascia_line(n, _trade_name("en"), Vector3(0, -height * 0.32, 0.0), height * 0.20, width * 0.42, BRASS_LIGHT, 0.34, 3)
	en.name = "English"
	return n

## Shows or hides the painted-in name on a fascia from name_board, keeping its panel (the
## neon name goes in front of the panel from neon signage up).
static func show_lettering(board: Node3D, on: bool) -> void:
	for child_name in ["Arabic", "English"]:
		var l := board.get_node_or_null(child_name) as Node3D
		if l:
			l.visible = on

## Width to height of the name fascia.
const FASCIA_ASPECT := 0.34
const CHARCOAL := Color("2a2623")
const TEAK := Color("8c5a36")
const TEAK_LIGHT := Color("a8724a")
const BRASS := Color("b8914a")
const BRASS_LIGHT := Color("d9b56d")
const IVORY := Color("f4ead6")
const SAIL := Color("e8dcc4")
const STONE_TOP := Color("c9bba5")

## The stand's trade name in one script, from the strings table whatever the player's language.
static func _trade_name(locale: String) -> String:
	var t := TranslationServer.get_translation_object(locale)
	var s := String(t.get_message("ui.sign")) if t else ""
	if s.is_empty():
		s = "مشاوي" if locale == "ar" else "MASHAWI"
	return s

static var _spaced_font: FontVariation

## One line of lettering fitted inside `max_w` x `cap_h` metres. `spacing` opens the
## letters (a fraction of the height), which suits Latin capitals and never Arabic.
static func _fascia_line(parent: Node3D, text: String, pos: Vector3, cap_h: float, max_w: float, col: Color,
		spacing: float = 0.0, weight: int = 0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	var font: Font = UiTheme.font()
	var font_size := 96
	if spacing > 0.0:
		if _spaced_font == null:
			_spaced_font = FontVariation.new()
			_spaced_font.base_font = font
			_spaced_font.spacing_glyph = int(font_size * spacing * 0.5)
		font = _spaced_font
	l.font = font
	l.font_size = font_size
	# an outline in the letter's own colour thickens the strokes, like a heavier cut of the font
	l.outline_size = weight
	l.outline_modulate = col
	l.modulate = col
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Fit by measured size: the line's ink height is about the font size, its width the string's.
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var px := cap_h / float(font_size)
	if size.x * px > max_w:
		px = max_w / size.x
	l.pixel_size = px
	l.position = pos
	parent.add_child(l)
	return l

## A modern flat roof: a sand shade sail stretched in a slim charcoal steel frame, with a
## teak edge on the front and a warm light strip tucked under it (lit at night by the caller
## through `strip`'s material). `size` is width x depth, `pos` its centre, `tilt` the pitch
## towards the street in degrees. Returns {"node", "strip"}.
static func shade_roof(parent: Node3D, size: Vector2, pos: Vector3, tilt: float = 4.0, sail: Color = SAIL) -> Dictionary:
	var n := Node3D.new()
	n.position = pos
	n.rotation.x = deg_to_rad(tilt)
	parent.add_child(n)
	var w := size.x
	var d := size.y
	var rail := 0.028
	ModelLib.box(n, Vector3(w - rail, 0.018, d - rail), Vector3(0, 0.0, 0), sail)
	# the sail sags a little between the rails: a shallow darker crease down its middle
	ModelLib.box(n, Vector3(w * 0.82, 0.004, 0.012), Vector3(0, 0.010, 0), sail.darkened(0.08))
	for z in [-d * 0.5, d * 0.5]:
		ModelLib.box(n, Vector3(w, 0.034, rail), Vector3(0, 0.004, z), CHARCOAL)
	for x in [-w * 0.5, w * 0.5]:
		ModelLib.box(n, Vector3(rail, 0.034, d), Vector3(x, 0.004, 0), CHARCOAL)
	# teak fascia on the street edge
	ModelLib.box(n, Vector3(w + 0.01, 0.05, 0.016), Vector3(0, -0.012, d * 0.5 + 0.02), TEAK)
	var strip := ModelLib.box(n, Vector3(w * 0.9, 0.008, 0.012), Vector3(0, -0.04, d * 0.5 + 0.004), Color("ffd9a0"))
	strip.material_override = ModelLib.flat_material_unique(Color("ffd9a0"), 0.0)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"node": n, "strip": strip}

## The light strip under a roof edge: dark by day, a warm glow at night.
static func strip_night(strip: MeshInstance3D, night: bool) -> void:
	if strip == null or not is_instance_valid(strip):
		return
	var m := strip.material_override as StandardMaterial3D
	if m == null:
		return
	m.emission_enabled = night
	m.emission = Color("ffcf8a")
	m.emission_energy_multiplier = 2.6 if night else 0.0
	m.albedo_color = Color("ffd9a0") if night else Color("8f8172")

## Plain lettering on a board (Order / Pickup, and the name without sign art).
static func sign(parent: Node3D, pos: Vector3, font_size: int, pixel_size: float, key: String = "ui.sign",
		color: Color = Color(0.45, 0.1, 0.1)) -> Label3D:
	var l := Label3D.new()
	l.text = TranslationServer.translate(key)
	l.font = UiTheme.font()
	l.font_size = font_size
	l.pixel_size = pixel_size
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	parent.add_child(l)
	return l

## Skewers on a grill: the meat leaves piece by piece with the grill meats in stock, the
## vegetables with the veg; the bare sticks stay on the coals.
static func stock_skewers(food: FoodDisplay, skewers: Array, lift: float) -> void:
	var meat: Array = []
	var veg: Array = []
	var anchor: Node3D = null
	for sk in skewers:
		if sk == null:
			continue
		if anchor == null:
			anchor = sk
		meat.append_array((sk as Node).find_children("meat*", "Node3D", true, false))
		veg.append_array((sk as Node).find_children("vegetables*", "Node3D", true, false))
	if food == null or anchor == null:
		return
	food.add_parts("meat", meat, anchor, lift)
	food.add_parts("veg", veg)

## Charcoal boxes with separate grates, embers and skewers resting on the rim.
static func grill(parent: Node3D, pos: Vector3, n: int, batch: MeshBatch, food: FoodDisplay = null) -> void:
	var skewers: Array = []
	for i in range(n):
		var p := pos + Vector3(i * 0.2, 0, 0)
		batch.add_box(Vector3(0.177, 0.052, 0.153), DARK, Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.026))
		batch.add_box(Vector3(0.145, 0.012, 0.118), Color("553428"), Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.054))
		for z in [-0.060, 0.060]:
			batch.add_box(Vector3(0.182, 0.013, 0.015), STEEL, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.063, z)))
		for x in [-0.055, -0.018, 0.018, 0.055]:
			batch.add_box(Vector3(0.010, 0.010, 0.115), DARK, Transform3D(Basis.IDENTITY, p + Vector3(x, 0.066, 0)))
		for ember in [Vector3(-0.040, 0.061, -0.02), Vector3(0.042, 0.061, 0.025)]:
			batch.add_box(Vector3(0.018, 0.009, 0.025), Color("b04d2e"), Transform3D(Basis.IDENTITY, p + ember), 0.42)
		skewers.append(spawn("skewer" if i % 2 == 0 else "skewer_veg", parent, p + Vector3(0, 0.073, 0.0), 90, 0.32, false))
	stock_skewers(food, skewers, 0.10)

## Fitted vertical broiler. Only the shaft and roast turn.
static func shawarma(parent: Node3D, p: Vector3, food: FoodDisplay = null) -> Node3D:
	var b := MeshBatch.new()
	var brushed := Color("aaa9a0")
	var dark_steel := Color("6e716e")
	b.add_box(Vector3(0.268, 0.032, 0.241), brushed, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.016, -0.014)))
	b.add_box(Vector3(0.226, 0.372, 0.043), dark_steel, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.22, -0.109)))
	for x in [-0.119, 0.119]:
		b.add_box(Vector3(0.027, 0.369, 0.099), brushed, Transform3D(Basis.IDENTITY, p + Vector3(x, 0.219, -0.088)))
	for i in range(3):
		var y := 0.114 + i * 0.091
		b.add_box(Vector3(0.147, 0.062, 0.011), Color("aa4a2b"), Transform3D(Basis.IDENTITY, p + Vector3(-0.012, y, -0.082)), 0.28)
		for vent in range(3):
			b.add_box(Vector3(0.136, 0.006, 0.008), Color("723728"),
				Transform3D(Basis.IDENTITY, p + Vector3(-0.012, y + (vent - 1) * 0.017, -0.074)))
		b.add_cyl(0.012, 0.012, DARK, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), p + Vector3(0.114, y, -0.03)), 0.0, 12)
	b.add_box(Vector3(0.245, 0.031, 0.168), brushed, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.400, -0.051)))
	b.add_box(Vector3(0.077, 0.046, 0.065), dark_steel, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.382, 0.005)))
	b.add_box(Vector3(0.093, 0.013, 0.016), dark_steel, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.022, 0.113)))
	b.flush(parent)
	var roast := spawn("doner", parent, p + Vector3(0, 0.03, 0.005), 25, 0.34)
	var rotor := roast.find_child("SpitRotor", true, false) as Node3D if roast else null
	stock_roast(food, rotor, roast, 0.42)
	return rotor

## The roast on a spit thins as the chicken goes. A model with a separate "Roast" piece
## keeps its bare shaft; an older one-piece rotor thins whole.
static func stock_roast(food: FoodDisplay, rotor: Node3D, anchor: Node3D, lift: float) -> void:
	if food == null or rotor == null:
		return
	var meat := rotor.find_child("Roast*", true, false) as Node3D
	food.add_roast("chicken", meat if meat else rotor, anchor, lift)

static func fryer(parent: Node3D, p: Vector3, tier: int, food: FoodDisplay = null) -> void:
	var b := MeshBatch.new()
	b.add_box(Vector3(0.26, 0.087, 0.19), STEEL, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.044, 0)))
	b.add_box(Vector3(0.21, 0.012, 0.14), DARK, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.088, 0)))
	for i in range(2 if tier >= 3 else 1):
		var x := (i - 0.5) * 0.092 if tier >= 3 else 0.0
		b.add_box(Vector3(0.078, 0.018, 0.091), GOLD, Transform3D(Basis.IDENTITY, p + Vector3(x, 0.099, -0.012)))
		b.add_box(Vector3(0.021, 0.022, 0.070), DARK, Transform3D(Basis.IDENTITY, p + Vector3(x, 0.109, 0.064)))
	b.add_box(Vector3(0.038, 0.017, 0.008), RED, Transform3D(Basis.IDENTITY, p + Vector3(-0.073, 0.059, 0.098)))
	b.flush(parent)
	var basket := spawn("fries", parent, p + Vector3(0.097, 0.086, -0.047), 0, 0.19, false)
	if food and basket:
		food.add_parts("fries", basket.find_children("fries*", "Node3D", true, false), basket, 0.13)

static func dessert_case(parent: Node3D, p: Vector3, tier: int, food: FoodDisplay = null) -> void:
	spawn("sweets", parent, p, 0, 1.0)
	if tier >= 2:
		var cake := ModelLib.spawn("food/saffron-cake", parent, p + Vector3(-0.075, 0.219, 0), 20, 0.24)
		var halwa := ModelLib.spawn("food/omani-halwa", parent, p + Vector3(0.075, 0.219, 0), -10, 0.24)
		if food:
			food.add_single("cake", cake)
			food.add_single("halwa", halwa)

## Grill smoke rising from pos (keep these few: one GPUParticles3D each).
static func smoke(parent: Node3D, pos: Vector3, extents: Vector3 = Vector3(0.08, 0.01, 0.06), amount: int = 16) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.2, 1, 0)
	pm.spread = 15.0
	pm.initial_velocity_min = 0.18
	pm.initial_velocity_max = 0.3
	pm.gravity = Vector3(0, 0.12, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(1, 0.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.alpha_curve = ct
	p.process_material = pm
	p.amount = amount
	p.lifetime = 1.6
	p.position = pos
	var sm := SphereMesh.new()
	sm.radius = 0.028
	sm.height = 0.056
	sm.radial_segments = 8
	sm.rings = 4
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.85, 0.85, 0.85, 0.35)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.vertex_color_use_as_albedo = true
	sm.material = smat
	p.draw_pass_1 = sm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p

## Fine water mist (misting fan).
static func mist(parent: Node3D, pos: Vector3, dir: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir
	pm.spread = 18.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 0.7
	pm.gravity = Vector3(0, -0.1, 0)
	pm.damping_min = 0.4
	pm.damping_max = 0.6
	p.process_material = pm
	p.amount = 24
	p.lifetime = 1.0
	p.position = pos
	var sm := SphereMesh.new()
	sm.radius = 0.012
	sm.height = 0.024
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.85, 0.95, 1.0, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = m
	p.draw_pass_1 = sm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p

const BULB_COLS := [Color(1.0, 0.82, 0.45), Color(1.0, 0.55, 0.3), Color(1.0, 0.92, 0.7)]

## A sagging strand from a to b: wire pieces into the batch, bulbs as one MultiMesh
## (returned so set_night can swap its material).
static func string_lights(parent: Node3D, batch: MeshBatch, a: Vector3, b: Vector3, n: int, sag: float = 0.08) -> MultiMeshInstance3D:
	var pts: Array[Vector3] = []
	for i in range(n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		pts.append(p)
	for i in range(n):
		var mid := (pts[i] + pts[i + 1]) * 0.5
		var d := pts[i + 1] - pts[i]
		var basis := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.FORWARD)
		batch.add_box(Vector3(0.008, 0.008, d.length()), DARK, Transform3D(basis, mid))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := SphereMesh.new()
	sm.radius = 0.022
	sm.height = 0.044
	sm.radial_segments = 8
	sm.rings = 4
	mm.mesh = sm
	mm.instance_count = n - 1
	for i in range(1, n):
		mm.set_instance_transform(i - 1, Transform3D(Basis.IDENTITY, pts[i] - Vector3(0, 0.025, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = bulb_material(false)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi

static func bulb_material(night: bool) -> StandardMaterial3D:
	return ModelLib.flat_material(Color(1.0, 0.85, 0.5), 3.0 if night else 0.4)

## Night glass for the lantern model's "amber glass" surface (surface 1).
static func lantern_glass(night: bool) -> Material:
	return ModelLib.flat_material(Color(1.0, 0.68, 0.3), 3.5) if night else null

## A thin post from the ground to height h into the batch.
static func post(batch: MeshBatch, pos: Vector3, h: float, col: Color = DARK, w: float = 0.03) -> void:
	batch.add_box(Vector3(w, h, w), col, Transform3D(Basis.IDENTITY, pos + Vector3(0, h / 2.0, 0)))

## Night-only point light (caller registers it for set_night).
static func omni(parent: Node3D, pos: Vector3, col: Color, energy: float = 1.2, rng: float = 2.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.visible = false
	parent.add_child(l)
	return l

static var _lantern_night: Mesh

## The lantern model's mesh; the night copy has an emissive amber glass surface.
static func lantern_mesh(night: bool) -> Mesh:
	var base := ModelLib.mesh_of(PROPS["lantern"])
	if base == null or not night:
		return base
	if _lantern_night == null:
		var am := (base as ArrayMesh).duplicate() as ArrayMesh
		if am.get_surface_count() > 1:
			am.surface_set_material(1, lantern_glass(true))
		_lantern_night = am
	return _lantern_night

## Many lanterns as one MultiMesh (swap .multimesh.mesh with lantern_mesh() at night).
static func lantern_batch(parent: Node3D, xforms: Array) -> MultiMeshInstance3D:
	var mesh := lantern_mesh(false)
	if mesh == null or xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi

## A lantern hanging at p (scaled), as a transform for lantern_batch().
static func lantern_at(p: Vector3, scale: float = 1.0) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * scale), p)
