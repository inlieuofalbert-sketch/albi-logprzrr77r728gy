shader_type canvas_item;
// Moving water for the hex test's cistern backdrop (assets/hex/backdrop.png).
// The mask says where things are: red = water surface, green = the two waterfalls, blue = light shafts.
// Everything here is done in one pass on the painting, so it costs very little.

uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 board_uv = vec2(0.344, 0.62);   // where the floating board's shadow falls on the water
uniform vec2 board_size = vec2(0.27, 0.17);
uniform vec2 fall_a = vec2(0.167, 0.46);     // where each waterfall hits the water
uniform vec2 fall_b = vec2(0.886, 0.66);
uniform float glow = 0.0;                    // 0..1, the leyline's light under the board
uniform float dim = 0.8;                     // overall brightness of the painting behind the board
uniform float swell = 1.0;                   // how lively the water is
uniform float flood = 0.0;                   // 0..1, the tide: water rises over the floor of the cistern
uniform float forecast = -1.0;               // 0..1 where the water would rise to; below 0 = no forecast line
uniform float flood_top = 0.32;              // how far up the screen the water climbs at a full tide

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return v;
}

// The classic light-on-the-pool-floor pattern.
float caustic(vec2 p, float t) {
	vec2 i = p;
	float c = 1.0;
	float inten = 0.005;
	for (int n = 0; n < 4; n++) {
		float tt = t * (1.0 - (3.5 / float(n + 1)));
		i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / inten), p.y / (cos(i.y + tt) / inten)));
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.0);
}

float rings(vec2 uv, vec2 at, float t) {
	float r = length((uv - at) * vec2(1.0, 2.3));
	return sin(r * 150.0 - t * 5.0) * exp(-r * 16.0);
}

void fragment() {
	vec3 m = texture(mask, UV).rgb;
	float water = m.r;
	float fall = m.g;
	float shaft = m.b;
	float t = TIME;
	// water nearer the camera (lower on screen) moves more
	float near = smoothstep(0.3, 1.0, UV.y);
	vec2 p = UV * vec2(7.0, 16.0);

	// slow swell: bend the painting itself
	vec2 flow = vec2(fbm(p * 1.4 + vec2(t * 0.11, t * 0.05)), fbm(p * 1.4 + vec2(-t * 0.08, t * 0.1) + 7.3)) - 0.5;
	float ring = (rings(UV, fall_a, t) + rings(UV, fall_b, t)) * water;
	vec2 uv = UV + (flow * 0.007 * (0.4 + near) + vec2(0.0, ring * 0.004)) * water * swell;
	// do not drag stone into the water at the shoreline
	float there = texture(mask, uv).r;
	uv = mix(UV, uv, smoothstep(0.2, 0.7, there));
	vec3 col = texture(TEXTURE, uv).rgb;

	// caustic light drifting across the surface
	// the pattern repeats every TAU, and wants its usual far-off origin to stay well behaved
	float c = caustic(mod((UV * vec2(3.0, 7.0) + flow * 0.25) * TAU, TAU) - 250.0, t * 0.6);
	col += vec3(0.10, 0.34, 0.24) * c * water * (0.35 + 0.65 * near) * 1.25 * swell;

	// thin glints that slide along the swell
	float band = sin(p.y * 7.0 + fbm(p * 2.5 + vec2(t * 0.15, 0.0)) * 7.0 + t * 0.4);
	float glint = pow(max(band, 0.0), 30.0) * smoothstep(0.45, 0.8, fbm(p * 3.5 - vec2(t * 0.2, 0.0)));
	col += vec3(0.45, 0.75, 0.62) * glint * water * (0.3 + near) * 0.6 * swell;

	// rings where the waterfalls land
	col += vec3(0.25, 0.4, 0.33) * max(ring, 0.0) * 0.5;

	// the floating board's shadow, and the leyline's glow coming up through the water under it
	vec2 d = (UV - board_uv) / board_size;
	float under = smoothstep(1.1, 0.3, length(d));
	col *= 1.0 - 0.32 * under * water;
	float lit = smoothstep(1.0, 0.0, length(d)) * water;
	col += vec3(0.06, 0.34, 0.14) * lit * glow * (0.75 + 0.25 * sin(t * 1.4)) * (0.6 + 0.8 * c);

	// waterfalls: streaks sliding down, brighter at the lip
	float streak = fbm(vec2(UV.x * 260.0, UV.y * 26.0 - t * 2.6));
	col += vec3(0.30, 0.46, 0.42) * fall * (streak - 0.38) * 1.3;

	// light shafts breathe, with slow haze drifting through them
	float haze = fbm(vec2(UV.x * 7.0 + t * 0.04, UV.y * 3.0 - t * 0.06));
	float breathe = 0.8 + 0.2 * sin(t * 0.6 + UV.x * 9.0);
	col += vec3(0.09, 0.15, 0.13) * shaft * breathe * (0.4 + haze);

	// the tide: water climbs from the bottom of the painting. Visual pressure only, not a rule.
	float line = 1.0 - flood * flood_top + 0.004 * sin(UV.x * 40.0 + t * 1.7);
	float under_line = smoothstep(line - 0.004, line + 0.004, UV.y);
	if (under_line > 0.0) {
		vec3 deep = vec3(0.05, 0.16, 0.15);
		float depth = clamp((UV.y - line) * 6.0, 0.0, 1.0);
		vec3 flooded = mix(col, deep, 0.45 + 0.3 * depth);
		flooded += vec3(0.10, 0.30, 0.22) * c * 0.9 + vec3(0.4, 0.7, 0.6) * glint * 0.4;
		col = mix(col, flooded, under_line * (1.0 - water * 0.6));
		// bright edge where the water meets the stone
		col += vec3(0.45, 0.8, 0.7) * smoothstep(0.006, 0.0, abs(UV.y - line)) * 0.6;
	}
	// forecast: a dashed line where the water would rise to if the hovered pipe were opened
	if (forecast >= 0.0) {
		float fl = 1.0 - forecast * flood_top;
		float dash = step(0.5, fract(UV.x * 60.0 - t * 1.5));
		col += vec3(1.0, 0.85, 0.4) * smoothstep(0.004, 0.0, abs(UV.y - fl)) * dash * 0.9;
	}

	// COLOR already holds the plain texture sample here, so it is replaced, not multiplied
	COLOR = vec4(col * dim, 1.0);
}
