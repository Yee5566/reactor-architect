class_name HeatmapRenderer
extends RefCounted
## Pure color-scale mapper for educational core visualization (Blue-Red and colorblind-safe Viridis).
## Supports fixed-range vs auto-range scaling for fair configuration comparison.

enum ColorScale {
	BLUE_RED,
	VIRIDIS,
}

enum DisplayMode {
	FUEL_TYPE,
	RELATIVE_FLUX,
	RELATIVE_POWER,
	TEMPERATURE,
	POWER_BARS_3D,
}

static func sample_color(t_raw: float, scale: ColorScale = ColorScale.VIRIDIS) -> Color:
	var t := clampf(t_raw, 0.0, 1.0)
	if scale == ColorScale.BLUE_RED:
		return _sample_blue_red(t)
	return _sample_viridis(t)


static func normalize_value(val: float, min_v: float, max_v: float) -> float:
	if is_nan(val) or is_inf(val):
		return 0.0
	var span := max_v - min_v
	if span <= 1e-6:
		return 0.5
	return clampf((val - min_v) / span, 0.0, 1.0)


static func _sample_blue_red(t: float) -> Color:
	const STOPS: Array[Color] = [
		Color(0.11, 0.24, 0.72, 1.0),
		Color(0.14, 0.68, 0.88, 1.0),
		Color(0.28, 0.86, 0.48, 1.0),
		Color(0.98, 0.84, 0.22, 1.0),
		Color(0.92, 0.20, 0.16, 1.0),
	]
	return _sample_stops(STOPS, t)


static func _sample_viridis(t: float) -> Color:
	const STOPS: Array[Color] = [
		Color(0.267, 0.005, 0.329, 1.0),
		Color(0.230, 0.322, 0.546, 1.0),
		Color(0.128, 0.567, 0.551, 1.0),
		Color(0.369, 0.789, 0.383, 1.0),
		Color(0.993, 0.906, 0.144, 1.0),
	]
	return _sample_stops(STOPS, t)


static func _sample_stops(stops: Array[Color], t: float) -> Color:
	var scaled := t * float(stops.size() - 1)
	var idx := mini(int(floor(scaled)), stops.size() - 2)
	var frac := scaled - float(idx)
	return stops[idx].lerp(stops[idx + 1], frac)
