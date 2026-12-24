class_name ProceduralTextures
extends RefCounted
## High-clarity runtime procedural textures for refined Q-style industrial visuals with zero external bloat.

static var _cache: Dictionary = {}


static func get_floor_tile_texture(base_col: Color, grout_col: Color) -> ImageTexture:
	var key := "tile256_%s_%s" % [base_col.to_html(), grout_col.to_html()]
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var size := 256
	var half := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var bevel_hi := base_col.lightened(0.08)
	var bevel_lo := base_col.darkened(0.09)
	var rivet_col := grout_col.darkened(0.14)

	for y in range(size):
		var ly := y % half
		for x in range(size):
			var lx := x % half
			if lx < 3 or ly < 3 or lx >= half - 2 or ly >= half - 2:
				img.set_pixel(x, y, grout_col)
			elif lx < 6 or ly < 6:
				img.set_pixel(x, y, bevel_hi)
			elif lx >= half - 5 or ly >= half - 5:
				img.set_pixel(x, y, bevel_lo)
			elif (lx == 10 or lx == half - 10) and (ly == 10 or ly == half - 10):
				img.set_pixel(x, y, rivet_col)
			else:
				var grain := sin(float(x) * 0.25) * cos(float(y) * 0.25) * 0.018
				var c := Color(
					clampf(base_col.r + grain, 0.0, 1.0),
					clampf(base_col.g + grain, 0.0, 1.0),
					clampf(base_col.b + grain, 0.0, 1.0),
					1.0
				)
				img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_wall_panel_texture() -> ImageTexture:
	## Cleanroom architectural steel wall cladding with vertical expansion seams and lower wainscot band.
	var key := "wall_panel_256"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var upper := Color(0.80, 0.84, 0.89, 1.0)
	var lower := Color(0.58, 0.64, 0.72, 1.0)
	var stripe := Color(0.20, 0.48, 0.74, 1.0)
	var seam := Color(0.46, 0.52, 0.60, 1.0)
	var hi := Color(0.88, 0.91, 0.95, 1.0)

	for y in range(size):
		for x in range(size):
			var lx := x % 64
			var col := upper
			if y >= 184:
				col = lower
			elif y >= 174 and y < 184:
				col = stripe
			elif y >= 170 and y < 174:
				col = hi
			if lx == 0 or lx == 63:
				col = seam
			elif lx == 1 and y < 170:
				col = hi
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_signboard_plate_texture(accent_col: Color) -> ImageTexture:
	## High-contrast industrial placard: dark slate bezel, vibrant fuel-color header bar, warm ivory body.
	var key := "signboard_%s" % accent_col.to_html()
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var bezel := Color(0.11, 0.15, 0.22, 0.98)
	var inner_border := Color(0.72, 0.78, 0.85, 1.0)
	var plate := Color(0.95, 0.97, 0.99, 0.99)
	var plate_bottom := Color(0.89, 0.93, 0.97, 0.99)
	var r := 14

	for y in range(h):
		for x in range(w):
			# Rounded rectangle mask
			var cx := clampi(x, r, w - 1 - r)
			var cy := clampi(y, r, h - 1 - r)
			var dist_sq := (x - cx) * (x - cx) + (y - cy) * (y - cy)
			if dist_sq > r * r:
				continue
			if dist_sq >= (r - 4) * (r - 4) or x < 5 or x >= w - 5 or y < 5 or y >= h - 5:
				img.set_pixel(x, y, bezel)
			elif y < 19:
				img.set_pixel(x, y, accent_col)
			elif y == 19 or y == 20:
				img.set_pixel(x, y, accent_col.darkened(0.25))
			elif x == 5 or x == w - 6 or y == h - 6:
				img.set_pixel(x, y, inner_border)
			else:
				var t := float(y - 20) / float(h - 26)
				img.set_pixel(x, y, plate.lerp(plate_bottom, t))

	# Corner mounting bolts
	var bolt_col := Color(0.55, 0.62, 0.70, 1.0)
	for bx: int in [14, w - 15]:
		for by: int in [h - 14]:
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					if dx * dx + dy * dy <= 5:
						img.set_pixel(bx + dx, by + dy, bolt_col)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_hazard_stripe_texture() -> ImageTexture:
	var key := "hazard_stripes"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var yellow := Color(0.92, 0.73, 0.14, 1.0)
	var dark := Color(0.15, 0.18, 0.22, 1.0)
	for y in range(size):
		for x in range(size):
			var band := ((x + y) / 16) % 2
			if x < 3 or x >= size - 3:
				img.set_pixel(x, y, dark)
			else:
				img.set_pixel(x, y, yellow if band == 0 else dark)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_metal_tread_texture() -> ImageTexture:
	var key := "metal_tread_128"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var base := Color(0.45, 0.51, 0.58, 1.0)
	var ridge := Color(0.66, 0.72, 0.79, 1.0)
	var seam := Color(0.28, 0.33, 0.39, 1.0)
	img.fill(base)
	for y in range(size):
		for x in range(size):
			if x < 2 or y < 2 or x == 64 or y == 64:
				img.set_pixel(x, y, seam)
				continue
			var lx := x % 16
			var ly := y % 16
			if ((lx + ly >= 6 and lx + ly <= 9) and lx >= 3 and lx <= 12 and ly >= 3 and ly <= 12):
				img.set_pixel(x, y, ridge)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_fuel_pin_grid_texture() -> ImageTexture:
	## High-detail grayscale albedo mask multiplied by material albedo_color to depict individual fuel rods & Zircaloy spacer grids.
	var key := "fuel_pin_grid_256"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var groove := Color(0.32, 0.35, 0.40, 1.0)
	var spacer_hi := Color(0.90, 0.93, 0.96, 1.0)
	var spacer_lo := Color(0.58, 0.62, 0.68, 1.0)

	for y in range(size):
		var is_spacer := (y >= 54 and y <= 68) or (y >= 120 and y <= 134) or (y >= 186 and y <= 200)
		for x in range(size):
			var col_mod := x % 32
			if is_spacer:
				if y == 54 or y == 68 or y == 120 or y == 134 or y == 186 or y == 200 or col_mod == 0:
					img.set_pixel(x, y, spacer_lo)
				else:
					img.set_pixel(x, y, spacer_hi)
			else:
				if col_mod <= 4 or col_mod >= 28:
					img.set_pixel(x, y, groove)
				else:
					var norm := (float(col_mod) - 16.0) / 12.0
					var cyl_shade := clampf(1.0 - norm * norm * 0.42, 0.52, 1.0)
					img.set_pixel(x, y, Color(cyl_shade, cyl_shade, cyl_shade, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_fuel_top_cap_texture() -> ImageTexture:
	## 5x5 miniature fuel pin cap matrix seen when viewing assemblies from above.
	var key := "fuel_top_cap"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var plate := Color(0.22, 0.27, 0.34, 1.0)
	var pin := Color(0.86, 0.90, 0.95, 1.0)
	var guide := Color(0.46, 0.76, 0.96, 1.0)
	img.fill(plate)
	for gy in range(5):
		for gx in range(5):
			var cx := 10 + gx * 11
			var cy := 10 + gy * 11
			var is_guide := ((gx == 1 or gx == 3) and (gy == 1 or gy == 3)) or (gx == 2 and gy == 2)
			var col := guide if is_guide else pin
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if dx * dx + dy * dy <= 10:
						img.set_pixel(cx + dx, cy + dy, col)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_console_screen_texture() -> ImageTexture:
	var key := "console_screen"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var w := 128
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bg := Color(0.05, 0.12, 0.20, 1.0)
	var grid := Color(0.11, 0.25, 0.38, 1.0)
	var trace := Color(0.24, 0.95, 0.68, 1.0)
	var trace2 := Color(0.32, 0.78, 1.0, 1.0)
	img.fill(bg)
	for y in range(h):
		for x in range(w):
			if x % 16 == 0 or y % 16 == 0:
				img.set_pixel(x, y, grid)
	for x in range(6, w - 6):
		var y1 := int(34.0 - sin(float(x) * 0.12) * 12.0 - float(x) * 0.08)
		var y2 := int(44.0 - cos(float(x) * 0.09) * 8.0)
		for dy in [-1, 0, 1]:
			if y1 + dy >= 2 and y1 + dy < h - 2:
				img.set_pixel(x, y1 + dy, trace)
			if y2 + dy >= 2 and y2 + dy < h - 2:
				img.set_pixel(x, y2 + dy, trace2)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_mimic_board_texture() -> ImageTexture:
	## Stylized SMR Primary -> Steam Generator -> Turbine -> Generator schematic board for Control Room wall.
	var key := "mimic_board"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bg := Color(0.04, 0.09, 0.15, 1.0)
	var grid := Color(0.08, 0.18, 0.27, 1.0)
	var primary := Color(0.18, 0.84, 1.0, 1.0)
	var steam := Color(1.0, 0.74, 0.22, 1.0)
	var core_col := Color(0.98, 0.44, 0.26, 1.0)
	var gen_col := Color(0.32, 0.92, 0.56, 1.0)
	img.fill(bg)
	for y in range(h):
		for x in range(w):
			if x % 16 == 0 or y % 16 == 0:
				img.set_pixel(x, y, grid)
	for y in range(24, 104):
		for x in range(30, 74):
			if x <= 31 or x >= 72 or y <= 25 or y >= 102:
				img.set_pixel(x, y, primary)
			elif x >= 40 and x <= 64 and y >= 64 and y <= 94:
				img.set_pixel(x, y, core_col)
	for x in range(74, 144):
		for dy in [0, 1, 2]:
			img.set_pixel(x, 38 + dy, steam)
			img.set_pixel(x, 88 + dy, primary)
	for y in range(32, 96):
		for x in range(144, 186):
			var half := 10 + int(float(x - 144) * 0.45)
			if absi(y - 64) <= half:
				img.set_pixel(x, y, steam.darkened(0.22))
	for y in range(40, 88):
		for x in range(196, 238):
			var dx := x - 217
			var dy := y - 64
			if dx * dx + dy * dy <= 340:
				img.set_pixel(x, y, gen_col)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
