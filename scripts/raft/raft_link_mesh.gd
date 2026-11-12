class_name RaftLinkMesh
extends RefCounted
## The raft's chain link: a stadium-shaped loop with its long axis on local Y, lying in the XY plane
## (thickness along Z). The stud variant adds the cross-bar of anchor chain. Also the shared
## rust-and-wet material for every link, loose chain and trailing end.

const STRAIGHT := 0.2
const BEND := 0.16
const BEND_STEPS := 8
const TUBE_STEPS := 8

static var _meshes := {}
static var _material: StandardMaterial3D


## Distance between consecutive link centres in a strand: the inner length of the loop.
static func pitch(wire: float) -> float:
	return STRAIGHT + 2.0 * BEND - 2.0 * wire


## Full width and thickness of an on-edge or flat link.
static func width(wire: float) -> float:
	return 2.0 * (BEND + wire)


static func link_mesh(wire: float, studded: bool) -> ArrayMesh:
	var key := "%s_%s" % [wire, studded]
	if _meshes.has(key):
		return _meshes[key]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centres: Array[Vector3] = []
	var outwards: Array[Vector3] = []
	for half in 2:
		var cap_y := STRAIGHT * 0.5 if half == 0 else -STRAIGHT * 0.5
		for step in BEND_STEPS + 1:
			var angle := PI * (half + float(step) / BEND_STEPS)
			var out := Vector3(cos(angle), sin(angle), 0.0)
			centres.append(Vector3(0.0, cap_y, 0.0) + out * BEND)
			outwards.append(out)
	var side_axes: Array[Vector3] = []
	side_axes.resize(centres.size())
	side_axes.fill(Vector3(0, 0, 1))
	_add_tube(surface, centres, outwards, side_axes, wire, true, 0.0)
	if studded:
		var bar_centres: Array[Vector3] = []
		var bar_up: Array[Vector3] = []
		var bar_side: Array[Vector3] = []
		for step in 5:
			bar_centres.append(Vector3(lerpf(-BEND, BEND, step / 4.0), 0.0, 0.0))
			bar_up.append(Vector3(0, 1, 0))
			bar_side.append(Vector3(0, 0, 1))
		_add_tube(surface, bar_centres, bar_up, bar_side, wire * 0.85, false, 2.0)
	surface.generate_tangents()
	var mesh := surface.commit()
	_meshes[key] = mesh
	return mesh


## One ring of `TUBE_STEPS + 1` vertices per centre; `outward` and `side` span each ring's plane.
static func _add_tube(surface: SurfaceTool, centres: Array[Vector3], outwards: Array[Vector3], sides: Array[Vector3], wire: float, closed: bool, v_offset: float) -> void:
	var rings := centres.size()
	var ring_total := rings + (1 if closed else 0)
	for ring in ring_total:
		var source := ring % rings
		for step in TUBE_STEPS + 1:
			var theta := TAU * step / TUBE_STEPS
			var normal := outwards[source] * cos(theta) + sides[source] * sin(theta)
			surface.set_normal(normal)
			surface.set_uv(Vector2(float(step) / TUBE_STEPS, v_offset + float(ring) / rings * 2.0))
			surface.add_vertex(centres[source] + normal * wire)
	var columns := TUBE_STEPS + 1
	for ring in ring_total - 1:
		for step in TUBE_STEPS:
			var a := ring * columns + step
			var b := (ring + 1) * columns + step
			surface.add_index(a)
			surface.add_index(a + 1)
			surface.add_index(b + 1)
			surface.add_index(a)
			surface.add_index(b + 1)
			surface.add_index(b)


static func material() -> StandardMaterial3D:
	if _material != null:
		return _material
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.metallic = 0.85
	_material.roughness = 1.0
	_material.roughness_texture = _noise_texture(false)
	_material.normal_enabled = true
	_material.normal_texture = _noise_texture(true)
	_material.normal_scale = 0.8
	_material.uv1_scale = Vector3(1.0, 3.0, 1.0)
	return _material


static func _noise_texture(as_normal: bool) -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.045
	noise.fractal_octaves = 4
	noise.seed = 11
	var size := 128
	var height := noise.get_seamless_image(size, size)
	height.convert(Image.FORMAT_L8)
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var here := height.get_pixel(x, y).r
			if as_normal:
				var dx := height.get_pixel((x + 1) % size, y).r - height.get_pixel((x - 1 + size) % size, y).r
				var dy := height.get_pixel(x, (y + 1) % size).r - height.get_pixel(x, (y - 1 + size) % size).r
				var normal := Vector3(-dx * 6.0, -dy * 6.0, 1.0).normalized()
				image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5))
			else:
				var rough := lerpf(0.4, 0.95, here)
				image.set_pixel(x, y, Color(rough, rough, rough))
	return ImageTexture.create_from_image(image)
