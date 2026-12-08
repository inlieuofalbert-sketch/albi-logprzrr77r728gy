shader_type canvas_item;
// 77.73: full-map ground (adds the map grid mask, tier view and growing creep). 77.72 proposal: seamless sewer ground (Will's references: one continuous floor, no tile grid).
// Four of Will's seamless Goddot2 ground textures are laid in world space and mixed per NATIVE pixel, so the result
// stays crisp pixel art: each pixel picks one texture, and the borders between them are a dithered pixel fringe
// (ordered Bayer), never a blurry crossfade. Where each texture goes comes from zone_tex (built from the room:
// grime hugs the canal banks, moss creeps from damp corners, silt drifts in open patches and along wall feet).

uniform sampler2D tex_base : filter_nearest, repeat_enable;   // worn stone paving
uniform sampler2D tex_silt : filter_nearest, repeat_enable;
uniform sampler2D tex_grime : filter_nearest, repeat_enable;
uniform sampler2D tex_moss : filter_nearest, repeat_enable;
uniform sampler2D zone_tex : filter_linear;                   // R grime, G moss, B silt (0..1)
uniform vec2 field_origin = vec2(0.0);
uniform vec2 field_size = vec2(640.0, 420.0);
uniform float patchiness = 0.55;
uniform float fringe = 0.18;
uniform sampler2D grid_tex : filter_nearest;    // map grid: R class*50 (0 void), G tier*40
uniform vec2 cell = vec2(32.0, 26.5);
uniform vec2 grid_size = vec2(209.0, 117.0);
uniform bool use_grid = false;
uniform float show_tiers = 0.0;
uniform int creep_count = 0;
uniform vec4 creep[128];                          // xy centre, z radius now, w pulse phase
uniform vec3 creep_col = vec3(0.86, 0.68, 0.22);

varying vec2 wp;

void vertex() {
	wp = VERTEX + field_origin;
}

float h21(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.1 + 7.0) * 0.3 + vnoise(p * 4.3 + 3.0) * 0.15;
}
float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int idx = x + y * 4;
	int b[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(b[idx]) + 0.5) / 16.0;
}
vec4 tap(sampler2D t, vec2 p) {
	vec2 sz = vec2(textureSize(t, 0));
	return texture(t, (mod(p, sz) + 0.5) / sz);
}

void fragment() {
	vec2 p = floor(wp);                       // one decision per native pixel: stays on the pixel grid
	float tier = 0.0;
	if (use_grid) {
		ivec2 gc = ivec2(floor(p / cell));
		if (gc.x < 0 || gc.y < 0 || float(gc.x) >= grid_size.x || float(gc.y) >= grid_size.y) {
			discard;
		}
		vec4 gv = texelFetch(grid_tex, gc, 0);
		if (gv.r < 0.1) {
			discard;
		}
		tier = floor(gv.g * 255.0 / 40.0 + 0.5);
	}
	vec2 zuv = use_grid ? (p / cell) / grid_size : (p + 0.5 - field_origin) / field_size;
	vec3 z = texture(zone_tex, zuv).rgb;
	float d = (bayer4(p) - 0.5) * fringe;     // dithered fringe at every border
	float n1 = fbm(p * 0.035);
	float n2 = fbm(p * 0.06 + 19.0);
	float n3 = fbm(p * 0.05 + 41.0);
	float w_silt = max(z.b, smoothstep(0.62, 0.78, n1) * patchiness) + (n2 - 0.5) * 0.35;
	float w_grime = z.r + (n3 - 0.5) * 0.45;
	float w_moss = z.g + (n2 - 0.5) * 0.5;
	vec4 c = tap(tex_base, p);
	if (w_silt + d > 0.5) {
		c = tap(tex_silt, p + vec2(37.0, 11.0));
	}
	if (w_grime + d > 0.5) {
		c = tap(tex_grime, p + vec2(5.0, 61.0));
	}
	if (w_moss + d > 0.55) {
		c = tap(tex_moss, p + vec2(83.0, 29.0));
	}
	// Albi's creep: golden territory growing out from the heart and each baby sprout, organic pixel edge
	float cr = 0.0;
	for (int i = 0; i < 128; i++) {
		if (i >= creep_count) {
			break;
		}
		vec2 dv = (p - creep[i].xy) * vec2(1.0, 1.2);
		float edge = creep[i].z * (0.86 + 0.18 * fbm(p * 0.09 + float(i) * 7.0));
		cr = max(cr, smoothstep(edge, edge - 6.0, length(dv)));
	}
	if (cr + (bayer4(p) - 0.5) * 0.3 > 0.5) {
		float vein = smoothstep(0.55, 0.75, fbm(p * 0.18 + 3.0));
		c.rgb = mix(c.rgb, c.rgb * 0.85 + creep_col * 0.32, 0.28 + vein * 0.45);
	}
	if (show_tiers > 0.0 && tier > 0.0) {
		vec3 tc = tier < 1.5 ? vec3(0.3, 0.8, 0.35) : tier < 2.5 ? vec3(0.7, 0.85, 0.3) : tier < 3.5 ? vec3(0.95, 0.7, 0.25) : tier < 4.5 ? vec3(0.95, 0.4, 0.2) : vec3(0.9, 0.15, 0.25);
		c.rgb = mix(c.rgb, tc, 0.35 * show_tiers);
	}
	COLOR = c;
}
