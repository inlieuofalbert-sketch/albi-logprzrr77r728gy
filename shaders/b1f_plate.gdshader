shader_type canvas_item;
// B1F environment plate V4 (960x540, drawn 2x nearest). Only pixels inside the water mask move:
// the floor, ledge and back wall are never touched, so the board stays exactly where the layout says.
// Offsets are whole internal pixels, so the water stays pixel art.
uniform sampler2D water_mask : filter_nearest;
uniform sampler2D edge_mask : filter_linear;   // R contact shadow, G ripple envelope
uniform sampler2D light_mask : filter_linear;  // R leyline light, G key light, B occlusion
uniform float t = 0.0;          // driven by the script; frozen when motion is reduced
uniform float tide = 0.0;       // 0..1 of the live tide meter
uniform float forecast = -1.0;  // tide after the hovered pipe, or -1
uniform float swell = 1.0;      // 1 normally, larger during a major wave
uniform float glow = 0.0;       // leyline light after a real feed or heal, decays to 0
uniform float calm = 0.0;       // 1 = reduced motion

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 col = texture(TEXTURE, UV);
	if (texture(water_mask, UV).r > 0.5) {
		vec2 p = floor(UV / px);
		float amp = (0.6 + 1.2 * tide) * swell * (1.0 - calm);
		float ox = round(sin(p.y * 0.37 + t * 1.5) * amp);
		float oy = round(sin(p.x * 0.11 + t * 1.1) * amp * 0.5);
		vec2 uv2 = UV + vec2(ox, oy) * px;
		if (texture(water_mask, uv2).r > 0.5) {
			col = texture(TEXTURE, uv2);
		}
		float level = tide;
		if (forecast > tide) {
			level = mix(tide, forecast, calm > 0.5 ? 1.0 : 0.5 + 0.5 * sin(t * 4.0));
		}
		// a higher tide reads as livelier, lighter water; the waterline itself never rises onto the board
		col.rgb = mix(col.rgb, col.rgb * vec3(0.92, 1.1, 1.1) + vec3(0.0, 0.03, 0.035), level);
		vec4 e = texture(edge_mask, UV);
		float band = 0.5 + 0.5 * sin(t * 2.0 - length(p - vec2(380.0, 276.0)) * 0.22);
		col.rgb += vec3(0.07, 0.13, 0.12) * e.g * (0.2 + 0.8 * level) * mix(band, 0.6, calm);
		col.rgb *= 1.0 - 0.15 * e.r;
	}
	vec4 l = texture(light_mask, UV);
	col.rgb += vec3(0.3, 0.85, 0.35) * l.r * glow * 0.4;
	COLOR = col;
}
