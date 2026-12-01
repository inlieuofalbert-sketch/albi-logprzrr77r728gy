shader_type spatial;
// Soft radial glow (additive), e.g. behind a Grove Heart.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.35, 0.55);
uniform float strength = 0.4;

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float g = pow(clamp(1.0 - d, 0.0, 1.0), 2.0);
	ALBEDO = color * g * strength;
}
