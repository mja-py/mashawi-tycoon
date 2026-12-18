class_name Facade
extends RefCounted
## Weathered surfaces for batched imported models (scripts/world/facade.gdshader): one
## ShaderMaterial per source material, cached, so batching still groups by material and
## a street of buildings stays a handful of draw calls. City buildings also get the Gulf
## stone-and-glass treatment. Presentation only.

const SHADER := preload("res://scripts/world/facade.gdshader")
## Material classes of the city kit's palette (tools/make_world_textures.py).
const CLASSES := preload("res://assets/textures/world/buildings-classes.png")
## Model folders whose pale walls become limestone and whose windows become glass.
const STONE_KITS := ["buildings/building-"]

static var _materials := {}

## The weathered material for `mesh` (a part of model `name`), or null to keep the
## model's own material (several materials on one mesh, or not a plain StandardMaterial3D).
static func for_mesh(name: String, mesh: Mesh) -> Material:
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var source := mesh.surface_get_material(0) as StandardMaterial3D
	if source == null or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return null
	for s in range(1, mesh.get_surface_count()):
		if mesh.surface_get_material(s) != source:
			return null
	var stone := 0.0
	for prefix in STONE_KITS:
		if name.begins_with(prefix):
			stone = 1.0
	var key := "%s|%.0f" % [str(source.get_rid()), stone]
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	m.shader = SHADER if source.cull_mode == BaseMaterial3D.CULL_DISABLED else _culled()
	m.set_shader_parameter("palette", source.albedo_texture)
	m.set_shader_parameter("base_color", source.albedo_color)
	m.set_shader_parameter("grain", ModelLib.GRAIN)
	m.set_shader_parameter("grain_scale", ModelLib.GRAIN_SCALE)
	m.set_shader_parameter("stone", stone)
	if stone > 0.0:
		m.set_shader_parameter("classes", CLASSES)
	_materials[key] = m
	return m

static var _culled_shader: Shader

## The same shader culling back faces, for models whose own material did (closed meshes
## then skip their hidden insides, as before).
static func _culled() -> Shader:
	if _culled_shader == null:
		_culled_shader = Shader.new()
		_culled_shader.code = SHADER.code.replace("render_mode cull_disabled;", "render_mode cull_back;")
	return _culled_shader

## Windows light up after dark (0 by day, 1 at night; in between at dusk).
static func set_night(amount: float) -> void:
	for m in _materials.values():
		(m as ShaderMaterial).set_shader_parameter("night", amount)
