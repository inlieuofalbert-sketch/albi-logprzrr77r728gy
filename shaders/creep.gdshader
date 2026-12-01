shader_type spatial;
// Creep patch (GardenWorld): the semi-invisible growing area around a Grove Heart.
// Top-down vine art laid flat on the floor, tinted by
// network status, and clipped to the walkable floor so it never spills over
// ledges onto the painted arches below (PlateRoom's walk mask).
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;

uniform sampler2D tex : source_color, filter_nearest;
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D walk_mask : filter_nearest;
uniform vec4 mask_rect = vec4(0.0, 0.0, 1.0, 1.0);   // world x, z, width, depth
uniform bool use_mask = false;
uniform float opacity = 1.0;   // faint normally, clear in Garden Edit / while placing

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) {
		discard;
	}
	if (use_mask) {
		vec2 m = (world_pos.xz - mask_rect.xy) / mask_rect.zw;
		if (m.x < 0.0 || m.y < 0.0 || m.x > 1.0 || m.y > 1.0 || texture(walk_mask, m).r < 0.5) {
			discard;
		}
	}
	ALBEDO = c.rgb * tint;
	ALPHA = opacity;
}
