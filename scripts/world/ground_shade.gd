class_name GroundShade
extends RefCounted
## The soft dark patch where a person or a prop meets the ground.
##
## Godot's web renderer (gl_compatibility) has no screen-space ambient occlusion and
## its directional shadow is coarse, so without this every actor floats a finger above
## the paving. One shared 64 px radial texture, one shared material and one shared plane
## serve the whole street, so a patch costs a draw call and nothing else; batched props
## go through MeshBatch.add_shade and cost nothing at all.
##
## Presentation only: never reads or writes game state and draws no random numbers.

const SIZE := 64
## Lifted above the paving (y 0.005-0.006) so the two never fight for the same depth.
const LIFT := 0.014
const TINT := Color(0.10, 0.08, 0.06, 0.46)

static var _texture: Texture2D
static var _material: StandardMaterial3D
static var _mesh: PlaneMesh

## A filled circle fading to nothing at the rim.
static func texture() -> Texture2D:
	if _texture != null:
		return _texture
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var half := SIZE * 0.5
	for y in range(SIZE):
		for x in range(SIZE):
			var dx := (x + 0.5 - half) / half
			var dy := (y + 0.5 - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var a := pow(clampf(1.0 - r, 0.0, 1.0), 1.5)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_texture = ImageTexture.create_from_image(img)
	return _texture

static func material() -> StandardMaterial3D:
	if _material != null:
		return _material
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = TINT
	m.albedo_texture = texture()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Never write depth: the patch lies on the ground and must not clip what stands in it.
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = -1
	_material = m
	return _material

static func mesh() -> PlaneMesh:
	if _mesh == null:
		_mesh = PlaneMesh.new()
		_mesh.size = Vector2.ONE
	return _mesh

## The patch under a person. `width` is its diameter in metres of street, whatever
## scale the actor was spawned at.
static func attach(actor: Node3D, width: float, depth: float = 0.0) -> MeshInstance3D:
	if actor == null:
		return null
	var s := maxf(actor.scale.x, 0.0001)
	var mi := MeshInstance3D.new()
	mi.name = "_shade"
	mi.mesh = mesh()
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(width / s, 1.0, (depth if depth > 0.0 else width) / s)
	mi.position = Vector3(0, LIFT / s, 0)
	actor.add_child(mi)
	return mi

## The same patch for a fixed thing, as a transform for MeshBatch.add_shade.
static func lying_at(pos: Vector3, width: float, depth: float = 0.0) -> Transform3D:
	var basis := Basis.from_scale(Vector3(width, 1.0, depth if depth > 0.0 else width))
	return Transform3D(basis, pos + Vector3(0, LIFT, 0))
