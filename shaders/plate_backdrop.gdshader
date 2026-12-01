shader_type spatial;
// Plate backdrop (PlateRoom, ortho tunnels): draws the painted plate and brings
// its water to life. Pixels inside the water mask get:
//   - flowing ripples: the painting is re-sampled with a small animated offset,
//     snapped to the plate's own pixels so it stays crisp pixel art
//   - shimmering reflections: bright painted highlights (lantern glow) flicker and
//     stretch along the current
//   - caustic light bands and drifting sparkles
// Everything outside the mask is drawn untouched.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D plate : source_color, filter_nearest, repeat_disable;
uniform sampler2D water_mask : filter_nearest, repeat_disable;   // white = water
uniform sampler2D noise : filter_linear, repeat_enable;          // seamless noise
uniform vec2 plate_size = vec2(1576.0, 941.0);   // plate pixels
uniform float flow_dir = 1.0;        // +1 flows east (right), -1 west
uniform float flow_speed = 0.035;    // noise UV per second
uniform float ripple_px = 2.0;       // max wobble, in plate pixels
uniform float sparkle = 0.55;
uniform float caustics = 0.18;
uniform vec3 water_tint : source_color = vec3(0.55, 1.0, 0.95);
uniform float segment_index = 0.0;   // offsets the noise per copy so repeats differ
// Look B grade (data/look.json): backgrounds only, so the actors stay bright.
uniform float grade_saturation = 1.0;
uniform float grade_brightness = 1.0;
uniform vec3 grade_tint : source_color = vec3(1.0);
uniform float grade_tint_amount = 0.0;

vec3 grade(vec3 c) {
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 g = mix(vec3(lum), c, grade_saturation);
	g = mix(g, g * grade_tint * 1.35, grade_tint_amount);
	return g * grade_brightness;
}

void fragment() {
	vec2 uv = UV;
	float m = texture(water_mask, uv).r;
	if (m < 0.5) {
		ALBEDO = grade(texture(plate, uv).rgb);
	} else {
		float t = TIME;
		vec2 p = uv * vec2(plate_size.x / plate_size.y, 1.0) * 3.0 + vec2(segment_index * 1.7, 0.0);
		// Two layers of noise flowing along the channel at different speeds.
		vec2 f1 = vec2(flow_dir * t * flow_speed, 0.0);
		vec2 f2 = vec2(flow_dir * t * flow_speed * 1.9, t * 0.01);
		float n1 = texture(noise, p * vec2(0.6, 2.4) - f1).r;
		float n2 = texture(noise, p * vec2(1.3, 4.0) - f2 + vec2(0.37, 0.11)).r;
		float wave = sin((p.x * 9.0 - flow_dir * t * 2.2) + n1 * 6.0) * 0.5 + 0.5;
		// Ripple offset in plate pixels, snapped to whole pixels (crisp).
		vec2 off_px = vec2((n1 - 0.5) * 2.0 * ripple_px, (n2 - 0.5) * ripple_px * 0.6);
		off_px = floor(off_px + 0.5);
		vec2 suv = uv + off_px / plate_size;
		// Stay inside the water so the curb pixels never leak in.
		if (texture(water_mask, suv).r < 0.5) {
			suv = uv;
		}
		vec3 c = texture(plate, suv).rgb;
		// Painted reflections (bright pixels) shimmer and stretch with the flow.
		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		float glint = smoothstep(0.55, 0.85, lum);
		c *= 1.0 + glint * (wave - 0.5) * 0.6;
		// Caustic bands.
		float caus = pow(clamp(1.0 - abs(n1 - n2) * 3.0, 0.0, 1.0), 4.0);
		c += water_tint * caus * caustics;
		// Sparkles drifting with the current.
		float sp = texture(noise, p * vec2(3.0, 9.0) - f2 * 2.0).r;
		float s = step(0.86, sp) * step(0.5, fract(t * 1.3 + sp * 7.0));
		c += vec3(0.8, 1.0, 0.95) * s * sparkle;
		ALBEDO = grade(c);
	}
}
