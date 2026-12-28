extends Node3D
# Shared decoration for every place: ground and water shaders, grass MultiMesh,
# fixed-seed scatter, story items with fallback shapes, fields, edge trees, fences,
# dust, smoke, birds, ripples and small movements.

const Models = preload("res://scripts/models.gd")

const EARTH_SHADER := """
shader_type spatial;
uniform vec3 c1 : source_color = vec3(0.56, 0.44, 0.3);
uniform vec3 c2 : source_color = vec3(0.48, 0.37, 0.25);
uniform vec3 c3 : source_color = vec3(0.62, 0.5, 0.35);
uniform vec3 c4 : source_color = vec3(0.52, 0.4, 0.27);
uniform vec3 green_col : source_color = vec3(0.32, 0.44, 0.22);
uniform vec3 green_col2 : source_color = vec3(0.4, 0.52, 0.26);
uniform sampler2D green_mask : filter_linear, repeat_disable;
uniform vec2 area_pos = vec2(-22.0, -20.0);
uniform vec2 area_size = vec2(44.0, 42.0);
varying vec2 lpos;
void vertex() {
	lpos = VERTEX.xz;
}
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float n1 = noise(lpos * 0.18);
	float n2 = noise(lpos * 0.45 + 7.0);
	float n3 = noise(lpos * 0.3 + 3.0);
	vec3 col = mix(c1, c2, smoothstep(0.3, 0.7, n1));
	col = mix(col, c3, smoothstep(0.45, 0.8, n2) * 0.55);
	col = mix(col, c4, smoothstep(0.55, 0.9, n3) * 0.45);
	vec2 uv = (lpos - area_pos) / area_size;
	float g = texture(green_mask, uv).r;
	vec3 grass = mix(green_col, green_col2, noise(lpos * 0.7 + 2.0));
	col = mix(col, grass, smoothstep(0.3, 0.72, g));
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
"""

const PATH_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform vec3 path_color : source_color = vec3(0.74, 0.65, 0.5);
uniform vec3 edge_color : source_color = vec3(0.6, 0.5, 0.36);
varying vec2 uv;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	uv = UV;
}
void fragment() {
	float edge = 1.0 - abs(uv.x * 2.0 - 1.0);
	float wob = noise(vec2(uv.y * 5.0, 3.0)) * 0.35;
	float a = smoothstep(0.0, 0.42, edge + wob - 0.16);
	vec3 col = mix(edge_color, path_color, smoothstep(0.08, 0.62, edge));
	col *= 0.9 + 0.18 * noise(uv * vec2(4.0, 22.0));
	ALBEDO = col;
	ALPHA = a;
	ROUGHNESS = 1.0;
}
"""

const BANK_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 mud : source_color = vec3(0.34, 0.26, 0.18);
uniform vec3 earth : source_color = vec3(0.64, 0.53, 0.39);
varying vec2 uv;
void vertex() {
	uv = UV;
}
void fragment() {
	float t = clamp(uv.x, 0.0, 1.0);
	vec3 col = mix(mud, earth, smoothstep(0.0, 0.75, t));
	col *= 0.92 + 0.12 * sin(uv.y * 40.0);
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 deep : source_color = vec3(0.05, 0.26, 0.3);
uniform vec3 pale : source_color = vec3(0.25, 0.5, 0.48);
uniform vec3 shine : source_color = vec3(0.9, 0.98, 0.9);
varying vec2 uv;
varying vec3 wpos;
void vertex() {
	uv = UV;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float d = 1.0 - abs(uv.x * 2.0 - 1.0);
	vec3 col = mix(pale, deep, smoothstep(0.0, 0.75, d));
	float a = sin(wpos.x * 1.7 + TIME * 1.3 + sin(wpos.z * 2.1) * 1.2);
	float b = sin(wpos.x * 3.3 - TIME * 0.9 + wpos.z * 2.6);
	float wave = a * 0.5 + b * 0.5;
	float spark = smoothstep(0.7, 0.98, wave) * (0.35 + 0.65 * d);
	col = mix(col, pale * 1.15, 0.18 + 0.12 * wave);
	col = mix(col, shine, spark * 0.8);
	ALBEDO = col;
}
"""

const GRASS_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float sway = 0.1;
uniform float mesh_height = 0.5;
varying vec3 vcol;
void vertex() {
	vcol = COLOR.rgb;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = clamp(VERTEX.y / mesh_height, 0.0, 1.0);
	VERTEX.x += sin(TIME * 2.0 + origin.x * 1.1 + origin.z * 1.5) * sway * h;
	VERTEX.z += cos(TIME * 1.7 + origin.x * 0.8 + origin.z * 0.6) * sway * 0.6 * h;
}
void fragment() {
	ALBEDO = vcol * tint;
	ROUGHNESS = 1.0;
}
"""

var model_dir := "res://models/"
var area := Rect2(-20, -18, 40, 38)
var blocked: Array = []
var clear: Array = []
var clear_radius := 1.9
var foreground: Array = []
var rng := RandomNumberGenerator.new()
var sway_nodes: Array = []
var hens: Array = []
var birds: Array = []
var ripples: Array = []
var boats: Array = []
var lamps: Array = []
var occluders: Array = []
var green_mask: ImageTexture = null
var mask_img: Image = null
var green_ratio := 0.0
var water_y := -0.18
var t := 0.0

func setup(area_rect: Rect2, blocked_rects: Array, clear_points: Array, dir := "res://models/") -> void:
	area = area_rect
	blocked = blocked_rects
	clear = clear_points
	model_dir = dir
	rng.seed = 7

# --- Materials and masks ---

static func _hash1(v: float) -> float:
	return fposmod(sin(v * 127.1) * 43758.5453, 1.0)

static func _noise2(x: float, y: float) -> float:
	var ix := floorf(x)
	var iy := floorf(y)
	var fx := x - ix
	var fy := y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := _hash1(ix * 57.0 + iy * 131.0)
	var b := _hash1((ix + 1.0) * 57.0 + iy * 131.0)
	var c := _hash1(ix * 57.0 + (iy + 1.0) * 131.0)
	var d := _hash1((ix + 1.0) * 57.0 + (iy + 1.0) * 131.0)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)

func make_green_mask(green_zones: Array, bare_zones: Array, seed := 3) -> void:
	# green_zones: [[Vector2 pos, radius, weight], ...]; bare_zones: [[Rect2, strength], ...]
	var n := 96
	mask_img = Image.create(n, n, false, Image.FORMAT_L8)
	var raw := PackedFloat32Array()
	raw.resize(n * n)
	for iy in n:
		for ix in n:
			var p := area.position + Vector2((float(ix) + 0.5) / n * area.size.x, (float(iy) + 0.5) / n * area.size.y)
			var s := 0.0
			for g in green_zones:
				var gp: Vector2 = g[0]
				var rad: float = g[1]
				var d := p.distance_to(gp)
				if d < rad * 2.2:
					s += float(g[2]) * exp(-(d * d) / (rad * rad * 0.9))
			s += (_noise2(p.x * 0.22 + seed, p.y * 0.22 + seed * 2.0) - 0.5) * 0.7
			for b in bare_zones:
				var r: Rect2 = b[0]
				if r.has_point(p):
					s -= float(b[1])
				elif r.grow(1.2).has_point(p):
					s -= float(b[1]) * 0.35
			raw[iy * n + ix] = s
	var sorted := raw.duplicate()
	sorted.sort()
	var thr: float = sorted[int(sorted.size() * 0.55)]
	var count := 0
	for iy in n:
		for ix in n:
			var v := smoothstep(thr - 0.18, thr + 0.18, raw[iy * n + ix])
			mask_img.set_pixel(ix, iy, Color(v, v, v, 1.0))
			if v > 0.5:
				count += 1
	green_ratio = float(count) / float(n * n)
	green_mask = ImageTexture.create_from_image(mask_img)

func _mask_at(x: float, z: float) -> float:
	if mask_img == null:
		return 0.0
	var u := (x - area.position.x) / area.size.x
	var v := (z - area.position.y) / area.size.y
	if u < 0.0 or u >= 1.0 or v < 0.0 or v >= 1.0:
		return 0.0
	return mask_img.get_pixel(int(u * mask_img.get_width()), int(v * mask_img.get_height())).r

func earth_material(c1: Color, c2: Color, c3: Color, c4: Color, green_col := Color(0.32, 0.44, 0.22)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = EARTH_SHADER
	m.shader = sh
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	m.set_shader_parameter("c3", c3)
	m.set_shader_parameter("c4", c4)
	m.set_shader_parameter("green_col", green_col)
	m.set_shader_parameter("green_col2", green_col.lightened(0.12))
	m.set_shader_parameter("green_mask", green_mask)
	m.set_shader_parameter("area_pos", area.position)
	m.set_shader_parameter("area_size", area.size)
	return m

static func water_material(deep: Color, pale: Color, shine: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SHADER
	m.shader = sh
	m.set_shader_parameter("deep", deep)
	m.set_shader_parameter("pale", pale)
	m.set_shader_parameter("shine", shine)
	return m

static func path_material(color: Color, edge: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = PATH_SHADER
	m.shader = sh
	m.set_shader_parameter("path_color", color)
	m.set_shader_parameter("edge_color", edge)
	return m

static func river_z(x: float, center: float, amp: float, freq: float) -> float:
	return center + amp * sin(x * freq) + amp * 0.45 * sin(x * freq * 2.3 + 1.0)

func add_occluder(node: Node3D, radius: float) -> void:
	if node != null:
		occluders.append({"node": node, "radius": radius, "alpha": 0.0})

func add_path(points: Array, width: float, color: Color, seed := 1, footprints := true) -> void:
	var rngp := RandomNumberGenerator.new()
	rngp.seed = seed
	var pts: Array = []
	for i in points.size() - 1:
		var p0: Vector2 = points[maxi(0, i - 1)]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[i + 1]
		var p3: Vector2 = points[mini(points.size() - 1, i + 2)]
		for k in 8:
			var tt := float(k) / 8.0
			var q := 0.5 * ((2.0 * p1) + (-p0 + p2) * tt + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * tt * tt + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * tt * tt * tt)
			pts.append(q)
	pts.append(points[points.size() - 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dist := 0.0
	var centers: Array = []
	var dirs: Array = []
	for i in pts.size():
		var p: Vector2 = pts[i]
		var prev: Vector2 = pts[maxi(0, i - 1)]
		var next: Vector2 = pts[mini(pts.size() - 1, i + 1)]
		var tan := next - prev
		if tan.length() < 0.001:
			tan = Vector2(0, 1)
		tan = tan.normalized()
		var nrm := Vector2(-tan.y, tan.x)
		if i > 0:
			dist += p.distance_to(pts[i - 1])
		var w := width * (0.86 + 0.28 * _hash1(dist * 0.35 + float(seed)))
		var l := p + nrm * w * 0.5
		var r := p - nrm * w * 0.5
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, dist * 0.5))
		st.add_vertex(Vector3(l.x, 0.03, l.y))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, dist * 0.5))
		st.add_vertex(Vector3(r.x, 0.03, r.y))
		centers.append(p)
		dirs.append(tan)
	for i in pts.size() - 1:
		var a := i * 2
		for idx in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
			st.add_index(idx)
	var mi := MeshInstance3D.new()
	mi.name = "Path"
	mi.mesh = st.commit()
	mi.material_override = path_material(color, color.darkened(0.22))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if footprints:
		var next_d := 0.4
		var d := 0.0
		var side := 1.0
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(0.3, 0.22, 0.15, 0.5)
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.roughness = 1.0
		for i in range(1, centers.size()):
			d += centers[i].distance_to(centers[i - 1])
			if d >= next_d:
				next_d += 0.85
				var p: Vector2 = centers[i]
				var tan: Vector2 = dirs[i]
				var nrm := Vector2(-tan.y, tan.x)
				var fp := p + nrm * side * 0.2
				side = -side
				var foot := MeshInstance3D.new()
				var fm := BoxMesh.new()
				fm.size = Vector3(0.11, 0.01, 0.26)
				fm.material = fmat
				foot.mesh = fm
				foot.position = Vector3(fp.x, 0.045, fp.y)
				foot.rotation.y = atan2(tan.x, tan.y)
				foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(foot)
	var next_e := 0.8
	var ed := 0.0
	for i in range(1, centers.size()):
		ed += centers[i].distance_to(centers[i - 1])
		if ed >= next_e:
			next_e += 1.7
			var p: Vector2 = centers[i]
			var tan: Vector2 = dirs[i]
			var nrm := Vector2(-tan.y, tan.x)
			var sgn := 1.0 if rngp.randf() < 0.5 else -1.0
			var sp := p + nrm * sgn * (width * 0.5 + rngp.randf_range(0.05, 0.25))
			var rock := make_item("rock_b" if rngp.randf() < 0.5 else "rock_a")
			if rock != null:
				rock.name = "PathStone"
				add_child(rock)
				rock.position = Vector3(sp.x, 0.0, sp.y)
				rock.rotation.y = rngp.randf_range(0.0, TAU)
				rock.scale = Vector3.ONE * rngp.randf_range(0.35, 0.6)

func add_river(center: float, amp: float, freq: float, half_w: float, deep: Color, pale: Color, shine: Color, bank_outer := 0.9) -> MeshInstance3D:
	var x0 := -40.0
	var x1 := 40.0
	var steps := 80
	var wst := SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bst := SurfaceTool.new()
	bst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z_out_n := center - half_w - bank_outer - 0.3
	var z_out_s := center + half_w + bank_outer + 0.3
	var prev := {}
	for i in steps + 1:
		var x := lerpf(x0, x1, float(i) / float(steps))
		var zc := river_z(x, center, amp, freq)
		var hw := half_w + 0.25 * sin(x * 0.27 + 0.5)
		if i > 0:
			var u0 := float(i - 1) / float(steps)
			var u1 := float(i) / float(steps)
			var wv := [
				[Vector3(prev.x, water_y, prev.zc - prev.hw), Vector2(0, u0)],
				[Vector3(prev.x, water_y, prev.zc + prev.hw), Vector2(1, u0)],
				[Vector3(x, water_y, zc - hw), Vector2(0, u1)],
				[Vector3(x, water_y, zc + hw), Vector2(1, u1)],
			]
			for idx in [0, 1, 2, 1, 3, 2]:
				wst.set_normal(Vector3.UP)
				wst.set_uv(wv[idx][1])
				wst.add_vertex(wv[idx][0])
			var n_out_prev := Vector3(prev.x, 0.006, z_out_n)
			var n_in_prev := Vector3(prev.x, water_y, prev.zc - prev.hw)
			var n_out := Vector3(x, 0.006, z_out_n)
			var n_in := Vector3(x, water_y, zc - hw)
			var nq := [[n_out_prev, Vector2(1, u0)], [n_in_prev, Vector2(0, u0)], [n_out, Vector2(1, u1)], [n_in_prev, Vector2(0, u0)], [n_in, Vector2(0, u1)], [n_out, Vector2(1, u1)]]
			for q in nq:
				bst.set_normal(Vector3.UP)
				bst.set_uv(q[1])
				bst.add_vertex(q[0])
			var s_in_prev := Vector3(prev.x, water_y, prev.zc + prev.hw)
			var s_out_prev := Vector3(prev.x, 0.006, z_out_s)
			var s_in := Vector3(x, water_y, zc + hw)
			var s_out := Vector3(x, 0.006, z_out_s)
			var sq := [[s_in_prev, Vector2(0, u0)], [s_out_prev, Vector2(1, u0)], [s_in, Vector2(0, u1)], [s_out_prev, Vector2(1, u0)], [s_out, Vector2(1, u1)], [s_in, Vector2(0, u1)]]
			for q in sq:
				bst.set_normal(Vector3.UP)
				bst.set_uv(q[1])
				bst.add_vertex(q[0])
		prev = {"x": x, "zc": zc, "hw": hw}
	var water := MeshInstance3D.new()
	water.name = "River"
	water.mesh = wst.commit()
	water.material_override = water_material(deep, pale, shine)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	var banks := MeshInstance3D.new()
	banks.name = "RiverBanks"
	banks.mesh = bst.commit()
	var bmat := ShaderMaterial.new()
	var bsh := Shader.new()
	bsh.code = BANK_SHADER
	bmat.shader = bsh
	banks.material_override = bmat
	add_child(banks)
	return water

func add_lotus(pos: Vector3, radius := 0.32) -> void:
	var leaf := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.02
	cm.radial_segments = 10
	cm.material = mat(Color(0.24, 0.46, 0.28))
	leaf.mesh = cm
	leaf.position = Vector3(pos.x, water_y + 0.02, pos.z)
	leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(leaf)
	if _hash1(pos.x * 3.1 + pos.z) > 0.55:
		var fl := sph_mesh(0.07, 0.12, Color(0.95, 0.62, 0.68))
		fl.position = Vector3(pos.x + 0.05, water_y + 0.08, pos.z + 0.04)
		add_child(fl)

func build_hills(positions: Array, color := Color(0.36, 0.46, 0.3)) -> void:
	for i in positions.size():
		var p: Vector3 = positions[i]
		var r := 5.0 + _hash1(float(i) * 3.7) * 4.0
		var h := 2.2 + _hash1(float(i) * 5.1) * 2.2
		var hill := sph_mesh(r, h * 2.0, color.lerp(Color(0.5, 0.42, 0.3), _hash1(float(i) * 7.3) * 0.5))
		hill.name = "Hill"
		hill.position = Vector3(p.x, -h * 0.25, p.z)
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hill)

static func mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	return m

static func box_mesh(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat(color)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi

static func cyl_mesh(rt: float, rb: float, h: float, color: Color, seg := 10) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = rt
	mesh.bottom_radius = rb
	mesh.height = h
	mesh.radial_segments = seg
	mesh.material = mat(color)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi

static func sph_mesh(r: float, h: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = h
	mesh.radial_segments = 10
	mesh.rings = 5
	mesh.material = mat(color)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi

# --- Free-space checks ---

func is_free(x: float, z: float, radius := 0.0) -> bool:
	if not area.has_point(Vector2(x, z)):
		return false
	for r in blocked:
		if (r as Rect2).grow(radius).has_point(Vector2(x, z)):
			return false
	for p in clear:
		if Vector2(x - p.x, z - p.z).length() < clear_radius + radius:
			return false
	return true

func is_free_tall(x: float, z: float, radius := 0.0) -> bool:
	if not is_free(x, z, radius):
		return false
	for r in foreground:
		if (r as Rect2).grow(radius).has_point(Vector2(x, z)):
			return false
	return true

# --- Grass MultiMesh: dense clusters of thin blades ---

func _grass_mesh() -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rngg := RandomNumberGenerator.new()
	rngg.seed = 21
	for b in 48:
		var ang := rngg.randf_range(0.0, TAU)
		var rad := sqrt(rngg.randf()) * 0.36
		var base := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var face := rngg.randf_range(0.0, PI)
		var right := Vector3(cos(face), 0, sin(face)) * rngg.randf_range(0.018, 0.032)
		var h := rngg.randf_range(0.26, 0.62)
		var lean := Vector3(rngg.randf_range(-0.12, 0.12), 0, rngg.randf_range(-0.12, 0.12))
		var c0 := Color(0.3, 0.42, 0.2).lerp(Color(0.42, 0.54, 0.26), rngg.randf())
		var c1 := c0.lightened(0.22)
		var p0 := base - right
		var p1 := base + right
		var p2 := base + right * 0.75 + Vector3(0, h * 0.55, 0) + lean * 0.5
		var p3 := base - right * 0.75 + Vector3(0, h * 0.55, 0) + lean * 0.5
		var p4 := base + right * 0.35 + Vector3(0, h, 0) + lean
		var p5 := base - right * 0.35 + Vector3(0, h, 0) + lean
		for tri in [[p0, p1, p2, c0, c0, c1], [p0, p2, p3, c0, c1, c1], [p3, p2, p4, c1, c1, c1], [p3, p4, p5, c1, c1, c1]]:
			for k in 3:
				st.set_normal(Vector3(0, 1, 0))
				st.set_color(tri[3 + k])
				st.add_vertex(tri[k])
	return [st.commit(), 0.62, Color(1, 1, 1)]

func build_grass(count := 260, tint := Color(1, 1, 1)) -> void:
	var gm := _grass_mesh()
	var mesh: Mesh = gm[0]
	var height: float = gm[1]
	var xforms: Array = []
	var guard := 0
	while xforms.size() < count and guard < count * 30:
		guard += 1
		var x := rng.randf_range(area.position.x, area.end.x)
		var z := rng.randf_range(area.position.y, area.end.y)
		if not is_free(x, z, 0.15):
			continue
		var m := _mask_at(x, z)
		if m < 0.32 and rng.randf() > 0.12:
			continue
		var s := rng.randf_range(0.8, 1.35)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.25), s))
		xforms.append(Transform3D(b, Vector3(x, 0.0, z)))
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass"
	mmi.multimesh = mm
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GRASS_SHADER
	sm.shader = sh
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("mesh_height", height)
	mmi.material_override = sm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

# --- Items ---

func make_item(item_name: String, dir := "") -> Node3D:
	var d := dir if dir != "" else model_dir
	var m := Models.load_model(item_name, d)
	if m != null:
		return m
	return _fallback_item(item_name)

func place_item(item_name: String, pos: Vector3, rot_y := 0.0, scale := 1.0) -> Node3D:
	var node := make_item(item_name)
	if node == null:
		return null
	node.name = "Item_" + item_name
	add_child(node)
	node.position = pos
	node.rotation.y = rot_y
	node.scale = Vector3.ONE * scale
	if item_name in ["palm", "banana", "flower_bush", "tree"]:
		var amp := 0.012 if item_name in ["palm", "banana"] else 0.025
		sway_nodes.append({"node": node, "amp": amp, "speed": rng.randf_range(0.9, 1.6), "phase": rng.randf_range(0.0, TAU), "base": node.rotation})
		if item_name in ["palm", "banana", "tree"]:
			add_occluder(node, 1.6)
	elif item_name == "hen":
		hens.append({"node": node, "head": node.get_node_or_null("Head"), "phase": rng.randf_range(0.0, TAU), "base_y": pos.y})
	elif item_name == "small_boat":
		boats.append({"node": node, "phase": rng.randf_range(0.0, TAU), "base_y": pos.y})
	elif item_name == "diya_lamp":
		var light := node.find_child("FlameLight", true, false) as OmniLight3D
		if light != null:
			lamps.append({"light": light, "phase": rng.randf_range(0.0, TAU)})
	return node

func _fallback_item(item_name: String) -> Node3D:
	var root := Node3D.new()
	match item_name:
		"flower_bush":
			var bush := sph_mesh(0.38, 0.6, Color(0.32, 0.5, 0.26))
			bush.position.y = 0.28
			root.add_child(bush)
			for i in 3:
				var col: Color = [Color(0.95, 0.72, 0.25), Color(0.9, 0.45, 0.35), Color(0.95, 0.9, 0.75)][i]
				var fl := sph_mesh(0.09, 0.18, col)
				fl.position = Vector3(cos(i * 2.1) * 0.22, 0.5 + i * 0.04, sin(i * 2.1) * 0.22)
				root.add_child(fl)
		"rock_a":
			var r := box_mesh(Vector3(0.55, 0.36, 0.48), Color(0.56, 0.53, 0.47))
			r.position.y = 0.16
			r.rotation.y = 0.4
			root.add_child(r)
		"rock_b":
			var r2 := box_mesh(Vector3(0.38, 0.26, 0.52), Color(0.48, 0.45, 0.4))
			r2.position.y = 0.11
			r2.rotation.y = 1.1
			root.add_child(r2)
		"reeds":
			for i in 4:
				var h := 1.0 + i * 0.16
				var reed := box_mesh(Vector3(0.05, h, 0.05), Color(0.42, 0.5, 0.28) if i % 2 == 0 else Color(0.55, 0.5, 0.3))
				reed.position = Vector3((i - 1.5) * 0.12, h * 0.5, (i % 2) * 0.1)
				reed.rotation.z = (i - 1.5) * 0.06
				root.add_child(reed)
		"palm":
			var trunk := box_mesh(Vector3(0.35, 3.4, 0.35), Color(0.45, 0.3, 0.18))
			trunk.position.y = 1.7
			root.add_child(trunk)
			var leaves := box_mesh(Vector3(2.4, 0.4, 2.4), Color(0.34, 0.5, 0.28))
			leaves.position.y = 3.6
			root.add_child(leaves)
		"banana":
			var stem := box_mesh(Vector3(0.3, 1.8, 0.3), Color(0.36, 0.5, 0.26))
			stem.position.y = 0.9
			root.add_child(stem)
			var bl := box_mesh(Vector3(1.8, 0.35, 1.3), Color(0.45, 0.62, 0.3))
			bl.position.y = 1.9
			root.add_child(bl)
		"tree":
			var tr := cyl_mesh(0.22, 0.32, 2.6, Color(0.42, 0.28, 0.16), 8)
			tr.position.y = 1.3
			root.add_child(tr)
			var c1 := sph_mesh(1.5, 2.2, Color(0.3, 0.48, 0.26))
			c1.position.y = 3.4
			root.add_child(c1)
			var c2 := sph_mesh(1.1, 1.7, Color(0.38, 0.56, 0.3))
			c2.position = Vector3(0.7, 3.0, 0.3)
			root.add_child(c2)
		"string_cot":
			var frame := box_mesh(Vector3(1.9, 0.12, 0.95), Color(0.45, 0.3, 0.18))
			frame.position.y = 0.42
			root.add_child(frame)
			var top := box_mesh(Vector3(1.7, 0.08, 0.8), Color(0.82, 0.7, 0.48))
			top.position.y = 0.5
			root.add_child(top)
			for lx in [-0.8, 0.8]:
				for lz in [-0.38, 0.38]:
					var leg := box_mesh(Vector3(0.1, 0.4, 0.1), Color(0.35, 0.22, 0.12))
					leg.position = Vector3(lx, 0.2, lz)
					root.add_child(leg)
		"firewood":
			for i in 5:
				var log := cyl_mesh(0.09, 0.09, 0.9, Color(0.42, 0.28, 0.16), 7)
				log.rotation.z = PI / 2.0
				log.position = Vector3(0, 0.1 + (i / 3) * 0.17, -0.3 + (i % 3) * 0.2 + (i / 3) * 0.1)
				root.add_child(log)
		"hen":
			var body := sph_mesh(0.2, 0.36, Color(0.85, 0.78, 0.62))
			body.position.y = 0.24
			root.add_child(body)
			var head := Node3D.new()
			head.name = "Head"
			head.position = Vector3(0, 0.36, 0.14)
			var hm := sph_mesh(0.1, 0.2, Color(0.9, 0.84, 0.7))
			hm.position = Vector3(0, 0.06, 0.08)
			head.add_child(hm)
			var comb := box_mesh(Vector3(0.05, 0.08, 0.08), Color(0.85, 0.25, 0.2))
			comb.position = Vector3(0, 0.17, 0.08)
			head.add_child(comb)
			var beak := box_mesh(Vector3(0.05, 0.04, 0.1), Color(0.95, 0.7, 0.25))
			beak.position = Vector3(0, 0.04, 0.2)
			head.add_child(beak)
			root.add_child(head)
		"goat":
			var gb := box_mesh(Vector3(0.42, 0.42, 0.85), Color(0.78, 0.74, 0.66))
			gb.position.y = 0.62
			root.add_child(gb)
			var gh := box_mesh(Vector3(0.28, 0.3, 0.36), Color(0.82, 0.78, 0.7))
			gh.position = Vector3(0, 0.86, 0.5)
			root.add_child(gh)
			for hx in [-0.09, 0.09]:
				var horn := box_mesh(Vector3(0.05, 0.22, 0.05), Color(0.45, 0.38, 0.3))
				horn.position = Vector3(hx, 1.08, 0.42)
				horn.rotation.x = -0.3
				root.add_child(horn)
			for lx in [-0.14, 0.14]:
				for lz in [-0.3, 0.3]:
					var leg := box_mesh(Vector3(0.09, 0.45, 0.09), Color(0.62, 0.58, 0.5))
					leg.position = Vector3(lx, 0.22, lz)
					root.add_child(leg)
		"resting_bullock":
			var bb := box_mesh(Vector3(0.85, 0.65, 1.5), Color(0.82, 0.78, 0.7))
			bb.position.y = 0.38
			root.add_child(bb)
			var bh := box_mesh(Vector3(0.42, 0.42, 0.5), Color(0.86, 0.82, 0.74))
			bh.position = Vector3(0, 0.55, 0.95)
			root.add_child(bh)
			for hx in [-0.16, 0.16]:
				var horn := box_mesh(Vector3(0.07, 0.3, 0.07), Color(0.4, 0.34, 0.26))
				horn.position = Vector3(hx, 0.85, 0.9)
				horn.rotation.z = hx * 2.0
				root.add_child(horn)
		"clothes_line":
			for pz in [-1.1, 1.1]:
				var pole := box_mesh(Vector3(0.1, 2.1, 0.1), Color(0.42, 0.28, 0.16))
				pole.position = Vector3(0, 1.05, pz)
				root.add_child(pole)
			var rope := box_mesh(Vector3(0.04, 0.04, 2.3), Color(0.75, 0.68, 0.55))
			rope.position = Vector3(0, 1.95, 0)
			root.add_child(rope)
			var cols := [Color(0.85, 0.4, 0.28), Color(0.95, 0.8, 0.4), Color(0.35, 0.5, 0.65)]
			for i in 3:
				var cloth := box_mesh(Vector3(0.05, 0.75, 0.5), cols[i])
				cloth.position = Vector3(0, 1.55, -0.7 + i * 0.7)
				root.add_child(cloth)
		"basket_grain":
			var basket := cyl_mesh(0.34, 0.26, 0.36, Color(0.62, 0.45, 0.25), 10)
			basket.position.y = 0.18
			root.add_child(basket)
			var grain := sph_mesh(0.28, 0.24, Color(0.92, 0.78, 0.4))
			grain.position.y = 0.38
			root.add_child(grain)
		"diya_lamp":
			var bowl := cyl_mesh(0.16, 0.1, 0.1, Color(0.72, 0.38, 0.22), 8)
			bowl.position.y = 0.05
			root.add_child(bowl)
			var flame := sph_mesh(0.06, 0.16, Color(1.0, 0.75, 0.3))
			flame.position.y = 0.18
			var fmat := StandardMaterial3D.new()
			fmat.albedo_color = Color(1.0, 0.78, 0.35)
			fmat.emission_enabled = true
			fmat.emission = Color(1.0, 0.65, 0.25)
			fmat.emission_energy_multiplier = 2.0
			flame.material_override = fmat
			root.add_child(flame)
			var fl := OmniLight3D.new()
			fl.name = "FlameLight"
			fl.position.y = 0.3
			fl.light_color = Color(1.0, 0.72, 0.4)
			fl.light_energy = 0.9
			fl.omni_range = 2.6
			fl.shadow_enabled = false
			root.add_child(fl)
		"well_pulley":
			for px in [-0.45, 0.45]:
				var post := box_mesh(Vector3(0.12, 1.9, 0.12), Color(0.42, 0.28, 0.16))
				post.position = Vector3(px, 0.95, 0)
				root.add_child(post)
			var bar := cyl_mesh(0.07, 0.07, 1.1, Color(0.35, 0.22, 0.12), 8)
			bar.rotation.z = PI / 2.0
			bar.position.y = 1.75
			root.add_child(bar)
			var rope := box_mesh(Vector3(0.04, 1.1, 0.04), Color(0.8, 0.72, 0.55))
			rope.position.y = 1.15
			root.add_child(rope)
			var bucket := cyl_mesh(0.16, 0.12, 0.26, Color(0.5, 0.35, 0.2), 8)
			bucket.position.y = 0.52
			root.add_child(bucket)
		"signpost":
			var sp := box_mesh(Vector3(0.12, 2.0, 0.12), Color(0.42, 0.28, 0.16))
			sp.position.y = 1.0
			root.add_child(sp)
			var b1 := box_mesh(Vector3(0.95, 0.22, 0.06), Color(0.85, 0.72, 0.48))
			b1.position = Vector3(0.3, 1.65, 0)
			b1.rotation.y = 0.3
			root.add_child(b1)
			var b2 := box_mesh(Vector3(0.85, 0.22, 0.06), Color(0.82, 0.68, 0.44))
			b2.position = Vector3(-0.25, 1.3, 0)
			b2.rotation.y = -0.5
			root.add_child(b2)
		"pots":
			for i in 2:
				var p := cyl_mesh(0.2, 0.14, 0.42, Color(0.72, 0.38, 0.22), 10)
				p.position = Vector3(i * 0.45 - 0.2, 0.21, i * 0.15)
				root.add_child(p)
				var rim := cyl_mesh(0.24, 0.2, 0.08, Color(0.58, 0.3, 0.18), 10)
				rim.position = Vector3(i * 0.45 - 0.2, 0.44, i * 0.15)
				root.add_child(rim)
		"haystack":
			var hay := cyl_mesh(0.3, 0.95, 1.3, Color(0.88, 0.72, 0.36), 10)
			hay.position.y = 0.65
			root.add_child(hay)
			var top := cyl_mesh(0.02, 0.32, 0.55, Color(0.82, 0.66, 0.32), 10)
			top.position.y = 1.55
			root.add_child(top)
		"market_stall":
			for px in [-1.0, 1.0]:
				for pz in [-0.7, 0.7]:
					var post := box_mesh(Vector3(0.1, 2.1, 0.1), Color(0.42, 0.28, 0.16))
					post.position = Vector3(px, 1.05, pz)
					root.add_child(post)
			for i in 4:
				var strip := box_mesh(Vector3(0.55, 0.08, 1.7), Color(0.85, 0.4, 0.25) if i % 2 == 0 else Color(0.95, 0.78, 0.35))
				strip.position = Vector3(-0.82 + i * 0.55, 2.12, 0)
				strip.rotation.z = -0.12
				root.add_child(strip)
			var table := box_mesh(Vector3(1.9, 0.12, 1.2), Color(0.5, 0.34, 0.2))
			table.position.y = 0.8
			root.add_child(table)
			for i in 3:
				var goods := sph_mesh(0.16, 0.26, [Color(0.9, 0.7, 0.3), Color(0.75, 0.3, 0.2), Color(0.4, 0.6, 0.3)][i])
				goods.position = Vector3(-0.55 + i * 0.55, 0.98, 0.1)
				root.add_child(goods)
		"small_boat":
			var hull := box_mesh(Vector3(0.9, 0.3, 2.2), Color(0.5, 0.34, 0.2))
			hull.position.y = 0.12
			root.add_child(hull)
			var bow := box_mesh(Vector3(0.6, 0.26, 0.5), Color(0.45, 0.3, 0.18))
			bow.position = Vector3(0, 0.14, 1.25)
			bow.rotation.y = 0.78
			root.add_child(bow)
			var seat := box_mesh(Vector3(0.8, 0.08, 0.3), Color(0.65, 0.48, 0.28))
			seat.position = Vector3(0, 0.3, 0.2)
			root.add_child(seat)
		_:
			var box := box_mesh(Vector3(0.5, 0.5, 0.5), Color(0.6, 0.5, 0.4))
			box.position.y = 0.25
			root.add_child(box)
	return root

# --- Scatter ---

func scatter_nature(counts := {}) -> void:
	var plan := {
		"flower_bush": 18, "rock_a": 14, "rock_b": 14, "palm": 7, "banana": 7,
	}
	for k in counts:
		plan[k] = counts[k]
	for item_name in plan:
		var want: int = int(plan[item_name])
		var tall: bool = item_name in ["palm", "banana"]
		var radius := 0.5 if not tall else 1.3
		var placed := 0
		var guard := 0
		while placed < want and guard < want * 60:
			guard += 1
			var x := rng.randf_range(area.position.x, area.end.x)
			var z := rng.randf_range(area.position.y, area.end.y)
			if tall:
				if not is_free_tall(x, z, radius):
					continue
			elif not is_free(x, z, radius):
				continue
			if item_name == "flower_bush" and _mask_at(x, z) < 0.3:
				continue
			place_item(item_name, Vector3(x, 0.0, z), rng.randf_range(0.0, TAU), rng.randf_range(0.85, 1.2))
			placed += 1

func scatter_reeds(strips: Array, count := 20) -> void:
	var placed := 0
	var guard := 0
	while placed < count and guard < count * 30:
		guard += 1
		var strip: Rect2 = strips[rng.randi_range(0, strips.size() - 1)]
		var x := rng.randf_range(strip.position.x, strip.end.x)
		var z := rng.randf_range(strip.position.y, strip.end.y)
		var ok := true
		for r in blocked:
			if (r as Rect2).has_point(Vector2(x, z)):
				ok = false
				break
		if not ok:
			continue
		for p in clear:
			if Vector2(x - p.x, z - p.z).length() < clear_radius:
				ok = false
				break
		if not ok:
			continue
		place_item("reeds", Vector3(x, 0.0, z), rng.randf_range(0.0, TAU), rng.randf_range(0.8, 1.25))
		placed += 1

# --- Fields, trees, fences, particles, sky ---

func build_fields(rects: Array, colors: Array) -> void:
	for i in rects.size():
		var r: Rect2 = rects[i]
		var col: Color = colors[i % colors.size()]
		var base := box_mesh(Vector3(r.size.x, 0.04, r.size.y), col.darkened(0.12))
		base.position = Vector3(r.position.x + r.size.x * 0.5, 0.02, r.position.y + r.size.y * 0.5)
		add_child(base)
		var rows := int(r.size.y / 1.1)
		for k in rows:
			var row := box_mesh(Vector3(r.size.x - 0.6, 0.05, 0.45), col.lightened(0.08) if k % 2 == 0 else col)
			row.position = Vector3(r.position.x + r.size.x * 0.5, 0.055, r.position.y + 0.6 + k * 1.1)
			add_child(row)

func build_edge_trees(rects: Array, count := 26) -> void:
	var names := ["palm", "banana", "tree"]
	for i in count:
		var r: Rect2 = rects[i % rects.size()]
		var x := rng.randf_range(r.position.x, r.end.x)
		var z := rng.randf_range(r.position.y, r.end.y)
		var nm: String = names[rng.randi_range(0, names.size() - 1)]
		place_item(nm, Vector3(x, 0.0, z), rng.randf_range(0.0, TAU), rng.randf_range(0.9, 1.35))

func add_fence(a: Vector3, b: Vector3, wood := Color(0.45, 0.3, 0.18)) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.1:
		return
	var along_x := absf(d.x) > absf(d.z)
	var count := int(ceil(length / 2.2))
	for i in count + 1:
		var p := a.lerp(b, float(i) / float(count))
		var post := box_mesh(Vector3(0.16, 1.1, 0.16), wood.darkened(0.2))
		post.position = Vector3(p.x, 0.55, p.z)
		add_child(post)
	var mid := (a + b) * 0.5
	for y in [0.42, 0.82]:
		var size := Vector3(length, 0.1, 0.08) if along_x else Vector3(0.08, 0.1, length)
		var rail := box_mesh(size, wood)
		rail.position = Vector3(mid.x, y, mid.z)
		add_child(rail)

func add_dust(pos: Vector3, extents: Vector3, amount := 60, color := Color(1.0, 0.9, 0.7, 0.45)) -> void:
	var p := CPUParticles3D.new()
	p.name = "Dust"
	p.amount = amount
	p.lifetime = 10.0
	p.preprocess = 5.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.position = pos
	p.gravity = Vector3(0.06, 0.02, 0.0)
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.08
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.color = color
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	quad.material = m
	p.mesh = quad
	add_child(p)

func add_smoke(pos: Vector3, amount := 14) -> void:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = amount
	p.lifetime = 4.5
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.15
	p.position = pos
	p.direction = Vector3(0.15, 1, 0)
	p.spread = 12.0
	p.gravity = Vector3(0.05, 0.22, 0.0)
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.45
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.color = Color(0.9, 0.88, 0.85, 0.4)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.9, 0.88, 0.85, 0.4)
	quad.material = m
	p.mesh = quad
	add_child(p)

func add_birds(count := 5, sky := Rect2(-22, -20, 44, 40), height := 10.5) -> void:
	for i in count:
		var bird := Node3D.new()
		bird.name = "Bird"
		var col := Color(0.16, 0.13, 0.12)
		var wl := box_mesh(Vector3(0.5, 0.04, 0.16), col)
		wl.position.x = -0.25
		bird.add_child(wl)
		var wr := box_mesh(Vector3(0.5, 0.04, 0.16), col)
		wr.position.x = 0.25
		bird.add_child(wr)
		add_child(bird)
		bird.position = Vector3(rng.randf_range(sky.position.x, sky.end.x), height + rng.randf_range(-0.6, 0.8), rng.randf_range(sky.position.y, sky.end.y))
		var dir := Vector3(1, 0, rng.randf_range(-0.35, 0.35)).normalized()
		bird.rotation.y = atan2(dir.x, dir.z) - PI / 2.0
		birds.append({"node": bird, "wl": wl, "wr": wr, "speed": rng.randf_range(2.2, 3.4), "dir": dir, "phase": rng.randf_range(0.0, TAU), "sky": sky})

func add_ripples(positions: Array) -> void:
	for pos in positions:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.22
		mesh.outer_radius = 0.28
		mesh.rings = 12
		mesh.ring_segments = 6
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.85, 0.95, 1.0, 0.4)
		mesh.material = m
		var mi := MeshInstance3D.new()
		mi.name = "Ripple"
		mi.mesh = mesh
		mi.position = pos
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		ripples.append({"node": mi, "mat": m, "phase": rng.randf_range(0.0, 1.0)})

func _process(delta: float) -> void:
	t += delta
	for s in sway_nodes:
		var n: Node3D = s.node
		if n == null:
			continue
		var base: Vector3 = s.base
		n.rotation.z = base.z + sin(t * s.speed + s.phase) * s.amp
		n.rotation.x = base.x + cos(t * s.speed * 0.8 + s.phase) * s.amp * 0.6
	for h in hens:
		var head: Node3D = h.head
		if head == null:
			continue
		var p := 0.5 + 0.5 * sin(t * 2.2 + h.phase)
		var peck := smoothstep(0.55, 0.95, p)
		head.rotation.x = peck * 1.1
		h.node.position.y = h.base_y - peck * 0.02
	for b in boats:
		var bn: Node3D = b.node
		if bn == null:
			continue
		bn.position.y = b.base_y + sin(t * 1.4 + b.phase) * 0.04
		bn.rotation.z = sin(t * 1.1 + b.phase) * 0.04
		bn.rotation.x = cos(t * 0.9 + b.phase) * 0.03
	for l in lamps:
		var light: OmniLight3D = l.light
		if light != null:
			light.light_energy = 0.85 + 0.25 * sin(t * 9.0 + l.phase) + 0.1 * sin(t * 23.0 + l.phase)
	for bd in birds:
		var bn2: Node3D = bd.node
		if bn2 == null:
			continue
		var dir: Vector3 = bd.dir
		bn2.position += dir * bd.speed * delta
		var sky: Rect2 = bd.sky
		if bn2.position.x > sky.end.x + 4.0:
			bn2.position.x = sky.position.x - 4.0
			bn2.position.z = rng.randf_range(sky.position.y, sky.end.y)
		if bn2.position.z > sky.end.y + 4.0:
			bn2.position.z = sky.position.y - 4.0
		if bn2.position.z < sky.position.y - 4.0:
			bn2.position.z = sky.end.y + 4.0
		var flap := sin(t * 9.0 + bd.phase) * 0.45
		(bd.wl as Node3D).rotation.z = flap
		(bd.wr as Node3D).rotation.z = -flap
	for rp in ripples:
		var rn: MeshInstance3D = rp.node
		if rn == null:
			continue
		var f := fmod(t * 0.28 + rp.phase, 1.0)
		var s := 0.5 + f * 2.2
		rn.scale = Vector3(s, 1.0, s)
		(rp.mat as StandardMaterial3D).albedo_color.a = (1.0 - f) * 0.45
	# Fade trees and roofs that cover the hero.
	var hero := get_tree().get_first_node_in_group("hero") as Node3D
	var hpos := Vector3.ZERO
	var hvis := hero != null and hero.visible
	if hvis:
		hpos = to_local(hero.global_position)
	for oc in occluders:
		var on: Node3D = oc.node
		if on == null:
			continue
		var p := to_local(on.global_position)
		var cover := hvis and p.z > hpos.z + 0.4 and p.z - hpos.z < 7.5 and absf(p.x - hpos.x) < float(oc.radius)
		var want := 0.35 if cover else 0.0
		oc.alpha = lerpf(float(oc.alpha), want, minf(1.0, delta * 7.0))
		for child in on.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).transparency = oc.alpha
