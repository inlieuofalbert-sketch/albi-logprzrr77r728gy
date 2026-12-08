shader_type canvas_item;
render_mode unshaded;
// 77.73: full-map variant of water_real.gdshader: the water shape, shore distance and lip come from the map grid
// (no per-pixel masks for a 6688 px world). 77.72 proposal: Goddot2 realistic water (art direction 2026-12-07). Pixel-art banks, photoreal water inside.
//  - mask_tex (nearest): the canal sheets' #FF00FF areas -> shoreline snapped to the pixel banks
//  - flow_tex (linear): RG flow direction*speed (-1..1), B distance to shore (/24 px), A foam amount
//  - shade_tex (linear): R shade from bridges / catwalks above the water
// Everything inside the mask is evaluated per screen pixel (4x the native grid), so motion and detail are smooth.
// One continuous field over the whole sewer: tiles never restart the pattern.

uniform sampler2D grid_tex : filter_nearest;    // per cell: R class*50 (2 channel, 3 gate, 4 bridge = water)
uniform sampler2D flow_tex : filter_linear;     // per cell: RG flow, B foam, A shade (linear -> smooth bends)
uniform vec2 cell = vec2(32.0, 26.5);
uniform vec2 grid_size = vec2(209.0, 117.0);
uniform vec4 bank = vec4(7.0, 8.0, 7.0, 8.0);   // bank insets N, E, S, W (native px, matches the kit canal art)
uniform vec2 field_origin = vec2(0.0);
uniform float flow_speed = 16.0;        // native px per second at full current
uniform float cycle = 3.0;              // seconds per flow-map phase
uniform vec3 deep_col = vec3(0.006, 0.026, 0.034);
uniform vec3 shallow_col = vec3(0.030, 0.085, 0.092);
uniform vec3 ambient = vec3(0.09, 0.12, 0.16);
uniform float ripple_strength = 1.6;
uniform float shininess = 260.0;
uniform float glitter = 1.4;
uniform float scum = 0.14;   // faint drifting flecks everywhere: makes the current readable
uniform vec3 env_col = vec3(0.10, 0.13, 0.16);   // the dim sewer vault reflected in the surface
uniform int light_count = 0;
// 77.84 Effects Kit: blood plumes advected downstream (CPU moves them along the flow field) and expanding ripples
uniform sampler2D blood_tex : filter_linear;     // blood_diffusion_tint.png
uniform sampler2D ripple_tex : filter_linear;    // water_ripple_mask.png
uniform int blood_count = 0;
uniform vec4 blood[8];    // xy world pos, z age 0..1, w size px
uniform int ripple_count = 0;
uniform vec4 ripples[8];  // xy world pos, z age 0..1, w size px
uniform vec4 light_pos[4];   // xy native world px, z height above water (px), w range (px)
uniform vec4 light_col[4];   // rgb, a energy

varying vec2 wp;

float isw(vec2 c) {
	if (c.x < 0.0 || c.y < 0.0 || c.x >= grid_size.x || c.y >= grid_size.y) {
		return 0.0;
	}
	float v = texelFetch(grid_tex, ivec2(c), 0).r * 255.0 / 50.0;
	return (v > 1.5) ? 1.0 : 0.0;
}

void vertex() {
	wp = VERTEX + field_origin;
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}
float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(dot(hash2(i), f), dot(hash2(i + vec2(1, 0)), f - vec2(1, 0)), u.x),
			   mix(dot(hash2(i + vec2(0, 1)), f - vec2(0, 1)), dot(hash2(i + vec2(1, 1)), f - vec2(1, 1)), u.x), u.y);
}
// surface height: ripples stretched across the current (they ride along it), several octaves of fine detail
float height(vec2 p, vec2 dir) {
	vec2 side = vec2(-dir.y, dir.x);
	vec2 q = vec2(dot(p, side), dot(p, dir));
	q *= vec2(1.0, 1.7);
	float h = 0.0;
	float a = 0.6;
	float f = 0.045;          // longest ripples ~22 native px; finer octaves fade fast so it reads smooth, not grainy
	for (int o = 0; o < 4; o++) {
		h += gnoise(q * f + float(o) * 13.7) * a;
		f *= 1.93;
		a *= 0.42;
	}
	return h;
}
vec3 surface_normal(vec2 p, vec2 dir) {
	float e = 0.5;
	float h0 = height(p, dir);
	float hx = height(p + vec2(e, 0.0), dir);
	float hy = height(p + vec2(0.0, e), dir);
	return normalize(vec3((h0 - hx) / e * ripple_strength, (h0 - hy) / e * ripple_strength, 1.0));
}
float foam_noise(vec2 p) {
	float n = gnoise(p * 0.22) * 0.6 + gnoise(p * 0.55 + 7.0) * 0.3 + gnoise(p * 1.3 + 3.0) * 0.12;
	return n * 0.5 + 0.5;
}

void fragment() {
	vec2 cp = wp / cell;
	vec2 ci = floor(cp);
	vec2 lp = (cp - ci) * cell;           // native px inside the cell
	float k = isw(ci);
	if (k < 0.5) {
		discard;
	}
	float wN = isw(ci + vec2(0, -1)), wS = isw(ci + vec2(0, 1)), wW = isw(ci + vec2(-1, 0)), wE = isw(ci + vec2(1, 0));
	// distances to the closed banks (pixel-snapped edges, so the shoreline sits exactly on the kit's banks)
	vec2 lps = floor(lp) + 0.5;
	float dN = wN > 0.5 ? 99.0 : lps.y - bank.x;
	float dS = wS > 0.5 ? 99.0 : (cell.y - bank.z) - lps.y;
	float dW = wW > 0.5 ? 99.0 : lps.x - bank.w;
	float dE = wE > 0.5 ? 99.0 : (cell.x - bank.y) - lps.x;
	// inner corners: open on both sides but the diagonal is land -> a small bank block
	float cNW = (wN > 0.5 && wW > 0.5 && isw(ci + vec2(-1, -1)) < 0.5) ? max(lps.x - bank.w, lps.y - bank.x) : 99.0;
	float cNE = (wN > 0.5 && wE > 0.5 && isw(ci + vec2(1, -1)) < 0.5) ? max((cell.x - bank.y) - lps.x, lps.y - bank.x) : 99.0;
	float cSW = (wS > 0.5 && wW > 0.5 && isw(ci + vec2(-1, 1)) < 0.5) ? max(lps.x - bank.w, (cell.y - bank.z) - lps.y) : 99.0;
	float cSE = (wS > 0.5 && wE > 0.5 && isw(ci + vec2(1, 1)) < 0.5) ? max((cell.x - bank.y) - lps.x, (cell.y - bank.z) - lps.y) : 99.0;
	float shore = min(min(min(dN, dS), min(dW, dE)), min(min(cNW, cNE), min(cSW, cSE)));
	if (shore < 0.0) {
		discard;
	}
	vec4 fl = texture(flow_tex, cp / grid_size);
	vec2 flow = fl.rg * 2.0 - 1.0;
	float spd = length(flow);
	vec2 dir = spd > 0.001 ? flow / spd : vec2(1.0, 0.0);
	float foam_amt = max(fl.b, scum);
	float shade = fl.a;
	float lip = wN > 0.5 ? 0.0 : clamp(1.0 - dN / 4.0, 0.0, 1.0);
	// two-phase flow-map advection: the surface really travels with the current, no visible reset
	float t = TIME / cycle;
	float ph0 = fract(t);
	float ph1 = fract(t + 0.5);
	float w1 = abs(ph0 - 0.5) * 2.0;
	vec2 adv = flow * flow_speed * cycle;
	vec2 p0 = wp - adv * ph0;
	vec2 p1 = wp - adv * ph1 + vec2(31.7, 17.3);
	vec3 n = normalize(mix(surface_normal(p0, dir), surface_normal(p1, dir), w1));
	for (int i = 0; i < 8; i++) {
		if (i >= ripple_count) {
			break;
		}
		vec2 rel = (wp - ripples[i].xy) / (ripples[i].w * (0.25 + ripples[i].z)) * vec2(1.0, 1.25);
		if (abs(rel.x) < 0.5 && abs(rel.y) < 0.5) {
			float amp = texture(ripple_tex, rel + 0.5).a * (1.0 - ripples[i].z);
			vec2 g = normalize(rel + 0.0001);
			n = normalize(n + vec3(g * amp * 0.9, 0.0));
		}
	}
	// slow, large swell that is not advected, breaks any repetition
	n = normalize(n + vec3(gnoise(wp * 0.02 + TIME * 0.05), gnoise(wp * 0.02 - TIME * 0.04 + 5.0), 0.0) * 0.15);

	// body colour: dark and deep in the middle of the channel, a touch lighter at the banks
	float depth = smoothstep(0.0, 10.0, shore);
	vec3 body = mix(shallow_col, deep_col, depth);
	vec3 col = body * (ambient * 2.2) * (1.0 - shade * 0.6);

	// camera looks from the south, 50 deg up
	vec3 V = normalize(vec3(0.0, 0.643, 0.766));
	float fres = 0.04 + 0.96 * pow(1.0 - max(dot(n, V), 0.0), 5.0);
	fres = max(fres, 0.18);
	// the dark vault overhead reflected in the ripples: keeps the moving surface readable away from lights
	col += env_col * fres * (0.55 + 0.9 * smoothstep(-0.25, 0.35, n.y + n.x * 0.4)) * (1.0 - shade * 0.8);
	for (int i = 0; i < 4; i++) {
		if (i >= light_count) {
			break;
		}
		vec3 lp = light_pos[i].xyz;
		float range = light_pos[i].w;
		vec3 lc = light_col[i].rgb * light_col[i].a;
		vec2 d2 = lp.xy - wp;
		float dist = length(d2);
		vec3 L = normalize(vec3(d2.x, d2.y, lp.z));
		float att = pow(clamp(1.0 - dist / range, 0.0, 1.0), 2.0);
		// light soaking into the water body (subsurface-ish, weak; deep water stays dark)
		col += body * lc * att * (0.6 + 0.8 * max(dot(n, L), 0.0)) * (1.0 - depth * 0.55) * (1.0 - shade * 0.85);
		// mirror reflection: a streak that stretches toward the camera and breaks on the moving ripples
		// highlight stretched along the current: damp the normal's tilt along the flow, keep it across
		vec2 nxy = n.xy - dir * dot(n.xy, dir) * 0.75;
		// fine ripples only matter where there is light to catch them
		vec2 pm = mix(p0, p1, w1);
		nxy += vec2(gnoise(pm * 0.9 + TIME * 0.6), gnoise(pm * 0.9 - TIME * 0.5 + 3.0)) * 0.10 * att;
		vec3 na = normalize(vec3(nxy, n.z));
		vec3 H = normalize(L + V);
		float nh = max(dot(na, H), 0.0);
		float spec = pow(nh, shininess * 0.45) * 2.2 + pow(nh, shininess * 0.1) * 0.35;
		float glint = smoothstep(0.55, 1.0, nh) * smoothstep(0.45, 0.85, gnoise(p0 * 0.22) * 0.5 + 0.5) * glitter;
		float reach = 1.0 / (1.0 + pow(dist / (range * 0.55), 2.0));
		col += lc * (spec + glint * 0.35) * fres * reach * (1.0 - shade);
	}

	// blood plumes: tinted, spreading and fading as they drift downstream
	for (int i = 0; i < 8; i++) {
		if (i >= blood_count) {
			break;
		}
		vec2 rel = (wp - blood[i].xy) / (blood[i].w * (0.5 + blood[i].z * 1.5)) * vec2(1.0, 1.2);
		if (abs(rel.x) < 0.5 && abs(rel.y) < 0.5) {
			vec2 wob = vec2(gnoise(wp * 0.08 + TIME * 0.3), gnoise(wp * 0.08 - TIME * 0.25 + 4.0)) * 0.08;
			float a = texture(blood_tex, rel + 0.5 + wob).a * (1.0 - blood[i].z) * 0.85;
			col = mix(col, vec3(0.32, 0.03, 0.03) * (0.6 + 0.6 * max(col.r * 4.0, 0.4)), a);
		}
	}
	// foam only where the field asks for it (obstacles, outfalls, junctions), carried by the current
	float fn = mix(foam_noise(p0 * 0.8), foam_noise(p1 * 0.8 + 11.0), w1);
	float foam = smoothstep(1.0 - foam_amt * 0.9, 1.05 - foam_amt * 0.75, fn) * foam_amt;
	vec3 foam_light = ambient * 1.6;
	for (int i = 0; i < 4; i++) {
		if (i >= light_count) {
			break;
		}
		float dist = length(light_pos[i].xy - wp);
		foam_light += light_col[i].rgb * light_col[i].a * pow(clamp(1.0 - dist / light_pos[i].w, 0.0, 1.0), 2.0) * 0.8;
	}
	col = mix(col, vec3(0.72, 0.78, 0.76) * foam_light * (1.0 - shade * 0.6), clamp(foam, 0.0, 0.85));

	// soft shoulder on the brightest reflections so the peak never clips to a hard white spot
	col = col / (1.0 + max(col - 0.55, vec3(0.0)) * 0.9);
	// the north bank's short face throws the water right below it into shadow
	col *= 1.0 - lip * 0.55;
	// wet contact line where the water meets the stone (thin, follows the pixel bank exactly)
	col *= mix(0.55, 1.0, smoothstep(0.0, 1.6, shore));
	COLOR = vec4(col, 1.0);
}
