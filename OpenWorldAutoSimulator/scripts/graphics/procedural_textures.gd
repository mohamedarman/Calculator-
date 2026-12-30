class_name ProceduralTextures
extends RefCounted
## Generates seamless tileable PBR texture sets (albedo, normal, roughness) and 1D cinematic
## colour-grading LUTs at runtime using FastNoiseLite — zero external files needed.


static func make_asphalt_set(size: int = 512) -> Dictionary:
	var n_fine: FastNoiseLite = FastNoiseLite.new()
	n_fine.seed = 4101
	n_fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n_fine.frequency = 0.24
	n_fine.fractal_octaves = 4

	var n_med: FastNoiseLite = FastNoiseLite.new()
	n_med.seed = 4102
	n_med.noise_type = FastNoiseLite.TYPE_CELLULAR
	n_med.frequency = 0.045

	var n_crack: FastNoiseLite = FastNoiseLite.new()
	n_crack.seed = 4109
	n_crack.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_crack.frequency = 0.032
	n_crack.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n_crack.fractal_octaves = 3

	var h_arr: PackedFloat32Array = PackedFloat32Array()
	h_arr.resize(size * size)
	var img_a: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var img_r: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)

	for y: int in range(size):
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var v: float = float(y) / float(size)
			var a: float = _tile_noise(n_fine, u, v, 8.0) * 0.5 + 0.5
			var m: float = _tile_noise(n_med, u, v, 4.0) * 0.5 + 0.5
			var c: float = _tile_noise(n_crack, u, v, 4.0) * 0.5 + 0.5
			var crack_mask: float = smoothstep(0.86, 0.96, c)
			var lum: float = clampf(lerpf(0.24, 0.44, a) * lerpf(0.86, 1.12, m) * (1.0 - crack_mask * 0.55), 0.08, 0.65)
			var h: float = clampf(a * 0.72 + m * 0.28 - crack_mask * 0.45, 0.0, 1.0)
			h_arr[y * size + x] = h
			img_a.set_pixel(x, y, Color(lum, lum * 0.99, lum * 1.02, 1.0))
			var rough: float = clampf(lerpf(0.62, 0.92, a) + crack_mask * 0.08, 0.42, 0.98)
			img_r.set_pixel(x, y, Color(rough, rough, rough, 1.0))

	img_a.generate_mipmaps()
	img_r.generate_mipmaps()
	var img_n: Image = _height_to_normal(h_arr, size, 2.4)
	img_n.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(img_a),
		"normal": ImageTexture.create_from_image(img_n),
		"roughness": ImageTexture.create_from_image(img_r),
	}


static func make_rock_set(size: int = 256) -> Dictionary:
	var n1: FastNoiseLite = FastNoiseLite.new()
	n1.seed = 7711
	n1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n1.frequency = 0.08
	n1.fractal_octaves = 4

	var n2: FastNoiseLite = FastNoiseLite.new()
	n2.seed = 7717
	n2.noise_type = FastNoiseLite.TYPE_CELLULAR
	n2.frequency = 0.06

	var h_arr: PackedFloat32Array = PackedFloat32Array()
	h_arr.resize(size * size)
	var img_a: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var img_r: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)

	for y: int in range(size):
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var v: float = float(y) / float(size)
			var f1: float = _tile_noise(n1, u, v, 5.0) * 0.5 + 0.5
			var f2: float = _tile_noise(n2, u, v, 3.0) * 0.5 + 0.5
			var h: float = clampf(f1 * 0.65 + f2 * 0.35, 0.0, 1.0)
			h_arr[y * size + x] = h
			var warm: Color = Color(0.38, 0.35, 0.32, 1.0)
			var moss: Color = Color(0.24, 0.30, 0.21, 1.0)
			var col: Color = warm.lerp(Color(0.58, 0.54, 0.49, 1.0), h).lerp(moss, smoothstep(0.68, 0.92, f2) * 0.32)
			img_a.set_pixel(x, y, col)
			var rv: float = lerpf(0.76, 0.95, 1.0 - f2 * 0.3)
			img_r.set_pixel(x, y, Color(rv, rv, rv, 1.0))

	img_a.generate_mipmaps()
	img_r.generate_mipmaps()
	var img_n: Image = _height_to_normal(h_arr, size, 2.8)
	img_n.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(img_a),
		"normal": ImageTexture.create_from_image(img_n),
		"roughness": ImageTexture.create_from_image(img_r),
	}


static func make_grading_lut(shadows: Color, midtones: Color, highlights: Color, lift: float = 0.0, contrast: float = 1.0) -> ImageTexture:
	# 256x1 1D colour-correction ramp supported directly by Godot Environment.adjustment_color_correction
	var img: Image = Image.create(256, 1, false, Image.FORMAT_RGB8)
	for i: int in range(256):
		var t: float = float(i) / 255.0
		var tc: float = clampf((t - 0.5) * contrast + 0.5 + lift, 0.0, 1.0)
		var tint: Color
		if tc < 0.5:
			tint = shadows.lerp(midtones, tc * 2.0)
		else:
			tint = midtones.lerp(highlights, (tc - 0.5) * 2.0)
		var r: float = clampf(tc * tint.r, 0.0, 1.0)
		var g: float = clampf(tc * tint.g, 0.0, 1.0)
		var b: float = clampf(tc * tint.b, 0.0, 1.0)
		img.set_pixel(i, 0, Color(r, g, b, 1.0))
	return ImageTexture.create_from_image(img)


static func _tile_noise(n: FastNoiseLite, u: float, v: float, freq_scale: float) -> float:
	# Periodic 4D torus trick projected to 3D seamlessly wraps edges at u=0/1 and v=0/1
	var ax: float = u * TAU
	var ay: float = v * TAU
	var r: float = freq_scale
	return n.get_noise_3d(cos(ax) * r, sin(ax) * r, cos(ay) * r + sin(ay) * r * 0.41)


static func _height_to_normal(h: PackedFloat32Array, size: int, strength: float) -> Image:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in range(size):
		var ym: int = (y - 1 + size) % size
		var yp: int = (y + 1) % size
		for x: int in range(size):
			var xm: int = (x - 1 + size) % size
			var xp: int = (x + 1) % size
			var dx: float = (h[y * size + xp] - h[y * size + xm]) * strength
			var dy: float = (h[yp * size + x] - h[ym * size + x]) * strength
			var nv: Vector3 = Vector3(-dx, -dy, 1.0).normalized()
			img.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5, 1.0))
	return img
