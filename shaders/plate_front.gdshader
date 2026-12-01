shader_type spatial;
// Plate foreground layer (railings, parapets) drawn over characters, with the same
// look-B grade as the backdrop (desaturate, tint, darken). Alpha-cut, unshaded.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform float grade_saturation = 1.0;
uniform float grade_brightness = 1.0;
uniform vec3 grade_tint : source_color = vec3(1.0);
uniform float grade_tint_amount = 0.0;

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) {
		discard;
	}
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 g = mix(vec3(lum), c.rgb, grade_saturation);
	g = mix(g, g * grade_tint * 1.35, grade_tint_amount);
	ALBEDO = g * grade_brightness;
}
