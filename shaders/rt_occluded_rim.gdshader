shader_type canvas_item;
// Real-time v1: draws only the 1-texel inner rim of a sprite in line_color (warm bone).
// Used for living vermin hidden behind Albi or an offspring; the parent mask clips it to the occluder.
uniform vec4 line_color : source_color = vec4(0.933, 0.871, 0.737, 0.95);

void fragment() {
	float a = texture(TEXTURE, UV).a;
	vec2 px = TEXTURE_PIXEL_SIZE;
	float n = min(min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
	float rim = step(0.5, a) * (1.0 - step(0.5, n));
	COLOR = vec4(line_color.rgb, line_color.a * rim);
}
