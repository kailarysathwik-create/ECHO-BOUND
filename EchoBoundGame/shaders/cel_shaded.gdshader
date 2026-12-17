shader_type spatial;
render_mode cull_back;

// ECHOBOUND Cel Shader — crisp multi-band shading, cool shadow tint,
// Fresnel rim highlight, and optional zero-overhead screen-derivative box edges.

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_texture = false;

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
	vec3 surface_rgb = tex_rgb * base_color.rgb * instance_tint.rgb;

	if (use_box_edge_lines) {
		vec2 uv_deriv = max(fwidth(UV), vec2(0.0001));
		vec2 edge_dist = min(UV, 1.0 - UV);
		vec2 edge_aa = smoothstep(vec2(0.0), uv_deriv * edge_thickness, edge_dist);
		float edge_mask = (1.0 - min(edge_aa.x, edge_aa.y)) * edge_strength;
		surface_rgb = mix(surface_rgb, edge_color.rgb, edge_mask);
	}

	ALBEDO = surface_rgb;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	vec3 rim_contrib = rim_color.rgb * (fresnel * rim_strength);
	float total_emission = emission_energy + instance_emission;
	vec3 base_emit = (total_emission > 0.0) ? (surface_rgb * total_emission + emission_color.rgb * total_emission * 0.25) : vec3(0.0);
	EMISSION = base_emit + rim_contrib;
}


void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float lit_value = ndotl * ATTENUATION;

	float mid_band = smoothstep(shadow_threshold - band_softness, shadow_threshold + band_softness, lit_value);
	float hi_band = smoothstep(highlight_threshold - band_softness, highlight_threshold + band_softness, lit_value);

	vec3 toon_ramp = mix(shadow_tint.rgb, vec3(1.0), mid_band);
	toon_ramp = mix(toon_ramp, vec3(1.15), hi_band * 0.3);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * toon_ramp * 0.36;

	vec3 half_vec = normalize(LIGHT + VIEW);
	float ndoth = max(dot(NORMAL, half_vec), 0.0);
	float spec = smoothstep(0.92, 0.95, ndoth) * specular_strength * ATTENUATION * mid_band;
	SPECULAR_LIGHT += LIGHT_COLOR * spec;
}
