shader_type spatial;
render_mode cull_front, unshaded;

// Distance-normalized inverted-hull ink outline extruded in view space (Vulkan-safe).

uniform vec4 outline_color : source_color = vec4(0.015, 0.012, 0.025, 1.0);
uniform float outline_width : hint_range(0.0005, 0.08, 0.0005) = 0.0055;
uniform float distance_scale : hint_range(0.0, 0.01, 0.0002) = 0.0014;
uniform float max_width : hint_range(0.001, 0.15, 0.001) = 0.048;


void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 raw_n = (MODELVIEW_NORMAL_MATRIX * NORMAL).xyz;
	float n_len = length(raw_n);
	vec3 view_normal = (n_len > 0.0001) ? (raw_n / n_len) : vec3(0.0, 0.0, 1.0);
	float cam_dist = length(view_pos.xyz);
	float scaled_width = min(outline_width + cam_dist * distance_scale, max_width);
	view_pos.xyz += view_normal * scaled_width;
	POSITION = PROJECTION_MATRIX * view_pos;
}


void fragment() {
	ALBEDO = outline_color.rgb;
}
