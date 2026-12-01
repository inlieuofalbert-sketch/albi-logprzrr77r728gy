shader_type spatial;
// Soft golden light shaft (SunShaft). Billboard quad, additive, fades at the
// sides and toward the floor; a slow shimmer of dust.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.82, 0.45);
uniform float strength = 0.35;

// The camera never rotates (FF9 lock), so a plain quad facing +Z always faces it.

void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	side = smoothstep(0.0, 0.8, side);
	float top_to_floor = smoothstep(1.0, 0.55, UV.y) * smoothstep(0.0, 0.15, UV.y);
	float dust = 0.85 + 0.15 * sin(UV.y * 40.0 - TIME * 0.8 + UV.x * 7.0);
	ALBEDO = color * strength * side * top_to_floor * dust;
}
