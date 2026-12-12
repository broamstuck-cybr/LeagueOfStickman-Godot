shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float progress : hint_range(0.0, 1.0) = 0.45;
uniform float arc_radius : hint_range(0.1, 0.5) = 0.37;
uniform float arc_width : hint_range(0.02, 0.25) = 0.14;
uniform float start_angle = -1.65;
uniform float end_angle = 1.45;
uniform float facing = 1.0;
uniform vec4 core_color : source_color = vec4(0.88, 0.98, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.11, 0.90, 1.0, 1.0);
uniform float glow_intensity : hint_range(0.2, 5.0) = 2.2;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	centered.x *= (facing < 0.0) ? -1.0 : 1.0;

	float dist = length(centered);
	float ang = atan(centered.y, centered.x);

	float span = max(0.05, end_angle - start_angle);
	float arc_t = clamp((ang - start_angle) / span, 0.0, 1.0);
	float in_span = step(start_angle, ang) * step(ang, end_angle);

	// Sweep head forward while wiping tail out as progress approaches 1.0
	float head = clamp(progress * 1.35, 0.0, 1.0);
	float tail = clamp((progress - 0.32) * 1.47, 0.0, 1.0);
	float sweep_mask = smoothstep(tail, tail + 0.12, arc_t) * (1.0 - smoothstep(head - 0.06, head + 0.03, arc_t));

	// Taper radial thickness toward arc endpoints for sharp blade-tip crescent
	float active_t = clamp((arc_t - tail) / max(0.05, head - tail), 0.0, 1.0);
	float taper = sin(active_t * 3.14159265);
	taper = pow(max(taper, 0.0), 0.65) * (0.45 + 0.55 * active_t);

	float half_w = arc_width * 0.5 * taper;
	float radial_dist = abs(dist - arc_radius);
	float edge_mask = 1.0 - smoothstep(half_w * 0.28, max(half_w, 0.002), radial_dist);
	float core_mask = 1.0 - smoothstep(0.0, max(half_w * 0.42, 0.001), abs(dist - (arc_radius + half_w * 0.25)));

	float streaks = 0.78 + 0.22 * sin(ang * 22.0 + progress * 14.0);
	float alpha = clamp(in_span * sweep_mask * edge_mask * streaks, 0.0, 1.0);

	vec3 col = mix(edge_color.rgb, core_color.rgb, core_mask) * glow_intensity;
	COLOR = vec4(col * alpha, alpha * edge_color.a);
}
