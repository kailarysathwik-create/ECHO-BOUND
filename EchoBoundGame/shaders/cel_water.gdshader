shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_opaque;

// Stylized cel-shaded harbor water for Helios City (Vulkan-safe).

uniform vec4 deep_color : source_color = vec4(0.04, 0.24, 0.45, 0.92);
uniform vec4 shallow_color : source_color = vec4(0.14, 0.62, 0.85, 0.88);
uniform vec4 foam_color : source_color = vec4(0.88, 0.96, 1.0, 0.95);
uniform float wave_speed : hint_range(0.05, 3.0, 0.05) = 0.65;
uniform float wave_scale : hint_range(0.01, 1.0, 0.01) = 0.09;
uniform float wave_height : hint_range(0.0, 0.6, 0.02) = 0.14;

varying float v_crest;


void vertex() {
	float w1 = sin(VERTEX.x * wave_scale + TIME * wave_speed);
	float w2 = cos(VERTEX.z * wave_scale * 1.3 - TIME * wave_speed * 0.85);
	float wave = (w1 + w2) * 0.5;
	VERTEX.y += wave * wave_height;
	v_crest = wave;
}


void fragment() {
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 0.999);
	float fresnel = pow(max(1.0 - ndotv, 0.0001), 2.5);
	float band = smoothstep(-0.1, 0.15, v_crest);
	float foam = smoothstep(0.68, 0.76, v_crest + fresnel * 0.25);

	vec3 water = mix(deep_color.rgb, shallow_color.rgb, band);
	water = mix(water, foam_color.rgb, foam * 0.65);

	ALBEDO = water;
	ALPHA = mix(deep_color.a, foam_color.a, foam * 0.4);
	ROUGHNESS = 0.15;
	METALLIC = 0.1;
	EMISSION = clamp(shallow_color.rgb * (fresnel * 0.25 + foam * 0.15), vec3(0.0), vec3(2.0));
}
