shader_type canvas_item;

uniform vec4 rim_color : source_color = vec4(0.11, 0.90, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 3.0) = 0.85;
uniform float rim_width_px : hint_range(0.5, 4.0) = 1.6;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 telegraph_color : source_color = vec4(1.0, 0.16, 0.22, 1.0);
uniform float telegraph_tint : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	vec2 px = TEXTURE_PIXEL_SIZE * rim_width_px;

	float neighbor_min = 1.0;
	neighbor_min = min(neighbor_min, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	neighbor_min = min(neighbor_min, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
	neighbor_min = min(neighbor_min, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	neighbor_min = min(neighbor_min, texture(TEXTURE, UV - vec2(0.0, px.y)).a);

	// Highlight silhouette edge while preserving pitch-black interior mass
	float is_edge = tex.a * (1.0 - smoothstep(0.15, 0.85, neighbor_min));
	vec3 active_rim = mix(rim_color.rgb, telegraph_color.rgb, telegraph_tint);
	float rim_factor = is_edge * clamp(rim_strength + telegraph_tint * 1.4, 0.0, 3.0);

	vec3 out_rgb = tex.rgb + active_rim * rim_factor;
	out_rgb = mix(out_rgb, vec3(1.0), hit_flash);
	COLOR = vec4(out_rgb, tex.a);
}
