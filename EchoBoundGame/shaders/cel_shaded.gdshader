shader_type spatial;
render_mode cull_back;

// ECHOBOUND Cel Shader — crisp multi-band shading, cool shadow tint,
// Vulkan-safe Fresnel rim (NaN-free), and clamped HDR output.

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_texture = false;
uniform bool use_vertex_color = false;

uniform vec4 shadow_tint : source_color = vec4(0.32, 0.30, 0.48, 1.0);
uniform float shadow_threshold : hint_range(-0.5, 0.5, 0.01) = 0.08;
uniform float highlight_threshold : hint_range(0.2, 0.95, 0.01) = 0.68;
uniform float band_softness : hint_range(0.005, 0.15, 0.005) = 0.03;
uniform float specular_strength : hint_range(0.0, 1.0, 0.05) = 0.22;

uniform vec4 rim_color : source_color = vec4(0.15, 0.85, 1.0, 1.0);
uniform float rim_power : hint_range(1.0, 10.0, 0.1) = 3.8;
uniform float rim_strength : hint_range(0.0, 1.5, 0.05) = 0.35;

uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 8.0, 0.1) = 0.0;

uniform bool use_box_edge_lines = false;
uniform vec4 edge_color : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform float edge_thickness : hint_range(0.5, 4.0, 0.1) = 1.45;
uniform float edge_strength : hint_range(0.0, 1.0, 0.05) = 0.72;

instance uniform vec4 instance_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
instance uniform float instance_emission = 0.0;


void fragment() {
	vec3 tex_rgb = has_albedo_texture ? texture(albedo_texture, UV).rgb : vec3(1.0);
	vec3 vtx_rgb = use_vertex_color ? COLOR.rgb : vec3(1.0);
	vec3 surface_rgb = clamp(tex_rgb * vtx_rgb * base_color.rgb * instance_tint.rgb, vec3(0.0), vec3(1.5));

	if (use_box_edge_lines) {
		vec2 uv_deriv = clamp(fwidth(UV), vec2(0.0001), vec2(0.045));
		vec2 edge_dist = max(min(UV, 1.0 - UV), vec2(0.0));
		vec2 edge_aa = smoothstep(vec2(0.0), uv_deriv * edge_thickness, edge_dist);
		float edge_mask = clamp((1.0 - min(edge_aa.x, edge_aa.y)) * edge_strength, 0.0, 1.0);
		surface_rgb = mix(surface_rgb, edge_color.rgb, edge_mask);
	}

	ALBEDO = surface_rgb;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 0.999);
	float fresnel = pow(max(1.0 - ndotv, 0.0001), rim_power);
	vec3 rim_contrib = rim_color.rgb * (fresnel * rim_strength);
	float total_emission = max(emission_energy + instance_emission, 0.0);
	vec3 base_emit = (total_emission > 0.0)
		? (surface_rgb * total_emission + emission_color.rgb * total_emission * 0.25)
		: vec3(0.0);
	EMISSION = clamp(base_emit + rim_contrib, vec3(0.0), vec3(3.5));
}


void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float atten = smoothstep(0.32, 0.56, clamp(ATTENUATION, 0.0, 1.0));
	float soft = max(band_softness * 0.45, 0.012);

	float ndotl_band = smoothstep(shadow_threshold - soft, shadow_threshold + soft, ndotl);
	float mid_band = min(ndotl_band, atten);
	float hi_band = smoothstep(highlight_threshold - soft, highlight_threshold + soft, ndotl) * atten;

	// Ultimate Spider-Man comic Ben-Day halftone dots inside shadowed regions
	vec2 ht_grid = fract(FRAGCOORD.xy / 5.5) - vec2(0.5);
	float ht_dot = step(length(ht_grid), 0.34);
	float sh_mask = clamp(1.0 - mid_band, 0.0, 1.0);
	vec3 comic_sh = mix(shadow_tint.rgb, shadow_tint.rgb * 0.48, ht_dot * sh_mask * 0.85);

	vec3 toon_ramp = mix(comic_sh, vec3(1.04), mid_band);
	toon_ramp = mix(toon_ramp, vec3(1.18), hi_band * 0.28);
	DIFFUSE_LIGHT += clamp(ALBEDO * LIGHT_COLOR * toon_ramp * 0.36, vec3(0.0), vec3(2.6));

	vec3 sum_v = LIGHT + VIEW;
	float sum_len = length(sum_v);
	vec3 half_vec = (sum_len > 0.0005) ? (sum_v / sum_len) : NORMAL;
	float ndoth = max(dot(NORMAL, half_vec), 0.0);
	float spec = smoothstep(0.91, 0.93, ndoth) * specular_strength * mid_band;
	SPECULAR_LIGHT += clamp(LIGHT_COLOR * spec, vec3(0.0), vec3(1.5));
}
