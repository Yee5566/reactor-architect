class_name VisualShaders
extends RefCounted
## Lightweight GL Compatibility (WebGL 2.0 & Desktop) procedural shaders for water ripples, glow, and billboard signboards.

static var _pool_water_mat: ShaderMaterial
static var _signboard_shader: Shader


static func get_reactor_pool_water_material() -> ShaderMaterial:
	if _pool_water_mat != null:
		return _pool_water_mat

	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.10, 0.54, 0.76, 0.62);
uniform vec4 deep_color : source_color = vec4(0.04, 0.28, 0.50, 0.76);
uniform vec4 caustic_color : source_color = vec4(0.46, 0.88, 0.98, 1.0);
uniform float wave_speed = 1.25;
uniform float cherenkov_boost = 0.0;

void fragment() {
	vec2 uv = UV * 12.0;
	float w1 = sin(uv.x * 2.4 + TIME * wave_speed) * cos(uv.y * 2.1 - TIME * wave_speed * 0.8);
	float w2 = sin((uv.x + uv.y) * 3.1 - TIME * wave_speed * 1.15);
	float w3 = cos((uv.x - uv.y * 1.3) * 2.7 + TIME * wave_speed * 0.65);
	float ripple = (w1 + w2 + w3) * 0.333;
	float caustic = smoothstep(0.38, 0.92, ripple * 0.5 + 0.5);

	vec2 centered = UV - vec2(0.5);
	float radial = clamp(length(centered) * 1.85, 0.0, 1.0);
	vec3 base_col = mix(shallow_color.rgb, deep_color.rgb, radial);
	base_col = mix(base_col, caustic_color.rgb, caustic * 0.20);

	// Subtle grid reflection lines
	vec2 grid_uv = abs(fract(UV * 16.0 - 0.5) - 0.5);
	float tile_hint = (1.0 - smoothstep(0.0, 0.06, min(grid_uv.x, grid_uv.y))) * 0.06;
	base_col += vec3(0.06, 0.14, 0.20) * tile_hint;

	float core_glow = (1.0 - smoothstep(0.0, 0.48, length(centered))) * cherenkov_boost;
	ALBEDO = base_col;
	EMISSION = vec3(0.10, 0.70, 0.96) * (caustic * 0.05 + core_glow * 0.70);
	ROUGHNESS = 0.08;
	METALLIC = 0.06;
	ALPHA = mix(shallow_color.a, deep_color.a, radial);
}
"""
	_pool_water_mat = ShaderMaterial.new()
	_pool_water_mat.shader = shader
	return _pool_water_mat


static func create_signboard_plate_material(plate_tex: Texture2D) -> ShaderMaterial:
	## Unshaded Y-billboard or full-billboard placard pushed 4cm back in view space so a co-located Label3D renders razor-sharp in front with zero Z-fighting.
	if _signboard_shader == null:
		_signboard_shader = Shader.new()
		_signboard_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D plate_tex : source_color, filter_linear;

void vertex() {
	// Full camera-facing billboard matching Label3D BILLBOARD_ENABLED (un-foreshortened from isometric angles)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	// Push 10 cm behind the co-located Label3D in view space (-Z is away from camera)
	VERTEX.z -= 0.10;
}

void fragment() {
	vec4 tex = texture(plate_tex, UV);
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _signboard_shader
	mat.set_shader_parameter("plate_tex", plate_tex)
	return mat
