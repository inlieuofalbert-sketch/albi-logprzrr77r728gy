shader_type canvas_item;
// Title-screen backdrop (approved concept title_study_concept_simple_v3). Two independent layers ride on it:
//   - weather, only on the window glass (mask R): twinkling stars, drifting clouds, rain
//   - the mage's slow breathing while he studies (mask G): a soft vertical sway of his upper body
// Everything is driven from title.gd; reduce motion freezes `t`.

uniform sampler2D masks : filter_linear;
uniform float t = 0.0;
uniform float clouds : hint_range(0.0, 1.0) = 0.3;
uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform float stars : hint_range(0.0, 1.0) = 1.0;
uniform float breathe_px = 2.0;
uniform vec2 tex_size = vec2(1920.0, 1080.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int k = 0; k < 4; k++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }

void fragment() {
	vec2 uv = UV;
	// mage breathing: shoulders and head rise a pixel or two, more towards the top of the mask
	float mage = texture(masks, uv).g;
	uv.y += mage * sin(t * 1.3) * breathe_px / tex_size.y * smoothstep(1.0, 0.35, uv.y);
	vec4 col = texture(TEXTURE, uv);
	float glass = texture(masks, UV).r;
	if (glass > 0.5) {
		vec2 px = UV * tex_size;
		// stars twinkle in the upper sky
		vec2 cell = floor(px / 7.0);
		float s = step(0.992, hash(cell)) * step(length(fract(px / 7.0) - 0.5), 0.16) * (0.55 + 0.45 * sin(t * (1.5 + 3.0 * hash(cell + 3.1)) + hash(cell) * 6.28));
		col.rgb += vec3(0.85, 0.9, 1.0) * s * stars * smoothstep(0.62, 0.15, UV.y) * (1.0 - clouds * 0.8);
		// clouds drift slowly to the right
		float c = fbm(vec2(px.x / 260.0 - t * 0.02, px.y / 120.0));
		float cl = smoothstep(0.45, 0.8, c) * clouds;
		col.rgb = mix(col.rgb, vec3(0.32, 0.34, 0.46), cl * 0.55);
		// rain: slanted streaks plus a slight darkening
		vec2 rp = vec2(px.x + px.y * 0.18, px.y);
		float lane = floor(rp.x / 9.0);
		float fall = fract((rp.y / 90.0) - t * (1.6 + hash(vec2(lane, 1.0))) + hash(vec2(lane, 7.0)));
		float streak = step(0.86, fall) * step(abs(fract(rp.x / 9.0) - 0.5), 0.08) * step(0.35, hash(vec2(lane, 3.0)));
		col.rgb = mix(col.rgb, col.rgb * 0.82, rain * 0.5);
		col.rgb += vec3(0.55, 0.62, 0.75) * streak * rain * 0.6;
	}
	COLOR = col;
}
